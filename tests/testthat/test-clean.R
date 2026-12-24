source("../../R/inputs.R")
source("../../R/clean.R")

make_loaded <- function(n_time = 60) load_bold(list(cifti = fake_dtseries(n_time)))

# Cleaned series as T' x V, from the written layout.
cleaned_matrix <- function(out, V) t(out$data[seq_len(V), , drop = FALSE])

test_that("drop = TRUE removes the flagged timepoints", {
  loaded <- make_loaded(60)
  flag <- rep(FALSE, 60); flag[c(10, 30)] <- TRUE
  conf <- load_confounds(fake_confounds(60))
  out <- clean_bold(loaded, conf, flag, drop = TRUE)
  expect_equal(out$n_time, 58)
  expect_equal(dim(cleaned_matrix(out, ncol(loaded$X))), c(58, ncol(loaded$X)))
})

test_that("drop = FALSE keeps all timepoints, flagged ones equal the kept mean, kept means preserved", {
  loaded <- make_loaded(60)
  loaded$X <- loaded$X + 1000  # BOLD-like baseline
  flag <- rep(FALSE, 60); flag[c(10, 30)] <- TRUE
  conf <- load_confounds(fake_confounds(60))
  out <- clean_bold(loaded, conf, flag, drop = FALSE)
  m <- cleaned_matrix(out, ncol(loaded$X))
  kept_mean <- colMeans(loaded$X[!flag, ])
  expect_equal(nrow(m), 60)
  for (t in which(flag)) expect_true(all(abs(m[t, ] - kept_mean) < 1e-6))
  expect_true(all(abs(colMeans(m[!flag, ]) - kept_mean) < 1e-6))
})

test_that("blockwise cleaning equals a direct regression", {
  loaded <- make_loaded(40)
  flag <- rep(FALSE, 40); flag[c(5, 22)] <- TRUE
  conf <- load_confounds(fake_confounds(40))
  out <- clean_bold(loaded, conf, flag, drop = FALSE)
  design <- cbind(1, fMRItools::dct_bases(40, 4), as.matrix(conf[, MOTION_COLS]),
                  fMRIscrub::flags2spikes(which(flag), 40))
  direct <- sweep(qr.resid(qr(design), loaded$X), 2, colMeans(loaded$X[!flag, ]), "+")
  expect_equal(cleaned_matrix(out, ncol(loaded$X)), direct, tolerance = 1e-8, ignore_attr = TRUE)
})

test_that("cleaned CIFTI round-trips through Workbench in the same grayordinate order", {
  for (drop in c(FALSE, TRUE)) {
    loaded <- load_bold(list(cifti = fake_dtseries_91k(30)))
    flag <- rep(FALSE, 30); flag[7] <- TRUE
    out <- clean_bold(loaded, NULL, flag, drop = drop)
    wd <- tempfile("cii"); dir.create(wd)
    old <- setwd(wd)
    write_cleaned(out, loaded)
    back <- load_bold(list(cifti = file.path(wd, "cifti_cleaned", "cifti.nii")))
    setwd(old)
    expect_equal(back$X, cleaned_matrix(out, ncol(loaded$X)), tolerance = 1e-4)
    expect_equal(back$n_time, if (drop) 29 else 30)
  }
})

test_that("the cleaned volume is written as float32", {
  set.seed(5)
  arr <- array(rnorm(4 * 4 * 3 * 20) + 100, c(4, 4, 3, 20))
  bp <- tempfile(fileext = ".nii.gz"); mp <- tempfile(fileext = ".nii.gz")
  mask <- array(0L, c(4, 4, 3)); mask[2:3, 2:3, ] <- 1L
  RNifti::writeNifti(arr, bp); RNifti::writeNifti(mask, mp)
  loaded <- load_bold(list(bold = bp, mask = mp))
  cleaned <- clean_bold(loaded, NULL, rep(FALSE, 20))
  wd <- tempfile("vol"); dir.create(wd)
  old <- setwd(wd); on.exit(setwd(old))
  write_cleaned(cleaned, loaded)
  hdr <- RNifti::niftiHeader("bold_cleaned/bold.nii.gz")
  expect_equal(as.integer(hdr$datatype), 16L)
  expect_equal(as.integer(hdr$bitpix), 32L)
  back <- RNifti::readNifti("bold_cleaned/bold.nii.gz")
  expect_equal(dim(back), c(4, 4, 3, 20))
  expect_equal(back[2, 2, 1, ], cleaned$data[which(mask == 1)[1], ], tolerance = 1e-4)
})
