# Build and write the regressors table: incoming columns unchanged, plus one
# spike column per flagged timepoint and the measure used for flagging.

build_regressors <- function(confounds, flag, method = "projection", measure = NULL) {
  n <- length(flag)
  out <- if (is.null(confounds)) data.frame(row.names = seq_len(n)) else confounds
  idx <- which(flag)
  if (length(idx)) {
    spikes <- fMRIscrub::flags2spikes(idx, n)
    colnames(spikes) <- sprintf("statmind_spike_%03d", idx)
    out <- cbind(out, as.data.frame(spikes))
  }
  if (!is.null(measure)) out[[paste0("statmind_", method, "_measure")]] <- as.numeric(measure)
  out
}

write_regressors <- function(df, method, cutoff, dir = "regressors") {
  dir.create(dir, showWarnings = FALSE, recursive = TRUE)
  write.table(df, file.path(dir, "regressors.tsv"), sep = "\t", quote = FALSE,
              row.names = FALSE, na = "n/a")
  num <- function(x) format(signif(x, 3), trim = TRUE)
  how <- if (method == "DVARS" && !is.null(names(cutoff)) && length(cutoff) == 2) {
    sprintf("fMRIscrub 0.15.2, method DVARS, Dual rule: %s",
            paste(sprintf("%s > %s", names(cutoff), num(cutoff)), collapse = " and "))
  } else {
    sprintf("fMRIscrub 0.15.2, method %s, cutoff %s", method, paste(num(cutoff), collapse = ", "))
  }
  meta <- list()
  for (col in grep("^statmind_", names(df), value = TRUE)) {
    meta[[col]] <- list(Description = if (startsWith(col, "statmind_spike_")) {
      sprintf("Spike regressor (1 at timepoint %d, 0 elsewhere) for a timepoint flagged as an outlier by %s.",
              as.integer(sub("statmind_spike_", "", col)), how)
    } else {
      sprintf("Outlyingness measure per timepoint used for flagging, from %s.", how)
    })
  }
  jsonlite::write_json(meta, file.path(dir, "regressors.json"), auto_unbox = TRUE, pretty = TRUE)
  invisible(dir)
}
