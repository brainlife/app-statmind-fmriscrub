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

test_that("drop = FALSE keeps all timepoints, flagged ones equal the kept mean, kept means preserved", {
  loaded <- make_loaded(60)
  loaded$X <- loaded$X + 1000  # BOLD-like baseline
  flag <- rep(FALSE, 60); flag[c(10, 30)] <- TRUE
  conf <- load_confounds(fake_confounds(60))
  out <- clean_bold(loaded, conf, flag, drop = FALSE)
  m <- t(as.matrix(out))  # T x V
  kept_mean <- colMeans(loaded$X[!flag, ])
  expect_equal(nrow(m), 60)
  for (t in which(flag)) expect_true(all(abs(m[t, ] - kept_mean) < 1e-6))
  expect_true(all(abs(colMeans(m[!flag, ]) - kept_mean) < 1e-6))
})
