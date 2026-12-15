# The model handoff uses shorter names than the public CSV.
normalize_inputs <- function(newdata, required) {
  if (!is.data.frame(newdata) || nrow(newdata) == 0L) {
    stop("Supply a data.frame containing at least one record.", call. = FALSE)
  }
  x <- as.data.frame(newdata)
  nm <- names(x)
  if (anyNA(nm)) {
    stop("Column names cannot be NA.", call. = FALSE)
  }
  nm[nm %in% c("baseline value", "baseline.value")] <- "baseline_value"
  nm[nm == "prolonged_decelerations"] <- "prolongued_decelerations"
  nm <- sub("^mean_value_of_((short|long)_term_variability)$", "mean_\\1", nm)
  nm[nm == "percentage_of_time_with_abnormal_long_term_variability"] <-
    "pct_abnormal_long_term_variability"
  nm <- sub("^histogram_(number_of_)?", "hist_", nm)
  dup <- intersect(nm[duplicated(nm)], required)
  if (length(dup)) {
    stop("Duplicate input columns: ", paste(dup, collapse = ", "), call. = FALSE)
  }
  missing <- setdiff(required, nm)
  if (length(missing)) {
    stop("Missing input columns: ", paste(missing, collapse = ", "), call. = FALSE)
  }
  names(x) <- nm
  x <- x[, required, drop = FALSE]
  for (key in required) {
    v <- x[[key]]
    if (!is.numeric(v) || !is.null(dim(v))) {
      stop(key, " must be a numeric column.", call. = FALSE)
    }
    bad <- which(!is.finite(v))
    if (length(bad)) {
      stop(key, " has a missing or non-finite value in row ", bad[1], ".", call. = FALSE)
    }
    if (key != "hist_tendency" && any(v < 0)) {
      stop(key, " must be non-negative.", call. = FALSE)
    }
    x[[key]] <- as.double(v)
  }
  if (any(x$abnormal_short_term_variability > 100 |
          x$pct_abnormal_long_term_variability > 100)) {
    stop("Variability percentages must be between 0 and 100.", call. = FALSE)
  }
  if (!all(x$hist_tendency %in% -1:1)) {
    stop("hist_tendency must be -1, 0 or 1.", call. = FALSE)
  }
  x
}

prepare_features <- function(newdata, features) {
  x <- normalize_inputs(newdata, features[1:21])
  x$decel_total <- x$light_decelerations + x$severe_decelerations +
    x$prolongued_decelerations
  x$decel_weighted <- x$light_decelerations + 2 * x$severe_decelerations +
    3 * x$prolongued_decelerations
  x$hist_skew <- (x$hist_mean - x$hist_median) / (sqrt(x$hist_variance) + 1)
  x$hist_peak_density <- x$hist_peaks / (x$hist_width + 1)
  x$hist_zero_frac <- x$hist_zeroes / (x$hist_width + 1)
  x$variability_idx <- x$abnormal_short_term_variability * x$mean_short_term_variability
  x$long_term_burden <- x$pct_abnormal_long_term_variability * x$mean_long_term_variability
  x$baseline_flag <- as.integer(x$baseline_value < 110 | x$baseline_value > 160)
  x$no_accel <- as.integer(x$accelerations == 0)
  x$accel_movement <- x$accelerations + x$fetal_movement
  X <- as.matrix(x[, features, drop = FALSE])
  if (any(!is.finite(X)) || any(abs(X) > 3.4028234e38)) {
    stop("Some predictors exceed the model's numeric range.", call. = FALSE)
  }
  X
}
