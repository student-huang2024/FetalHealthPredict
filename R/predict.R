asset <- function(name) {
  system.file("extdata", name, package = "FetalHealthPredict", mustWork = TRUE)
}

#' Example cardiotocography records
#'
#' Read six records selected from the held-out fetal health dataset. The
#' selection includes records on either side of the decision threshold.
#' These examples demonstrate the interface and are unsuitable for estimating
#' performance.
#'
#' @return A data frame with six rows and 21 numeric predictor columns, in the
#'   format expected by [predict_fetal()]. The source CSV is in
#'   `system.file("extdata", "example.csv", package = "FetalHealthPredict")`.
#' @source [Fetal Health Classification on Kaggle](https://www.kaggle.com/datasets/andrewmvd/fetal-health-classification).
#' @examples
#' x <- fetal_example()
#' dim(x)
#' predict_fetal(x)
#' @export
fetal_example <- function() {
  utils::read.csv(asset("example.csv"))
}

#' Classify one or more fetal cardiotocography records
#'
#' Reproduce the BIO215 team's binary classification of cardiotocography
#' traces. For coursework only. The labels describe trace interpretations
#' and do not establish a diagnosis.
#'
#' @param newdata A nonempty data frame with one row per trace. Supply the
#'   21 finite numeric columns listed below, in any order. Extra columns,
#'   including labels and previously derived features, are ignored.
#'   Missing, duplicated or nonnumeric predictors cause an error. Read
#'   CSV files with `check.names = FALSE` to preserve duplicate headings
#'   so that the function can detect them.
#' @details
#' Use [fetal_example()] as an input template. The required columns are
#'
#' * `baseline_value` (beats per minute).
#' * `accelerations`, `fetal_movement`, `uterine_contractions`,
#'   `light_decelerations`, `severe_decelerations`, and
#'   `prolongued_decelerations` (events per second).
#' * `abnormal_short_term_variability` and
#'   `pct_abnormal_long_term_variability` (percentages from 0 to 100).
#' * `mean_short_term_variability` and `mean_long_term_variability`
#'   (mean variability in the original dataset units).
#' * `hist_width`, `hist_min`, `hist_max`, `hist_peaks`, `hist_zeroes`,
#'   `hist_mode`, `hist_mean`, `hist_median`, `hist_variance`, and
#'   `hist_tendency` (histogram descriptors).
#'
#' All values must be non-negative except `hist_tendency` (-1, 0 or 1).
#' Original Kaggle column names are also accepted. For example, the function
#' maps `baseline value` to `baseline_value` and `histogram_number_of_peaks`
#' to `hist_peaks`. Supply only one name for each measurement. The spelling
#' `prolonged_decelerations` is accepted alongside the dataset spelling
#' `prolongued_decelerations` as an alternative name. Ten additional predictors
#' are computed internally. A score at or above the stored threshold
#' (approximately 0.2264) gives the positive class.
#'
#' @return A character vector in input row order, with one label per row.
#'   `"Normal"` is the negative class. `"Non-reassuring"` combines the
#'   original Suspect and Pathological classes.
#' @examples
#' x <- fetal_example()
#' predict_fetal(x[1, , drop = FALSE])
#' data.frame(record = seq_len(nrow(x)), prediction = predict_fetal(x))
#' path <- system.file("extdata", "example.csv", package = "FetalHealthPredict")
#' input <- read.csv(path, check.names = FALSE)
#' input$prediction <- predict_fetal(input)
#' input[, c("baseline_value", "prediction")]
#' @export
predict_fetal <- function(newdata) {
  spec <- readRDS(asset("deployment_spec.rds"))
  X <- prepare_features(newdata, spec$features)
  scores <- predict_scores(X)
  ifelse(scores >= spec$threshold, "Non-reassuring", "Normal")
}

predict_scores <- function(X) {
  path <- asset("fetal.ubj")
  model <- xgboost::xgb.load.raw(readBin(path, "raw", n = file.size(path)))
  dm <- xgboost::xgb.DMatrix(X, nthread = 1L)
  as.numeric(stats::predict(model, dm))
}
