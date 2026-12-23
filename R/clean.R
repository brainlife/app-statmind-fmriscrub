# Optional cleaned output: regress out slow drifts, motion and spikes (or drop flagged timepoints).
#
# Memory: a 91k CIFTI run is a large T x V matrix. The cleaned data is computed in blocks of
# grayordinates straight into the layout that is written to disk, so only the input matrix and the
# output (about one more copy) are held at once.

MOTION_COLS <- c("trans_x", "trans_y", "trans_z", "rot_x", "rot_y", "rot_z")
BLOCK <- 5000

# Returns list(data, dims, n_time): data is the cleaned series laid out as rows (CIFTI: grayordinates,
# zero padded to Workbench's NIfTI layout; volume: every voxel, zero outside the mask) by timepoints.
clean_bold <- function(loaded, confounds, flag, drop = FALSE) {
  X <- loaded$X
  n <- nrow(X)
  design <- cbind(1, fMRItools::dct_bases(n, 4))  # intercept + slow drifts
  if (!is.null(confounds) && all(MOTION_COLS %in% names(confounds))) {
    design <- cbind(design, as.matrix(confounds[, MOTION_COLS]))
  }
  rows_t <- if (drop) which(!flag) else seq_len(n)
  if (drop) {
    design <- design[rows_t, , drop = FALSE]
  } else if (any(flag)) {
    design <- cbind(design, fMRIscrub::flags2spikes(which(flag), n))
  }
  q <- qr(design)
  Q <- qr.Q(q)[, seq_len(q$rank), drop = FALSE]  # orthonormal basis of the design
  n_out <- length(rows_t)
  if (!is.null(loaded$cifti)) {
    dims <- loaded$cifti$fake_dim
    rows_v <- seq_len(ncol(X))
  } else {
    dims <- dim(loaded$mask)
    rows_v <- which(loaded$mask)
  }
  out <- matrix(0, prod(dims), n_out)
  kept <- !flag
  for (start in seq(1, ncol(X), by = BLOCK)) {
    j <- start:min(start + BLOCK - 1, ncol(X))
    Xc <- X[rows_t, j, drop = FALSE]
    # Residuals, plus each location's mean over the kept (unflagged) timepoints so BOLD intensity is kept.
    Yc <- Xc - Q %*% crossprod(Q, Xc)
    Yc <- Yc + rep(colMeans(X[kept, j, drop = FALSE]), each = n_out)
    out[rows_v[j], ] <- t(Yc)
  }
  list(data = out, dims = c(dims, n_out), n_time = n_out)
}

write_cleaned <- function(cleaned, loaded) {
  data <- cleaned$data
  dim(data) <- cleaned$dims
  if (!is.null(loaded$cifti)) {
    dir.create("cifti_cleaned", showWarnings = FALSE, recursive = TRUE)
    fake <- tempfile(fileext = ".nii")
    on.exit(unlink(fake))
    RNifti::writeNifti(data, fake, datatype = "float")
    rm(data)
    args <- c("-cifti-convert", "-from-nifti", shQuote(fake), shQuote(loaded$cifti$path),
              shQuote("cifti_cleaned/cifti.dtseries.nii"))
    if (cleaned$n_time != loaded$n_time) {  # flagged timepoints dropped
      args <- c(args, "-reset-timepoints", loaded$cifti$time_step, loaded$cifti$time_start)
    }
    run_wb(args)
    # brainlife stores neuro/cifti as cifti.nii.
    file.rename("cifti_cleaned/cifti.dtseries.nii", "cifti_cleaned/cifti.nii")
  } else {
    dir.create("bold_cleaned", showWarnings = FALSE, recursive = TRUE)
    img <- RNifti::asNifti(data, reference = loaded$nifti)
    RNifti::writeNifti(img, "bold_cleaned/bold.nii.gz", datatype = "float")
  }
  invisible(TRUE)
}
