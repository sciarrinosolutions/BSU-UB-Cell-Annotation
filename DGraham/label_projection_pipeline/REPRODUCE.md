# Reproducing the DKD label-projection result

This guide rebuilds the Open Problems **Diabetic Kidney Disease (DKD)** benchmark from scratch, then checks that your scores match the published website results (January 2025) and David's run.

The pipeline is bash + Docker + Nextflow. It runs on Linux and macOS. **On Windows, everything runs inside WSL2** (a Linux system built into Windows); Nextflow doesn't run natively on Windows.

## What you need

- At least **8 GB RAM** (16 GB is more comfortable). Docker needs 7 GB for the Census download step.
- At least **40 GB free disk** on the drive that holds WSL and Docker (usually `C:`). The Docker images are about 2.5 GB each with shared layers.
- A stable internet connection. The first run downloads data from CELLxGENE Census and builds several Docker images.

## 1. Set up WSL2 and Docker (Windows only)

1. **Install WSL2 with Ubuntu.** In PowerShell as Administrator:
   ```powershell
   wsl --install -d Ubuntu-24.04
   ```
   Restart when asked, then open **Ubuntu** from the Start menu and create a Linux username and password.

2. **Give WSL enough memory.** Create the file `C:\Users\<your Windows user>\.wslconfig` with:
   ```ini
   [wsl2]
   memory=8GB
   ```
   Use `memory=12GB` if the PC has 16 GB or more. Then in PowerShell run `wsl --shutdown` so it takes effect.

3. **Install Docker Desktop for Windows.** In its settings:
   - General → **Use the WSL 2 based engine** is on.
   - Resources → WSL integration → turn on **Ubuntu-24.04**.

   With the WSL2 engine, Docker's memory comes from `.wslconfig` (step 2), not from a Docker slider.

4. **Check it** in the Ubuntu terminal:
   ```bash
   docker run --rm hello-world
   docker info | grep "Total Memory"     # should be about 7.5 GiB or more
   ```

**From here on, type every command in the Ubuntu (WSL) terminal**, not PowerShell or Git Bash.

## 2. Install the tools (inside Ubuntu / WSL)

```bash
sudo apt update && sudo apt install -y git curl openjdk-21-jdk-headless

mkdir -p ~/.local/bin && cd ~/.local/bin
curl -s https://get.nextflow.io | bash        # Nextflow launcher
curl -fsSL dl.viash.io | bash                 # Viash
chmod +x nextflow viash

cat >> ~/.bashrc << 'EOF'
export PATH="$HOME/.local/bin:$PATH"
export NXF_VER=24.10.4
EOF
source ~/.bashrc

java -version        # 17 or newer
nextflow -version    # must say 24.10.4
viash --version      # 0.9.x
```

**Nextflow must be 24.10.4.** Newer versions (26.x) reject the January 2025 code. The pipeline scripts set `NXF_VER=24.10.4` themselves, but setting it in `~/.bashrc` keeps manual runs consistent.

## 3. Get the code

Clone **inside WSL** (your Linux home folder), not into a Windows folder such as `C:\Users\...` or `/mnt/c/...`. Windows folders are slow from WSL and can break file permissions and line endings.

```bash
cd ~
git clone https://github.com/sciarrinosolutions/BSU-UB-Cell-Annotation.git
cd BSU-UB-Cell-Annotation
git switch dgraham/label-projection-pipeline   # until it is merged into main
cd DGraham/label_projection_pipeline
```

Run all the commands below from this `DGraham/label_projection_pipeline` folder.

## 4. One-time setup: the official repos

```bash
pipeline/setup_repos.sh
```

This creates `~/op_work` and, inside it:
- clones `openproblems-bio/task_label_projection` at commit **`f52ca0a`** (its `common/` submodule must be at `b60eda0`; the script checks this)
- clones `openproblems-bio/openproblems` at commit **`f52c8c4`**
- applies our one-line fix to `openproblems` (`extract_metadata` → `extract_uns_metadata`; it affects only the dataset metadata file)
- builds the code and the Docker images for the dataset-building steps

To keep data somewhere else, `export OP_WORK=/path/you/want` before running any script (and add it to `~/.bashrc`).

## 5. Build the DKD dataset from CELLxGENE

```bash
pipeline/build_common_dataset.sh pipeline/datasets/dkd.yaml
```

This downloads DKD from CELLxGENE Census version `2023-07-25` and processes it with the official workflow (log-CP10k normalization, HVGs, PCA, kNN graph). It is the slowest step.

**Check:** `~/op_work/datasets/common/cellxgene_census/dkd/dataset.h5ad` exists. It should have 39,176 cells, 11 donors and 13 cell types.

## 6. Hold out the published test donor

```bash
pipeline/split_dataset.sh cellxgene_census/dkd 1
```

Seed `1` selects donor **`control_3`**, the donor held out in the published run. The script prints the donors found and the one selected.

**Check:**
```bash
stat -c %s ~/op_work/datasets/task_label_projection/cellxgene_census/dkd/solution.h5ad
# expected: 159201224   (exactly the size listed on the Open Problems website)
```

## 7. Run the benchmark

```bash
pipeline/run_benchmark.sh "cellxgene_census/dkd" "logistic_regression,multilayer_perceptron" dkd_repro_lr_mlp
```

This builds the method images on first use, runs logistic regression, the multilayer perceptron and the three controls (`majority_vote`, `random_labels`, `true_labels`), and computes the metrics. Results go to `~/op_work/results/dkd_repro_lr_mlp/score_uns.yaml`.

> **Do not run `knn`.** It is not one of the project's 5 methods (see "Methods in scope" in [CLAUDE.md](CLAUDE.md)). Our first reproduction used it only as a validation check.

## 8. Compare with the expected results

| Method | Accuracy | F1 weighted | F1 macro | Expected match |
|---|---|---|---|---|
| Logistic regression | 0.9566 | 0.9561 | 0.9399 | within about 0.001 of published |
| Multilayer perceptron (published) | 0.9540 | 0.9529 | 0.9245 | not yet run by us; expect within about 0.01 |
| Majority vote | 0.2954 | 0.1347 | 0.0351 | exact |
| True labels | 1 | 1 | 1 | exact |

The published logistic regression values are 0.9572 / 0.9567 / 0.9413. Our run is about 0.0006 lower, probably because the method image installs the current scikit-learn, not the January 2025 version. That is far below the noise of a single held-out donor (about 0.01). The MLP row shows the published values. We have not run it locally yet, and the MLP's random initialization and the unpinned scikit-learn can move it slightly.

**Scaled score** (the number shown on the website): for each of accuracy and F1 weighted, macro and micro, compute `(x - floor) / (true_labels - floor)`, where `floor` is the lower of `majority_vote` and `random_labels` for that metric. Clip to [0, 1] and average the four. Expected: **LR 0.946, MLP about 0.939** (MLP computed from the published values). `random_labels` is random, so the third decimal can move slightly.

If majority vote matches exactly, your data and held-out donor are identical to the published run.

## Troubleshooting

| Symptom | Fix |
|---|---|
| `$'\r': command not found` or `bad interpreter` | The repo was cloned with Windows line endings. Delete it and clone again inside WSL (step 3). |
| `docker: command not found` in Ubuntu | Docker Desktop → Settings → Resources → WSL integration → enable Ubuntu. Restart the Ubuntu terminal. |
| A job exits with code **137** | Out of memory. Raise `memory=` in `.wslconfig`, then `wsl --shutdown`, then start Docker again. |
| Nextflow errors about `tempDir` or `nextflow.script.ScriptParser` | Wrong Nextflow version. `export NXF_VER=24.10.4`. |
| `Missing .../openproblems` or `.../task_label_projection` | Run `pipeline/setup_repos.sh`, or set `OP_WORK` to where you put the repos. |
| `Start Docker Desktop first.` | Start Docker Desktop on Windows and wait until it says it is running. |

## Recording a run

Every result must record: both commits (`f52ca0a`, `f52c8c4`), Census version `2023-07-25`, Nextflow `24.10.4`, the **seed** and the **held-out donor** (both in `split.log` next to the split files), and the run name. Store missing scores as NA, never 0.
