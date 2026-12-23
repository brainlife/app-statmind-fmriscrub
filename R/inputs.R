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
    drop_flagged = isTRUE(as.logical(get("drop_flagged", FALSE)))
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

# Resolution tag from the file itself: 32k mesh with subcortex is 91k grayordinates, 59k mesh with
# subcortex is 170k, 32k mesh without subcortex is 32k. Anything else gives the fallback (the input's tag).
resolution_tag <- function(xii, fallback = NULL) {
  res <- unique(stats::na.omit(ciftiTools::infer_resolution(xii)))
  res <- res[res > 0]
  sub <- !is.null(xii$data$subcort)
  if (length(res) == 1) {
    if (res == 32492 && sub) return("91k")
    if (res == 59292 && sub) return("170k")
    if (res == 32492 && !sub) return("32k")
  }
  fallback
}

# Returns X as a T x V matrix, plus the xifti or nifti/mask needed to write results back.
load_bold <- function(cfg) {
  if (!is.null(cfg$cifti)) {
    info <- ciftiTools::info_cifti(cfg$cifti)
    intent <- info$cifti$intent
    if (!identical(as.integer(intent), 3002L)) {
      stop("The cifti input needs a timeseries (dtseries) file, but this is a ", cifti_kind(intent),
           " file. Please give the BOLD dtseries, not a map.", call. = FALSE)
    }
    xii <- ciftiTools::read_cifti(cfg$cifti, brainstructures = info$cifti$brainstructures)
    X <- t(as.matrix(xii))
    if (nrow(X) < 2) {
      stop("The cifti input needs a timeseries, but this dtseries file has only ", nrow(X),
           " timepoint, so it is a map, not a timeseries.", call. = FALSE)
    }
    return(list(X = X, xifti = xii, nifti = NULL, mask = NULL, n_time = nrow(X),
                resolution = resolution_tag(xii)))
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
  list(X = X, xifti = NULL, nifti = img, mask = mask, n_time = n_time)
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
