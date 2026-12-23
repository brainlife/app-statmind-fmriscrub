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

test_that("the cleaned volume is written as float32", {
  set.seed(5)
  img <- RNifti::asNifti(array(rnorm(4 * 4 * 3 * 20) + 100, c(4, 4, 3, 20)))
  mask <- array(FALSE, c(4, 4, 3)); mask[2:3, 2:3, ] <- TRUE
  X <- t(apply(as.array(img), 4, function(v) v[mask]))
  loaded <- list(X = X, xifti = NULL, nifti = img, mask = mask, n_time = 20)
  cleaned <- clean_bold(loaded, NULL, rep(FALSE, 20))
  wd <- tempfile("vol"); dir.create(wd)
  old <- setwd(wd); on.exit(setwd(old))
  write_cleaned(cleaned, loaded)
  hdr <- RNifti::niftiHeader("bold_cleaned/bold.nii.gz")
  expect_equal(as.integer(hdr$datatype), 16L)
  expect_equal(as.integer(hdr$bitpix), 32L)
})
