#!/bin/bash
# Run the official label-projection benchmark (task_label_projection, branch
# pinned-f52ca0a) on split datasets produced by pipeline/split_dataset.sh.
#
# Usage: pipeline/run_benchmark.sh "<dataset glob>" "<method,method,...>" [RUN_NAME]
#   e.g. pipeline/run_benchmark.sh "cellxgene_census/dkd" "logistic_regression,multilayer_perceptron"
# Project methods (official ids): logistic_regression, multilayer_perceptron,
#   scanvi, scanvi_scarches, scimilarity. Do not run knn (not in scope).
# The three control methods (needed for the scaled score) are always added.
# Results: $OP_WORK/results/<RUN_NAME>/ (see paths.sh)
set -euo pipefail
source "$(cd "$(dirname "$0")" && pwd)/paths.sh"

DATASETS="${1:?dataset glob, e.g. cellxgene_census/dkd or '**'}"
METHODS="${2:?comma-separated method ids}"
RUN_NAME="${3:-run_$(date +%Y-%m-%d_%H-%M-%S)}"
TASK_REPO="$OP_WORK/task_label_projection"
SPLIT_DIR="$OP_WORK/datasets/task_label_projection"
WORK_DIR="$OP_WORK/nextflow_work/benchmark"
PIPELINE_DIR="$(cd "$(dirname "$0")" && pwd)"

[ -d "$TASK_REPO" ] || { echo "Missing $TASK_REPO. Set OP_WORK or run pipeline/setup_repos.sh (see REPRODUCE.md)."; exit 1; }
docker info >/dev/null 2>&1 || { echo "Start Docker Desktop first."; exit 1; }

ALL_METHODS="$METHODS,majority_vote,random_labels,true_labels"
METHODS_JSON=$(echo "$ALL_METHODS" | awk -F, '{for(i=1;i<=NF;i++) printf "%s\"%s\"", (i>1?", ":""), $i}')

# build the Docker images of the selected components (cached after first time)
cd "$TASK_REPO"
QUERY="^(methods/($(echo "$METHODS" | tr , '|'))|control_methods/.*|metrics/.*)$"
viash ns build --setup cachedbuild --query "$QUERY" 2>&1 | tail -1

PARAMS="$(mktemp -d "${TMPDIR:-/tmp}/run_benchmark.XXXXXX")/params.yaml"
cat > "$PARAMS" << HERE
input_states: $SPLIT_DIR/$DATASETS/state.yaml
rename_keys: 'input_train:output_train;input_test:output_test;input_solution:output_solution'
output_state: "state.yaml"
publish_dir: $OP_WORK/results/$RUN_NAME
settings: '{"methods_include": [$METHODS_JSON]}'
HERE
cat "$PARAMS"

mkdir -p "$WORK_DIR"
echo "task commit: $(git rev-parse --short HEAD)"
nextflow run . \
  -main-script target/nextflow/workflows/run_benchmark/main.nf \
  -profile docker \
  -resume \
  -entry auto \
  -work-dir "$WORK_DIR" \
  -c common/nextflow_helpers/labels_ci.config \
  -c "$PIPELINE_DIR/local.config" \
  -params-file "$PARAMS"
