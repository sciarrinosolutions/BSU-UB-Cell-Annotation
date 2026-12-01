# Shared settings, sourced by the pipeline scripts. Works on macOS and Linux/WSL.
#
# OP_WORK: folder holding both Open Problems repos, datasets, results and Nextflow
#   work folders. Defaults to /Volumes/op_work if it exists (David's Mac), else
#   $HOME/op_work. Override with e.g. `export OP_WORK=/some/path`.
# OP_MEMORY: memory for single Viash jobs (split step). Docker must have at least this.
if [ -z "${OP_WORK:-}" ]; then
  if [ -d /Volumes/op_work ]; then OP_WORK=/Volumes/op_work; else OP_WORK="$HOME/op_work"; fi
fi
OP_MEMORY="${OP_MEMORY:-7GB}"
export NXF_VER=24.10.4 NXF_ANSI_LOG=false
