# Real-data runs

Run locally on 2026-12-23 in `brainlife/statmind-r:2027.01` (linux/amd64, emulated on an Apple-silicon Mac in an
8 GB VM, so times are inflated). The data and run folders live outside the repo, in a folder
`statmind-realdata/` next to this repository.

## Data

1. CHIASM project (brainlife project `5ddfa986936ca339b1c5f455`, openly published), subject ALB1, run 4,
   fMRIPrep surface output.
   - cifti object `615bf5ec39b58c6571c4281d`: 91k dtseries, 168 timepoints x 91282 grayordinates (intent 3002)
   - regressors object `615bf5ec39b58c3a87c427be`: 168 rows, 216 fMRIPrep confound columns (largest FD 0.176 mm),
     with its `regressors.json` (508 entries)
   - local: `statmind-realdata/chiasm-ALB1-run4/{cifti/cifti.nii, regressors/regressors.tsv, regressors/regressors.json}`
2. OpenNeuro ds000102 (flanker), sub-01 run 1, fMRIPrep derivatives, 64 x 64 x 40 x 146, downloaded from
   `https://openneuro-derivatives.s3.amazonaws.com/fmriprep/ds000102-fmriprep/sub-01/func/`:
   `sub-01_task-flanker_run-1_desc-preproc_bold.nii.gz`, `..._desc-brain_mask.nii.gz`,
   `..._desc-confounds_timeseries.tsv` and its `.json` (150 entries) (local: `statmind-realdata/ds000102-sub-01/`).
3. For memory only: synthetic 91k dtseries with 300 and 400 timepoints (random data on the ALB1 grayordinates,
   written with Workbench using the ALB1 file as the template).

## Commands

Each case has its own folder `statmind-realdata/runs/<case>/` with a `config.json` (container paths, for example
`{"cifti": "/git/statmind-realdata/chiasm-ALB1-run4/cifti/cifti.nii", "method": "projection"}`). From the folder
that holds both this repository and `statmind-realdata/`:

```
docker run --rm --platform linux/amd64 -v "$PWD":/git -w /git/statmind-realdata/runs/<case> \
  brainlife/statmind-r:2027.01 Rscript /git/app-statmind-fmriscrub/run.R
```

| Case | config (besides the input paths) |
|---|---|
| cifti-projection | `method: projection` (no regressors input) |
| cifti-dvars | `method: DVARS` |
| cifti-fd | `method: FD`, regressors given |
| cifti-projection-cleaned | `method: projection`, regressors given, `write_cleaned: true` |
| volume-projection | `bold`, `mask`, `regressors`, `method: projection`, `write_cleaned: true` |

## Results

Peak memory is the container's anonymous (process) memory, sampled every 0.2 seconds from the cgroup's
`memory.stat`; the cgroup's own `memory.peak` (which also counts the page cache of written files) is in brackets.
Wall time includes starting the container.

| Case | Timepoints | Regressor rows | Flagged | Cutoff | Wall time | Peak memory |
|---|---|---|---|---|---|---|
| cifti-projection | 168 | 168 | 16 | 0.0601 | 6 s | 1.22 GB (1.38) |
| cifti-dvars | 168 | 168 | 0 | DPD > 5.00 and ZD > 3.43 | 4 s | 0.43 GB (0.55) |
| cifti-fd | 168 | 168 | 0 | 0.4 | 2 s | 0.34 GB (0.46) |
| cifti-projection-cleaned | 168 | 168 | 16 | 0.0601 | 8 s | 1.22 GB (1.39) |
| volume-projection (cleaned) | 146 | 146 | 10 | 0.0606 | 5 s | 1.48 GB (1.62) |

Checks, all passed:

- every run finished with exit code 0
- regressors rows equal the CIFTI or BOLD timepoints
- with a regressors input (cifti-fd, cifti-projection-cleaned, volume-projection) every original column is
  identical cell for cell, as text; the only new columns are `statmind_spike_NNN` (no measure column)
- the incoming `regressors.json` entries (508 for ALB1, 150 for ds000102) are all kept with the same content;
  entries are added for the new columns only
- `report/html/measure.tsv` holds the measure per timepoint; for DVARS and FD it is `n/a` at timepoint 1
- `report/index.html` shows `html/measure.png`, which exists; `report/html/index.html` is the same page from
  inside the folder; both list the flagged timepoints and the citations
- cleaned CIFTI: intent 3002 (dtseries), 168 x 91282, time step 1.5 s, same as the input; its values match a
  direct regression computed independently with ciftiTools (largest difference 0.001 on values near 1000,
  float32 rounding); `product.json` gives it datatype tags `dtseries`, `scrubbed`, `91k` (the resolution read
  from the file)
- cleaned volume: 64 x 64 x 40 x 146, float32, same dimensions as the input; datatype tag `scrubbed`

Flagged timepoints:

- ALB1 projection: 1, 2, 3, 5, 126, 128-134, 165-168
- ds000102 sub-01 projection: 1, 2, 18, 19, 37, 42, 59, 60, 96, 146

## Memory and run length

The first version wrote the cleaned CIFTI with `ciftiTools::write_cifti`, which needed 6.6 GB (7.2 GB with
cache) at 168 timepoints and was killed at 300 timepoints in the 8 GB VM. The App now reads and writes the
dtseries through Workbench (`wb_command -cifti-convert`) and computes the cleaned data in blocks of grayordinates
straight into the layout it writes, so it holds about two copies of the data at most. Measured with
`write_cleaned` on 91k CIFTIs (peak anonymous memory, with `memory.peak` in brackets):

| Timepoints | Data | projection + write_cleaned | Other modes |
|---|---|---|---|
| 168 | ALB1 (real) | 1.22 GB (1.39) | |
| 300 | synthetic | 2.36 GB (2.48) | |
| 400 | synthetic | 2.85 GB (2.99) | projection only 3.12 GB (3.27); DVARS + write_cleaned 2.00 GB (2.30); projection + drop_flagged 2.85 GB (3.02) |

The highest peak is now in fMRIscrub's projection step itself, not in writing. A straight line through 168 and
400 timepoints (using the highest value at 400, 3.27 GB) reaches about 9.8 GB at 1200 timepoints, so `main`
asks for `vmem=16gb` with a 2 hour walltime. Very long runs, especially with `write_cleaned`, need more memory.

## Notes

- brainlife stores every `neuro/cifti` file as `cifti.nii`; ciftiTools warns that the name is not a CIFTI
  extension and then uses the intent code 3002. The App muffles those two naming warnings.
- fMRIscrub reports that 1114 constant columns (of 91282) were removed from the ALB1 data before projection.
