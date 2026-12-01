#!/bin/bash
# Split a common dataset into train/test/solution with the official
# task_label_projection process_dataset component (one held-out batch = donor).
#
# Usage: pipeline/split_dataset.sh <dataset_id> <seed>
#   e.g. pipeline/split_dataset.sh cellxgene_census/dkd 1
# The script picks random.sample(batch_categories, 1) after random.seed(seed);
# the selected donor is printed. Record the seed: without one the split is
# not reproducible (the official benchmark ran without a seed).
# Input:  $OP_WORK/datasets/common/<dataset_id>/dataset.h5ad
# Output: $OP_WORK/datasets/task_label_projection/<dataset_id>/{train,test,solution}.h5ad + state.yaml
set -euo pipefail
source "$(cd "$(dirname "$0")" && pwd)/paths.sh"

ID="${1:?dataset id, e.g. cellxgene_census/dkd}"
SEED="${2:?seed (integer >= 1)}"
TASK_REPO="$OP_WORK/task_label_projection"
IN="$OP_WORK/datasets/common/$ID/dataset.h5ad"
OUT="$OP_WORK/datasets/task_label_projection/$ID"

[ -f "$IN" ] || { echo "Missing $IN (set OP_WORK, or build the dataset first)."; exit 1; }
docker info >/dev/null 2>&1 || { echo "Start Docker Desktop first."; exit 1; }

mkdir -p "$OUT"
EXE="$TASK_REPO/target/executable/data_processors/process_dataset/process_dataset"
"$EXE" ---setup cachedbuild >/dev/null
"$EXE" ---memory "$OP_MEMORY" --input "$IN" --seed "$SEED" \
  --output_train "$OUT/train.h5ad" --output_test "$OUT/test.h5ad" --output_solution "$OUT/solution.h5ad" \
  | tee "$OUT/split.log" | grep -E "Batches found|Selected test batches"
printf 'id: %s\noutput_train: !file train.h5ad\noutput_test: !file test.h5ad\noutput_solution: !file solution.h5ad\n' "$ID" > "$OUT/state.yaml"
echo "seed: $SEED" >> "$OUT/split.log"
