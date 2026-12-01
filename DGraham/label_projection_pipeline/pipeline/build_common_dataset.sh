#!/bin/bash
# Build an Open Problems "common dataset" from CELLxGENE Census, using the
# official process_cellxgene_census workflow of openproblems-bio/openproblems
# pinned to f52c8c4 (the code that built the January 2025 benchmark datasets).
#
# Usage: pipeline/build_common_dataset.sh pipeline/datasets/<name>.yaml [OUT_DIR]
#   <name>.yaml holds `param_list:` (one entry per dataset, same keys as the
#   production script src/datasets/resource_scripts/cellxgene_census.sh) and
#   `normalization_methods:`.
#   OUT_DIR defaults to $OP_WORK/datasets/common (see paths.sh)
set -euo pipefail
source "$(cd "$(dirname "$0")" && pwd)/paths.sh"

SETTINGS="$(cd "$(dirname "$1")" && pwd)/$(basename "$1")"
OUT_DIR="${2:-$OP_WORK/datasets/common}"
OP_REPO="$OP_WORK/openproblems"
WORK_DIR="$OP_WORK/nextflow_work/datasets"
PIPELINE_DIR="$(cd "$(dirname "$0")" && pwd)"

[ -d "$OP_REPO" ] || { echo "Missing $OP_REPO. Set OP_WORK or run pipeline/setup_repos.sh (see REPRODUCE.md)."; exit 1; }
docker info >/dev/null 2>&1 || { echo "Start Docker Desktop first."; exit 1; }

PARAMS="$(mktemp -d "${TMPDIR:-/tmp}/build_common_dataset.XXXXXX")/params.yaml"
cat "$SETTINGS" > "$PARAMS"
cat >> "$PARAMS" << 'HERE'
output_dataset: '$id/dataset.h5ad'
output_meta: '$id/dataset_metadata.yaml'
output_state: '$id/state.yaml'
output_raw: force_null
output_normalized: force_null
output_pca: force_null
output_hvg: force_null
output_knn: force_null
HERE
echo "publish_dir: $OUT_DIR" >> "$PARAMS"

mkdir -p "$OUT_DIR" "$WORK_DIR"
cd "$OP_REPO"
echo "openproblems commit: $(git rev-parse --short HEAD)  settings: $SETTINGS"
nextflow run . \
  -main-script target/nextflow/datasets/workflows/scrnaseq/process_cellxgene_census/main.nf \
  -profile docker \
  -resume \
  -work-dir "$WORK_DIR" \
  -c common/nextflow_helpers/labels_ci.config \
  -c "$PIPELINE_DIR/local.config" \
  -params-file "$PARAMS"
