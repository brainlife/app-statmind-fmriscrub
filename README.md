[![Abcdspec-compliant](https://img.shields.io/badge/ABCD_Spec-v1.1-green.svg)](https://github.com/brain-life/abcd-spec)

# fMRIscrub outlier timepoints (StatMIND lab)

Finds the timepoints of an fMRI run that are outliers (for example because of a head movement) with the
[fMRIscrub](https://github.com/mandymejia/fMRIscrub) R package from the StatMIND lab (Amanda Mejia, Indiana
University). It flags the outlying timepoints and gives you back a **regressors** file with one "spike" column for
each flagged timepoint, a **report** with a plot of the outlyingness over time, and, if you ask for it, a
**cleaned copy** of the data.

The method and the R package are by the StatMIND lab (Amanda Mejia), with many thanks to them. The brainlife App
that wraps the package is maintained by the brainlife.io team.

## At a glance

| | |
|---|---|
| Container | `brainlife/statmind-r:2027.01` (R with fMRIscrub 0.15.2, ciftiTools and Connectome Workbench) |
| Methods | `projection` (default), `DVARS`, `FD` |
| Works on | a CIFTI dtseries (for example fMRIPrep surface output), or a volume BOLD run with its brain mask |
| Resources | 4 cores, 16 GB, up to 2 hours (a 168-timepoint, 91k-grayordinate run takes seconds to a minute) |

## What it does

1. Reads the BOLD data (CIFTI dtseries, or a NIfTI BOLD run and its mask) and, if given, the regressors (confounds) table.
2. Flags outlying timepoints with the chosen method:
   - `projection`: projection scrubbing. Each timepoint's outlyingness comes from a data-driven projection of
     the data, and the cutoff is a multiple (`cutoff`) of the median leverage.
   - `DVARS`: the DVARS outlier rule with its dual cutoff (DPD and ZD).
   - `FD`: framewise displacement, computed from the six motion parameters, above `fd_cutoff` (needs the regressors input).
3. Writes the regressors table: **every column that came in, unchanged** (each cell copied exactly as written),
   plus one `statmind_spike_NNN` column per flagged timepoint (the number is the timepoint, counted from 1). The
   measure used for flagging is not a regressor, so it is not in this table; it is in the report (step 4). The `regressors.json` description that
   came with the table (for example fMRIPrep's CompCor details) is kept as it is, with entries added for the new
   columns. If the table already has `statmind_*` columns from an earlier run of this App, they are replaced by
   this run's columns, and the run's messages say so.
4. Writes an HTML report with the method, the cutoff, the flagged timepoints, the plot, the citations, and
   `measure.tsv` (columns `timepoint`, counted from 1, `<method>_measure` and `flagged`, 0 or 1; DVARS and FD have no
   value at the first timepoint, so it is `n/a` there, as in fMRIPrep).
5. Optionally (`write_cleaned`) writes the data with slow drifts, the spikes and, when the regressors table has
   all six motion columns (`trans_x`, `trans_y`, `trans_z`, `rot_x`, `rot_y`, `rot_z`), motion regressed out, or
   with the flagged timepoints dropped (`drop_flagged`). The mean intensity of each location is kept.

## Inputs

| Input | Datatype | Required | Notes |
|---|---|---|---|
| `cifti` | `neuro/cifti` with tag `dtseries` | one of `cifti` or `bold`+`mask` | A timeseries. Maps (dscalar, dlabel, a one-timepoint file) are refused with a clear message. |
| `bold` | `neuro/func/task` | with `mask` | Volume BOLD run (4D). |
| `mask` | `neuro/mask` | with `bold` | Brain mask in the same space as `bold`. |
| `regressors` | `neuro/regressors` | for `FD`; otherwise optional | One row per timepoint, as written by fMRIPrep. FD needs the six motion columns `trans_x`, `trans_y`, `trans_z`, `rot_x`, `rot_y`, `rot_z` (computed by fMRIscrub). Rows must match the timepoints. |

Give exactly one of the CIFTI or the `bold`+`mask` pair.

## Outputs

| Output | Datatype | Contents |
|---|---|---|
| `regressors` | `neuro/regressors` | `regressors.tsv` and `regressors.json`: the incoming columns and the spike columns (no measure column). Tags `statmind`, `fmriscrub`; `meta` has the method, the number flagged and the number of timepoints. |
| `report` | `report/html` | `index.html` (the page), and `html/` with `measure.png`, `measure.tsv` (the measure per timepoint) and a copy of the page |
| `cifti_cleaned` (optional) | `neuro/cifti`, datatype tags `dtseries`, `scrubbed` and the resolution (`91k`, `32k` or `170k`, read from the file, else taken from the input) | `cifti.nii`, with `write_cleaned` and CIFTI input |
| `bold_cleaned` (optional) | volume BOLD (`neuro/func/task`), datatype tag `scrubbed` | `bold.nii.gz` (float32), with `write_cleaned` and volume input |

## Settings

| Key | Default | Meaning |
|---|---|---|
| `method` | `projection` | `projection`, `DVARS` or `FD` |
| `cutoff` | `4` | Cutoff multiple for projection scrubbing |
| `fd_cutoff` | `0.4` | FD cutoff in mm (used by `FD`) |
| `regressors_out` | `all` | `all`: incoming columns plus spike columns. `spikes`: only the `statmind_spike_NNN` columns (empty file if nothing is flagged). See "Feeding other Apps" |
| `write_cleaned` | `false` | Also write the cleaned data |
| `drop_flagged` | `false` | In the cleaned data, remove the flagged timepoints instead of regressing them out |

## Using the regressors later

Apps that read `neuro/regressors` regress out every column of `regressors.tsv`. For that reason the table holds
only nuisance regressors: the columns that came in (fMRIPrep's confounds, passed through unchanged, so a
downstream App may need to select the ones it wants) and our `statmind_spike_NNN` columns, which are ready to
use as they are. The outlyingness measure is a QC score and lives in `report/html/measure.tsv`.

The regressors are meant to be given to the model you fit afterwards (for example a GLM or a connectivity model),
as extra columns of the design, so the model accounts for the outlying timepoints while it estimates everything else.
This is better than regressing noise out of the data first and fitting the model on the cleaned copy, which
removes degrees of freedom a second time without telling the model. The cleaned output is there for the cases
that need cleaned data, and is off by default.

## Feeding other Apps

Downstream Apps read `neuro/regressors` in two ways. Use `regressors_out = all` (the default) for Apps that pick
fMRIPrep columns by name, such as fMRI-to-matrix or fitlins: they find their columns and our spike columns.
Use `regressors_out = spikes` for Apps that regress out every column, such as Connectivity Gradients: fMRIPrep
tables can have hundreds of columns (216 for 168 timepoints in our CHIASM run), which would remove nearly all the
signal. With `spikes` and no flagged timepoints, `regressors.tsv` is an empty file (a table with no columns is not
valid) and `product.json` carries a warning; Apps that check for a non-empty file skip it.

## Example results

Subject ALB1, run 4, from the openly published CHIASM dataset on brainlife.io (fMRIPrep surface output: a
91k-grayordinate dtseries with 168 timepoints and its regressors table). Details of the objects and commands
are in [docs/real-run.md](docs/real-run.md).

| Method | Flagged timepoints | Notes |
|---|---|---|
| `projection` | 16 of 168 | 1, 2, 3, 5 at the start, 126 and 128 to 134, and 165 to 168 |
| `DVARS` | 0 of 168 | Dual cutoff: DPD > 5 and ZD > 3.43 |
| `FD` (cutoff 0.4) | 0 of 168 | The FD computed by fMRIscrub peaks at 0.18 mm on this run |

On this run projection flagged 16 timepoints where DVARS and FD flagged none (the run moves little: FD stays
at or below 0.18 mm). Projection is the default because it is fMRIscrub's data-driven method and the default
method of the package's `IDvols()`; see Pham et al. (2023), cited below, for data-driven scrubbing.

Projection scrubbing on ALB1 (red points are flagged, dashed line is the cutoff):

![projection measure for ALB1](docs/images/measure-projection-ALB1-run4.png)

DVARS on the same run. The plot shows the DVARS value per timepoint (DVARS is undefined for the first timepoint,
so the line starts at the second). Flagging uses the Dual rule on DPD and ZD (values in the report), and no timepoint met both here:

![DVARS measure for ALB1](docs/images/measure-DVARS-ALB1-run4.png)

The volume path was also run on public data, sub-01 of OpenNeuro ds000102 (flanker task, fMRIPrep
derivatives): 10 of 146 timepoints flagged with `projection`, with the cleaned volume written. Details are in
[docs/real-run.md](docs/real-run.md).

## Memory

Memory grows with the number of timepoints. Measured on a 91k-grayordinate CIFTI with `projection` and
`write_cleaned`: about 1.4 GB at 168 timepoints (real data), 2.5 GB at 300 and 3.0 to 3.3 GB at 400 (synthetic data);
numbers are in [docs/real-run.md](docs/real-run.md). The App asks for 16 GB, which by linear extrapolation covers
runs up to about 1200 timepoints. Very long runs, especially with `write_cleaned`, need more memory.

## Running locally

```
cat > config.json <<'JSON'
{"cifti": "bold.dtseries.nii", "regressors": "regressors.tsv", "method": "projection"}
JSON
./main      # needs singularity; or: docker run --rm -v $PWD:/w -w /w brainlife/statmind-r:2027.01 Rscript /path/to/run.R
```

Tests: `Rscript -e 'testthat::test_dir("tests/testthat", load_helpers = TRUE)'` inside the container.

## License

GPL-3, like fMRIscrub (see [LICENSE](LICENSE)).

## Authors and citations

fMRIscrub is developed by the StatMIND lab: Amanda Mejia (author, maintainer), John Muschelli, Damon Pham, with
contributions from Daniel McDonald and Fatma Parlak. Please cite (as given by `citation("fMRIscrub")`):

> Mejia AF, Nebel MB, Eloyan A, Caffo B, Lindquist MA (2017). PCA leverage: outlier detection for
> high-dimensional functional magnetic resonance imaging data. *Biostatistics*, 18(3), 521-536.
> https://doi.org/10.1093/biostatistics/kxw050

> Pham DD, McDonald D, Ding L, Nebel MB, Mejia A (2023). Less is more: balancing noise reduction and data
> retention in fMRI with data-driven scrubbing. *NeuroImage*, 119972.

The same citations are printed in every report.
