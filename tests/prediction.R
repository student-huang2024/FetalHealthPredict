library(FetalHealthPredict)
x <- fetal_example()
expected <- rep(c("Normal", "Non-reassuring"), 3L)
stopifnot(identical(dim(x), c(6L, 21L)),
          identical(predict_fetal(x), expected),
          identical(predict_fetal(x[1, , drop = FALSE]), expected[1]),
          identical(predict_fetal(x[6:1, 21:1]), rev(expected)))

extra <- transform(x, fetal_health = 1, decel_weighted = -999, id = letters[1:6])
stopifnot(identical(predict_fetal(extra), expected))

csv <- x
names(csv)[1] <- "baseline value"
names(csv)[c(9, 11)] <- c("mean_value_of_short_term_variability",
                         "mean_value_of_long_term_variability")
names(csv)[10] <- "percentage_of_time_with_abnormal_long_term_variability"
names(csv) <- sub("^hist_", "histogram_", names(csv))
names(csv)[15:16] <- c("histogram_number_of_peaks", "histogram_number_of_zeroes")
stopifnot(identical(predict_fetal(csv), expected))
names(csv) <- make.names(names(csv))
stopifnot(identical(predict_fetal(csv), expected))

# Preserve the order and multiplicity of repeated rows, including singletons.
idx <- c(4, 3, 3, 6, 2, 1)
stopifnot(identical(predict_fetal(x[idx, ]), expected[idx]))
alternate <- x
names(alternate)[7] <- "prolonged_decelerations"
stopifnot(identical(predict_fetal(alternate), expected))

# Two near-boundary scores catch changes that leave easy cases unaffected.
spec <- readRDS(system.file("extdata", "deployment_spec.rds",
                           package = "FetalHealthPredict", mustWork = TRUE))
prepare <- getFromNamespace("prepare_features", "FetalHealthPredict")
score <- getFromNamespace("predict_scores", "FetalHealthPredict")
scores <- score(prepare(x, spec$features))
reference <- c(0.0020199625, 0.9671331048, 0.2259141505,
               0.2269350588, 0.0019265779, 0.9556869268)
stopifnot(length(scores) == nrow(x), max(abs(scores - reference)) < 1e-6,
          abs(spec$threshold - 0.22642460465431213) < 1e-12)

expect_error <- function(input, pattern) {
  msg <- tryCatch({predict_fetal(input); ""}, error = conditionMessage)
  stopifnot(grepl(pattern, msg, fixed = TRUE))
}
expect_error(as.matrix(x), "data.frame")
expect_error(x[0, ], "at least one")
expect_error(x[, -1], "baseline_value")
expect_error(transform(x, baseline.value = 1), "Duplicate")
expect_error(transform(x, accelerations = "0.01"), "numeric")
expect_error(transform(x, hist_min = NA_real_), "non-finite")
expect_error(transform(x, hist_max = Inf), "non-finite")
expect_error(transform(x, hist_variance = -1), "non-negative")
expect_error(transform(x, hist_tendency = 2), "hist_tendency")
expect_error(transform(x, abnormal_short_term_variability = 101), "percentages")
expect_error(transform(x, pct_abnormal_long_term_variability = -1), "non-negative")
expect_error(transform(x, hist_variance = NaN), "non-finite")
expect_error(transform(x, baseline_value = factor(baseline_value)), "numeric")
bad <- x
names(bad)[1] <- NA_character_
expect_error(bad, "Column names")
duplicate <- cbind(x, x[, 1, drop = FALSE])
names(duplicate)[ncol(duplicate)] <- names(x)[1]
expect_error(duplicate, "Duplicate")
