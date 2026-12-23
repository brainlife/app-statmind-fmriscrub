# brainlife.io registration spec (to do after review)

Register first as a private App, run it on the CHIASM ALB1 objects in `real-run.md`, then make it public.

- Name: `app-statmind-fmriscrub`
- Container: `brainlife/statmind-r:2027.01` (singularity `docker://brainlife/statmind-r:2027.01`)
- Entry point: `main` (resources 4 cores, 10 GB, 2 hours)

## Inputs

| id | Datatype | Tags | Optional | Notes |
|---|---|---|---|---|
| `cifti` | `neuro/cifti` | required tag `dtseries` | yes | give this or `bold` + `mask` |
| `regressors` | `neuro/regressors` | | yes | required by method `FD` |
| `bold` | `neuro/func/task` | | yes | with `mask` |
| `mask` | `neuro/mask` | | yes | with `bold` |

## Outputs

| id | Datatype | Tags | Optional | Notes |
|---|---|---|---|---|
| `regressors` | `neuro/regressors` | `statmind`, `fmriscrub` (set by `product.json`) | no | `regressors/` |
| `report` | `report/html` | | no | `html/` |
| `cifti_cleaned` | `neuro/cifti` | `dtseries`, `scrubbed`, resolution tag of the input (set by `product.json`) | yes | `cifti_cleaned/cifti.nii` |
| `bold_cleaned` | `neuro/func/task` (the closest fit: a 4D BOLD run; `neuro/func/bold` is not a brainlife datatype) | `scrubbed` | yes | `bold_cleaned/bold.nii.gz`; to confirm when registering |

## Config

| Key | Type | Default |
|---|---|---|
| `method` | select: `projection`, `DVARS`, `FD` | `projection` |
| `cutoff` | number | `4` |
| `fd_cutoff` | number | `0.4` |
| `write_cleaned` | boolean | `false` |
| `drop_flagged` | boolean | `false` |

Inputs arrive in `config.json` as file paths under the input ids above (`cifti`, `regressors`, `bold`, `mask`).
After a successful run on brainlife.io, add the App id to the `neuro/cifti` record's `usage.inputs_of`
(datatype catalog follow-up).
