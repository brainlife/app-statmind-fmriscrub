source("../../R/inputs.R")
source("../../R/flag.R")

planted <- function() {
  set.seed(10)
  X <- matrix(rnorm(60 * 500), nrow = 60)
  X[c(20, 40), ] <- X[c(20, 40), ] * 20
  X + 1000  # BOLD-like baseline; DVARS normalizes by the mean image
}

test_that("projection flags planted outliers", {
  r <- flag_timepoints(planted(), NULL, "projection", 4, 0.4)
  expect_true(all(r$flag[c(20, 40)]))
  expect_length(r$flag, 60)
  expect_length(r$measure, 60)
  expect_true(is.numeric(r$cutoff))
})

test_that("DVARS flags planted outliers", {
  r <- flag_timepoints(planted(), NULL, "DVARS", 4, 0.4)
  expect_true(all(r$flag[c(20, 40)]))
})

test_that("FD flags a motion spike and its neighbours only", {
  conf <- load_confounds(fake_confounds(60))
  mot <- c("trans_x", "trans_y", "trans_z", "rot_x", "rot_y", "rot_z")
  conf[mot] <- conf[mot] * 0.001  # quiet head, then one 3 mm jump
  conf$trans_x[30] <- 3
  r <- flag_timepoints(matrix(0, 60, 2), conf, "FD", 4, 0.4)
  expect_true(r$flag[30])
  expect_true(all(abs(which(r$flag) - 30) <= 1))
})

test_that("pure noise gives no DVARS flags", {
  set.seed(12)
  X <- matrix(rnorm(60 * 500), nrow = 60) + 1000
  r <- flag_timepoints(X, NULL, "DVARS", 4, 0.4)
  expect_equal(sum(r$flag), 0)
})

test_that("DVARS keeps the named cutoffs", {
  r <- flag_timepoints(planted(), NULL, "DVARS", 4, 0.4)
  expect_equal(names(r$cutoff), c("DPD", "ZD"))
})

test_that("DVARS and FD measures are n/a (NA) at the first timepoint, projection is not", {
  d <- flag_timepoints(planted(), NULL, "DVARS", 4, 0.4)
  expect_true(is.na(d$measure[1]))
  expect_false(anyNA(d$measure[-1]))
  conf <- load_confounds(fake_confounds(60))
  f <- flag_timepoints(matrix(0, 60, 2), conf, "FD", 4, 0.4)
  expect_true(is.na(f$measure[1]))
  expect_false(anyNA(f$measure[-1]))
  p <- flag_timepoints(planted(), NULL, "projection", 4, 0.4)
  expect_false(is.na(p$measure[1]))
})
