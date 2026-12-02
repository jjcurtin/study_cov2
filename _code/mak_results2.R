# R script to analyze results of simulations

# EDIT THIS FOR QUESTION AND DATE
# options: selection, likelihood, omitted, reliability
question <- "selection"

date_run <- "2026-11-30"

# options: ag or disag (for likelihood and selection), otherwise full
specification <- "full"

# load packages
library(tidyverse)
source("https://github.com/jjcurtin/lab_support/blob/main/format_path.R?raw=true")

# set path to results
path_chtc <- format_path(str_c("cov2/chtc/", question, "_", date_run))

# set path to processed data
path_processed <- format_path("cov2")

# import combined results
data <- data.table::fread(here::here(path_chtc, "batch_results.csv"))

# calculate average type I error
data <- data |>
  mutate(
    type_i =
      case_when(
        x_effect == "zero" & p_value < .05 ~ 1,
        x_effect == "zero" & p_value >= .05 ~ 0,
        TRUE ~ NA
    ),
    type_ii =
      case_when(
        x_effect == "non_zero" & p_value >= .05 ~ 1,
        x_effect == "non_zero" & p_value < .05 ~ 0,
        TRUE ~ NA
      ),
    count = 1
  )

# create indicator for whether or not covariate was included

data <- data |>
  mutate(
    cov_incl = case_when(
      ndf == 2 ~ 1,
      ndf == 1 ~ 0
    ))

# specify grouping variables for each RQ

if (question == "selection"){
  if (specification == "disag"){
    grouping_vars <- c("dgp", "method")
  } else if (specification == "ag"){
    grouping_vars <- c("method")
  }
}

if (question == "likelihood"){
  if (specification == "disag"){
    grouping_vars <- c("condition", "dgp")
  } else if (specification == "ag"){
    grouping_vars <- c("condition")
  }
}

if (question == "omitted"){
  grouping_vars <- c("b_cx", "b_cy", "n_covs")
}

if (question == "reliability"){
  grouping_vars <- c("e_c")
}

# create density plots

figure_name <- paste0("plot_", question, ".png")

if (question == "likelihood"){
  density_plot <- data |>
    ggplot(aes(x = estimate, color = dgp)) +
    geom_density() +
    facet_wrap(condition ~ x_effect, ncol = 2)
} else {
  density_plot <- data |>
    ggplot(aes(x = estimate, color = dgp)) +
    geom_density() +
    facet_wrap(~ x_effect)
}

# compute average parameter estimates, type I & type II error rates, and % of times cov is included

file_name <- paste0("results_", question, "_", specification, ".csv")

results <- data |>
  group_by(across(c(all_of(grouping_vars), "x_effect"))) |>
  summarise(across(c("type_i", "type_ii", "estimate", "cov_incl"), ~mean(.x, na.rm = TRUE)),
            count = sum(count, na.rm = TRUE)) |>
  mutate(
    across(where(is.numeric) & !count, ~sprintf("%.3f", .x)),
    across(c("type_i", "type_ii"), ~ifelse(.x == "NaN", "--", .x))) |>
  arrange(x_effect, across(all_of(grouping_vars))) |>
  select(x_effect, everything())

# export density plot and summary

ggsave(
  filename = here::here(path_processed, figure_name),
  plot = density_plot,
  width = 12,
  height = 10,
  units = "in",
  dpi = 300
)

results |> write.csv(here::here(path_processed, file_name), row.names = FALSE)