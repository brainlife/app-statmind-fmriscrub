# Optional cleaned output: regress out slow drifts, motion and spikes (or drop flagged timepoints).

MOTION_COLS <- c("trans_x", "trans_y", "trans_z", "rot_x", "rot_y", "rot_z")

# Returns a xifti (CIFTI input) or an RNifti image (volume input) with the cleaned data.
clean_bold <- function(loaded, confounds, flag, drop = FALSE) {
  X <- loaded$X
  n <- nrow(X)
  design <- cbind(1, fMRItools::dct_bases(n, 4))  # intercept + slow drifts
  if (!is.null(confounds) && all(MOTION_COLS %in% names(confounds))) {
    design <- cbind(design, as.matrix(confounds[, MOTION_COLS]))
  }
  if (drop) {
    keep <- !flag
    design <- design[keep, , drop = FALSE]
    X <- X[keep, , drop = FALSE]
  } else if (any(flag)) {
    design <- cbind(design, fMRIscrub::flags2spikes(which(flag), n))
  }
  # Add back each location's mean over the kept (unflagged) timepoints so BOLD intensity is preserved.
  kept_mean <- colMeans(if (drop) X else X[!flag, , drop = FALSE])
  Y <- sweep(qr.resid(qr(design), X), 2, kept_mean, "+")  # T' x V
  if (!is.null(loaded$xifti)) {
    return(ciftiTools::newdata_xifti(loaded$xifti, t(Y)))
  }
  mask <- loaded$mask
  arr <- array(0, c(dim(mask), nrow(Y)))
  for (t in seq_len(nrow(Y))) {
    vol <- array(0, dim(mask))
    vol[mask] <- Y[t, ]
    arr[, , , t] <- vol
  }
  RNifti::asNifti(arr, reference = loaded$nifti)
}

write_cleaned <- function(cleaned, loaded) {
  if (!is.null(loaded$xifti)) {
    dir.create("cifti_cleaned", showWarnings = FALSE, recursive = TRUE)
    # write_cifti insists on the .dtseries.nii extension; brainlife expects cifti.nii.
    tmp <- "cifti_cleaned/cifti.dtseries.nii"
    ciftiTools::write_cifti(cleaned, tmp, verbose = FALSE)
    file.rename(tmp, "cifti_cleaned/cifti.nii")
  } else {
    dir.create("bold_cleaned", showWarnings = FALSE, recursive = TRUE)
    RNifti::writeNifti(cleaned, "bold_cleaned/bold.nii.gz", datatype = "float")
  }
  invisible(TRUE)
}
