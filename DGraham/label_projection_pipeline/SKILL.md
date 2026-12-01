---
name: aai-cancer-immunity
description: Reference the AAI Cancer Immunity student research project's current objectives, dataset shortlist, benchmarking strategy, uncertainty collection, and proposed agentic architecture. Use when planning or implementing cell-type annotation experiments, method selection, error detection, or biological investigation.
---

# AAI Cancer Immunity — project reference

## Status and scope

Conversation snapshot: 2026-11-30; updated 2026-12-01 after a follow-up session that set up the official pipeline and reproduced published DKD results (see "Benchmark pipeline" below). Student researchers are investigating scRNA-seq cell-type annotation in collaboration with a cancer immunity lab. Two discussed objectives are (1) selecting an appropriate annotation method for a dataset and (2) evaluating annotations and flagging questionable labels for human review. Agentic investigation is a proposed extension, not a confirmed PI requirement. Do not assume the older project scope or that an agent is required. No validated selection rules exist yet. The first benchmark runs exist: DKD with logistic regression and kNN reproduces the published Open Problems scores (2026-12-01).

Dominic raised the hypothesis that dataset properties (sparsity, outliers, correlations, class imbalance and other factors) and model hyperparameters affect relative method performance. He favored manually running methods on quality datasets before designing a selector. Anne was asked about suitable datasets; the immediate milestone discussed was getting a benchmark running. Treat these as conversation context, not a current deadline.

## Research principles

- Establish empirical baselines before building automation. Treat the value of an agent as a research hypothesis.
- Distinguish experimentally supported labels from researcher-curated reference annotations; neither is infallible. A mismatch is not proof of a biological error.
- Use donor-disjoint reference/query splits where possible; reserve independent studies for final validation. Avoid leakage through preprocessing, hyperparameter tuning, calibration, or pretrained model training overlap.
- Multiple scenarios from one atlas are correlated, not independent datasets. Cell count is not the effective sample size for dataset-level method selection.
- Initially target individual-cell scRNA-seq annotation; cluster-level investigation can follow. Conventional Visium spots may contain multiple cells and require a different task (deconvolution); do not mix these with cell-level benchmarks.

## Existing benchmark evidence

Source discussed: Luecken et al. (2025), Open Problems, Nature Biotechnology, uploaded as `Luecken2025_OpenProblems_NatBiotech.pdf`, Supplementary Note 1.2 (Label projection).

The paper uses reference/query splits and compares predicted cell types against reference labels. Four biological datasets: human pancreas (including a 20% label-noise variant), mouse Tabula Muris Senis lung, C. elegans CeNGEN, and zebrafish. Methods include kNN, logistic regression, MLP, XGBoost, Seurat, scANVI and scArches. Metrics: accuracy, weighted F1, macro F1. Logistic regression with logCP10k led in five of eight evaluated scenarios. The authors report limited hyperparameter/preprocessing exploration and difficulties with unseen cell types. They identify confidence-aware unseen-label evaluation as future work.

The paper substantially covers dataset selection and benchmarking, partially covers performance analysis, but does not report a dedicated cell-level uncertainty/calibration or error-flagging evaluation. Do not confuse reference label noise with prediction uncertainty. Verified 2026-12-01: the official implementations do **not** retain per-cell probabilities. The task's prediction file format is only `obs["label_pred"]` plus `uns` IDs, and all five method scripts in `../open_problems/*/openproblems_implementation/` (logistic regression, MLP, scANVI, scANVI+scArches, SCimilarity) write only `label_pred`. Getting uncertainty therefore requires extending the method scripts (e.g. an extra `obsm["label_proba"]` slot), kept separate from the official scored output.

Resources:
- https://openproblems.bio/datasets/
- https://openproblems.bio/benchmarks/label_projection/
- https://github.com/openproblems-bio/openproblems
- https://github.com/openproblems-bio/task_label_projection (current task repo; local copies of method code and results are pinned to commit `f52ca0a`)
- Project repository previously discussed: https://github.com/sciarrinosolutions/BSU-UB-Cell-Annotation

The living benchmark differs from the 2025 paper. The website results in `../open_problems/_benchmark/` come from task commit `f52ca0a` (January 2025) on 6 CELLxGENE datasets (DKD, GTEx v9, HypoMap, Immune Cell Atlas, mouse pancreas, Tabula Sapiens), not the paper's v1 datasets. State which version a comparison refers to.

Benchmarking approach (adopted and validated 2026-12-01): reuse the official Viash/Nextflow code unchanged. Use `task_label_projection@f52ca0a` for split, methods and metrics, and `openproblems@f52c8c4` `process_cellxgene_census` to build datasets from CELLxGENE Census. Wrapper scripts are in `pipeline/`. Validation: the rebuilt DKD dataset (Census 2023-07-25) with held-out donor `control_3` reproduces the published DKD results. kNN (run as a validation check only; not a project method) matches exactly, logistic regression is within 0.0006, and both scaled scores match (0.946 / 0.936). The official split has no seed, so always record seed and held-out donor. The published full datasets on S3 are not publicly downloadable; rebuild from Census instead. Controls (random labels, majority vote, true labels) must run on every dataset because the scaled score is normalized between them. Note the official split holds out a single random donor once, and LR/MLP use a PCA fit on all cells (train + test), which differs from the stricter leakage rule below. Details and run commands are in the next section.

## Benchmark pipeline (validated on DKD)

Goal: a standardized label-projection benchmark for the 5 methods in `../open_problems/`, runnable on datasets outside openproblems.bio, with scores that follow the Open Problems protocol and stay comparable to the published website results. To set it up on a new machine, follow [REPRODUCE.md](REPRODUCE.md).

Methods in scope (all scored above 0.8 on Immune Cell Atlas), with official ids: logistic regression (`logistic_regression`), multilayer perceptron (`multilayer_perceptron`), scANVI (`scanvi`), scANVI + scArches (`scanvi_scarches`) and SCimilarity (`scimilarity`). Do not run `knn` or other benchmark methods.

| Step | Status (2026-12-01) |
|---|---|
| Get the official pipeline running | ✅ done (test run passes) |
| Reproduce a published result | ✅ DKD, logistic regression (scaled 0.946, matches). kNN was also run as a validation check only; it is not a project method. Next reproduction: LR + MLP |
| Reusable builder for new CELLxGENE datasets | ✅ `pipeline/` (setup + 3 scripts) |
| Second validation dataset (e.g. Immune Cell Atlas, about 360k cells) | ⬜ may exceed 7 GB of Docker memory on an 8 GB laptop |
| Per-cell probabilities (extension output) | ⬜ not started |
| GPU methods (scANVI, scArches, SCimilarity) | ⬜ need an HPC cluster or a GPU cloud machine |
| Our own / cancer datasets | ⬜ not started |

### Protocol rules

- **Reuse the official code; change only the input data.** Benchmark: `openproblems-bio/task_label_projection@f52ca0a` (January 2025, the version behind the website results). Dataset processing: `openproblems-bio/openproblems@f52c8c4` (`process_cellxgene_census`).
- **Scaled score** (verified against the website): for each of accuracy, F1 weighted, F1 macro and F1 micro, compute `(x - min(majority_vote, random_labels)) / (true_labels - that min)`, clip to [0, 1], then average. The floor is the *lower* control per metric. `random_labels` is random, so the floor varies slightly between runs. It is the only number comparable across datasets.
- **Keep official defaults:** scANVI with all genes; scikit-learn defaults for logistic regression and the MLP; SCimilarity model v1.1.
- **Keep extensions separate from official scores** (per-cell probabilities, per-cell-type metrics and confusion matrices, repeated donor hold-outs or seeds). Always report the protocol-identical result alongside them.

### Commands (`pipeline/`)

All data lives under `$OP_WORK` (set in `pipeline/paths.sh`: `/Volumes/op_work` if it exists, otherwise `$HOME/op_work`; override by exporting `OP_WORK`).

| Step | Command | Output |
|---|---|---|
| 0. One-time setup | `pipeline/setup_repos.sh` | both Open Problems repos in `$OP_WORK`, pinned and patched |
| 1. CELLxGENE → Common Dataset | `pipeline/build_common_dataset.sh pipeline/datasets/<name>.yaml` | `$OP_WORK/datasets/common/<id>/dataset.h5ad` |
| 2. Hold out one donor | `pipeline/split_dataset.sh <dataset_id> <seed>` | `$OP_WORK/datasets/task_label_projection/<id>/{train,test,solution}.h5ad` |
| 3. Run benchmark | `pipeline/run_benchmark.sh "<dataset glob>" "<method,...>" [run_name]` | `$OP_WORK/results/<run_name>/score_uns.yaml` |

- The scripts are bash (macOS or Linux; on Windows use WSL2).
- **Settings files** in `pipeline/datasets/` follow the production entries in `src/datasets/resource_scripts/cellxgene_census.sh` at `f52c8c4`, with `normalization_methods: [log_cp10k]`. For a new dataset, copy `dkd.yaml` and change the ID, filter, batch and descriptions.
- **Splits:** the official split has no seed, so always pass and record one. `split.log` in the output folder records the seed and the donor.
- **Local patch** to `openproblems@f52c8c4`, applied by `setup_repos.sh`: `process_cellxgene_census/main.nf` called the undefined `extract_metadata`; it now calls `extract_uns_metadata` (the declared dependency, same arguments). It affects only the metadata YAML step.
- `pipeline/local.config` caps jobs at 7 GB and 4 CPUs (sized for an 8 GB laptop), so jobs run one at a time. Raise it on a bigger machine; scores don't depend on it.

### DKD reproduction (run `dkd_repro_lr_knn`)

- Dataset: Census `2023-07-25`, dataset IDs `ad0bf220-dd49-4b71-bb5c-576fee675d2b` and `e067e5ca-e53e-485f-aa8e-efd5435229c8`, batch `donor_id`. 39,176 cells, 11 donors, 13 cell types. Today's `openproblems-bio/datasets` repo uses a different Census version and one dataset ID; don't use it to reproduce January 2025.
- Published held-out donor is `control_3`, identified by exactly matching the published majority-vote accuracy (0.2954), weighted F1 and macro F1. `split_dataset.sh cellxgene_census/dkd 1` selects it. The solution file is 159,201,224 bytes, same as the website listing.
- kNN (validation check only, not a project method) matches to 4 decimal places. To redo the reproduction, run LR + MLP instead (REPRODUCE.md step 7). Logistic regression is 0.0006 lower on accuracy, probably from unpinned scikit-learn (1.9.1 in the image on 2026-12-01).

### Environment requirements

- **Tools:** Docker, git, Java 17+, Viash 0.9.x, Nextflow. AWS CLI only for test resources.
- **Nextflow 24.10.4** (`NXF_VER=24.10.4`, set by `paths.sh`). Nextflow 26 rejects the pinned commits' config (`tempDir`) and generated modules (`nextflow.script.ScriptParser`).
- **Docker memory: at least 7 GB.** The Census download was OOM-killed at 4 GB (exit 137).
- **Building images:** build code with `viash ns build --parallel`, then images only for needed components with `--setup cachedbuild --query '<regex>'` (about 2.5 GB each, shared layers). `setup_repos.sh` and `run_benchmark.sh` do this.
- **S3:** test resources download with `aws s3 sync --no-sign-request` from `s3://openproblems-data/resources_test/...`. Full datasets under `s3://openproblems-data/resources/...` are AccessDenied; rebuild from Census.
- **Not in git** (live in `$OP_WORK`): datasets, results, Nextflow work folders, and the two Open Problems repos — `task_label_projection/` on branch `pinned-f52ca0a` (`common/` submodule at `b60eda0`; its `main` is newer, with floating image tags, scANVI via `scvi-tools`, and the LR `scran` variant removed) and `openproblems/` on branch `pinned-f52c8c4`.

### Repository layout

- This folder (`DGraham/label_projection_pipeline/` in `sciarrinosolutions/BSU-UB-Cell-Annotation`): `SKILL.md`, `REPRODUCE.md`, `pipeline/`.
- `../open_problems/README.md`: summary of the top-5 methods on Immune Cell Atlas; start here for method background. `../open_problems/<method>/` holds `README.md`, `openproblems_implementation/` (exact benchmark code), `docs/` and `github/`.
- `../open_problems/_benchmark/`: papers, full published results (`label_projection_results_all.csv`, page JSON) and task code excerpts. `../open_problems/papers.csv`: citations and open-access links.
- `../preliminary_research/`: early literature review and sources.

### Facts to keep straight

- We reproduce and compare against the **website** benchmark (`f52ca0a`, 6 CELLxGENE datasets), not the paper's v1 (decided).
- One donor is held out once, so differences of about 0.01 are noise.
- Micro F1 equals accuracy here; macro F1 reflects rare cell types.
- SCimilarity works on human data only. scANVI is transductive (test cells are in training, unlabelled). None of the 5 methods abstains or detects novel cell types.

### Working conventions

- Pin and record every version: task and openproblems commits, Census version, image package versions, parameters, **seed and held-out donor**.
- Store results in the dataset-level and cell-level tables (schemas below). Store missing or inapplicable scores as NA, never as 0.
- Verify claims about current repo code, dataset metadata or method outputs against the source before acting on them; the living benchmark changes over time.

## Dataset shortlist and qualification

Prioritized candidates (not verified gold standards):

| Dataset | Role | Source |
|---|---|---|
| Diabetic Kidney Disease | Smaller initial pipeline test; single-nucleus data, not cancer | https://openproblems.bio/datasets/cellxgene_census-dkd/ |
| Immune Cell Atlas | Immune diversity and donor generalization; possible CellTypist annotation bias | https://openproblems.bio/datasets/cellxgene_census-immune_cell_atlas/ |
| Tabula Sapiens | Diverse tissues and cell compartments | https://openproblems.bio/datasets/cellxgene_census-tabula_sapiens/ |
| Chan et al. 2021 lung cancer atlas | SCLC, LUAD and normal lung comparisons | https://cellxgene.cziscience.com/collections/62e8f058-9c37-48bc-9200-e767f318a8ec |
| Wu et al. breast cancer | Tumor, immune and stromal diversity | GEO GSE176078 |
| Pelka et al. colorectal cancer | Tumor immune environment and scalability | GEO GSE178341 |
| Cheng et al. pan-cancer myeloid atlas | Difficult myeloid subtype distinctions | GEO GSE154763 |
| Zheng Sorted PBMC | Experimentally sorted immune populations | Benchmark archive below |
| CellBench | Known cell-line populations; controlled classification, not complex tumor tissue | Benchmark archive below |

Other candidates discussed: GTEx v9, HypoMap, mouse pancreatic islet atlas, Baron/Muraro/Segerstolpe pancreas, Zheng 68K PBMC, and Slide-tags human skin melanoma (verify labels and resolution). Other repositories: https://cellxgene.cziscience.com/, https://tisch.compbio.cn/home/, https://www.ncbi.nlm.nih.gov/geo/, https://doi.org/10.5281/zenodo.3357167.

CELLxGENE filters: Homo sapiens; suspension type Cell; 10x 3' v2/v3/v3.1 or 5' v1/v2 transcription profiling; relevant cancer types and normal controls. Start with one assay (e.g. 10x 3' v3) to reduce variability; expand later to other technologies and nuclei as separate conditions. Verify actual filter names. Prefer manageable datasets initially (roughly 10k–100k cells, multiple donors; not hard requirements).

Qualification: documented annotation methodology, expert curation, independent experimental evidence when available, raw counts, per-cell labels, donor IDs, cell-type diversity, harmonizable label granularity, publication, model training overlap. Inspect actual h5ad files; do not assume catalog inclusion implies gold-standard labels. Chan study: DOI 10.1016/j.ccell.2021.09.008; https://github.com/dpeerlab/SCLC_atlas-HTAN. Exact downloadable metadata and labels remain unverified.

## Seven-phase roadmap

1. **Dataset selection and characterization:** standardize data and record cell/gene counts, sparsity, imbalance, label granularity, donors/batches, assay, tissue, disease, reference/query similarity. Deliver dataset inventory.
2. **Benchmark methods:** reproduce or extend Open Problems. Start with logistic regression and one additional method; later scANVI, scArches, SCimilarity, etc. Collect accuracy, macro/weighted F1, per-type metrics, confusion matrices, runtime/memory and per-cell outputs. Use consistent splits and recommended preprocessing; record versions and parameters.
3. **Analyze results:** study predictors of relative method performance and annotation errors. Examine high-confidence errors, calibration, marker evidence, neighbor consistency and method disagreement. Explore donor/tissue holdouts, reference size, sparsity, imbalance, missing reference types and hyperparameters as controlled scenarios.
4. **Task 1 — method selection:** compare best-overall fixed method with rules and, only if enough independent tasks exist, statistical/ML selection. Validate on unseen datasets. Define what “best” means (e.g. macro F1, resource constraints) before evaluation.
5. **Task 2A — flagging:** confidence-threshold baseline, multivariable rules, then supervised error classifier if warranted. Optimize error recall versus review workload; evaluate on independent data.
6. **Task 2B — investigation (proposed):** fixed biological investigation workflow versus ReAct agent; use marker panels, reference neighbors, method comparisons and literature retrieval. Return evidence-supported alternative labels or unresolved status; human review remains authoritative.
7. **Integration and evaluation:** validate on independent cancer datasets, compare non-agentic and agentic approaches, measure correction quality, review workload, costs and explanation quality; document limitations.

Immediate priority: phases 1–3. Download a manageable dataset, inspect AnnData, create donor-aware split, run logistic regression, retain probabilities and labels, calculate metrics, examine errors, repeat with another method.

Progress (2026-12-01): phase 2 has started. The pipeline runs, and DKD is reproduced for logistic regression (kNN was also run, as a validation check only). Not yet done:
- the MLP on DKD
- keeping per-cell probabilities (needs extended method scripts)
- per-type metrics and confusion matrices
- a second validation dataset
- the GPU methods

Compute constraint (2026-12-01): an 8 GB laptop without a CUDA GPU (e.g. David's Intel Mac) runs the CPU methods on datasets of about 40k cells, using an external drive for data and Docker, with 7 GB of Docker memory. Larger atlases (Immune Cell Atlas, about 360k cells) may not fit. scANVI (about 65 GB RAM on Immune Cell Atlas), scArches and SCimilarity need an HPC cluster or a GPU cloud machine; availability not yet confirmed.

## Implementation notes: uncertainty

For scikit-learn logistic regression, use `predict()` and `predict_proba()`; probability columns follow `model.classes_`. Fit preprocessing/model only on reference training data as appropriate. Preserve cell IDs and class order.

```python
import numpy as np
import pandas as pd
from scipy.stats import entropy
from sklearn.linear_model import LogisticRegression

model = LogisticRegression(max_iter=1000)
model.fit(X_train, y_train)
p = model.predict_proba(X_test)
order = np.argsort(p, axis=1)
results = pd.DataFrame({
    'cell_id': np.asarray(cell_ids),
    'reference_label': np.asarray(y_test),
    'predicted_label': model.predict(X_test),
    'confidence': p.max(axis=1),
    'second_predicted_label': model.classes_[order[:, -2]],
    'probability_margin': p.max(axis=1) - p[np.arange(len(p)), order[:, -2]],
    'entropy': entropy(p, axis=1),
})
results['correct'] = results.reference_label == results.predicted_label
prob_df = pd.DataFrame(p, index=cell_ids, columns=model.classes_)
```

Example assumes at least two classes and aligned arrays. Confidence is maximum class probability, margin is top-two difference, entropy measures distribution spread (normalize by log of class count if useful). High confidence can still be wrong. Store full distributions when available. Not all method scores are probabilities or comparable across methods; calibrate/evaluate separately using held-out data.

Potential extraction interfaces (verify versions): scANVI `predict(adata_query, soft=True)`; CellTypist `probability_matrix` (one-vs-rest scores need not sum to one); Seurat label transfer scores; SCimilarity neighbor agreement/distances; scArches depends on underlying classifier. Do not compute categorical entropy on arbitrary scores without a justified conversion.

Dataset-level table: dataset_id, experiment_id, split, dataset/reference/query features, method/version/parameters, accuracy, macro_f1, weighted_f1, per-type metrics, runtime, memory.

Cell-level table (one row per cell per method/run): dataset_id, experiment_id, cell_id, donor_id, method, reference_label, predicted_label, confidence, score_type, second_predicted_label, probability_margin, entropy, correct. Optional marker expression, neighborhood consistency, method agreement, reference distance, sequencing depth. Store probability matrices separately with class labels and run IDs. Missing or inapplicable scores should remain missing, not zero.

Error detection target: mismatch with curated reference, not proven biological error. Generate out-of-sample predictions for training the error detector. Evaluate calibration, error precision/recall, fraction flagged, and risk versus coverage. Compare against simple confidence threshold before complex models. Features requiring multiple methods add compute and must be available at inference.

## Agent design and evaluation

Proposed pipeline: input -> characterize/select method -> annotate -> deterministic/ML error detection -> retain unflagged labels provisionally; group flagged cells -> fixed workflow or agent investigation -> human review.

Potential read-only tools: get_cluster_markers, check_marker_panel, compare_method_labels, query_reference_neighbors, search_evidence. Agent dynamically chooses evidence based on case, returns proposed label, reason codes, evidence citations and unresolved status. Earlier discussion suggested bounded steps, validation, audit traces and human escalation; these are design proposals, not finalized requirements. Do not equate an LLM explanation or fixed RAG workflow with an agent.

Compare A confidence threshold, B multivariable rules, C supervised error detector, D same detector + fixed biological investigation, E same detector + ReAct investigation. Evaluate flagging separately from correction; if D/E receive identical flagged cases, their initial flagging metrics will be identical. Assess correction accuracy against appropriate reference/expert review, evidence quality, workload, cost and time. Keep the agent only if it provides measurable additional value.

## Open questions and limitations

Pipeline questions (ask the user; don't assume):
- Compute for the GPU methods: is there an HPC cluster (Slurm, Singularity or Apptainer) or a cloud machine with a GPU?
- Extended outputs (probabilities, repeated splits, per-type metrics) require extending the method scripts on a branch.
- Which datasets come next, and how are they prepared? Decide label harmonization (Cell Ontology or authors' labels) and whether to keep malignant cells and cell types seen only in the test set.
- Methods: just the 5 plus controls, or also cheap baselines (XGBoost, Seurat)?
- Pin scikit-learn in the LR and MLP images for exact reproduction, or accept differences of about 0.001?

General:
- Confirm PI-approved scope, label granularity (cell versus cluster), reference availability, compute budget and reviewer capacity.
- Verify current benchmark wrappers, available intermediate outputs, dataset metadata and annotation quality before implementation.
- Check pretrained model overlap with test studies; reserve independent validation data.
- Determine sufficient independent datasets for method selection; do not fit a complex selector from a handful of atlases.
- No numerical example from the conversation constitutes measured benchmark results. Prior suggested thresholds (0.70 confidence, 0.15 margin) were illustrative only.
- This skill summarizes a conversation, not a systematic literature review or validated protocol. Reopen primary sources when exact claims are needed.
