# Small synthetic inputs for the tests. Everything is written under tempdir().

fake_dtseries <- function(n_time, n_vert = 32492) {
  set.seed(1)
  mk <- function() matrix(rnorm(n_vert * n_time), nrow = n_vert, ncol = n_time)
  xii <- ciftiTools::as.xifti(cortexL = mk(), cortexR = mk())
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

write_config <- function(...) {
  path <- tempfile(fileext = ".json")
  jsonlite::write_json(list(...), path, auto_unbox = TRUE)
  path
}
