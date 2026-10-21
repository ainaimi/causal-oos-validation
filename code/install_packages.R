# install_packages.R
# Install required packages on cluster

# Set library path
userLib <- "~/R/R_LIBS_USER"
dir.create(path.expand(userLib), recursive = TRUE, showWarnings = FALSE)
.libPaths(userLib)

cat("Installing packages to:", userLib, "\n\n")

# Required packages
packages <- c(
  "tidyverse",
  "SuperLearner",
  "furrr",
  "future",
  "progressr",
  "ranger",
  "glmnet",
  "xgboost",
  "nnet"
)

# Install
for (pkg in packages) {
  cat("Installing", pkg, "...\n")
  install.packages(pkg, lib = userLib, repos = "https://cloud.r-project.org")
}

# Verify
cat("\n=== Installed packages ===\n")
for (pkg in packages) {
  if (require(pkg, character.only = TRUE, quietly = TRUE)) {
    cat(pkg, ": OK\n")
  } else {
    cat(pkg, ": FAILED\n")
  }
}
