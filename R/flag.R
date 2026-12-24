# Flag outlying timepoints with fMRIscrub (0.15.2).

flag_timepoints <- function(X, confounds, method, cutoff = 4, fd_cutoff = 0.4) {
  res <- switch(method,
    projection = {
      p <- fMRIscrub::pscrub(X, cutoff = cutoff)
      list(measure = p$measure, flag = p$outlier_flag, cutoff = p$outlier_cutoff)
    },
    DVARS = {
      d <- fMRIscrub::DVARS(X)
      list(measure = d$measure$DVARS, flag = d$outlier_flag$Dual, cutoff = d$outlier_cutoff)
    },
    FD = {
      mot <- c("trans_x", "trans_y", "trans_z", "rot_x", "rot_y", "rot_z")
      missing <- setdiff(mot, names(confounds))
      if (is.null(confounds) || length(missing)) {
        stop("FD needs the columns ", paste(mot, collapse = ", "), " in the regressors file.", call. = FALSE)
      }
      f <- fMRIscrub::FD(as.matrix(confounds[, mot]), rot_units = "rad", cutoff = fd_cutoff)
      list(measure = f$measure, flag = f$outlier_flag, cutoff = f$outlier_cutoff)
    },
    stop("Unknown method '", method, "'.", call. = FALSE)
  )
  measure <- as.numeric(res$measure)
  # DVARS and FD compare each timepoint with the one before, so the first has no value (n/a, as in fMRIPrep).
  if (method %in% c("DVARS", "FD")) measure[1] <- NA
  cutoff <- res$cutoff
  storage.mode(cutoff) <- "double"  # keeps names (DPD, ZD for DVARS)
  list(method = method, measure = measure, flag = as.logical(res$flag),
       cutoff = cutoff)
}
