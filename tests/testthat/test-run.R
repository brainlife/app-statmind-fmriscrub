# Runs run.R as the App would: Rscript from a working directory holding config.json.
run_app <- function(write_cleaned = FALSE, method = "projection", fd_cutoff = 0.4,
                    cifti91k = FALSE, regressors = NULL, input_tags = list("91k"), regressors_out = "all", cutoff = 4) {
  n <- 60
  path <- if (cifti91k) fake_dtseries_91k(n) else fake_dtseries(n)
  xii <- ciftiTools::read_cifti(path, brainstructures = ciftiTools::info_cifti(path)$cifti$brainstructures)
  X <- as.matrix(xii) + 1000
  X[, c(20, 40)] <- X[, c(20, 40)] + 50  # two planted spikes
  ciftiTools::write_cifti(ciftiTools::newdata_xifti(xii, X), path, verbose = FALSE)
  wd <- tempfile("app"); dir.create(wd)
  jsonlite::write_json(
    list(cifti = path, regressors = if (is.null(regressors)) fake_confounds(n) else regressors,
         method = method, cutoff = cutoff, fd_cutoff = fd_cutoff, regressors_out = regressors_out, write_cleaned = write_cleaned,
         `_inputs` = list(list(id = "cifti", datatype_tags = input_tags))),
    file.path(wd, "config.json"), auto_unbox = TRUE)
  run_r <- normalizePath("../../run.R")
  old <- setwd(wd); on.exit(setwd(old))
  out <- system2("Rscript", run_r, stdout = TRUE, stderr = TRUE)
  list(wd = wd, out = paste(out, collapse = "\n"))
}

test_that("run.R writes regressors, report and product.json (no cleaned output by default)", {
  r <- run_app()
  for (f in c("regressors/regressors.tsv", "regressors/regressors.json", "report/index.html",
              "report/html/index.html", "report/html/measure.png", "report/html/measure.tsv", "product.json")) {
    expect_true(file.exists(file.path(r$wd, f)), info = paste(f, r$out))
  }
  expect_false(dir.exists(file.path(r$wd, "html")))
  expect_false(dir.exists(file.path(r$wd, "cifti_cleaned")))
  top <- paste(readLines(file.path(r$wd, "report", "index.html")), collapse = "\n")
  expect_true(grepl("src=\"html/measure.png\"", top, fixed = TRUE))
  inner <- paste(readLines(file.path(r$wd, "report", "html", "index.html")), collapse = "\n")
  expect_true(grepl("src=\"measure.png\"", inner, fixed = TRUE))
  expect_true(grepl("href=\"html/measure.tsv\"", top, fixed = TRUE))
  expect_true(grepl("Download the measure table", top, fixed = TRUE))
  inner_hdr <- strsplit(readLines(file.path(r$wd, "regressors", "regressors.tsv"), n = 1), "\t")[[1]]
  expect_false(any(grepl("_measure", inner_hdr)))
  m <- read.delim(file.path(r$wd, "report", "html", "measure.tsv"), colClasses = "character",
                  na.strings = character())
  expect_equal(names(m)[c(1, 3)], c("timepoint", "flagged"))
  expect_match(names(m)[2], "_measure$")
  expect_equal(m$timepoint[1:2], c("1", "2"))
  prod <- jsonlite::read_json(file.path(r$wd, "product.json"))
  expect_equal(unlist(prod$regressors$tags), c("statmind", "fmriscrub"))
})

test_that("write_cleaned on a 91k-like file gives cifti_cleaned datatype_tags dtseries, scrubbed, 91k", {
  r <- run_app(write_cleaned = TRUE, cifti91k = TRUE, input_tags = list())
  f <- file.path(r$wd, "cifti_cleaned", "cifti.nii")
  expect_true(file.exists(f), info = r$out)
  expect_equal(as.integer(RNifti::niftiHeader(f)$intent_code), 3002L)
  prod <- jsonlite::read_json(file.path(r$wd, "product.json"))
  expect_equal(unlist(prod$cifti_cleaned$datatype_tags), c("dtseries", "scrubbed", "91k"))
  expect_equal(unlist(prod$cifti_cleaned$tags), c("statmind", "fmriscrub"))
})

test_that("the regressors sidecar from the input is kept and extended", {
  regs <- fake_confounds_with_sidecar(60)
  r <- run_app(regressors = regs)
  js <- jsonlite::read_json(file.path(r$wd, "regressors", "regressors.json"))
  expect_equal(js$a_comp_cor_00$Method, "aCompCor")
  expect_equal(js$framewise_displacement$Description, "Framewise displacement")
  expect_false("statmind_projection_measure" %in% names(js), info = r$out)
})

test_that("statmind_ columns from an earlier run are replaced, with a note in product.json", {
  p <- fake_confounds(60)
  df <- read.delim(p, colClasses = "character", check.names = FALSE)
  df$statmind_spike_007 <- as.character(as.integer(seq_len(60) == 7))
  write.table(df, p, sep = "\t", quote = FALSE, row.names = FALSE)
  r <- run_app(regressors = p)
  hdr <- strsplit(readLines(file.path(r$wd, "regressors", "regressors.tsv"), n = 1), "\t")[[1]]
  expect_false("statmind_spike_007" %in% hdr, info = r$out)
  prod <- jsonlite::read_json(file.path(r$wd, "product.json"))
  msgs <- vapply(prod$brainlife, function(m) m$msg, "")
  expect_true(any(grepl("statmind_spike_007", msgs)))
})

test_that("more than half flagged gives a warning in product.json and the report", {
  r <- run_app(method = "FD", fd_cutoff = 0.0001)  # nearly every timepoint exceeds this FD
  prod <- jsonlite::read_json(file.path(r$wd, "product.json"))
  msgs <- vapply(prod$brainlife, function(m) m$msg, "")
  expect_true(any(grepl("more than half", msgs)), info = r$out)
  html <- paste(readLines(file.path(r$wd, "report", "index.html")), collapse = "\n")
  expect_true(grepl("more than half", html))
})

test_that("DVARS measure table has n/a at timepoint 1", {
  r <- run_app(method = "DVARS")
  m <- read.delim(file.path(r$wd, "report", "html", "measure.tsv"), colClasses = "character",
                  na.strings = character())
  expect_equal(names(m), c("timepoint", "DVARS_measure", "flagged"))
  expect_equal(nrow(m), 60)
  expect_equal(m$DVARS_measure[1], "n/a")
  expect_false(m$DVARS_measure[2] == "n/a")
})

test_that("regressors_out = spikes gives only spike columns, with their JSON entries", {
  r <- run_app(regressors_out = "spikes", cutoff = 1)
  hdr <- strsplit(readLines(file.path(r$wd, "regressors", "regressors.tsv"), n = 1), "\t")[[1]]
  m <- read.delim(file.path(r$wd, "report", "html", "measure.tsv"))
  expect_gt(sum(m$flagged), 0)
  expect_equal(hdr, sprintf("statmind_spike_%03d", m$timepoint[m$flagged == 1]), info = r$out)
  js <- jsonlite::read_json(file.path(r$wd, "regressors", "regressors.json"))
  expect_equal(names(js), hdr)
  expect_true(file.exists(file.path(r$wd, "report", "html", "measure.tsv")))
})

test_that("regressors_out = spikes with nothing flagged: one constant column and a warning", {
  r <- run_app(regressors_out = "spikes", cutoff = 1e6)
  lines <- readLines(file.path(r$wd, "regressors", "regressors.tsv"))
  expect_equal(lines, c("statmind_no_flagged_timepoints", rep("1", 60)), info = r$out)
  prod <- jsonlite::read_json(file.path(r$wd, "product.json"))
  w <- Filter(function(m) m$type == "warning", prod$brainlife)
  expect_true(any(grepl("No timepoints were flagged", vapply(w, function(m) m$msg, ""))))
  expect_true(file.exists(file.path(r$wd, "report", "html", "measure.tsv")))
})
