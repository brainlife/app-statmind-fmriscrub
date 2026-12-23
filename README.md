<p align="center">
  <img src="docs/images/measure-projection-ALB1-run4.png" alt="Projection scrubbing measure over time for one fMRI run, with the flagged timepoints in red" width="600">
</p>

<h1 align="center">fMRIscrub outlier timepoints</h1>

<p align="center">
  Spike regressors, a quality-control report and, if you ask for it, a cleaned copy of the data, from one fMRI run (CIFTI or volume), with the StatMIND lab's fMRIscrub R package.
</p>

<!-- DOI badge: added when the App is registered on brainlife.io -->
<p align="center">
  <a href="https://github.com/brainlife/abcd-spec"><img src="https://img.shields.io/badge/ABCD%20spec-v1.1-green" alt="ABCD spec v1.1"></a>
  <a href="https://github.com/mandymejia/fMRIscrub"><img src="https://img.shields.io/badge/fMRIscrub-0.15.2-orange" alt="fMRIscrub 0.15.2"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-GPL--3-lightgrey" alt="GPL-3 license"></a>
</p>

The method and the fMRIscrub R package are by the StatMIND lab (Amanda Mejia), with many thanks to them. This
App wraps the package for brainlife.io and is maintained by the brainlife.io team.

## At a glance

<!-- brainlife-app:begin (generated from the App manifest; edit the manifest, not this block) -->

> **Flags outlying timepoints of an fMRI run with the fMRIscrub R package (projection scrubbing, DVARS or FD) and writes one spike regressor per flagged timepoint, an HTML report and, optionally, a cleaned copy of the data.**

Reads a CIFTI dtseries (for example fMRIPrep surface output) or a volume BOLD run with its brain mask, and optionally its regressors (confounds) table. Flags outlying timepoints with fMRIscrub's projection scrubbing (default), DVARS (dual cutoff) or framewise displacement. The regressors output keeps every incoming column unchanged and adds one statmind_spike_NNN column per flagged timepoint, or holds only the spike columns (regressors_out = spikes) for Apps that regress out every column. The spike regressors are meant to be added to the design of the model fitted later (GLM, connectivity); the cleaned copy is optional.

| | |
|---|---|
| **Inputs** | `neuro/cifti` (optional) · `neuro/regressors` (optional) · `neuro/func/task` (optional) · `neuro/mask` (optional) |
| **Outputs** | `neuro/regressors` · `report/html` · `neuro/cifti` · `neuro/func/task` |
| **Container** | `brainlife/statmind-r:2027.01` |
| **Resources** | 4 CPUs · 16 GB memory · 2 h walltime |

#### Inputs

| Input | Datatype | Required | Description |
|---|---|---|---|
| `cifti` | `neuro/cifti` (dtseries) | no | BOLD timeseries as a CIFTI dtseries, for example the fMRIPrep surface output. Give this or the bold + mask pair, not both. Must be a timeseries (dtseries with at least two timepoints); maps such as dscalar or dlabel are refused. |
| `regressors` | `neuro/regressors` | no | Regressors (confounds) table of the same run, one row per timepoint, as written by fMRIPrep. Required by method FD, which needs the columns trans_x, trans_y, trans_z, rot_x, rot_y, rot_z. The number of rows must equal the number of timepoints. |
| `bold` | `neuro/func/task` | no | Volume BOLD run (4D NIfTI). Give it together with mask, instead of cifti. |
| `mask` | `neuro/mask` | no | Brain mask of the volume BOLD run. Same dimensions as bold. |

#### Outputs

| Output | Datatype | Description |
|---|---|---|
| `regressors` | `neuro/regressors` | regressors.tsv and regressors.json: the incoming columns unchanged plus one statmind_spike_NNN column per flagged timepoint (only the spike columns with regressors_out = spikes). Object tags statmind, fmriscrub. |
| `report` | `report/html` | HTML report with the method, cutoff, flagged timepoints, a plot of the measure over time and the citations; html/measure.tsv holds the measure per timepoint. |
| `cifti_cleaned` | `neuro/cifti` | Cleaned CIFTI dtseries (cifti.nii), written only with write_cleaned and CIFTI input. The resolution tag (91k, 32k or 170k) is added at run time. |
| `bold_cleaned` | `neuro/func/task` | Cleaned volume BOLD run (bold.nii.gz, float32), written only with write_cleaned and volume input. |

<details>
<summary><b>Parameters</b> (6)</summary>

| Parameter | Type | Default | Description |
|---|---|---|---|
| `method` | enum | `projection` | How outlying timepoints are found. Options: `projection`, `DVARS`, `FD`. |
| `cutoff` | number | `4` | Cutoff for projection scrubbing, as a multiple of the median leverage. Used by method projection. |
| `fd_cutoff` | number | `0.4` | Framewise displacement cutoff. Used by method FD. (mm) |
| `regressors_out` | enum | `all` | Columns of the regressors output. Options: `all`, `spikes`. |
| `write_cleaned` | boolean | `false` | Also write a cleaned copy of the data (slow drifts, motion when available, and spikes regressed out). |
| `drop_flagged` | boolean | `false` | In the cleaned copy, remove the flagged timepoints instead of regressing them out. |

</details>

<!-- brainlife-app:end -->

## Running the App

### On brainlife.io

The App is not registered on brainlife.io yet. Once it is, you find it by searching for "fMRIscrub" on the
**Apps** page.

1. **Prepare the inputs in your project.** Run fMRIPrep on the BOLD run first:
   - for surface data, [fMRIPrep - Surface Output](https://doi.org/10.25663/brainlife.app.267) gives a
     `neuro/cifti` dataset with datatype tag `dtseries` and a `neuro/regressors` dataset;
   - for volume data, [fMRIPrep - Volume Output](https://doi.org/10.25663/brainlife.app.160) gives a
     `neuro/func/task` dataset (tag `preprocessed`), a `neuro/mask` dataset (tags `brain`, `bold`, `func`) and a
     `neuro/regressors` dataset.
2. **Open the App** from the Apps page and press **Execute**.
3. **Choose the inputs**, all from the same subject and run. Give exactly one of:
   - `cifti`: the `neuro/cifti` dtseries, or
   - `bold` and `mask`: the volume BOLD run and its brain mask.

   Add `regressors`, the `neuro/regressors` dataset of the same run. It is optional for `projection` and
   `DVARS`, and required for `FD`. With it, the output table keeps all of fMRIPrep's columns, which most
   downstream Apps need (see [Using it with other Apps](#using-it-with-other-apps)).
4. **Set the options.** The defaults suit most runs.

   | Option | Default | When to change it |
   |---|---|---|
   | `method` | `projection` | `projection` is fMRIscrub's data-driven method and the default of its `IDvols()`. Choose `DVARS` for the classic intensity-change rule, or `FD` to flag head motion from the motion parameters (needs `regressors`). |
   | `cutoff` | `4` | Used by `projection` only. Raise it to flag fewer timepoints, lower it to flag more. If more than half of the run is flagged, the App warns you; look at the report before going on. |
   | `fd_cutoff` | `0.4` (mm) | Used by `FD` only. Lower it to flag smaller movements. |
   | `regressors_out` | `all` | Depends on the next App. Keep `all` for Apps that pick fMRIPrep columns by name. Choose `spikes` for Apps that regress out every column of the table. |
   | `write_cleaned` | `false` | Turn it on only when the next step needs cleaned data instead of regressors. Adding the spike regressors to the later model is usually better (see below). |
   | `drop_flagged` | `false` | Used only with `write_cleaned`. Removes the flagged timepoints from the cleaned copy instead of regressing them out. The `regressors` output still has one row per original timepoint, so it no longer lines up with that copy. |

5. **Submit.** A 168-timepoint, 91k-grayordinate run takes seconds to a minute. The task log shows how many
   timepoints were flagged, for example `16 of 168 timepoints flagged as outliers (method projection, cutoff 0.0601).`

**What appears in your project:**

| Output | Datatype and tags | What it is |
|---|---|---|
| `regressors` | `neuro/regressors`; object tags `statmind`, `fmriscrub`; meta `method`, `n_flagged`, `n_timepoints` | `regressors.tsv` and `regressors.json`, ready for the next App |
| `report` | `report/html` | The QC page; open it with the HTML viewer |
| `cifti_cleaned` | `neuro/cifti`; datatype tags `dtseries`, `scrubbed` and the resolution (`91k`, `32k` or `170k`) | Only with `write_cleaned` and CIFTI input |
| `bold_cleaned` | `neuro/func/task`; datatype tag `scrubbed` | Only with `write_cleaned` and volume input |

The spike regressors are meant to be added to the model you fit afterwards (a GLM or a connectivity model), as
extra columns of its design, so the model accounts for the outlying timepoints while it estimates everything
else. Regressing noise out first and fitting the model on the cleaned copy removes degrees of freedom a second
time without telling the model, which is why `write_cleaned` is off by default.

### Locally

You need [Singularity/Apptainer](https://apptainer.org/) (`main` runs `singularity exec` on
`docker://brainlife/statmind-r:2027.01`, which holds R, fMRIscrub and Connectome Workbench). Nothing else is
needed on the host.

1. Clone this repository:

   ```bash
   git clone https://github.com/brainlife/app-statmind-fmriscrub.git
   ```

2. In a working folder, create `config.json` with the paths to your inputs and the options you want. For a
   CIFTI run with its fMRIPrep regressors:

   ```json
   {
     "cifti": "/data/sub-01/func/sub-01_task-rest_space-fsLR_den-91k_bold.dtseries.nii",
     "regressors": "/data/sub-01/func/sub-01_task-rest_desc-confounds_timeseries.tsv",
     "method": "projection",
     "cutoff": 4,
     "fd_cutoff": 0.4,
     "regressors_out": "all",
     "write_cleaned": false,
     "drop_flagged": false
   }
   ```

   For volume data, give `bold` and `mask` instead of `cifti`. The App reads `regressors.json` from next to the
   regressors file when it is there (`x.tsv` gives `x.json`).

3. Run the App from that folder. The outputs (`regressors/`, `report/`, and `cifti_cleaned/` or `bold_cleaned/`)
   and `product.json` are written there:

   ```bash
   /path/to/app-statmind-fmriscrub/main
   ```

With Docker instead of Singularity, mount a folder that holds the repository, the data and a `run/` folder with
your `config.json` (paths in it as seen inside the container, under `/work`):

```bash
docker run --rm --platform linux/amd64 -v "$PWD":/work -w /work/run \
  brainlife/statmind-r:2027.01 Rscript /work/app-statmind-fmriscrub/run.R
```

The tests run inside the container: `Rscript -e 'testthat::test_dir("tests/testthat", load_helpers = TRUE)'`.

The exact objects, configurations and commands used for the real-data runs below are in
[docs/real-run.md](docs/real-run.md). The registration settings for brainlife.io are in
[docs/registration.md](docs/registration.md).

## Outputs

```text
regressors/
├── regressors.tsv     incoming columns + statmind_spike_NNN columns (only the spikes with regressors_out = spikes)
└── regressors.json    incoming descriptions (with all) + one entry per spike column
report/
├── index.html         the report page
└── html/              measure.png, measure.tsv and a copy of the page that works from inside the folder
cifti_cleaned/cifti.nii        with write_cleaned and CIFTI input
bold_cleaned/bold.nii.gz       with write_cleaned and volume input
product.json           messages, datatype tags and meta for brainlife.io
```

With `regressors_out = spikes` and no flagged timepoint, `regressors.tsv` has one column,
`statmind_no_flagged_timepoints`, with a 1 in every row (an empty file is not a valid brainlife output, and a table
with no columns breaks downstream Apps). Regressing it out only removes the mean, the same as giving no confounds.
The run carries a warning.

### How the outputs are made

1. Reads the BOLD data (a CIFTI dtseries, or a NIfTI BOLD run and its mask) and, if given, the regressors
   (confounds) table of the same run.
2. Flags outlying timepoints with the chosen method:
   - `projection`: projection scrubbing. Each timepoint's outlyingness comes from a data-driven projection of the
     data; the cutoff is `cutoff` times the median leverage.
   - `DVARS`: the DVARS outlier rule with its dual cutoff (DPD and ZD).
   - `FD`: framewise displacement, computed by fMRIscrub from the six motion columns of the regressors table,
     above `fd_cutoff`.
3. Writes the regressors table: every incoming column, unchanged cell for cell, plus one `statmind_spike_NNN`
   column per flagged timepoint (NNN is the timepoint, counted from 1). The incoming `regressors.json` (for
   example fMRIPrep's CompCor details) is kept, with entries added for the new columns. Columns named
   `statmind_*` from an earlier run of this App are replaced by this run's columns, and the run's messages say so.
4. Writes an HTML report: method, cutoff, flagged timepoints, a plot of the measure over time, the citations,
   and `measure.tsv` (columns `timepoint`, `<method>_measure`, `flagged`). DVARS and FD have no value at the first
   timepoint, so it is `n/a` there, as in fMRIPrep. The measure is a QC score, not a regressor, so it is not in
   `regressors.tsv`.
5. If `write_cleaned` is on, writes the data with an intercept, slow drifts (four cosine bases), the six motion
   columns (when the regressors table has all of them) and the spikes regressed out, or with the flagged
   timepoints removed (`drop_flagged`). The mean intensity of each location is kept.

### Example on real data

Subject ALB1, run 4, of the openly published CHIASM project on brainlife.io (fMRIPrep surface output: a
91k-grayordinate dtseries with 168 timepoints, and its regressors table with 216 columns):

| Method | Flagged timepoints | Notes |
|---|---|---|
| `projection` | 16 of 168 | 1, 2, 3, 5, 126, 128 to 134, and 165 to 168 |
| `DVARS` | 0 of 168 | Dual cutoff: DPD > 5 and ZD > 3.43 |
| `FD` (cutoff 0.4) | 0 of 168 | The FD computed by fMRIscrub peaks at 0.18 mm on this run |

The run moves little, so DVARS and FD flag nothing, while projection scrubbing flags 16 timepoints. The header
image shows the projection measure (red points are flagged, the dashed line is the cutoff). The volume path was
also run on sub-01 of OpenNeuro ds000102 (flanker task, fMRIPrep derivatives): 10 of 146 timepoints flagged with
`projection`. Details are in [docs/real-run.md](docs/real-run.md).

## Using it with other Apps

fMRIscrub sits between fMRIPrep and the App that fits your model:

```text
fMRIPrep - Surface Output (app.267)
  neuro/cifti (dtseries) ---+
  neuro/regressors ---------+--> fMRIscrub, regressors_out = spikes --> neuro/regressors --+
  neuro/surface/data (func) -------------------------------------------------------------+--> Connectivity Gradients (app.574)

fMRIPrep - Volume Output (app.160)
  neuro/func/task ----------+
  neuro/mask ---------------+--> fMRIscrub, regressors_out = all ----> neuro/regressors --+
  neuro/regressors ---------+                                                            +--> fMRI to Connectivity Matrices (app.167)
  neuro/func/task, neuro/mask (from fMRIPrep) -------------------------------------------+    or fitlins (app.890)
```

Give the downstream App the fMRIPrep data and the fMRIscrub `regressors`, not the cleaned copy: the cleaned
outputs carry the tag `scrubbed` but not `preprocessed`, which Apps such as fitlins ask for.

Downstream Apps read a `neuro/regressors` table in one of two ways, and `regressors_out` follows that:

- **Apps that pick fMRIPrep columns by name** need the full fMRIPrep table, so use `regressors_out = all`.
  Examples: [fMRI to Connectivity Matrices](https://doi.org/10.25663/brainlife.app.167) and
  [fitlins](https://doi.org/10.25663/brainlife.app.890). They choose their own sets of columns (for example
  motion and CompCor), so the `statmind_spike_NNN` columns travel along in the table but are used only when the
  App lets you name extra columns: fitlins has a `custom` confounds strategy that takes a list of column names
  (see its README); fMRI to Connectivity Matrices (version 0.1.5) uses its own fixed sets and its own spike
  threshold.
- **Apps that regress out every column** need a short table, so use `regressors_out = spikes`. Example:
  [Connectivity Gradients](https://doi.org/10.25663/brainlife.app.574), with inputs `neuro/surface/data` (the
  fMRIPrep surface output) and `neuro/regressors` (optional). When no timepoint is flagged, the table is the
  single constant column, which only removes the mean, so the run goes through as if there were no confounds.

Why it matters, on one run: the Connectivity Gradients App was run locally three times on CHIASM subject ALB1,
run 4 (168 timepoints; fMRIPrep's confounds table has 216 columns):

- **No confounds.** The reference maps.
- **All 216 fMRIPrep columns.** There are more regressors than timepoints, so the regression removes the signal:
  gradients 2 and 3 are nearly flat (standard deviation 0.0067 and 0.0063, against 0.049 and 0.033 without
  confounds), and gradient 1 correlates only |r| = 0.26 with the map without confounds.
- **fMRIscrub spikes (16 columns, `regressors_out = spikes`).** Gradient 1 correlates |r| = 0.92 with the map
  without confounds.

![Connectivity gradient 1, left hemisphere, for CHIASM ALB1 run 4: no confounds, all 216 fMRIPrep confounds, and the 16 fMRIscrub spike regressors](docs/images/gradient1-confounds.png)

This is one run, shown to illustrate the choice of `regressors_out`, not a validation of either setting.

## Troubleshooting

The App stops with one of these messages when the inputs or settings do not fit:

- **`Give exactly one of the cifti input or the bold + mask inputs.`** Give the CIFTI dtseries alone, or both
  `bold` and `mask`, not a mix.
- **`The cifti input needs a timeseries (dtseries) file, but this is a dscalar file. Please give the BOLD dtseries, not a map.`**
  (or `dlabel`, `dconn`, ...). Pick the `neuro/cifti` dataset with datatype tag `dtseries`.
- **`... this dtseries file has only 1 timepoint, so it is a map, not a timeseries.`** and
  **`The bold input needs a timeseries, but this NIfTI file has 1 volume, ...`**: the input is a single map;
  pick the BOLD run.
- **`The mask and the bold volume have different dimensions.`** Use the mask fMRIPrep wrote for the same run and
  space.
- **`The BOLD data has N timepoints but the regressors file has M rows. They must match.`** The regressors belong
  to another run; pick the ones of the same run.
- **`FD needs the regressors input (...)`** or **`FD needs the columns trans_x, trans_y, trans_z, rot_x, rot_y, rot_z in the regressors file.`**
  Add the fMRIPrep regressors of the run, or choose `projection` or `DVARS`.
- **`method must be projection, DVARS or FD`** or **`regressors_out must be all or spikes`** (local runs):
  fix the value in `config.json`; the names are case-sensitive.
- **`Connectome Workbench failed: ...`**: Workbench could not read or write the CIFTI file; the message that
  follows comes from `wb_command`.

And these warnings appear in the task log without stopping the run:

- **More than half of the timepoints were flagged.** The cutoff or the data may need a closer look; open the
  report.
- **No timepoints were flagged, so there are no spike regressors: regressors.tsv holds one constant column.** Only with
  `regressors_out = spikes`; the measure is still in the report.

Memory grows with the number of timepoints. Measured on a 91k-grayordinate CIFTI with `projection` and
`write_cleaned`: about 1.4 GB at 168 timepoints and 3.0 to 3.3 GB at 400 (synthetic data). The App asks for
16 GB, which by linear extrapolation covers runs up to about 1200 timepoints; much longer runs, especially with
`write_cleaned`, need more. Numbers are in [docs/real-run.md](docs/real-run.md).

## Citing

If you use this App, please cite fMRIscrub (as given by `citation("fMRIscrub")`), the software it builds on and
brainlife.io:

- Mejia AF, Nebel MB, Eloyan A, Caffo B, Lindquist MA. PCA leverage: outlier detection for high-dimensional functional magnetic resonance imaging data. *Biostatistics* 18(3):521–536 (2017). [doi:10.1093/biostatistics/kxw050](https://doi.org/10.1093/biostatistics/kxw050)
- Pham DD, McDonald D, Ding L, Nebel MB, Mejia A. Less is more: balancing noise reduction and data retention in fMRI with data-driven scrubbing. *NeuroImage* 119972 (2023).
- Pham DD, Muschelli J, Mejia AF. ciftiTools: A package for reading, writing, visualizing and manipulating CIFTI files in R. *NeuroImage* 250 (2022). [doi:10.1016/j.neuroimage.2022.118877](https://doi.org/10.1016/j.neuroimage.2022.118877)
- Marcus et al. Informatics and Data Mining Tools and Strategies for the Human Connectome Project. *Frontiers in Neuroinformatics* 5 (2011). [doi:10.3389/fninf.2011.00004](https://doi.org/10.3389/fninf.2011.00004)
- Hayashi S, Caron BA, Heinsfeld AS, et al. brainlife.io: a decentralized and open-source cloud platform to support neuroscience research. *Nature Methods* 21:809–813 (2024). [doi:10.1038/s41592-024-02237-2](https://doi.org/10.1038/s41592-024-02237-2)
- Avesani P, McPherson B, Hayashi S, et al. The open diffusion data derivatives, brain data upcycling via integrated publishing of derivatives and reproducible open cloud services. *Scientific Data* 6:69 (2019). [doi:10.1038/s41597-019-0073-y](https://doi.org/10.1038/s41597-019-0073-y)

The fMRIscrub citations are also printed in every report.

## Authors

**Method and fMRIscrub R package:** the StatMIND lab: Amanda Mejia (author, maintainer), John Muschelli, Damon
Pham, with contributions from Daniel McDonald and Fatma Parlak.

**brainlife.io App:** maintained by the brainlife.io team: Franco Pestilli.

## Funding

[![Wellcome-226486/Z/22/Z](https://img.shields.io/badge/Wellcome-226486%2FZ%2F22%2FZ-purple.svg)](https://wellcome.org/)
[![NIH-NINDS-U24NS140384](https://img.shields.io/badge/NIH_NINDS-U24NS140384-green.svg)](https://reporter.nih.gov/project-details/11261037)
[![NIH-NINDS-UM1NS132207](https://img.shields.io/badge/NIH_NINDS-UM1NS132207-green.svg)](https://reporter.nih.gov/project-details/11411328)
[![NIH-NIBIB-R01EB029272](https://img.shields.io/badge/NIH_NIBIB-R01EB029272-green.svg)](https://reporter.nih.gov/project-details/10262925)
[![NIH-NIBIB-R01EB030896](https://img.shields.io/badge/NIH_NIBIB-R01EB030896-green.svg)](https://reporter.nih.gov/project-details/10428625)
[![NIH-NIMH-R01MH126699](https://img.shields.io/badge/NIH_NIMH-R01MH126699-green.svg)](https://reporter.nih.gov/project-details/10460628)
[![NIH-NIDCD-R01DC020088](https://img.shields.io/badge/NIH_NIDCD-R01DC020088-green.svg)](https://reporter.nih.gov/project-details/11140284)
[![NSF-BCS-1734853](https://img.shields.io/badge/NSF_BCS-1734853-blue.svg)](https://www.nsf.gov/awardsearch/showAward?AWD_ID=1734853)
[![NSF-BCS-2203524](https://img.shields.io/badge/NSF_BCS-2203524-blue.svg)](https://www.nsf.gov/awardsearch/showAward?AWD_ID=2203524)
[![NSF-IIS-1636893](https://img.shields.io/badge/NSF_IIS-1636893-blue.svg)](https://www.nsf.gov/awardsearch/showAward?AWD_ID=1636893)
[![NSF-OAC-2148729](https://img.shields.io/badge/NSF_OAC-2148729-blue.svg)](https://www.nsf.gov/awardsearch/showAward?AWD_ID=2148729)
[![NSF-IIS-1912270](https://img.shields.io/badge/NSF_IIS-1912270-blue.svg)](https://www.nsf.gov/awardsearch/showAward?AWD_ID=1912270)
[![NSF-IIS-2148700](https://img.shields.io/badge/NSF_IIS-2148700-blue.svg)](https://www.nsf.gov/awardsearch/showAward?AWD_ID=2148700)
[![NSF-OAC-1916518](https://img.shields.io/badge/NSF_OAC-1916518-blue.svg)](https://www.nsf.gov/awardsearch/showAward?AWD_ID=1916518)

<sub>brainlife.io is publicly funded, and acknowledging that support helps keep it running. This App was developed with support from Wellcome, the U.S. National Institutes of Health (including the BRAIN Initiative BRAIN CONNECTS program: The Axonal Projectome EXchange, U24NS140384, and the Center for Mesoscale Connectomics, UM1NS132207) and the U.S. National Science Foundation.</sub>

## License

[GPL-3](LICENSE), the same as fMRIscrub.
