#!/bin/bash
# One-time setup: clone the two official Open Problems repos at the pinned commits
# behind the January 2025 website results, apply our one-line fix, and build the code.
#
# Usage: pipeline/setup_repos.sh
#   Clones into $OP_WORK (see paths.sh; default $HOME/op_work on Linux/WSL).
#   Needs: git, Java 17+, Viash, Nextflow (run with NXF_VER=24.10.4), Docker running.
# Safe to re-run: existing clones are left in place and only checked/rebuilt.
set -euo pipefail
source "$(cd "$(dirname "$0")" && pwd)/paths.sh"

TASK_COMMIT=f52ca0a       # task_label_projection: split, methods, metrics
COMMON_COMMIT=b60eda0     # its common/ submodule at that commit
OP_COMMIT=f52c8c4         # openproblems: process_cellxgene_census dataset workflow

docker info >/dev/null 2>&1 || { echo "Start Docker first."; exit 1; }
mkdir -p "$OP_WORK"/{datasets/common,datasets/task_label_projection,results,nextflow_work}
cd "$OP_WORK"

clone_pinned() {  # <repo> <commit>
  local repo=$1 commit=$2
  [ -d "$repo" ] || git clone "https://github.com/openproblems-bio/$repo.git"
  git -C "$repo" checkout -B "pinned-$commit" "$commit"
  git -C "$repo" submodule update --init --recursive
}

echo "== task_label_projection @ $TASK_COMMIT"
clone_pinned task_label_projection "$TASK_COMMIT"
got=$(git -C task_label_projection/common rev-parse --short=7 HEAD)
[ "$got" = "$COMMON_COMMIT" ] || { echo "common/ submodule is at $got, expected $COMMON_COMMIT"; exit 1; }
(cd task_label_projection && viash ns build --parallel 2>&1 | tail -1)

echo "== openproblems @ $OP_COMMIT"
clone_pinned openproblems "$OP_COMMIT"
# Fix: the workflow at f52c8c4 calls an undefined `extract_metadata`; the declared
# dependency with the same arguments is `extract_uns_metadata`. Only affects the
# dataset metadata YAML, not the data.
WF=openproblems/src/datasets/workflows/scrnaseq/process_cellxgene_census/main.nf
sed 's/| extract_metadata\.run(/| extract_uns_metadata.run(/' "$WF" > "$WF.tmp" && mv "$WF.tmp" "$WF"
grep -q 'extract_uns_metadata.run(' "$WF" || { echo "Patch failed: $WF"; exit 1; }
(cd openproblems && viash ns build --parallel 2>&1 | tail -1)
# Docker images for the dataset-building components (about 2.5 GB each, shared layers)
(cd openproblems && viash ns build --setup cachedbuild \
  --query '^(datasets/(loaders/scrnaseq/cellxgene_census|normalization/log_cp|processors/(hvg|pca|knn))|utils/extract_uns_metadata)$' \
  2>&1 | tail -1)

echo "Done. Repos are in $OP_WORK. Method images are built by run_benchmark.sh when first used."
