source("../../R/inputs.R")
source("../../R/clean.R")

make_loaded <- function(n_time = 60) {
  path <- fake_dtseries(n_time)
  xii <- ciftiTools::read_cifti(path)
  list(X = t(as.matrix(xii)), xifti = xii, nifti = NULL, mask = NULL, n_time = n_time)
}

test_that("drop = TRUE removes the flagged timepoints", {
  loaded <- make_loaded(60)
  flag <- rep(FALSE, 60); flag[c(10, 30)] <- TRUE
  conf <- read_delim_conf <- load_confounds(fake_confounds(60))
  out <- clean_bold(loaded, conf, flag, drop = TRUE)
  expect_equal(ncol(as.matrix(out)), 58)
})

test_that("drop = FALSE keeps all timepoints and zeroes the flagged ones", {
  loaded <- make_loaded(60)
  flag <- rep(FALSE, 60); flag[c(10, 30)] <- TRUE
  conf <- load_confounds(fake_confounds(60))
  out <- clean_bold(loaded, conf, flag, drop = FALSE)
  m <- as.matrix(out)
  expect_equal(ncol(m), 60)
  expect_true(all(abs(m[, flag]) < 1e-8))
})
