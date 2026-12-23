# brainlife entry point: reads config.json, writes outputs and product.json.
# Later steps (flagging, regressors, cleaning, report) are added in their own R/ files.
script_dir <- dirname(sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[1]))
source(file.path(script_dir, "R", "inputs.R"))

cfg <- read_app_config("config.json")
bold <- load_bold(cfg)
confounds <- load_confounds(cfg$regressors)
check_lengths(bold$n_time, confounds)
