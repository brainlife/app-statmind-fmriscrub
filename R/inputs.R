# Reading config.json and the input files.

METHODS <- c("projection", "DVARS", "FD")

# config.json holds input file paths and settings. Keys starting with "_" are
# brainlife bookkeeping (e.g. _inputs) and are ignored.
read_app_config <- function(path = "config.json") {
  raw <- jsonlite::read_json(path, simplifyVector = TRUE)
  raw <- raw[!startsWith(names(raw), "_")]
  get <- function(key, default = NULL) {
    v <- raw[[key]]
    if (is.null(v) || (is.character(v) && !nzchar(v[1]))) default else v
  }
  cfg <- list(
    cifti = get("cifti"),
    bold = get("bold"),
    mask = get("mask"),
    regressors = get("regressors"),
    method = get("method", "projection"),
    cutoff = as.numeric(get("cutoff", 4)),
    fd_cutoff = as.numeric(get("fd_cutoff", 0.4)),
    write_cleaned = isTRUE(as.logical(get("write_cleaned", FALSE))),
    drop_flagged = isTRUE(as.logical(get("drop_flagged", FALSE))),
    regressors_out = get("regressors_out", "all")
  )
  has_cifti <- !is.null(cfg$cifti)
  has_vol <- !is.null(cfg$bold) && !is.null(cfg$mask)
  has_part_vol <- !is.null(cfg$bold) || !is.null(cfg$mask)
  if (!xor(has_cifti, has_vol) || (has_cifti && has_part_vol)) {
    stop("Give exactly one of the cifti input or the bold + mask inputs.", call. = FALSE)
  }
  if (!(length(cfg$method) == 1 && cfg$method %in% METHODS)) {
    stop("method must be projection, DVARS or FD (got '", paste(cfg$method, collapse = ","), "').", call. = FALSE)
  }
  if (!(length(cfg$regressors_out) == 1 && cfg$regressors_out %in% c("all", "spikes"))) {
    stop("regressors_out must be all or spikes (got '", paste(cfg$regressors_out, collapse = ","), "').", call. = FALSE)
  }
  if (cfg$method == "FD" && is.null(cfg$regressors)) {
    stop("FD needs the regressors input (a TSV with the six motion columns ",
         "trans_x, trans_y, trans_z, rot_x, rot_y, rot_z).", call. = FALSE)
  }
  cfg
}

# Short name of a CIFTI intent code (NIfTI-2 intent codes for CIFTI-2).
CIFTI_KINDS <- c("3001" = "dconn", "3002" = "dtseries", "3003" = "pconn", "3004" = "ptseries",
                 "3006" = "dscalar", "3007" = "dlabel", "3008" = "pscalar")
cifti_kind <- function(intent) {
  kind <- CIFTI_KINDS[as.character(intent)]
  if (is.na(kind)) paste("intent", intent) else unname(kind)
}

# Resolution tag from the file itself (a xifti, or the info_cifti of a file): 32k mesh with subcortex
# is 91k grayordinates, 59k mesh with subcortex is 170k, 32k mesh without subcortex is 32k. Anything
# else gives the fallback (the input's tag).
resolution_tag <- function(x, fallback = NULL) {
  res <- unique(stats::na.omit(ciftiTools::infer_resolution(x)))
  res <- res[res > 0]
  sub <- !is.null(x$data$subcort) || "subcortical" %in% x$cifti$brainstructures
  if (length(res) == 1) {
    if (res == 32492 && sub) return("91k")
    if (res == 59292 && sub) return("170k")
    if (res == 32492 && !sub) return("32k")
  }
  fallback
}

wb_command <- function() ciftiTools::ciftiTools.getOption("wb_path")

run_wb <- function(args) {
  out <- suppressWarnings(system2(wb_command(), args, stdout = TRUE, stderr = TRUE))
  if (!is.null(attr(out, "status")) && attr(out, "status") != 0) {
    stop("Connectome Workbench failed: ", paste(out, collapse = "\n"), call. = FALSE)
  }
  invisible(out)
}

# Reads a dtseries as a T x V matrix in the file's own grayordinate order. Workbench converts it to a
# plain NIfTI (rows spread over the first three dimensions, zero padded); writing goes back the same
# way (write_cleaned), so the order never changes and no large intermediate copies are made.
read_dtseries_matrix <- function(path) {
  V <- RNifti::niftiHeader(path)$dim[7]
  fake <- tempfile(fileext = ".nii")
  on.exit(unlink(fake))
  run_wb(c("-cifti-convert", "-to-nifti", shQuote(path), shQuote(fake)))
  img <- RNifti::readNifti(fake, internal = TRUE)
  d <- dim(img)
  X <- matrix(0, d[4], V)
  for (t in seq_len(d[4])) X[t, ] <- as.vector(img[, , , t])[seq_len(V)]
  list(X = X, fake_dim = d[1:3])
}

# Returns X as a T x V matrix, plus what is needed to write results back (the cifti template, or the
# nifti and mask).
load_bold <- function(cfg) {
  if (!is.null(cfg$cifti)) {
    # brainlife names every neuro/cifti file cifti.nii; ciftiTools warns about the name, then uses the
    # intent code. Those two naming warnings are expected here and are muffled.
    info <- withCallingHandlers(ciftiTools::info_cifti(cfg$cifti), warning = function(w) {
      if (grepl("not named as a CIFTI|is not yet supported by ciftiTools", conditionMessage(w))) {
        invokeRestart("muffleWarning")
      }
    })
    intent <- info$cifti$intent
    if (!identical(as.integer(intent), 3002L)) {
      stop("The cifti input needs a timeseries (dtseries) file, but this is a ", cifti_kind(intent),
           " file. Please give the BOLD dtseries, not a map.", call. = FALSE)
    }
    m <- read_dtseries_matrix(cfg$cifti)
    X <- m$X
    if (nrow(X) < 2) {
      stop("The cifti input needs a timeseries, but this dtseries file has only ", nrow(X),
           " timepoint, so it is a map, not a timeseries.", call. = FALSE)
    }
    cifti <- list(path = cfg$cifti, fake_dim = m$fake_dim,
                  time_step = info$cifti$time_step, time_start = info$cifti$time_start)
    return(list(X = X, cifti = cifti, nifti = NULL, mask = NULL, n_time = nrow(X),
                resolution = resolution_tag(info)))
  }
  img <- RNifti::readNifti(cfg$bold)
  if (length(dim(img)) < 4 || dim(img)[4] < 2) {
    stop("The bold input needs a timeseries, but this NIfTI file has ",
         if (length(dim(img)) < 4) 1 else dim(img)[4],
         " volume, so it is a map, not a timeseries.", call. = FALSE)
  }
  mask <- RNifti::readNifti(cfg$mask)
  if (!identical(as.integer(dim(mask))[1:3], as.integer(dim(img))[1:3])) {
    stop("The mask and the bold volume have different dimensions.", call. = FALSE)
  }
  mask <- array(as.array(mask) != 0, dim(mask))
  n_time <- dim(img)[4]
  X <- matrix(0, nrow = n_time, ncol = sum(mask))
  for (t in seq_len(n_time)) X[t, ] <- img[, , , t][mask]
  list(X = X, cifti = NULL, nifti = img, mask = mask, n_time = n_time)
}

load_confounds <- function(path) {
  if (is.null(path)) return(NULL)
  read.delim(path, na.strings = "n/a", check.names = FALSE)
}

# The same table with every cell kept as the exact text in the file, for the pass-through copy.
load_confounds_raw <- function(path) {
  if (is.null(path)) return(NULL)
  read.delim(path, colClasses = "character", na.strings = character(), check.names = FALSE,
             quote = "", comment.char = "", strip.white = FALSE)
}

check_lengths <- function(n_time, confounds) {
  if (!is.null(confounds) && nrow(confounds) != n_time) {
    stop("The BOLD data has ", n_time, " timepoints but the regressors file has ", nrow(confounds),
         " rows. They must match.", call. = FALSE)
  }
  invisible(TRUE)
}
