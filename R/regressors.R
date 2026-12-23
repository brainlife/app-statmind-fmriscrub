# Build and write the regressors table: incoming columns unchanged (cell text kept exactly), plus one
# spike column per flagged timepoint and the measure used for flagging.

# raw: the incoming table read with load_confounds_raw (all character), or NULL.
# Columns named statmind_* come from an earlier run of this App; they are replaced by the new ones
# and their names are kept in attr(out, "dropped").
build_regressors <- function(raw, flag, method = "projection", measure = NULL) {
  n <- length(flag)
  out <- if (is.null(raw)) data.frame(row.names = seq_len(n)) else raw
  dropped <- grep("^statmind_", names(out), value = TRUE)
  out <- out[, setdiff(names(out), dropped), drop = FALSE]
  idx <- which(flag)
  if (length(idx)) {
    spikes <- fMRIscrub::flags2spikes(idx, n)
    colnames(spikes) <- sprintf("statmind_spike_%03d", idx)
    out <- cbind(out, as.data.frame(spikes))
  }
  if (!is.null(measure)) out[[paste0("statmind_", method, "_measure")]] <- as.numeric(measure)
  attr(out, "dropped") <- dropped
  out
}

# sidecar: the regressors.json that came with the input, if any. Its entries are kept as they are;
# statmind_* entries from an earlier run are replaced by the new ones.
write_regressors <- function(df, method, cutoff, dir = "regressors", sidecar = NULL) {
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
  meta <- if (!is.null(sidecar) && file.exists(sidecar)) {
    jsonlite::read_json(sidecar, simplifyVector = FALSE)
  } else {
    list()
  }
  if (length(meta)) meta <- meta[!startsWith(names(meta), "statmind_")]
  for (col in grep("^statmind_", names(df), value = TRUE)) {
    meta[[col]] <- list(Description = if (startsWith(col, "statmind_spike_")) {
      sprintf("Spike regressor (1 at timepoint %d, 0 elsewhere) for a timepoint flagged as an outlier by %s.",
              as.integer(sub("statmind_spike_", "", col)), how)
    } else {
      sprintf("Outlyingness measure per timepoint used for flagging, from %s.", how)
    })
  }
  if (!length(meta)) meta <- structure(list(), names = character())
  jsonlite::write_json(meta, file.path(dir, "regressors.json"), auto_unbox = TRUE, pretty = TRUE,
                       digits = NA, null = "null")
  invisible(dir)
}

# fMRIPrep and brainlife keep the description next to the table: x.tsv -> x.json.
sidecar_path <- function(regressors_path) {
  if (is.null(regressors_path)) return(NULL)
  sub("\\.tsv$", ".json", regressors_path)
}
