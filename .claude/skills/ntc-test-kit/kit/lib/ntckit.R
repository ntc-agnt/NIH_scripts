# ntckit.R — NTC shared test helpers (R, layered on testthat).
#
# Usage in tests/testthat/helper-ntckit.R:
#     source(file.path(Sys.getenv("NTCKIT_DIR", "tests/_ntckit"), "lib", "ntckit.R"))
# Then inside test_that(): expect_near(), expect_formakeheatmap(), expect_golden_table().
#
# Rule: R/stats output is NEVER byte-compared. Use expect_near (tolerance) for
# numerics and expect_golden_table (tolerance-aware) for tables. VENDORED/EO-owned
# (scripts/sync-testkit.sh) — edit in ntc-ecosystem-context, not in the consuming repo.

NTCKIT_VERSION <- "0.1.0"

# numeric compare with tolerance (wraps testthat::expect_equal)
expect_near <- function(actual, expected, tol = 1e-6, info = NULL) {
  testthat::expect_equal(actual, expected, tolerance = tol, info = info)
}

# a data.frame has exactly these columns (order-insensitive by default)
expect_cols <- function(df, cols, ordered = FALSE) {
  if (ordered) testthat::expect_identical(colnames(df), cols)
  else testthat::expect_setequal(colnames(df), cols)
}

# formakeheatmap contract: ID, desc, chr, start, end, strand (+extras), start<=end, strand +/-
expect_formakeheatmap <- function(df) {
  need <- c("ID", "desc", "chr", "start", "end", "strand")
  testthat::expect_true(all(need %in% colnames(df)) || ncol(df) >= 6,
                        info = "formakeheatmap needs >=6 cols incl ID/chr/start/end/strand")
  s <- as.integer(df[[4]]); e <- as.integer(df[[5]])
  testthat::expect_true(all(s <= e, na.rm = TRUE), info = "formakeheatmap: start>end")
  testthat::expect_true(all(as.character(df[[6]]) %in% c("+", "-")), info = "formakeheatmap: strand not +/-")
}

# golden table compare with per-column tolerance for numerics (UPDATE_GOLDEN=1 rewrites).
expect_golden_table <- function(actual, golden_path, tol = 1e-6, sep = "\t") {
  if (identical(Sys.getenv("UPDATE_GOLDEN"), "1")) {
    dir.create(dirname(golden_path), showWarnings = FALSE, recursive = TRUE)
    utils::write.table(actual, golden_path, sep = sep, quote = FALSE, row.names = FALSE)
    message("NTCKIT: updated golden ", golden_path); return(invisible(TRUE))
  }
  testthat::expect_true(file.exists(golden_path),
    info = paste("no golden", golden_path, "- run with UPDATE_GOLDEN=1 to create"))
  gold <- utils::read.table(golden_path, sep = sep, header = TRUE, stringsAsFactors = FALSE)
  testthat::expect_equal(dim(actual), dim(gold), info = "golden table dim mismatch")
  for (j in seq_len(ncol(gold))) {
    if (is.numeric(gold[[j]])) expect_near(as.numeric(actual[[j]]), gold[[j]], tol = tol,
                                           info = paste("golden col", colnames(gold)[j]))
    else testthat::expect_identical(as.character(actual[[j]]), as.character(gold[[j]]),
                                    info = paste("golden col", colnames(gold)[j]))
  }
}
