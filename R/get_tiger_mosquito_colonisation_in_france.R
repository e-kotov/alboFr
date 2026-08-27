#' Get latest tiger mosquito colonisation data in France from the online map
#'
#' @description
#' Get latest tiger mosquito colonisation data in France from the online map at [https://signalement-moustique.anses.fr/signalement_albopictus/colonisees](https://signalement-moustique.anses.fr/signalement_albopictus/colonisees).
#'
#' @param output The output format. Can be either `"sf"` or `"geojson"`.
#' @param page Optional pre-fetched HTML page source code (as a character vector of lines or a single string). If `NULL` (the default), the page will be downloaded automatically.
#' @param timeout Connection timeout in seconds when downloading the page. Default is `60`.
#' @param max_retries Maximum number of download attempts. Default is `3`.
#' @param retry_delay Base delay in seconds between retries (exponential backoff with jitter). Default is `5`.
#' @param user_agent Custom User-Agent header string. Defaults to `alboFr/<version> (R <version>; <platform>)`.
#'
#' @return
#' If `output = "sf"`, an `sf` object with the tiger mosquito colonisation data in France. All polygons that exist on the map are covering the territories where the tiger mosquito (Aedes Albopictus) has alreadt been detected in France.
#' If `output = "geojson"`, a `GeoJSON` in a `character` vector with the tiger mosquito colonisation data in France. Using the 'geojson' option allows to use the package without the `sf` package. You can therefore just save the resulting string to a text file. See examples.
#'
#' @export
#'
#' @examples
#' \dontrun{
#' # get the latest data in `sf`
#' x <- get_tiger_mosquito_colonisation_in_france(output = "sf")
#'
#' # save the data to GeoPackage file with `sf`
#' if (interactive()) {
#'   library(sf)
#'   st_write(x, "tiger_mosquito_colonisation_in_france.gpkg")
#' }
#'
#' # fetch once and reuse page for both data and metadata
#' page_html <- fetch_tiger_mosquito_page()
#' x_sf <- get_tiger_mosquito_colonisation_in_france(output = "sf", page = page_html)
#' x_meta <- get_tiger_mosquito_colonisation_metadata(page = page_html)
#'
#' # get the latest data in `geojson`
#' x <- get_tiger_mosquito_colonisation_in_france(output = "geojson")
#'
#' # save the data to text file
#' if (interactive()) {
#'   writeLines(x, "tiger_mosquito_colonisation_in_france.geojson")
#' }
#' }
#'
get_tiger_mosquito_colonisation_in_france <- function(
  output = c("sf", "geojson"),
  page = NULL,
  timeout = 60,
  max_retries = 3,
  retry_delay = 5,
  user_agent = NULL
) {
  output <- match.arg(output)

  if (is.null(page)) {
    x_page <- fetch_tiger_mosquito_page(
      timeout = timeout,
      max_retries = max_retries,
      retry_delay = retry_delay,
      user_agent = user_agent
    )
    x_page_lines <- normalize_page_to_lines(x_page)
  } else {
    if (!is.character(page) || length(page) == 0) {
      rlang::abort("`page` must be a character string or character vector containing HTML page source")
    }
    x_page_lines <- normalize_page_to_lines(page)
  }

  # isolate the line with the JSON data
  sp_match_idx <- grep("var result_commune =", x_page_lines)
  if (length(sp_match_idx) == 0) {
    rlang::abort("Could not locate `var result_commune =` in the page content. The page structure may have changed.")
  }
  sp_data_line <- x_page_lines[sp_match_idx[1]]

  # clean the variable name
  sp_data_json <- sub("^.*?var result_commune[[:space:]]*=[[:space:]]*", "", sp_data_line)
  sp_data_json <- sub(";?[[:space:]]*(</script>)?[[:space:]]*$", "", sp_data_json)

  # parse as JSON
  sp_data_list <- RcppSimdJson::fparse(sp_data_json)

  # normalize parsed structure into a flat list of individual commune records
  items_list <- if (is.data.frame(sp_data_list)) {
    split(sp_data_list, seq_len(nrow(sp_data_list)))
  } else if (is.list(sp_data_list) && length(sp_data_list) == 1 && is.data.frame(sp_data_list[[1]])) {
    split(sp_data_list[[1]], seq_len(nrow(sp_data_list[[1]])))
  } else {
    sp_data_list
  }

  # convert to a list of geometries with type-safe character extraction
  coords_strings <- vapply(
    items_list,
    function(x) {
      val <- x[["coordonnees"]]
      if (is.null(val) || length(val) == 0 || is.na(val)) NA_character_ else as.character(val)
    },
    FUN.VALUE = character(1),
    USE.NAMES = FALSE
  )

  # identify corrupt or missing items
  corrupt_items <- which(coords_strings == "[]" | is.na(coords_strings))
  # keep only valid items
  items_with_geometry <- if (length(corrupt_items) > 0) {
    items_list[-corrupt_items]
  } else {
    items_list
  }

  if (length(items_with_geometry) == 0) {
    rlang::abort("No valid geometries found in the tiger mosquito colonisation payload")
  }

  # convert all geometries to native R sf objects
  features_list <- lapply(
    items_with_geometry,
    function(x) js_coords_to_geojson(x)
  )

  geojson_full <- build_geojson_full(features_list)

  if (output == "sf") {
    assert_package("sf")
    combined_sf_data <- sf::st_read(geojson_full, quiet = TRUE)
    return(combined_sf_data)
  } else if (output == "geojson") {
    return(geojson_full)
  }
}
