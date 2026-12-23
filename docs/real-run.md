# Real-data runs

Run locally on 2026-12-23 in `brainlife/statmind-r:2027.01` (linux/amd64, emulated on an Apple-silicon Mac, so
times are inflated). The data and run folders live outside the repo in `../statmind-realdata/`.

## Data

1. CHIASM project (brainlife project `5ddfa986936ca339b1c5f455`, openly published), subject ALB1, run 4,
   fMRIPrep surface output.
   - cifti object `615bf5ec39b58c6571c4281d`: 91k dtseries, 168 timepoints x 91282 grayordinates (intent 3002)
   - regressors object `615bf5ec39b58c3a87c427be`: 168 rows, 216 fMRIPrep confound columns (largest FD 0.176 mm)
   - local: `statmind-realdata/chiasm-ALB1-run4/{cifti/cifti.nii, regressors/regressors.tsv, regressors/regressors.json}`
2. OpenNeuro ds000102 (flanker), sub-01 run 1, fMRIPrep derivatives, 64 x 64 x 40 x 146, downloaded from
   `https://openneuro-derivatives.s3.amazonaws.com/fmriprep/ds000102-fmriprep/sub-01/func/`:
   `sub-01_task-flanker_run-1_desc-preproc_bold.nii.gz`, `..._desc-brain_mask.nii.gz`,
   `..._desc-confounds_timeseries.tsv` (local: `statmind-realdata/ds000102-sub-01/`).

## Commands

Each case has its own folder `statmind-realdata/runs/<case>/` with a `config.json` (container paths, for example
`{"cifti": "/git/statmind-realdata/chiasm-ALB1-run4/cifti/cifti.nii", "method": "projection"}`), and is run with

```
docker run --rm --platform linux/amd64 -v /Users/fp4834/git:/git -w /git/statmind-realdata/runs/<case> \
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

Peak memory is the highest container memory reported by `docker stats`, sampled about every 2 seconds, over
1 to 3 runs per case (coarse: the true peak can be a little higher). Wall time includes starting the container.

| Case | Timepoints | Regressor rows | Flagged | Cutoff | Wall time | Peak memory |
|---|---|---|---|---|---|---|
| cifti-projection | 168 | 168 | 16 | 0.0601 | 8 s | 1.0 GB |
| cifti-dvars | 168 | 168 | 0 | DPD > 5.00 and ZD > 3.43 | 6 s | 0.6 GB |
| cifti-fd | 168 | 168 | 0 | 0.4 | 4 s | 0.13 GB |
| cifti-projection-cleaned | 168 | 168 | 16 | 0.0601 | 17 s | 6.2 GB |
| volume-projection (cleaned) | 146 | 146 | 10 | 0.0606 | 7 s | 1.1 GB |

Checks, all passed:

- every run finished with exit code 0
- regressors rows equal the CIFTI or BOLD timepoints
- with a regressors input (cifti-fd, cifti-projection-cleaned, volume-projection) all original columns are
  identical in the output; new columns are `statmind_spike_NNN` and `statmind_<method>_measure`
- `html/index.html` references `measure.png`, which exists, and lists the flagged timepoints and citations
- cleaned CIFTI: intent 3002 (dtseries), dimensions 168 x 91282, same as the input
- cleaned volume: 64 x 64 x 40 x 146, same as the input

Flagged timepoints:

- ALB1 projection: 1, 2, 3, 5, 126, 128-134, 165-168
- ds000102 sub-01 projection: 1, 2, 18, 19, 37, 42, 59, 60, 96, 146

## Notes

- ciftiTools warns that `cifti.nii` is not named like a CIFTI (brainlife stores the file as `cifti.nii`); it
  continues using the intent code 3002. Harmless.
- fMRIscrub warns that 1114 constant columns (of 91282) were removed from the ALB1 data (medial wall).
- The `#PBS` request in `main` is `vmem=10gb`, about 1.5 times the largest peak (6.2 GB, the CIFTI cleaned
  output, which holds the data and its residuals), with a 2 hour walltime.
