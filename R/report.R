# The HTML report and brainlife's product.json.

html_escape <- function(x) {
  x <- gsub("&", "&amp;", x, fixed = TRUE)
  x <- gsub("<", "&lt;", x, fixed = TRUE)
  gsub(">", "&gt;", x, fixed = TRUE)
}

half_flagged <- function(flag) mean(flag) > 0.5

HALF_MSG <- "Note that more than half of the timepoints were flagged as outliers, so the cutoff or the data may need a closer look."

cutoff_text <- function(result) {
  cut <- result$cutoff
  num <- function(x) format(signif(x, 3), trim = TRUE)
  if (!is.null(names(cut)) && length(cut) > 1) {
    paste(sprintf("%s > %s", names(cut), num(cut)), collapse = " and ")
  } else {
    num(cut)
  }
}

# The measure used for flagging, one row per timepoint (NA written as n/a). It is a QC score, not a
# regressor, so it lives in the report and not in regressors.tsv.
write_measure <- function(measure, flag, method, dir = file.path("report", "html")) {
  dir.create(dir, showWarnings = FALSE, recursive = TRUE)
  tab <- data.frame(timepoint = seq_along(flag), measure = as.numeric(measure), flagged = as.integer(flag))
  names(tab)[2] <- paste0(method, "_measure")
  write.table(tab, file.path(dir, "measure.tsv"), sep = "\t", quote = FALSE, row.names = FALSE, na = "n/a")
  invisible(dir)
}

# brainlife's report/html output: report/index.html is the page, report/html/ holds the plot and
# a copy of the page that works from inside the folder (as in the other brainlife QC Apps).
write_report <- function(result, dir = "report") {
  html_dir <- file.path(dir, "html")
  dir.create(html_dir, showWarnings = FALSE, recursive = TRUE)
  flag <- result$flag
  idx <- which(flag)
  write_measure(result$measure, flag, result$method, html_dir)
  grDevices::png(file.path(html_dir, "measure.png"), width = 900, height = 400)
  plot(seq_along(result$measure), result$measure, type = "l", xlab = "Timepoint",
       ylab = paste(result$method, "measure"), main = "Outlyingness over time")
  if (length(result$cutoff) == 1 && is.finite(result$cutoff)) {
    abline(h = result$cutoff, col = "red", lty = 2)
  }
  points(idx, result$measure[idx], col = "red", pch = 19)
  grDevices::dev.off()

  cit <- format(utils::citation("fMRIscrub"), style = "text")
  cit <- gsub("[_*]", "", html_escape(gsub("\n", " ", cit)))
  cit_items <- paste0("<li>", cit, "</li>", collapse = "\n")
  version <- as.character(utils::packageVersion("fMRIscrub"))
  warn <- if (half_flagged(flag)) paste0("<p><strong>Warning:</strong> ", HALF_MSG, "</p>") else ""
  page <- function(img, tsv) paste0(
    "<!DOCTYPE html>\n<html><head><meta charset=\"utf-8\"><title>fMRIscrub report</title></head><body>\n",
    "<h1>Outlier timepoints (fMRIscrub)</h1>\n",
    "<p>Outlying timepoints were flagged with the fMRIscrub R package (version ", version,
    "), developed by the StatMIND lab (Amanda Mejia).</p>\n",
    warn, "\n<ul>\n",
    "<li>Method: ", html_escape(result$method), "</li>\n",
    "<li>Cutoff: ", html_escape(cutoff_text(result)), "</li>\n",
    "<li>Flagged timepoints: ", length(idx), " of ", length(flag), "</li>\n",
    "<li>Flagged timepoint numbers (1-based): ", if (length(idx)) paste(idx, collapse = ", ") else "none", "</li>\n",
    "</ul>\n<p><a href=\"", tsv, "\">Download the measure table</a> (timepoint, measure, flagged)</p>\n<img src=\"", img, "\" alt=\"Measure over time\">\n",
    "<h2>References</h2>\n<ul>\n", cit_items, "\n</ul>\n</body></html>\n")
  writeLines(page("html/measure.png", "html/measure.tsv"), file.path(dir, "index.html"))
  writeLines(page("measure.png", "measure.tsv"), file.path(html_dir, "index.html"))
  invisible(dir)
}

# Resolution tag (91k, 32k, 170k) of the cifti input, from config.json's _inputs. Used only when the
# file itself does not tell (see resolution_tag in inputs.R).
input_resolution_tags <- function(config_path = "config.json") {
  if (!file.exists(config_path)) return(character())
  raw <- jsonlite::read_json(config_path, simplifyVector = FALSE)
  tags <- character()
  for (inp in raw[["_inputs"]]) {
    if (identical(inp$id, "cifti")) tags <- unlist(inp$datatype_tags)
  }
  intersect(as.character(tags), c("91k", "32k", "170k"))
}

# resolution: the tag read from the file (load_bold), or NULL to use the input's tag.
# dropped: statmind_* columns from an earlier run that were replaced.
write_product <- function(result, cfg, path = "product.json", config_path = "config.json",
                          resolution = NULL, dropped = character(), regressors_out = "all") {
  flag <- result$flag
  n <- sum(flag)
  msgs <- list(list(type = "info", msg = sprintf(
    "%d of %d timepoints flagged as outliers (method %s, cutoff %s).",
    n, length(flag), result$method, cutoff_text(result))))
  if (half_flagged(flag)) msgs[[length(msgs) + 1]] <- list(type = "warning", msg = HALF_MSG)
  if (regressors_out == "spikes" && n == 0) {
    msgs[[length(msgs) + 1]] <- list(type = "warning", msg = paste0(
      "No timepoints were flagged, so there are no spike regressors: regressors.tsv holds one constant column ",
      "(statmind_no_flagged_timepoints), which only removes the mean. The measure table is still in the report."))
  }
  if (length(dropped)) {
    msgs[[length(msgs) + 1]] <- list(type = "info", msg = paste0(
      "The regressors input already had columns from an earlier fMRIscrub run; they were replaced by ",
      "this run's columns: ", paste(dropped, collapse = ", "), "."))
  }
  tags <- list("statmind", "fmriscrub")
  prod <- list(
    brainlife = msgs,
    regressors = list(tags = tags,
                      meta = list(method = result$method, n_flagged = n, n_timepoints = length(flag))),
    report = list(meta = list(method = result$method, n_flagged = n))
  )
  if (cfg$write_cleaned && !is.null(cfg$cifti)) {
    if (is.null(resolution)) resolution <- input_resolution_tags(config_path)
    prod$cifti_cleaned <- list(
      datatype_tags = as.list(c("dtseries", "scrubbed", resolution)),
      tags = tags,
      meta = list(method = result$method, dropped_flagged = cfg$drop_flagged))
  }
  if (cfg$write_cleaned && is.null(cfg$cifti)) {
    prod$bold_cleaned <- list(datatype_tags = list("scrubbed"), tags = tags,
                              meta = list(method = result$method, dropped_flagged = cfg$drop_flagged))
  }
  jsonlite::write_json(prod, path, auto_unbox = TRUE, pretty = TRUE)
  invisible(path)
}
