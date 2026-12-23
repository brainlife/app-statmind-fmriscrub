# Runs run.R as the App would: Rscript from a working directory holding config.json.
run_app <- function(write_cleaned = FALSE, method = "projection", fd_cutoff = 0.4) {
  n <- 60
  path <- fake_dtseries(n)
  xii <- ciftiTools::read_cifti(path)
  X <- as.matrix(xii) + 1000
  X[, c(20, 40)] <- X[, c(20, 40)] + 50  # two planted spikes
  ciftiTools::write_cifti(ciftiTools::newdata_xifti(xii, X), path, verbose = FALSE)
  wd <- tempfile("app"); dir.create(wd)
  jsonlite::write_json(
    list(cifti = path, regressors = fake_confounds(n), method = method, fd_cutoff = fd_cutoff,
         write_cleaned = write_cleaned,
         `_inputs` = list(list(id = "cifti", datatype_tags = list("91k")))),
    file.path(wd, "config.json"), auto_unbox = TRUE)
  run_r <- normalizePath("../../run.R")
  old <- setwd(wd); on.exit(setwd(old))
  out <- system2("Rscript", run_r, stdout = TRUE, stderr = TRUE)
  list(wd = wd, out = paste(out, collapse = "\n"))
}

test_that("run.R writes regressors, report and product.json (no cleaned output by default)", {
  r <- run_app()
  for (f in c("regressors/regressors.tsv", "regressors/regressors.json", "html/index.html",
              "html/measure.png", "product.json")) {
    expect_true(file.exists(file.path(r$wd, f)), info = paste(f, r$out))
  }
  expect_false(dir.exists(file.path(r$wd, "cifti_cleaned")))
  prod <- jsonlite::read_json(file.path(r$wd, "product.json"))
  expect_equal(unlist(prod$regressors$tags), c("statmind", "fmriscrub"))
})

test_that("write_cleaned adds a dtseries cifti_cleaned output tagged with the resolution", {
  r <- run_app(write_cleaned = TRUE)
  f <- file.path(r$wd, "cifti_cleaned", "cifti.nii")
  expect_true(file.exists(f), info = r$out)
  expect_equal(as.integer(ciftiTools::info_cifti(f)$cifti$intent), 3002L)
  prod <- jsonlite::read_json(file.path(r$wd, "product.json"))
  expect_equal(unlist(prod$cifti_cleaned$tags), c("dtseries", "scrubbed", "91k"))
})

test_that("more than half flagged gives a warning in product.json and the report", {
  r <- run_app(method = "FD", fd_cutoff = 0.0001)  # nearly every timepoint exceeds this FD
  prod <- jsonlite::read_json(file.path(r$wd, "product.json"))
  msgs <- vapply(prod$brainlife, function(m) m$msg, "")
  expect_true(any(grepl("more than half", msgs)), info = r$out)
  html <- paste(readLines(file.path(r$wd, "html", "index.html")), collapse = "\n")
  expect_true(grepl("more than half", html))
})
