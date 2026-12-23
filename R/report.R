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

write_report <- function(result, dir = "html") {
  dir.create(dir, showWarnings = FALSE, recursive = TRUE)
  flag <- result$flag
  idx <- which(flag)
  grDevices::png(file.path(dir, "measure.png"), width = 900, height = 400)
  plot(seq_along(result$measure), result$measure, type = "l", xlab = "Timepoint",
       ylab = paste(result$method, "measure"), main = "Outlyingness over time")
  if (length(result$cutoff) == 1 && is.finite(result$cutoff)) {
    abline(h = result$cutoff, col = "red", lty = 2)
  }
  points(idx, result$measure[idx], col = "red", pch = 19)
  grDevices::dev.off()

  cit <- format(utils::citation("fMRIscrub"), style = "text")
  cit <- html_escape(paste(cit, collapse = "\n"))
  cit_items <- paste0("<li>", strsplit(cit, "\n\n", fixed = TRUE)[[1]], "</li>", collapse = "\n")
  version <- as.character(utils::packageVersion("fMRIscrub"))
  warn <- if (half_flagged(flag)) paste0("<p><strong>Warning:</strong> ", HALF_MSG, "</p>") else ""
  html <- paste0(
    "<!DOCTYPE html>\n<html><head><meta charset=\"utf-8\"><title>fMRIscrub report</title></head><body>\n",
    "<h1>Outlier timepoints (fMRIscrub)</h1>\n",
    "<p>Outlying timepoints were flagged with the fMRIscrub R package (version ", version,
    "), developed by the StatMIND lab (Amanda Mejia).</p>\n",
    warn, "\n<ul>\n",
    "<li>Method: ", html_escape(result$method), "</li>\n",
    "<li>Cutoff: ", html_escape(cutoff_text(result)), "</li>\n",
    "<li>Flagged timepoints: ", length(idx), " of ", length(flag), "</li>\n",
    "<li>Flagged timepoint numbers (1-based): ", if (length(idx)) paste(idx, collapse = ", ") else "none", "</li>\n",
    "</ul>\n<img src=\"measure.png\" alt=\"Measure over time\">\n",
    "<h2>References</h2>\n<ul>\n", cit_items, "\n</ul>\n</body></html>\n")
  writeLines(html, file.path(dir, "index.html"))
  invisible(dir)
}

# Resolution tags (91k, 32k, 170k) of the cifti input, from config.json's _inputs.
input_resolution_tags <- function(config_path = "config.json") {
  raw <- jsonlite::read_json(config_path, simplifyVector = FALSE)
  tags <- character()
  for (inp in raw[["_inputs"]]) {
    if (identical(inp$id, "cifti")) tags <- unlist(inp$datatype_tags)
  }
  intersect(as.character(tags), c("91k", "32k", "170k"))
}

write_product <- function(result, cfg, path = "product.json", config_path = "config.json") {
  flag <- result$flag
  n <- sum(flag)
  msgs <- list(list(type = "info", msg = sprintf(
    "%d of %d timepoints flagged as outliers (method %s, cutoff %s).",
    n, length(flag), result$method, cutoff_text(result))))
  if (half_flagged(flag)) msgs[[2]] <- list(type = "warning", msg = HALF_MSG)
  prod <- list(
    brainlife = msgs,
    regressors = list(tags = list("statmind", "fmriscrub"),
                      meta = list(method = result$method, n_flagged = n, n_timepoints = length(flag))),
    report = list(meta = list(method = result$method, n_flagged = n))
  )
  if (cfg$write_cleaned && !is.null(cfg$cifti)) {
    prod$cifti_cleaned <- list(
      tags = as.list(c("dtseries", "scrubbed", input_resolution_tags(config_path))),
      meta = list(method = result$method, dropped_flagged = cfg$drop_flagged))
  }
  if (cfg$write_cleaned && is.null(cfg$cifti)) {
    prod$bold_cleaned <- list(tags = list("scrubbed"),
                              meta = list(method = result$method, dropped_flagged = cfg$drop_flagged))
  }
  jsonlite::write_json(prod, path, auto_unbox = TRUE, pretty = TRUE)
  invisible(path)
}
