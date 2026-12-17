
# FetalHealthPredict

Classify one or more cardiotocography (CTG) records in R. Each row of 21
numeric measurements produces one label, **Normal** or
**Non-reassuring**. The second label groups the original Suspect and
Pathological interpretations. This BIO215 course project is for
education only.

The [Fetal Health
Explorer](https://tang625.shinyapps.io/bio215-fetal-health/) offers a
web interface. Its Predict tab displays both a class and a score. Use
the same 21 input columns in R to obtain the class with
`predict_fetal()`.

## Installation

Use R 4.3 or later with **xgboost** 3.2.1.1 or later. We tested the
package on Windows with R 4.5.0 and xgboost 3.2.1.1. A compatible binary
of xgboost simplifies installation.

``` r
install.packages("remotes")
remotes::install_github("student-huang2024/FetalHealthPredict")
```

## Try six example records

``` r
library(FetalHealthPredict)
x <- fetal_example()
predict_fetal(x[1, , drop = FALSE])
```

    ## [1] "Normal"

``` r
labels <- predict_fetal(x)
data.frame(record = seq_len(nrow(x)), prediction = labels)
```

    ##   record     prediction
    ## 1      1         Normal
    ## 2      2 Non-reassuring
    ## 3      3         Normal
    ## 4      4 Non-reassuring
    ## 5      5         Normal
    ## 6      6 Non-reassuring

``` r
stopifnot(identical(labels, rep(c("Normal", "Non-reassuring"), 3)))
```

The [example CSV](inst/extdata/example.csv) includes two records close
to the decision boundary. Rows 3 and 4 fall just below and just above
it, respectively. They are useful for checking a second implementation.

## Predict from a CSV file

Use one row per trace. Keep the units in the [input
dictionary](inst/extdata/input_dictionary.csv). The function accepts the
example column names or the original Kaggle headers, in any order. It
ignores extra columns such as `fetal_health` and recomputes the derived
features. Missing or duplicate inputs, nonnumeric measurements and
non-finite values produce errors. See `?predict_fetal` for all input
constraints.

``` r
path <- system.file("extdata", "example.csv", package = "FetalHealthPredict")
records <- read.csv(path, check.names = FALSE)
records$prediction <- predict_fetal(records)
records[, c("baseline_value", "hist_mean", "prediction")]
```

    ##   baseline_value hist_mean     prediction
    ## 1            133       135         Normal
    ## 2            139       152 Non-reassuring
    ## 3            143       144         Normal
    ## 4            135       140 Non-reassuring
    ## 5            131       137         Normal
    ## 6            159       163 Non-reassuring

Replace `path` with the path to your own CSV. To save the result, run
`write.csv(records, "predictions.csv", row.names = FALSE)`.

### Common input errors

| Message | What to check |
|:---|:---|
| Missing input columns | Compare the header with `names(fetal_example())`. Supply all 21 measurements. |
| Duplicate input columns | Keep one column per measurement. For instance, `baseline value` and `baseline_value` refer to the same input. |
| Must be a numeric column | Check for text, units or misplaced decimal separators with `str(records)`. |
| Missing or non-finite value | Inspect the reported row and column in the source file. Confirm the measurement before retrying. |

Keep `check.names = FALSE` so R preserves duplicate headers for
validation. The package returns one label per row, including repeated
records, in the original order.

## Data and model

The [Kaggle Fetal Health Classification
dataset](https://www.kaggle.com/datasets/andrewmvd/fetal-health-classification)
comes from the [UCI Cardiotocography
collection](https://archive.ics.uci.edu/dataset/193/cardiotocography).
Removing 13 duplicate rows left 2,113 records. The team used a
stratified split with 1,691 training records and 422 held-out records.

The package computes ten additional predictors and places all 31 in the
order stored with the model. The fitted XGBoost classifier uses 177
boosting rounds. It assigns **Non-reassuring** when the score reaches
the stored threshold (approximately 0.2264). The fitted trees are stored
in native UBJSON format. Prediction runs locally and requires no
retraining.

## Performance on 422 test records

On the held-out test set, the deployed XGBoost classifier achieved an
AUROC of **0.989** (95% CI 0.981–0.997), an AUPRC of **0.969**, and a
Brier score of **0.031**. At the deployment threshold, the classifier
flagged 89 of 93 non-reassuring traces and 19 of 329 normal traces.

| Observed label | Predicted Normal | Predicted Non-reassuring |
|:---------------|-----------------:|-------------------------:|
| Normal         |              310 |                       19 |
| Non-reassuring |                4 |                       89 |

| Threshold         | Accuracy | Sensitivity | Specificity | Precision |    F1 |
|:------------------|---------:|------------:|------------:|----------:|------:|
| 0.2264 (deployed) |    94.5% |       95.7% |       94.2% |     82.4% | 0.886 |
| 0.5               |    96.2% |       86.0% |       99.1% |     96.4% | 0.909 |

Lowering the threshold from 0.5 to 0.2264 caught **9 more positive
traces** and flagged **16 more normal traces**. The bars show counts
within each observed group.

<img src="man/figures/threshold-comparison-1.png" alt="Missed positives decrease from 13 to 4 while false positives increase from 3 to 19."  />

### Interpreting the results

The deployed threshold (0.2264) was selected to maximize the Youden
index (sensitivity + specificity - 1) on the 422 held-out test records.
Because this operating point was chosen on the evaluation set rather
than prespecified, threshold-dependent metrics (sensitivity,
specificity, and F1) at 0.2264 may be optimistic and should be evaluated
with a fixed threshold on independent data.

The dataset lacks patient identifiers, so multiple traces from the same
patient could appear in both partitions and inflate performance. The
labels represent expert CTG interpretations rather than clinical
outcomes; the model has no external clinical validation and must not be
used for diagnosis.

## Reproducibility

Starting with the 21 original columns, we reproduced all 31 predictors
for each of the 422 records. The package matched all 422 saved model
decisions. Of those decisions, 399 agreed with the observed labels. The
[regression tests](tests/prediction.R) check the example scores, row and
column order, accepted column names and error handling.

## Credits

The BIO215 team’s machine learning modeler supplied the trained
classifier, feature definitions and evaluation results. Yiming Huang
developed the R package. The package code uses the MIT license. See
[LICENSE](LICENSE).
