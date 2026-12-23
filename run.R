# brainlife entry point: reads config.json, writes outputs and product.json.
script_dir <- dirname(sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[1]))
for (f in c("inputs.R", "flag.R", "regressors.R", "clean.R", "report.R")) {
  source(file.path(script_dir, "R", f))
}

cfg <- read_app_config("config.json")
bold <- load_bold(cfg)
confounds <- load_confounds(cfg$regressors)
check_lengths(bold$n_time, confounds)

result <- flag_timepoints(bold$X, confounds, cfg$method, cfg$cutoff, cfg$fd_cutoff)
regs <- build_regressors(load_confounds_raw(cfg$regressors), result$flag, cfg$method, cfg$regressors_out)
write_regressors(regs, cfg$method, result$cutoff, sidecar = sidecar_path(cfg$regressors),
                 regressors_out = cfg$regressors_out)
dropped <- attr(regs, "dropped")
rm(regs)
invisible(gc())

if (cfg$write_cleaned) {
  cleaned <- clean_bold(bold, confounds, result$flag, cfg$drop_flagged)
  write_cleaned(cleaned, bold)
  rm(cleaned)
  invisible(gc())
}

write_report(result)
write_product(result, cfg, resolution = bold$resolution, dropped = dropped,
              regressors_out = cfg$regressors_out)
