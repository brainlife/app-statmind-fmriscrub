# brainlife.io registration spec (to do after review)

Register first as a private App, run it on the CHIASM ALB1 objects in `real-run.md`, then make it public.

- Name: `app-statmind-fmriscrub`
- Container: `brainlife/statmind-r:2027.01` (singularity `docker://brainlife/statmind-r:2027.01`)
- Entry point: `main` (resources 4 cores, 16 GB, 2 hours)
- License: GPL-3 (same as fMRIscrub)
- Authors / contributors: the method and the fMRIscrub R package are by the StatMIND lab (Amanda Mejia, with
  John Muschelli, Damon Pham, Daniel McDonald and Fatma Parlak); the brainlife App is maintained by the
  brainlife.io team.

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
| `regressors` | `neuro/regressors` | object tags `statmind`, `fmriscrub` (set by `product.json`) | no | `regressors/regressors.tsv`, `regressors/regressors.json` |
| `report` | `report/html` | | no | `report/index.html`, `report/html/` (plot and page copy) |
| `cifti_cleaned` | `neuro/cifti` | static datatype tags `dtseries`, `scrubbed`; `product.json` adds the resolution datatype tag (`91k`, `32k` or `170k`) | yes | `cifti_cleaned/cifti.nii` |
| `bold_cleaned` | `neuro/func/task` (the closest fit for a 4D BOLD run) | static datatype tag `scrubbed` | yes | `bold_cleaned/bold.nii.gz`; to confirm when registering |

Each output is archived by brainlife from the folder named after its id (`regressors/`, `report/`,
`cifti_cleaned/`, `bold_cleaned/`). `product.json` sets `datatype_tags` (and object `tags` `statmind`,
`fmriscrub`) per output.

## Config

| Key | Type | Default |
|---|---|---|
| `method` | select: `projection`, `DVARS`, `FD` | `projection` |
| `cutoff` | number | `4` |
| `fd_cutoff` | number | `0.4` |
| `write_cleaned` | boolean | `false` |
| `drop_flagged` | boolean | `false` |
| `regressors_out` | select: `all`, `spikes` | `all` |

Inputs arrive in `config.json` as file paths under the input ids above (`cifti`, `regressors`, `bold`, `mask`).
After a successful run on brainlife.io, add the App id to the `neuro/cifti` record's `usage.inputs_of`
(datatype catalog follow-up).
