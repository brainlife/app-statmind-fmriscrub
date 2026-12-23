source("../../R/inputs.R")
source("../../R/flag.R")
source("../../R/regressors.R")

test_that("no flags adds no spike column", {
  conf <- load_confounds(fake_confounds(60))
  out <- build_regressors(conf, rep(FALSE, 60))
  expect_false(any(startsWith(names(out), "statmind_spike_")))
})

test_that("two flags give two spike columns and leave originals untouched", {
  conf <- load_confounds(fake_confounds(60))
  flag <- rep(FALSE, 60); flag[c(20, 40)] <- TRUE
  out <- build_regressors(conf, flag, method = "DVARS", measure = seq_len(60))
  spikes <- grep("^statmind_spike_", names(out), value = TRUE)
  expect_equal(spikes, c("statmind_spike_020", "statmind_spike_040"))
  expect_equal(sum(out$statmind_spike_020), 1)
  expect_equal(which(out$statmind_spike_020 == 1), 20)
  expect_equal(which(out$statmind_spike_040 == 1), 40)
  expect_identical(out[, names(conf)], conf)
  expect_true(is.na(out$framewise_displacement[1]))
  expect_equal(out$statmind_DVARS_measure, as.numeric(seq_len(60)))
})

test_that("works without incoming confounds", {
  flag <- rep(FALSE, 10); flag[3] <- TRUE
  out <- build_regressors(NULL, flag, method = "FD", measure = rnorm(10))
  expect_equal(names(out), c("statmind_spike_003", "statmind_FD_measure"))
})

test_that("write_regressors keeps n/a and documents every statmind column", {
  conf <- load_confounds(fake_confounds(60))
  flag <- rep(FALSE, 60); flag[c(20, 40)] <- TRUE
  out <- build_regressors(conf, flag, method = "projection", measure = seq_len(60))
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
