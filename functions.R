# author: Matthew DeHass
# date created: 7/21/2026
# name: functions.R

# Desc --------------------------------------------------------------------

# This R file contains a selection of functions used in this repository.
# By the end of the project, all the functions should be moved here.
# Each code section in this file corresponds to the file the functions
# were originally designed for. This does not mean they are only used
# there!

library(MASS)
library(conflicted)
library(factoextra)
# library(dplyr)
library(ggrepel)
library(tidyverse)
library(cluster)
library(dendextend)
library(combinat)
library(multcomp)
library(ggtext)
library(printr)
library(magrittr)
library(data.table)
library(collapse)
library(logger)
library(progress)
library(RColorBrewer)
library(rlang)

conflict_prefer("select", "dplyr", "MASS")
conflicts_prefer(
  dplyr::filter,
  combinat::combn
)


# data-processing.Rmd -----------------------------------------------------


# Utilities

# z-score standardization
scale_df <- function(df) {
  require(magrittr)

  if (!is.data.frame(df)) stop(glue::glue("Need a data frame, got a {class(df)}"))
  non_numeric <- df %>% dplyr::select(!where(is.numeric))
  numeric <- df %>% dplyr::select(where(is.numeric))

  numeric %<>% scale() %>% as.data.frame()

  recombined <- bind_cols(non_numeric, numeric)

  # Return to the original order
  recombined[, colnames(df)]
}

# modes: "title", "book", "section"
get_title_segment <- function(string, mode = "book") {
  split_str <- unlist(strsplit(string, "_"))

  # We use gsub to ensure there are no spaces, might be unnecessary
  gsub(" ", "", paste(
    split_str[1],
    if (mode != "title") paste("_", split_str[2]),
    if (mode == "section") paste("_", split_str[3])
  ))
}

# very inefficient vectorized wrapper around the above function
vectorized_title_segment <- function(character, mode = "book") {
  map_chr(character, ~ get_title_segment(.x))
}

# For converting to readable names in graph labels.
lookup_table <- setNames(
  c("BAlex. 1-21", "BAlex. 22-78", "BAfr.", "De Amicitia", "BC 1", "BC 2", "BC 3", "BG 1", "BG 2", "BG 3", "BG 4", "BG 5", "BG 6", "BG 7", "BG 8", "Philippics 1", "Philippics 2", "Philippics 3", "Philippics 4", "Philippics 5", "Philippics 6", "Philippics 7", "Philippics 8", "Philippics 9", "Philippics 10", "Philippics 11", "Philippics 12", "Philippics 13", "Philippics 14", "De Senectute", "BHisp.", "pro Rege Deiotaro", "Brutus", "Catilinae Coniuratio", "Bellum Iugurthinum", "pro Ligario", "pro Marcello"),
  c("alexandrine_1", "alexandrine_2", "african_1", "amicitia_1", "civil_1", "civil_2", "civil_3", "gallic_1", "gallic_2", "gallic_3", "gallic_4", "gallic_5", "gallic_6", "gallic_7", "gallic_8", "philippics_1", "philippics_2", "philippics_3", "philippics_4", "philippics_5", "philippics_6", "philippics_7", "philippics_8", "philippics_9", "philippics_10", "philippics_11", "philippics_12", "philippics_13", "philippics_14", "senectute_1", "spanish_1", "deiotaro_1", "brutus_1", "catilinae_sallusti", "iugurthine_1", "ligario_1", "marcello_1")
)

corpus_title <- setNames(
  c(rep("Corpus Caesarianum", 15), rep("Cicero", 20), rep("Sallust", 2)),
  c("BAlex. 1-21", "BAlex. 22-78", "BHisp.", "BAfr.", "BC 1", "BC 2", "BC 3", "BG 1", "BG 2", "BG 3", "BG 4", "BG 5", "BG 6", "BG 7", "BG 8", "De Amicitia", "Philippics 1", "Philippics 2", "Philippics 3", "Philippics 4", "Philippics 5", "Philippics 6", "Philippics 7", "Philippics 8", "Philippics 9", "Philippics 10", "Philippics 11", "Philippics 12", "Philippics 13", "Philippics 14", "De Senectute", "pro Rege Deiotaro", "Brutus", "pro Ligario", "pro Marcello", "Catilinae Coniuratio", "Bellum Iugurthinum")
)

# add a version of `attributes<-` which returns the object too
caesar_works_v <- c("gallic_1", "gallic_2", "gallic_3", "gallic_4", "gallic_5", "gallic_6", "gallic_7", "gallic_8", "civil_1", "civil_2", "civil_3", "alexandrine_1", "alexandrine_2", "african_1", "spanish_1")

cicero_works <- "(philippics|senectute|amicitia|brutus|deiotaro|ligario|marcello)"
sallust_works <- "(catilinae_sallusti|iugurthine)"

cicero_all <- c(
  "amicitia_1",
  "brutus_1",
  "deiotaro_1",
  "ligario_1",
  "marcello_1",
  "philippics_1",
  "philippics_2",
  "philippics_3",
  "philippics_4",
  "philippics_5",
  "philippics_6",
  "philippics_7",
  "philippics_8",
  "philippics_9",
  "philippics_10",
  "philippics_11",
  "philippics_12",
  "philippics_13",
  "philippics_14",
  "senectute_1"
)

caesar_all <- c(
  "african_1",
  "alexandrine_1",
  "alexandrine_2",
  "civil_1",
  "civil_2",
  "civil_3",
  "gallic_1",
  "gallic_2",
  "gallic_3",
  "gallic_4",
  "gallic_5",
  "gallic_6",
  "gallic_7",
  "gallic_8",
  "spanish_1"
)

sallust_all <- c(
  "catilinae_sallusti",
  "iugurthine_1"
)

# lookup table for name of "author"
author_name_lookup <- c(
  setNames(rep("cicero", length(cicero_all)), cicero_all),
  setNames(rep("sallust", length(sallust_all)), sallust_all),
  setNames(rep("caesar", length(caesar_all)), caesar_all)
)

# lookup table for the classifier in data-processing.Rmd
# don't include supplementary corpus
classifier_name_lookup <- c(
  # setNames(rep("cicero", length(cicero_all)), cicero_all),
  # setNames(rep("sallust", length(sallust_all)), sallust_all),
  setNames(
    rep("caesar", 6),
    c(
      "civil_3", "gallic_1", "gallic_2",
      "gallic_3", "gallic_4", "gallic_8"
    )
  ),
  setNames(rep("contributor", 5), c(
    "civil_1", "civil_2", "gallic_5", "gallic_6",
    "gallic_7"
  ))
)


# reorder works so ones by the same author go together.
reorder_works <- function(source_data) {
  cicero_reordered <- filter(source_data, str_starts(title, cicero_works))
  # move Cicero to the end, to keep authors separated
  bind_rows(
    cicero_reordered[str_order(cicero_reordered$title, numeric = TRUE), ],
    filter(
      source_data,
      !str_starts(title, cicero_works) & !str_starts(title, sallust_works)
    ),
    filter(source_data, str_starts(title, sallust_works)),
  )
}

# Replace ambiguous names
replace_ambiguous <- function(data, use_parent) {
  # Replace ambiguous names (i.e. Imp can be Imperfective or Imperative)
  replace_value <- function(column, to_replace, replace_string) {
    # Rename "Imp" to "Imperative" in mood category
    levels(data[[column]]) <- c(levels(data[[column]]), replace_string)
    sequence <- which(data[[column]] == to_replace)
    data[[column]][sequence] <- replace_string
    remove(sequence)

    data[[column]][data[[column]] == to_replace] <- replace_string
    if (is.factor(data[[column]])) data[[column]] <- droplevels(data[[column]]) # Remove the old "Imp", if a factor
    return(data)
  }

  data <- replace_value("Mood", "Imp", "Imperative")
  data <- replace_value("Mood", "Ind", "Indicative")
  if (use_parent) {
    data <- replace_value("parent_Mood", "parent_Ind", "parent_Indicative")
    data <- replace_value("parent_Mood", "parent_Imp", "parent_Imperative")
  }

  data
}


# Cleans data from ./postagged folder by altering and renaming variables
# in a way convenient for the analysis in data-processing.Rmd.
# Does not modify in place, so the result must be assigned to the data frame
# passed in.
# If not used in data-processing.Rmd, the default value for the second argument
# CANNOT be used, unless the use_parent parameter is defined in the YAML header.
prepare_data <- function(data, use_parent = params$use_parent) {
  data %<>%
    mutate(Person = as.factor(Person))

  # The Bellum Alexandrinum may represent two clear stages of composition,
  # and we might want to respond to Gaertner's argument that the completion
  # of Alex. and the BC. were one project. I'll do this by making sections
  # 1-21 "book" 1 and the rest "book" 2

  # Don't forget the sections are zero-indexed, so 0-20 is the supposedly
  # Caesarian section, not 1-21.
  # since I'm using a data table, subset without the comma, unlike base R
  data$book[data$path == "alexandrine" & data$section > 20] <- 2


  # We also want to reduce the effect of noisy data on the final results.
  # For the moment, this is only a testing ground based on manual review.
  # I'm still gathering accuracy data, and will take a data-based approach
  # in the next round.
  #
  # The data needs to be split up by section first, then put back into
  # books. The way I recommend doing this is appending both the book and
  # section number to the title to get this result: "*title*\_*x_x(x)*".
  # Then, we use the same code blocks below as in the Letters to Atticus,
  # feeding this new title instead of the base one.

  data %<>%
    rowwise() %>%
    mutate(title = gsub(" ", "", paste(title, "_", book, "_", section))) %>%
    ungroup()

  data %<>% replace_ambiguous(use_parent)

  # Remove all words which have "X" as their part of speech
  data %<>% filter_out(tag %in% c("X", "PUNCT"))

  data
}

## Gorman Variables -------

# Filters to rows which have ZERO NA values in them
no_na <- function(tib, vec) {
  if (NA %in% vec) {
    return(tib)
  }
  tib <- filter(tib, .data[[vec[1]]] != FALSE)
  vec <- vec[2:length(vec)]
  return(no_na(tib, vec))
}

# Given a matrix which includes a set of column names in the source_data, return the number of rows that have valid data in all columns
variable_count <- function(matrix, source_data) {
  subset_of_data <- source_data %>%
    tidytable::select(all_of(matrix)) %>%
    no_na(colnames(.))

  return(nrow(subset_of_data))
}

# combinations_n <- 2

# Get rid of values that don't appear in more than 10% of the corpus
cull <- function(combinations) {
  print(paste("Length before culling: ", as.character(length(combinations$a))))

  # Get rid of features which occur in not more than 10% of the corpus
  filtered <- combinations |> filter(num > (nrow(data) / 10))

  print(paste("Length after culling: ", as.character(length(filtered$a))))
  return(filtered)
}

# This function returns a list of all combinations of a variable which occur
variable_combinations <- function(combinations_n, source_data) {
  cols <- if (params$use_parent) colnames(source_data |> tidytable::select(tag:parent_Deprel & !parent_form & !parent_lemma)) else colnames(source_data |> tidytable::select(tag:Gender))

  select_combinations <- combn(cols, combinations_n)

  # length(select_combinations)

  # Get a table showing the number of times all the features in a combination are attested
  combination_freqs <- apply(
    X = select_combinations,
    MARGIN = 2,
    FUN = variable_count,
    source_data = source_data %>%
      select(-title, -author, -book, -section)
  )

  tib_select_combinations <- as_tibble(select_combinations)

  # Get the length of the column
  col_len <- nrow(tib_select_combinations)

  # Add a new row with the frequency each one occurs
  tib_select_combinations[(col_len + 1), ] <- as.list(as.character(combination_freqs))

  # Time to take out the trash!
  remove(col_len)

  # transpose
  # browser()

  tib_select_combinations <-
    tib_select_combinations |>
    # The number of columns depends on the $ of combinations, hence the code in the following line
    mutate(type = c(letters[1:combinations_n], "num")) |>
    # Don't select 'num'
    pivot_longer(!type) |>
    pivot_wider(names_from = type, values_from = value) |>
    dplyr::select(!name) |>
    mutate(across(num, as.integer))

  # browser()

  arrange(tib_select_combinations, num)

  tib_select_combinations <- tib_select_combinations |>
    filter(num > 0)

  return(tib_select_combinations |> dplyr::select(-num))
}


#' Title
#'
#' This function should not be used outside of its intended space.
#' It is simply a wrapper to make re-running this code easy.
#' A side effect of the function is saving the results to disk
#' in file given in the to_disk variable.
#'
#' @param data
#' @param use_parent
#'
#' @returns
#' @export
#'
#' @examples
gorman_combinations <- function(data, to_disk, use_parent = params$use_parent) {
  # Weighing by author equally now
  data <- data |>
    mutate(author = author_name_lookup[title]) |>
    dplyr::slice_sample(n = 20000, by = author)

  # Let's get every combination of variables.

  cols <- if (use_parent) colnames(data |> tidytable::select(tag:parent_Deprel & !parent_form & !parent_lemma)) else colnames(data |> tidytable::select(tag:Gender))

  combinations <- bind_rows(
    tibble(a = cols), # Do it this way because we want to keep all of the single variables
    variable_combinations(2, data),
    variable_combinations(3, data),
    variable_combinations(4, data),
    variable_combinations(5, data)
  )

  frequencies <- run_combos(data, "sample", combinations)
  frequencies <- subset(frequencies, n >= 25)

  frequencies_t <- transpose_all_vars(frequencies)

  type_value_pairs <- combinations_from_existing(frequencies_t)

  save(type_value_pairs, file = to_disk)

  type_value_pairs
}

# Requires a row from a tibble that only includes valid column names and no numerics / other data types
# Discards any data points that occur less than 30 times
# USE THIS TO COUNT A VARIABLE OR SET OF VARIABLES!!!!
get_var_combos <- function(var_combn, source_data) {
  # browser()

  # This is used to select the desired columns
  selection_char <- as.character(var_combn)
  selection_char <- selection_char[!is.na(selection_char)]

  var_combos <- source_data[selection_char]
  # browser()
  # Added this line to avoid the expensive na.omit() operation
  var_combos <- var_combos[complete.cases(var_combos), ]

  var_combos <- collapse::fcount(var_combos, drop = TRUE) #|> na.omit()
  # Added next line to avoid expensive string comparisons

  if (nrow(var_combos) > 0) {
    # final.table <- table(var_combos) #|> as_tibble()

    # browser()

    return(var_combos) #|> filter(n > 30)) #initially not 30, but nrow(source_data / 5)
  } else {
    return(NULL)
  }
}

# This function takes a set of variable combinations (one_combinations,
# two_combinations, etc.) and applies the get_var_combos function to all
# of them, creating a data frame out of it. Any in the lower quartile are
# culled.

count_var_combos <- function(var_combn, source_data) {
  list_combn <- apply(var_combn, MARGIN = 1, get_var_combos, source_data = source_data) |> bind_rows()

  # unlist()

  # browser()
  # list_combn <- list_combn

  # browser()
  # Initially removed low-frequency items, but that resulted in NA values in the final data.
  # I've decided, though, that the reduction in quality is worth the increase in performance and lower memory usage. I remove anything below the lower quartile
  lower_quartile <- quantile(list_combn$N)[["25%"]]
  .GlobalEnv$lower_quartiles <- c(.GlobalEnv$lower_quartiles, lower_quartile)
  return(list_combn[list_combn$N > lower_quartile, ]) # subset(list_combn, list_combn > nrow(source_data) / 10)) # |> as_tibble() |> filter(V1 > 30))
}

# Some helper functions for the upcoming run_combos and get_vars function
# which creates the final data frame are in the cell below. They're a
# refactoring of the above cell, which should get replaced soon.

convert_row_to_character <- function(row_of_factors) {
  row_of_factors |> mutate(across(where(is.factor), as.character))
}

has_all_feature_types <- function(row_from_source_data, character_vector_of_feature_values) {
  # Unnecessary when using apply() around this function
  # row_from_source_data %<>% mutate(across(everything(), as.character))

  # if (!is.character(row_from_source_data)) {
  #   row_from_source_data %<>% mutate(across(where(is.factor), as.character))
  # }

  # Only return true for this row if ALL characters in the vector on the left are in the row on the right
  # Note on optimization: %chin% is supposedly faster than %in%
  all(character_vector_of_feature_values %in% row_from_source_data)
}

get_number_rows_with_feature_types <- function(combination, source_data) {
  fn_name <- "get_number_rows..."

  source_data <- source_data[, colnames(source_data) %notin% c("title", "author", "path", "book", "section")]

  combination <- combination[complete.cases(combination)]
  
  indices <- which(source_data %in% combination)

  rows <- index_to_row(indices, source_data)

  # Keep only rows where the number of cases is equal to the number of features
  #  in the combination

  unq_rows <- unique(rows)
  receiver <- rep(0, length(unq_rows))
  for (i in seq_along(unq_rows)) {
    if (sum(rows == unq_rows[i]) > length(combination)) {
      rlang::abort(
        "Error: one of the features in ({paste0(combination, collapse=',')}) was flagged more than once in row {.x}"
      )
    }
    if (sum(rows == unq_rows[i]) == length(combination)) receiver[i] <- 1
  }

  # log_debug("{fn_name}: The feature values '{paste0(combination, collapse = ',')}' occurred {sum(receiver)} times in the dataset.")

  sum(receiver)
}

# Okay, now we create functions used down below for transposing the data
# (ensuring rows are observations and columns are variables) and selecting
# the top *n* variables by relative frequency.

# all_vars <- all_vars |> mutate(title = unlist(title)

# First, like Gorman, remove ones appearing in less than 20% of the corpus. For section-by-section, that's 134 / 5 = 27

# Recommended operation on the output of get_vars()
transpose_all_vars <- function(all_vars) {
  all_vars <- all_vars |> mutate(title = unlist(title))

  all_vars <- pivot_wider(
    all_vars,
    values_fn = sum,
    names_from = pasted,
    values_from = n,
    values_fill = 0
  )

  return(all_vars |> as_tibble())
}

#' Reduces output of transpose_all_vars to top n variables; maximum value for n is 18,000
#'
#' @param all_vars Result of `get_vars_*()` function.
#' @param n Number of variables to cull to; defaults to max
#' @param criterion "sum" culls to top n variables by raw frequency, "sd" culls to top n variables by standard deviation
select_top_variables <- function(all_vars, n = length(unique(all_vars$pasted)), criterion = c("sum", "sd")) {
  # For logging
  fn_name <- get_logger_meta_variables(log_level = INFO)$fn

  # An optimization step to reduce the size of the data we're dealing with
  number_of_variables <- length(unique(all_vars$pasted))
  number_of_rows <- nrow(all_vars)
  min_val <- sort(all_vars$n, decreasing = TRUE)[1:(n * (number_of_rows / number_of_variables))] |>
    min()

  log_info("{fn_name}: Number of variables is {number_of_variables}, minimum value in sections 1:{(n * (number_of_rows / number_of_variables))} is {min_val}.")

  original_length <- nrow(all_vars)
  all_vars_reduced <- all_vars %>% filter(n > min_val)
  stopifnot("Selected value of n is too high" = nrow(all_vars_reduced) > 0)
  log_info("{fn_name}: Data frame reduced from {original_length} rows to {nrow(all_vars_reduced)}.")

  # Get a list of the distinct variables
  variables <- unique(all_vars_reduced$pasted)
  log_info("{fn_name}: Number of variables to compare is {format(length(variables), big.mark = ',')}")

  # Choose the right criterion function for the combined_vars variable below
  tryCatch(
    criterion_fun <- mget(criterion, inherits = TRUE)[[1]],
    error = function(cnd) abort("Criterion is not 'sum', 'sd', or the name of another function returning a single value and accepting a numeric vector")
  )

  # NOTE: COMMENTING THIS OUT FOR NOW, TO SEE HOW THE HEURISTIC PERFORMS
  # For each distinct variable, sum up its values across all works, then store in a list

  combined_vars <- lapply(variables, FUN = function(var) criterion_fun(all_vars_reduced$n[all_vars_reduced$pasted == var]))
  combined_vars %<>% unlist

  # Add the names to the list
  names(combined_vars) <- variables

  sorted <- sort(combined_vars, decreasing = TRUE)[1:n]
  to_filter_by <- names(sorted)

  all_vars |> filter(pasted %in% to_filter_by)
}

# Now, lets create a function that gets one long tibble with every single
# variable in it.

# character select : A character value which is the section/book we're using in this function
# NOTE: THIS FUNCTION IS NOT TO BE USED OUTSIDE OF get_vars_gorman()
#  IT ASSUMES combinations HAS ALREADY BEEN TRANSPOSED AND TURNED INTO A MATRIX
#  IT ALSO ASSUMES SOURCE_DATA IS A MATRIX
count_combinations_per_section <- function(combinations, source_data, title_str) {
  # browser()
  t1 <- proc.time()
  norm_val <- 1000 / nrow(source_data)
  counts <- apply(combinations, MARGIN = 2, FUN = get_number_rows_with_feature_types, source_data = source_data)
  counts <- counts * norm_val
  return_value <- bind_cols(t(combinations), tibble(n = counts))
  return_value$title <- title_str
  # dplyr::rowwise() %>%
  # summarize(
  #   n = get_number_rows_with_feature_types(c_across(everything()), source_data)
  # ) %>%
  # bind_cols(combinations, .) |>
  # mutate(n = n * norm_val, title = title_str)
  tryCatch(
    gorman_prog <- env_get(caller_env(), "gorman_prog", inherit = TRUE),
    error = function(cnd) abort("Could not find a defined progress bar named 'gorman_prog' when looking recursively through caller environment and its parents")
  )

  # note: must declare the progress bar in the global environment, since that is where the function used in group map is called?

  msg <- paste(glue::glue("Finished counting combinations for {title_str[[1]]} in "), round((proc.time() - t1)[["elapsed"]], digits = 3))
  gorman_prog$tick(tokens = list(mess = msg))

  return_value
}

run_combos <- function(source_data, title_str, combinations) {
  t1 <- proc.time()

  all_vars <- count_var_combos(combinations, source_data) |>
    unite(col = "pasted", -N, sep = "|", na.rm = TRUE) |>
    as_tibble(.name_repair = "universal_quiet")

  # browser()

  names(all_vars)[1] <- "pasted"

  # Normalize frequencies by occurrence per 1000 words
  norm_val <- 1000 / nrow(source_data)
  all_vars <- all_vars |>
    mutate(n = N * norm_val) |>
    dplyr::select(-N)

  all_vars <- all_vars |>
    mutate(title = title_str) # The titles should all be the same...


  delta_time <- proc.time() - t1
  log_debug(paste(names(delta_time), delta_time, sep = ": ", collapse = ", "))

  return(all_vars)
}

# mode: whether to divide the data into commentaries, books, or chapters
# If getting the variables from an existing data frame, make sure they're
# in the combinations variable and use_preset is set to TRUE
get_vars_gorman <- function(mode = "book", source, presupplied_variables = NULL) {
  if (mode == "book") {
    # browser()
    source_data <- source |>
      rowwise() |>
      mutate(title = get_title_segment(title))
  } else if (mode == "commentary") {
    source_data <- source |>
      rowwise() |>
      mutate(title = get_title_segment(title, "title"))
  } else if (mode == "chapter") {
    source_data <- source
  } else if (mode %in% c("groups", "group")) {
    source_data <- source |>
      mutate(title = groups)
  } else {
    return(NULL)
  }

  if (is.null(presupplied_variables)) {
    all_vars <- source_data |>
      group_by(title) %>%
      # lazy_dt() |>
      group_map(~ run_combos(.x, .y, pb = progress_bar$new(total = length(unique(source_data$title))))) |>
      bind_rows() |>
      mutate(title = unlist(title))
  } else {
    # browser()

    # more efficient than using rows
    presupplied_variables <- t(as.matrix(presupplied_variables))

    gorman_prog <- progress_bar$new(total = length(unique(source_data$title)), format = ":mess [:bar] :percent")

    all_vars <- source_data |>
      # For debugging:
      # slice_sample(n = 100) |>
      rowwise() |>
      # check whether this line is necessary
      # mutate(title = unlist(strsplit(title, "_"))[1:2] |> paste(collapse="_")) |>
      group_by(title) %>%
      group_map(~ count_combinations_per_section(presupplied_variables, source_data = as.matrix(.x), title_str = .y)) |>
      bind_rows() |>
      mutate(title = unlist(title)) |>
      unite(col = "pasted", 1:5, sep = "|", na.rm = TRUE)
  }

  return(all_vars)
}

# Each of these feature combinations is a column,
#   each row a document or document section, and
#   the cells are the normalized frequencies within those documents.

# helper function to "combinations_from_existing()"
# this function takes the colnames from an all_vars_* variable, and
# turns it into a data frame with each row as a new variable
combinations_table_from_vector <- function(vars_unsplit) {
  # lapply over the names, using strsplit on each one
  split_vars <- lapply(X = vars_unsplit, FUN = strsplit, split = "[|]")

  split_vars <- unlist(split_vars, recursive = FALSE)

  # For each item in the list (which is a character vector), we construct
  #   a data frame where each column is the character vector.
  #   NAs should appear in rows that aren't attested
  combinations_new <- data.frame(labels = letters[1:5])

  for (item in split_vars) {
    combinations_new <- cbind(combinations_new, item[1:5])
  }

  # Transpose the data frame
  combinations_new <- t(combinations_new) |>
    as_tibble(.name_repair = "unique_quiet") |>
    slice(-1)

  combinations_new
}

# Pass an output from get_vars(), get the variables back in table form
#   so they can be passed into the get_vars() function with a new dataset.
#   That way, a new dataset can be processed with the same variables as another.
combinations_from_existing <- function(all_vars) {
  # Get the names() attribute
  vars_unsplit <- all_vars |>
    dplyr::select(-title) |>
    colnames()

  # turn colnames into a data frame with five columns,
  # where each row has a different feature value in
  # each cell, with all unused cells filled with NAs.
  # This is the format that get_vars_gorman() expects.
  combinations_table_from_vector(vars_unsplit)
}

get_count_by_title_features <- function(title, feature_char, source_data, pipe = TRUE) {
  # Remove space from the title
  title_selected <- gsub(pattern = " ", replacement = "", title)

  # Split column name into a character vector
  if (pipe) {
    vars_unsplit <- unlist(strsplit(feature_char, "[|]"))
  } else {
    vars_unsplit <- unlist(strsplit(feature_char, "[.]"))
  }

  # Filter source_data to the title,
  #   using partial matches with str_starts() from stringr package
  filtered_data <- source_data |>
    filter(str_starts(gsub(" ", "", title), title_selected))

  # Pass character vector and source_data to
  #   get_number_rows_with_feature_types()
  count_from_source_data <- get_number_rows_with_feature_types(
    vars_unsplit,
    source_data = filtered_data
  )
  # Normalize the value per 1000 words
  (count_from_source_data / nrow(filtered_data)) * 1000
}

# NOTE: OBVIOUSLY ONLY USE THIS IF THE SAVED DATA WAS CREATED WITH THE SAME
# ORIGINAL POSTAGGED-TEXTS DATA!
#> If I want to replace a single variable that got run incorrectly before,
#> this function will replace only that one. Therefore, this function needs
#> to:
#> -  retrieve the data from file AS A TIBBLE, accounting for the `params` set in the global
#>      environment
#> -  make sure the name(s) supplied to the function is a valid column name
#> -  make sure we go through the colnames in the order they appear in the
#>      vector supplied to the function
#> -  if prepended with an "X", remove it. NOT APPLICABLE WITH A TIBBLE
#> -  use combinations_table_from_vector on the list of column names
#> -  use get_vars_gorman by supplying the new 'combinations'
#> -  use transpose_all_vars() on it
#> -  replace each column with the new ones, write to file again using same
#> -    process as in data-processing.Rmd
gorm_replace_feature_value_column <- function(.colnames, data, filename, mode = "book") {
  saved_data <- read_csv(filename)

  .colnames_in_data <- .colnames %in% colnames(saved_data)
  if (anyv(.colnames %in% colnames(saved_data), FALSE)) {
    stop(glue::glue("The columns {glue::glue_collapse(.colnames[not(.colnames_in_data)], sep = ', ')} were not found in the data set."))
  }

  combos <- combinations_table_from_vector(.colnames)

  new_vars <- get_vars_gorman(
    mode = mode,
    source = data,
    presupplied_variables = combos
  ) %>%
    transpose_all_vars()

  purrr::walk(.colnames, \(name) saved_data[, name] <<- new_vars[, name])

  write_csv(saved_data %>% unnest(everything()), file = filename, col_names = TRUE)
}

# CUSTOM FEATURE SET ----------------------------
#> This feature set is a hodge-podge developed from research, with the sources
#> described in more detail in the data-processing notebook.
#>
# The following code is run just like `run_combos()`
# Output is three-column tibble: title, pasted, n
# Avoid using the default values of the parameters to this function.
run_custom <- function(
  source_data,
  title_str,
  pos_ngrams = feature_ngrams(source_data, "tag", 3),
  lemmas = get_top_lemmas(source_data)
) {
  # Features to use:
  # High-frequency lemmas (concatenated with POS tag)
  # POS frequencies
  # POS n-grams

  # POS
  pos <- unique(as.character(source_data$tag))
  pos_count <- map_dbl(pos, ~ nrow(source_data[source_data$tag == .x, ]) / nrow(source_data))
  final_pos_count <- tibble(pasted = pos, n = pos_count)

  # LEMMAS
  final_lemmas <- count_lemmas(source_data, lemmas)

  # POS NGRAMS
  final_pos_ngrams <- count_ngrams(source_data, pos_ngrams)

  return_df <- bind_rows(final_pos_count, final_lemmas, final_pos_ngrams)

  log_debug("Finished {title_str}")

  # Multiply all frequencies by 1,000
  return_df |> mutate(title = title_str, n = n * 1000)
}

get_vars_custom <- function(mode = "book", source) {
  if (mode == "book") {
    # browser()
    source_data <- source |>
      rowwise() |>
      mutate(title = get_title_segment(title))
  } else if (mode == "commentary") {
    source_data <- source |>
      rowwise() |>
      mutate(title = get_title_segment(title, "title"))
  } else if (mode == "chapter") {
    source_data <- source
  } else {
    return(NULL)
  }

  lemmas <- get_top_lemmas(data)
  pos_ngrams <- feature_ngrams(data, "tag", 3, top = 100)
  pos <- unique(data$tag)
  pos <- data$tag[data$tag != "PUNCT"]

  source_data |>
    group_by(title) %>%
    group_map(~ run_custom(.x, .y, pos_ngrams, lemmas)) |>
    bind_rows() |>
    mutate(title = unlist(title))
}


# Custom feature set --------------------------------

# Get n-grams of a feature from the column.
# .unique tells whether to return unique values, or to return copies of every
#   n-gram. (So, if NOUN|NOUN|NOUN appears 20 times, it will appear 20 separate
#   times in the list when this argument is FALSE)
# top is accepts an integer as an argument, saying the number of top ngrams to
#   include. Pass NULL to return all
feature_ngrams <- function(source_data, colname, n, .unique = TRUE, top = NULL) {
  var <- source_data[[colname]]
  to_exclude <- c("PUNCT", "X")
  var <- var[var %notin% to_exclude]
  # For each variable, paste it with the *n* following items in the sequence.
  # The if statement ensures anything indexed past the end is discarded
  combos_with_repetition <- imap_chr(var, ~ {
    # browser()
    if (.y + (n - 1) < length(var)) paste0(var[.y:(.y + (n - 1))], collapse = "|") else NA_character_
  })
  combos_with_repetition <- na.omit(combos_with_repetition)

  # Get only the top n-grams, if requested
  if (length(top) > 0) {
    tab_ngrams <- sort(table(combos_with_repetition), decreasing = TRUE)
    combos_with_repetition <- names(tab_ngrams[1:top])
  }

  # Return only unique values
  if (.unique) unique(combos_with_repetition) else combos_with_repetition
}


# For lemmas, I would recommend sticking to top 20-25; some content words,
#   such as 'castra', begin to peek in. These will not help us distinguish
#   authors.
# Methods include "tf" and "tf-idf" currently
get_top_lemmas <- function(source_data) {
  # Get top lemmas, removing undesirable ones
  exclude <- c(
    ".", "Caesar", "?", "castra", "hostis", "bellum", "publicus",
    "legio", "dies", "miles", "magnus", "noster"
  )
  lemmas <- source_data %>%
    filter_out(lemma %in% exclude)
  lemmas <- paste(lemmas$lemma, lemmas$tag, sep = "|")
  names(sort(table(lemmas), decreasing = TRUE)[1:51])
}

# Counts lemma-tag combos provided from the get_top_lemmas function.
count_lemmas <- function(source_data, lemma_tag_combos) {
  source_data %<>% unite(col = pasted, lemma, tag, sep = "|")
  tibble(
    pasted = lemma_tag_combos,
    n = map_dbl(lemma_tag_combos, ~ nrow(source_data[source_data$pasted == .x, ]) / nrow(source_data))
  )
}

count_ngrams <- function(source_data, pos_ngrams) {
  # Split the n_grams
  # Turning into a tibble unnecessary, but helps
  n <- length(str_split(pos_ngrams[1], "[|]")[[1]])
  ngrams_in_section <- feature_ngrams(source_data, "tag", n, FALSE)

  counts <- map_dbl(pos_ngrams, ~ sum(str_count(ngrams_in_section, coll(.x))) / nrow(source_data))

  tibble(
    pasted = pos_ngrams,
    n = counts
  )
}

# Verify variable counts -----------------------------

# Set pipe to FALSE if each combined variable is separated by periods instead
verify_random_cell <- function(all_vars, source_data, pipe = TRUE) {
  # For logging purposes
  fn_name <- get_logger_meta_variables(log_level = INFO)$fn

  # Select a random cell from all_vars
  rand_row <- slice_sample(all_vars)
  column_number <- sample(2:ncol(rand_row), size = 1) # column number of the
  # targeted cell, excluding
  # titles
  cell <- rand_row[, column_number]

  # Get its title and column name
  title <- rand_row$title
  colname <- names(all_vars)[column_number]

  log_info("{fn_name}: Selecting all_vars[title == {title}, '{colname}']")
  log_info("{fn_name}: Value of cell is {cell}")

  count_from_source_data <- get_count_by_title_features(
    title = title,
    feature_char = colname,
    source_data = source_data,
    pipe
  )

  log_info("{fn_name}: The count retrieved from the source data is {count_from_source_data}")
  log_info("{fn_name}: count == cell: {signif(count_from_source_data, digits = 2) == signif(cell, digits = 2)}")
  (signif(count_from_source_data, digits = 2) == signif(cell, digits = 2))[[1]]
}

# Cluster verification functions ------------------------------

#' load_vars
#'
#' For use in first cell of Clustering section in data-processing.Rmd
#'
#' @param filename Character vector with path to .csv file
#' @param subset Character vector of subset of feature columns
#'
#' @returns
#' @export
#'
#' @examples
#'
#' file.vars.gorman <- "./feature_csv_files/feature_values_wordonly.csv"
#' # assume user is in corpus-caesarianum-authorship git repo
#' load("best_feature_set.RData")
#' gorman.vars <- load_vars(file.vars.gorman)
#' gorman.vars
#'
load_vars <- function(filename, subset = best_set) {
  subset_of_corpus <- TRUE # c("title", subset)   # c(1,250:500)
  return_value <- read_csv(filename)
  return_value$title <- gsub(" ", "", return_value$title)
  # for this next adjustment, see Obsidian notebook 8/29/2026
  # gorman.vars <- gorman.vars[,subset_of_corpus]
  # I have decided to z-standardize instead 9/26/2026
  # gorman.vars %<>% scale_df()
  return_value %<>% reorder_works()
  return_value[, subset_of_corpus]
}

# Wrapper around dist() and as.dist() which allows the user to supply a function
#   as a custom distance measure.
# The first two arguments of the custom method must be the vectors to be compared.
# The return value of the function passed to the method argument must be a
#   single double
# ... contains other arguments to be passed to the custom method.
# Retains default behavior of get_dist() if a string is supplied.
custom_dist <- function(m, method, diag = FALSE, upper = FALSE, ...) {
  # If a function is supplied, use it to create a distance matrix.
  if (typeof(method) == "closure") {
    # To convert the results to class "dist", all the code is wrapped in
    #   brackets and placed in the first argument to `as.dist()`
    as.dist(
      {
        # Get the number of observations (i.e. documents)
        observations <- nrow(m)

        # Each column of the following variable (to_compare) will be a length two
        #   integer vector that lets us select every combination of rows.
        # Each column will also be the 2D coordinate in the distance matrix.
        to_compare <- combn(observations, 2)

        # Result matrix, which we initialize as an empty matrix full of zeroes
        dist_matrix <- matrix(
          data = 0.0,
          nrow = observations,
          ncol = observations
        )

        anonymous <- function(x) {
          # Get two rows as vectors
          vec_a <- as.numeric(m[x[1], ])

          vec_b <- as.numeric(m[x[2], ])

          # Raise an error if the number of arguments is incorrect.
          tryCatch(
            error = function(cnd) {
              if (pmatch("unused argument", cnd$message, nomatch = 0L) > 0L) {
                rlang::abort(
                  message = paste0(
                    "Expected method with at least two arguments,",
                    glue::glue(" method has {length(formals(method))} arguments")
                  )
                )
              } else {
                stop(cnd)
              }
            },
            distance <- method(vec_a, vec_b, ...)
          )

          # Add the distance to the matrix
          tryCatch(
            error = function(cnd) {
              if (pmatch("replacement length", cnd$message, nomatch = 0L) > 0L) {
                rlang::abort(message = paste0(
                  "Expected distance method to return a single double,",
                  " got a vector of length ",
                  glue::glue("{length(distance)}: {distance[1:5]...}")
                ))
              } else {
                stop(cnd)
              }
            },
            {
              dist_matrix[x[2], x[1]] <<- distance
              if (upper) dist_matrix[x[1], x[2]] <<- distance
            }
          )
        }

        apply(X = to_compare, MARGIN = 2, anonymous)

        rownames(dist_matrix) <- rownames(m)

        dist_matrix
      },
      diag,
      upper
    )
  } else if (
    pmatch(
      method,
      c(
        "pearson",
        "spearman",
        "kendall",
        "euclidean",
        "maximum",
        "manhattan",
        "canberra",
        "binary",
        "minkowski"
      )
    )
  ) {
    factoextra::get_dist(m, method, diag, upper)
  }
}

minmax <- function(a, b) {
  min <- sum(map2_dbl(a, b, ~ min(c(.x, .y))))
  max <- sum(map2_dbl(a, b, ~ max(c(.x, .y))))
  value <- min / max
  1.0 - value
}

# Dissimilarity ----------------

if (!"pspearman" %in% .packages()) library(pspearman)
if (!"Kendall" %in% .packages()) library(Kendall)
if (!"lsa" %in% .packages()) library(lsa)

# NOW A DEPRECATED FUNCTION
retrieve_combination_similarity <- function(combo, section_vectors, type) {
  
  tryCatch(
    pb <- env_get(caller_env(2), "pb", inherit = TRUE),
    error = function(cnd) abort("Could not find a defined progress bar named 'pb' when looking recursively through caller environment and its parents")
  )
  pb$tick()
  
  vectors <- section_vectors |>
    filter(title %in% combo) |>
    dplyr::select(where(is.numeric))
  # browser()
  vec_a <- vectors[1, ] |>
    t() |>
    as.vector()
  vec_b <- vectors[2, ] |>
    t() |>
    as.vector()

  # browser()
  # If using Spearman, use approximation AS89 when the number of variables is under 1,290
  if (type == "spearman") {
    # amount_jitter <- 0.001
    # vec_a %<>% jitter(amount = amount_jitter)
    # vec_b %<>% jitter(amount = amount_jitter)

    # rho_estimate <- spearman.test(vec_a, vec_b, alternative = "two.sided", approximation = "AS89")$estimate
    # NOTE: updating to use the `cor()` function, since this is what `get_dist()` uses, which is what we're comparing with
    rho_estimate <- cor(vec_a, vec_b, method = type)
    rho_estimate <- 1 - rho_estimate
    
    # Note: we'll be comparing this with dissimilarity scores, which are actually the absolute value of (rho - 1)
    return(rho_estimate)
  } else if (type == "cosine") {
    return(cosine(vec_a, vec_b))
  } else if (type == "euclidean") {
    return(dist(rbind(vec_a, vec_b)))
  }
}

#' Get pairwise dissimilarities between observations (rows)
#' 
#' Usually meant to be used in `tapply()` with an INDEX, 
#' this function retrieves a list of unique dissimilarities
#' between all unique pairs of observation in the given
#' data set.
#'
#' @param section_vectors A data frame with rows as observations and columns as
#'   variables. Usually the result of get_vars_gorman() %>% transpose_all_vars(),
#'   but not necessarily.
#' @param rows A subset of rows to sample. Defaults to zero currently, which 
#'   means the entirety of `section_vectors` is used.
#' @param type A length-one character vector to be passed as the 
#'   method to `cor()`
#'
#' @returns A double numeric vector containing dissimilarity scores 
#'   (i.e. abridged `1 - cor(t(section_vectors), t(section_vectors), method = type)`).
#' @export
#'
#' @examples
within.book.similarity <- function(section_vectors, rows = 0, type = "spearman") {
  
  if (rows > 0) {
    # Ensure that sample doesn't try to sample more cases than there are rows
    number_of_rows <- nrow(section_vectors)
    if (rows > number_of_rows) rows <- number_of_rows  
    sub_section_vectors <- section_vectors[sample(1:number_of_rows, rows), ]
  } else sub_section_vectors <- section_vectors
  
  titles <- sub_section_vectors$title
  sub_section_vectors %<>%
    dplyr::select(where(is.numeric)) %>%
    t()
  colnames(sub_section_vectors) <- titles
  # browser()

  log_info("Starting sub_section_vectors...")
  t1 <- proc.time()

  #pb <- progress_bar$new(total = ncol(combos), format = "[:bar] :percent (:current/:total ticks)")
  
  #similarities <- apply(X = combos, MARGIN = 2, FUN = retrieve_combination_similarity, section_vectors = sub_section_vectors, type = type)
  similarities <- cor(sub_section_vectors, sub_section_vectors, method = type)
  # for debugging
  # saved_similarities[[unique(section_vectors$author)]] <<- similarities
  similarities <- 1 - unique(as.numeric(similarities))
  print("Finished one book in within.book.similarity")
  print(proc.time() - t1)
  
  return(similarities[map_lgl(similarities, ~ typeof(all.equal(.x, 0)) == "character")])
}

plot_dist_corpus_project <- function(gorman_dist, data, cell_text_size = 4) {
  attributes(gorman_dist)$Label <- as.factor(attributes(gorman_dist)$Label)
  attributes(gorman_dist)$Labels <- as.factor(attributes(gorman_dist)$Labels)


  mat <- as.matrix(gorman_dist)
  d_long <- expand.grid(Var1 = as.factor(rownames(mat)), Var2 = as.factor(colnames(mat)))
  d_long$value <- as.vector(mat)
  d_long$value <- round(d_long$value, digits = 2)
  d_long$x_axis <- rep(1:nrow(data), times = nrow(data))
  d_long$y_axis <- rep(1:nrow(data), each = nrow(data))
  d_long <- as.data.frame(d_long)
  graph <- fviz_dist(gorman_dist, show_labels = TRUE) + scale_x_discrete(labels = attributes(gorman_dist)$Labels) + scale_y_discrete(labels = rev(attributes(gorman_dist)$Labels))
  graph <- graph +
    geom_tile(
      data = d_long,
      aes(x = x_axis, y = rev(y_axis), fill = value),
      inherit.aes = FALSE
    ) +
    geom_text(
      data = d_long,
      aes(x = x_axis, y = rev(y_axis), label = value),
      color = "black",
      size.unit = "pt",
      size = cell_text_size,
      inherit.aes = FALSE
    )
}

## Finding most similar passages in set of texts

# NOTE: UNTESTED
#' lowest_dissimilarities
#'
#' Get the indices of the lowest dissimilarities between the target and any other texts given in source_dist
#'
#' @param target A length one character vector with a partial or whole match to a name in the format {title}_{book}_{section}
#' @param source_dist A dist object or equivalent matrix including in its labels a name or names that target would partially match.
#'
#' @return A matrix with x,y indices from source_dist (or matrix resulting from calling `as.matrix()` on source_dist) sorted by lowest to highest dissimilarities
#' @export
lowest_dissimilarities <- function(target, source_dist) {
  # Test for algorithm-breaking inputs
  stopifnot(any(c("matrix", "dist") %in% class(source_dist)))
  if ("matrix" %notin% class(source_dist)) {
    mat <- as.matrix(source_dist)
  } else {
    mat <- source_dist
  }
  stopifnot("dissimilarity matrix has different row and column names" = all(colnames(mat) == rownames(mat)))
  stopifnot("source_dist is not a matrix with equal rows and columns" = nrow(mat) == ncol(mat))
  stopifnot("'target' does not match any titles in the given source_dist" = any(str_starts(colnames(mat), target)))

  # get all dissimilarity scores in order from lowest to highest
  mat_lower <- deh.utilities::clear_upper_diag(mat)
  mat_culled <- mat_lower[,colnames(mat_lower)[str_starts(colnames(mat_lower), target)]]
  
  sort_scores(mat_lower)
}

#' sort_scores
#' 
#' This is meant as a helper functions to lower_dissimilarities. Get a matrix that indexes the original 2D matrix so that the scores are ordered in ascending order
#'
#' @param mat A 2D numeric matrix (a character matrix could work, but the simplicity of base R's lexicographic ordering would make it undesirable).
#'
#' @returns A 2D matrix used to index from the original matrix (the first column is the row numbers, the second the column numbers)
#'
#' @examples
sort_scores <- function(mat) {
  stopifnot("Must be a 2D matrix" = length(dim(mat)) == 2)
  scores <- sort(unique(as.numeric(mat)))
  locations <- purrr::map_int(scores, ~ which(mat == .x)[1])
  matrix(
    c(index_to_row(locations, mat), index_to_column(locations, mat)),
    nrow = length(locations),
    ncol = 2
  )
  
}

# Classifier tests

#' spec_sample
#' 
#' For use in the Corpus Caesarianum project only (currently). 
#' Returns data with a 'groups' column or a modified 'title' column, according to the function names passed to the dots (...).
#' This allows for easy sampling and reorganization of the data.
#'
#' @param data A data frame or tibble with the postagged text; each row is a word, and contains a 'title' column with information about the work and citation.
#' @param ... A function in the pipeline defined in the body of this function. Names can be unquoted. Options are `scramble`, `subdivide`, `divide_by_section`, `divide_by_book`, `divide_by_author`, `divide_by_title`, `divided_by`, and `train_test`. See details.
#' @param division_size Optional, used if `subdivide` is in the pipelin (see ...). Determines the size of each subsection in words.
#' @param custom A character vector whose length is equal to nrow(data). A custom set to divide by.
#' @param keep_groups Whether to keep the `groups` column in the output; generally, this is required behavior. However, if this is being passed on programmatically and the `groups` column is not expected in the output, it may be desirable to remove it.
#'
#' @returns A data frame of same length as `data` with new grouping applied.
#' @export
#' 
#' @details
#' The `data` argument should be the data frame, data table, or tibble retrieved from the .csv at postagged/postagged-texts.csv in the cubis182/corpus-caesarianum-authorship GitHub repo.
#' It can also be in the same format, where the first five columns are:
#'   * `title`: A character vector of format {title}-{book}-{section}
#'   * `author`: A character vector of author names (not always accurate)
#'   * `book`: The book number; defaults to 1 if the work is only one book.
#'   * `section`: The section number, which is the next subdivision down from book numbers (could be "chapters" in Perseus' TEI XML)
#'   * `path`: Another way of saying the name of the work.
#' The remaining columns are various stylometric features of each word, and each row is a new word.
#' 
#' The `...` argument is a list of unquoted names describing the order in which to apply various processes. Here are the options:
#'   * `scramble`: Cannot come before a grouping function (see others below). Does not change the order of the groups, but scrambles the order within groups, usually to make dividing into test and train samples later more effective.
#'   * `subdivide`: Cannot come before a grouping function (see others below). Divides each grouping into sections roughly the size of the `division_size` argument. The final group may be smaller, as whatever is left over at the end of the grouping forms the last group (that is, its size is `nrow(data[data$groups == group]) %% division_size`)
#'   * `train_test`: Cannot come before a grouping function (see others below). Adds a `test` column containing a logical vector, where TRUE means the row belongs to the test set, and FALSE means it belongs to the training set. It favors a 80% training, 20% test set.
#'   * `divide_by_section`: A grouping function. Causes other functions in the pipeline to operate on each subsection of a work at a time.
#'   * `divide_by_book`: A grouping function. Causes other functions in the pipeline to operate on one book of each work at a time.
#'   * `divide_by_author`: A grouping function. Causes other functions in the pipeline to operate on each author at a time (currently is bad and requires the `author_name_lookup` variable to be in the global environment).
#'   * `divide_by_title`: A grouping function. Causes other functions in the pipeline to operate on each full text (i.e. Gallic War, Civil War, etc.)
#'   * `divide_by`: A grouping function. Causes other functions in the pipeline to operate on each grouping identified in the `custom` argument.
#'   
#'
#' @examples
spec_sample <- function(data, ..., division_size = 0, custom, keep_groups = TRUE) {
  stopifnot("Data contains numeric vectors; is this from a postagged-*.csv file?"=all(apply(data, MARGIN = 2, is.numeric)))
  
  # The dots are a list of functions, in order.
  scramble <- function(x) {
    stopifnot("Cannot use scramble before a divide_* function"=!is.null(x$groups))
    
    x %>%
      slice_sample(by = groups, prop = 1.0)
  }
  subdivide <- function(x) {
    stopifnot("Cannot use subdivide before a divide_* function"=!is.null(x$groups))
    stopifnot("Division size is greater than number of words in chosen segment"=division_size < nrow(groups))
    
    x %>%
      group_by(groups) %>%
      mutate(subgroup = c(
        rep(1:((length(groups) %/% division_size)), each = division_size), 
        rep( ((length(groups) %/% division_size)),  ( length(groups) %% division_size )))) %>%
      unite(col = "groups", groups, subgroup)%>%
      ungroup()
  }
  divide_by_section <- function(x) {
    x$groups <- vectorized_title_segment(x$title, "section")
    x
  }
  divide_by_book <- function(x) {
    x$groups <- vectorized_title_segment(x$title)
    x
  }
  divide_by_author <- function(x) {
    x$groups <- author_name_lookup[vectorized_title_segment(x$title)]
    x
  }
  divide_by_title <- function(x) {
    x$groups <- x$title
    x
  }
  divide_by <- function(x) {
    stopifnot("Must provide grouping column as string to `custom` argument"=!missing(custom))
    
    abort("Not implemented")
  }
  train_test <- function(x) {
    stopifnot("Cannot use subdivide before a divide_* function"=!is.null(x$groups))
    
    # Add a 'test' column which divides into train and test sets; TRUE is test, FALSE is train
    x %>%
      group_by(groups) %>%
      mutate(test = sample(c(rep(TRUE, length(groups) %/% 5), rep(FALSE, length(groups) - (length(groups) %/% 5))))) %>%
      ungroup()
  }
  
  dots <- ensyms(...)
  # To call each function, loop over dots and call eval(.arg)(VALUE) on each one,
  # where `.arg` is each item in the loop, and the VALUE is what we're calling it on
  
  # Run pipeline IN ORDER
  new_data <- data
  for (.arg in dots) {
    new_data <- eval(.arg)(new_data)
  }
  
  if (keep_groups) new_data else new_data %>% select(-groups)
}

# Utils ----------------------

# TODO NEEDS TEST, make sure results are all valid row numbers (seq_along(dim(matrix)[[1]]))
index_to_row <- function(indices, matrix) {
  stopifnot(is.numeric(indices) && is.matrix(matrix))
  # getting the row number this way is slightly faster than nrow()
  row_nums <- indices %% dim(matrix)[[1]]
  # Not ready yet! 0 should be replaced with the highest row number
  row_nums[which(row_nums == 0)] <- dim(matrix)[[1]]
  row_nums
}

index_to_column <- function(indices, matrix) {
  stopifnot(is.numeric(indices) && is.matrix(matrix))

  rows <- nrow(matrix)
  for (i in seq_along(indices)) {
    indices[i] <- ((indices[i] - 1) %/% rows) + 1
  }
  indices
}

# x is a vector, y is a list of vectors of the same type
helper_in_list <- function(x, y) {
  # use setdiff so order doesn't matter
  any(purrr::map_lgl(y, ~ length(setdiff(.x, x)) == 0))
}
  
unique_rows_m <- function(mat) {
  results <- list()
  for (i in seq(nrow(mat))) {
    if (helper_in_list(mat[i,], results)) {
      next
    } else {
      results[[length(results) + 1]] <- mat[i,]
    }
    
  }
  
  return_mat <- matrix(NA, length(results), ncol(mat))
  
  for (i in seq_along(results))
    return_mat[i,] <- results[[i]]
  return_mat
}
