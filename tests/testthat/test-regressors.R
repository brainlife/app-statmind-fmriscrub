source("../../R/inputs.R")
source("../../R/flag.R")
source("../../R/regressors.R")

test_that("no flags adds no spike column", {
  raw <- load_confounds_raw(fake_confounds(60))
  out <- build_regressors(raw, rep(FALSE, 60))
  expect_false(any(startsWith(names(out), "statmind_spike_")))
})

test_that("two flags give two spike columns and leave originals untouched", {
  raw <- load_confounds_raw(fake_confounds(60))
  flag <- rep(FALSE, 60); flag[c(20, 40)] <- TRUE
  out <- build_regressors(raw, flag, method = "DVARS", measure = seq_len(60))
  spikes <- grep("^statmind_spike_", names(out), value = TRUE)
  expect_equal(spikes, c("statmind_spike_020", "statmind_spike_040"))
  expect_equal(sum(out$statmind_spike_020), 1)
  expect_equal(which(out$statmind_spike_020 == 1), 20)
  expect_equal(which(out$statmind_spike_040 == 1), 40)
  expect_identical(out[, names(raw)], raw)
  expect_equal(out$framewise_displacement[1], "n/a")
  expect_equal(out$statmind_DVARS_measure, as.numeric(seq_len(60)))
})

test_that("works without incoming confounds", {
  flag <- rep(FALSE, 10); flag[3] <- TRUE
  out <- build_regressors(NULL, flag, method = "FD", measure = rnorm(10))
  expect_equal(names(out), c("statmind_spike_003", "statmind_FD_measure"))
})

test_that("incoming statmind_ columns are replaced, not kept twice", {
  raw <- load_confounds_raw(fake_confounds(10))
  raw$statmind_spike_005 <- as.character(as.integer(seq_len(10) == 5))
  raw$statmind_DVARS_measure <- as.character(seq_len(10))
  flag <- rep(FALSE, 10); flag[3] <- TRUE
  out <- build_regressors(raw, flag, method = "projection", measure = rnorm(10))
  expect_equal(grep("^statmind_", names(out), value = TRUE),
               c("statmind_spike_003", "statmind_projection_measure"))
  expect_equal(attr(out, "dropped"), c("statmind_spike_005", "statmind_DVARS_measure"))
  expect_equal(attr(build_regressors(NULL, flag), "dropped"), character())
})

test_that("write_regressors copies incoming cells byte for byte and writes n/a for NA", {
  p <- tempfile(fileext = ".tsv")
  lines_in <- c("a\tb\tc", "n/a\t0.100000\t1e-3", "-0\t007\t 2", "1.5\tn/a\t3")
  writeLines(lines_in, p)
  flag <- c(FALSE, TRUE, FALSE)
  out <- build_regressors(load_confounds_raw(p), flag, method = "DVARS", measure = c(NA, 2, 3))
  d <- tempfile("reg-bytes")
  write_regressors(out, "DVARS", c(DPD = 5, ZD = 3), dir = d)
  got <- strsplit(readLines(file.path(d, "regressors.tsv")), "\t")
  inc <- strsplit(lines_in, "\t")
  for (i in seq_along(inc)) expect_identical(got[[i]][1:3], inc[[i]])
  expect_equal(got[[1]][4:5], c("statmind_spike_002", "statmind_DVARS_measure"))
  expect_equal(got[[2]][5], "n/a")
})

test_that("write_regressors keeps n/a and documents every statmind column", {
  raw <- load_confounds_raw(fake_confounds(60))
  flag <- rep(FALSE, 60); flag[c(20, 40)] <- TRUE
  out <- build_regressors(raw, flag, method = "projection", measure = seq_len(60))
  d <- file.path(tempdir(), "reg-out")
  write_regressors(out, "projection", 4, dir = d)
  lines <- readLines(file.path(d, "regressors.tsv"))
  hdr <- strsplit(lines[1], "\t")[[1]]
  first <- strsplit(lines[2], "\t")[[1]]
  expect_equal(first[hdr == "framewise_displacement"], "n/a")
  js <- jsonlite::read_json(file.path(d, "regressors.json"))
  for (col in grep("^statmind_", names(out), value = TRUE)) {
    expect_true(col %in% names(js))
    expect_match(js[[col]]$Description, "fMRIscrub 0.15.2")
    expect_match(js[[col]]$Description, "projection")
    expect_match(js[[col]]$Description, "4")
  }
})

test_that("write_regressors keeps the incoming sidecar and adds the statmind entries", {
  p <- fake_confounds_with_sidecar(20)
  sidecar <- sub("\\.tsv$", ".json", p)
  before <- jsonlite::read_json(sidecar)
  before$statmind_spike_009 <- list(Description = "from an earlier run")
  jsonlite::write_json(before, sidecar, auto_unbox = TRUE, pretty = TRUE)
  flag <- rep(FALSE, 20); flag[7] <- TRUE
  out <- build_regressors(load_confounds_raw(p), flag, method = "projection", measure = rnorm(20))
  d <- tempfile("reg-sidecar")
  write_regressors(out, "projection", 4, dir = d, sidecar = sidecar)
  js <- jsonlite::read_json(file.path(d, "regressors.json"))
  expect_identical(js$a_comp_cor_00, before$a_comp_cor_00)
  expect_identical(js$framewise_displacement, before$framewise_displacement)
  expect_null(js$statmind_spike_009)
  expect_match(js$statmind_spike_007$Description, "fMRIscrub")
  expect_match(js$statmind_projection_measure$Description, "fMRIscrub")
})

test_that("DVARS description names both cutoffs and the Dual rule", {
  flag <- rep(FALSE, 10); flag[3] <- TRUE
  out <- build_regressors(NULL, flag, method = "DVARS", measure = rnorm(10))
  d <- file.path(tempdir(), "reg-dvars")
  write_regressors(out, "DVARS", c(DPD = 5, ZD = 3.13906), dir = d)
  js <- jsonlite::read_json(file.path(d, "regressors.json"))
  desc <- js$statmind_spike_003$Description
  expect_match(desc, "DPD > 5")
  expect_match(desc, "ZD > 3.14")
  expect_match(desc, "Dual")
})
