# Small synthetic inputs for the tests. Everything is written under tempdir().

fake_dtseries <- function(n_time, n_vert = 32492) {
  set.seed(1)
  mk <- function() matrix(rnorm(n_vert * n_time), nrow = n_vert, ncol = n_time)
  xii <- ciftiTools::as.xifti(cortexL = mk(), cortexR = mk())
  path <- tempfile(fileext = ".dtseries.nii")
  ciftiTools::write_cifti(xii, path, verbose = FALSE)
  path
}

# Cortex at the 32k mesh plus a tiny subcortical part, like a 91k grayordinate file.
fake_dtseries_91k <- function(n_time, n_vert = 32492) {
  set.seed(1)
  mk <- function() matrix(rnorm(n_vert * n_time), nrow = n_vert, ncol = n_time)
  m <- array(FALSE, c(5, 5, 5)); m[2:3, 2:3, 2:3] <- TRUE
  xii <- ciftiTools::as.xifti(cortexL = mk(), cortexR = mk(),
                              subcortVol = matrix(rnorm(8 * n_time), 8), subcortLabs = rep(3, 8),
                              subcortMask = m)
  path <- tempfile(fileext = ".dtseries.nii")
  ciftiTools::write_cifti(xii, path, verbose = FALSE)
  path
}

fake_dscalar <- function(n_vert = 32492) {
  set.seed(2)
  mk <- function() matrix(rnorm(n_vert), nrow = n_vert, ncol = 1)
  xii <- ciftiTools::as.xifti(cortexL = mk(), cortexR = mk())
  xii$meta$cifti$intent <- 3006
  xii$meta$cifti$names <- "map"
  path <- tempfile(fileext = ".dscalar.nii")
  ciftiTools::write_cifti(xii, path, verbose = FALSE)
  path
}

fake_confounds <- function(n_time) {
  set.seed(3)
  df <- data.frame(
    trans_x = rnorm(n_time), trans_y = rnorm(n_time), trans_z = rnorm(n_time),
    rot_x = rnorm(n_time), rot_y = rnorm(n_time), rot_z = rnorm(n_time),
    framewise_displacement = abs(rnorm(n_time, 0.2, 0.1))
  )
  df$framewise_displacement[1] <- NA
  path <- tempfile(fileext = ".tsv")
  write.table(df, path, sep = "\t", quote = FALSE, row.names = FALSE, na = "n/a")
  path
}

# A regressors table in its own folder, next to an fMRIPrep-like regressors.json sidecar.
fake_confounds_with_sidecar <- function(n_time) {
  d <- tempfile("regs"); dir.create(d)
  path <- file.path(d, "regressors.tsv")
  file.copy(fake_confounds(n_time), path)
  jsonlite::write_json(list(
    a_comp_cor_00 = list(Method = "aCompCor", Retained = TRUE, VarianceExplained = 0.123),
    framewise_displacement = list(Description = "Framewise displacement")),
    file.path(d, "regressors.json"), auto_unbox = TRUE, pretty = TRUE)
  path
}

write_config <- function(...) {
  path <- tempfile(fileext = ".json")
  jsonlite::write_json(list(...), path, auto_unbox = TRUE)
  path
}
