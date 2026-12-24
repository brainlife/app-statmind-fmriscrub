source("../../R/inputs.R")

test_that("read_app_config returns the defaults for a cifti-only config", {
  cfg <- read_app_config(write_config(cifti = "a.dtseries.nii", `_inputs` = list(1)))
  expect_equal(cfg$cifti, "a.dtseries.nii")
  expect_null(cfg$bold)
  expect_null(cfg$mask)
  expect_null(cfg$regressors)
  expect_equal(cfg$method, "projection")
  expect_equal(cfg$cutoff, 4)
  expect_equal(cfg$fd_cutoff, 0.4)
  expect_false(cfg$write_cleaned)
  expect_false(cfg$drop_flagged)
})

test_that("read_app_config accepts bold plus mask", {
  cfg <- read_app_config(write_config(bold = "b.nii.gz", mask = "m.nii.gz"))
  expect_equal(cfg$bold, "b.nii.gz")
  expect_equal(cfg$mask, "m.nii.gz")
})

test_that("read_app_config needs exactly one input kind", {
  expect_error(read_app_config(write_config(cifti = "a", bold = "b", mask = "m")), "exactly one of")
  expect_error(read_app_config(write_config(method = "DVARS")), "exactly one of")
  expect_error(read_app_config(write_config(bold = "b")), "exactly one of")
})

test_that("read_app_config rejects an unknown method", {
  expect_error(read_app_config(write_config(cifti = "a", method = "foo")), "projection, DVARS or FD")
})

test_that("method FD needs regressors", {
  expect_error(read_app_config(write_config(cifti = "a", method = "FD")), "FD needs the regressors input")
  expect_error(read_app_config(write_config(cifti = "a", method = "FD")), "trans_x, trans_y, trans_z, rot_x, rot_y, rot_z")
  err <- tryCatch(read_app_config(write_config(cifti = "a", method = "FD")), error = conditionMessage)
  expect_false(grepl("framewise_displacement", err))
  cfg <- read_app_config(write_config(cifti = "a", method = "FD", regressors = "r.tsv"))
  expect_equal(cfg$method, "FD")
})

test_that("load_bold reads a dtseries as T x V", {
  cfg <- list(cifti = fake_dtseries(50))
  b <- load_bold(cfg)
  expect_equal(b$n_time, 50)
  expect_equal(nrow(b$X), 50)
  expect_true(ncol(b$X) > 1000)
  expect_equal(ncol(b$X), 2 * 32492)
  expect_equal(b$cifti$path, cfg$cifti)
  expect_null(b$nifti)
})

test_that("load_bold refuses a dscalar with a clear message", {
  expect_error(load_bold(list(cifti = fake_dscalar())), "needs a timeseries")
  expect_error(load_bold(list(cifti = fake_dscalar())), "dscalar")
})

test_that("load_bold reads a volume with a mask as T x V", {
  set.seed(4)
  img <- array(rnorm(4 * 4 * 3 * 20), c(4, 4, 3, 20))
  mask <- array(FALSE, c(4, 4, 3)); mask[2:3, 2:3, ] <- TRUE
  bp <- tempfile(fileext = ".nii.gz"); mp <- tempfile(fileext = ".nii.gz")
  RNifti::writeNifti(img, bp); RNifti::writeNifti(mask * 1L, mp)
  b <- load_bold(list(bold = bp, mask = mp))
  expect_equal(b$n_time, 20)
  expect_equal(dim(b$X), c(20, sum(mask)))
  expect_equal(unname(b$X[5, 1]), img[2, 2, 1, 5], tolerance = 1e-5)
  expect_equal(sum(b$mask), sum(mask))
  expect_null(b$cifti)
})

test_that("load_confounds reads n/a as NA", {
  conf <- load_confounds(fake_confounds(50))
  expect_equal(nrow(conf), 50)
  expect_true(is.na(conf$framewise_displacement[1]))
  expect_null(load_confounds(NULL))
})

test_that("check_lengths names both lengths on mismatch", {
  conf <- load_confounds(fake_confounds(49))
  expect_error(check_lengths(50, conf), "50 timepoints")
  expect_error(check_lengths(50, conf), "49 rows")
  expect_true(check_lengths(50, load_confounds(fake_confounds(50))))
  expect_true(check_lengths(50, NULL))
})

test_that("load_bold refuses a single-timepoint dtseries", {
  p <- fake_dtseries(1)
  expect_error(load_bold(list(cifti = p)), "needs a timeseries")
  expect_error(load_bold(list(cifti = p)), "dtseries")
})

test_that("load_bold refuses a single-volume NIfTI", {
  mp <- tempfile(fileext = ".nii.gz"); RNifti::writeNifti(array(1L, c(4, 4, 3)), mp)
  for (arr in list(array(rnorm(48), c(4, 4, 3)), array(rnorm(48), c(4, 4, 3, 1)))) {
    bp <- tempfile(fileext = ".nii.gz"); RNifti::writeNifti(arr, bp)
    expect_error(load_bold(list(bold = bp, mask = mp)), "needs a timeseries")
  }
})

test_that("cifti_kind names each CIFTI intent", {
  kinds <- c("3001" = "dconn", "3002" = "dtseries", "3003" = "pconn", "3004" = "ptseries",
             "3006" = "dscalar", "3007" = "dlabel", "3008" = "pscalar")
  for (code in names(kinds)) expect_equal(cifti_kind(as.integer(code)), kinds[[code]])
  expect_equal(cifti_kind(3099L), "intent 3099")
})

test_that("load_bold keeps the file's values (Workbench layout read back correctly)", {
  p <- fake_dtseries_91k(6)
  xii <- ciftiTools::read_cifti(p, brainstructures = c("left", "right", "subcortical"))
  b <- load_bold(list(cifti = p))
  expect_equal(dim(b$X), c(6, 2 * 32492 + 8))
  # cortex comes first in both orders; the values must match exactly (float32 data).
  expect_equal(b$X[, 1:(2 * 32492)], t(as.matrix(xii))[, 1:(2 * 32492)], tolerance = 1e-6)
  expect_equal(sort(b$X[3, ]), sort(t(as.matrix(xii))[3, ]), tolerance = 1e-6)
})

test_that("resolution_tag reads the mesh from the file, else falls back", {
  b91 <- load_bold(list(cifti = fake_dtseries_91k(5)))
  expect_equal(b91$resolution, "91k")
  b32 <- load_bold(list(cifti = fake_dtseries(5)))
  expect_equal(b32$resolution, "32k")
  small <- ciftiTools::as.xifti(cortexL = matrix(1, 100, 2), cortexR = matrix(1, 100, 2))
  expect_null(resolution_tag(small))
  expect_equal(resolution_tag(small, fallback = "170k"), "170k")
})

test_that("load_confounds_raw keeps every cell as written", {
  p <- tempfile(fileext = ".tsv")
  writeLines(c("a\tb\tc", "n/a\t0.100000\t1e-3", "-0\t007\t 2"), p)
  raw <- load_confounds_raw(p)
  expect_equal(names(raw), c("a", "b", "c"))
  expect_equal(raw$a, c("n/a", "-0"))
  expect_equal(raw$b, c("0.100000", "007"))
  expect_equal(raw$c, c("1e-3", " 2"))
  expect_null(load_confounds_raw(NULL))
})

test_that("regressors_out defaults to all, accepts spikes, rejects other values", {
  expect_equal(read_app_config(write_config(cifti = "a"))$regressors_out, "all")
  expect_equal(read_app_config(write_config(cifti = "a", regressors_out = "spikes"))$regressors_out, "spikes")
  expect_error(read_app_config(write_config(cifti = "a", regressors_out = "some")), "regressors_out must be all or spikes")
})
