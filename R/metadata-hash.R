source_url_tiger_mosquito <- "https://signalement-moustique.anses.fr/signalement_albopictus/colonisees"

#' Get source metadata for tiger mosquito colonisation data
#'
#' @description
#' Fetch metadata from the ANSES online map page, including the official update
#' date displayed on the page when it can be parsed.
#'
#' @return A named list with `source_url`, `source_official_update_date`, and
#' `fetched_at`.
#' @export
get_tiger_mosquito_colonisation_metadata <- function() {
  page <- paste(readLines(source_url_tiger_mosquito, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
  list(
    source_url = source_url_tiger_mosquito,
    source_official_update_date = parse_tiger_mosquito_update_date(page),
    fetched_at = format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ", tz = "UTC")
  )
}

#' Compute canonical feature hashes for tiger mosquito GeoJSON data
#'
#' @description
#' Compute one SHA-256 hash per GeoJSON feature after normalising JSON object
#' ordering and excluding archive-added fields.
#'
#' @details
#' Canonical feature hashing follows these normalization rules:
#' \itemize{
#'   \item \strong{Radix key ordering:} Object keys are sorted using
#'     \code{order(..., method = "radix")} to ensure byte-wise (C-locale)
#'     deterministic ordering regardless of session \code{LC_COLLATE} settings.
#'   \item \strong{15-digit coordinate precision:} Geometry coordinates are
#'     serialized with \code{digits = 15}, preserving IEEE-754 double precision
#'     for stable coordinate representation across platforms while absorbing
#'     minor floating-point printing artifacts across snapshots.
#'   \item \strong{Excluded metadata:} Archive-added and metadata attributes
#'     (\code{feature_hash}, \code{source_url},
#'     \code{source_official_update_date}, \code{fetched_at},
#'     \code{data_canonical_sha256}, and
#'     \code{previous_data_canonical_sha256}) are removed prior to hashing.
#' }
#'
#' @param x A GeoJSON string or path to a GeoJSON file.
#' @return A character vector of SHA-256 hashes, one per feature.
#' @export
get_tiger_mosquito_feature_hashes <- function(x) {
  geojson <- read_geojson_input(x)
  vapply(
    geojson$features,
    function(feature) {
      digest::digest(
        jsonlite::toJSON(
          canonicalise_feature(feature),
          auto_unbox = TRUE,
          null = "null",
          digits = 15
        ),
        algo = "sha256",
        serialize = FALSE
      )
    },
    character(1)
  )
}

#' Compute a canonical dataset hash for tiger mosquito GeoJSON data
#'
#' @description
#' Compute a SHA-256 hash for the set of GeoJSON features. The hash is stable to
#' feature order, whitespace, and JSON formatting changes.
#'
#' @details
#' Individual feature SHA-256 hashes are computed (using 15-digit coordinate
#' precision and radix-sorted properties) and then sorted in byte-wise order
#' using \code{sort(..., method = "radix")}. A SHA-256 digest is then computed over
#' the resulting canonical FeatureCollection structure.
#'
#' @param x A GeoJSON string or path to a GeoJSON file.
#' @return A SHA-256 hash as a character vector of length 1.
#' @export
get_tiger_mosquito_dataset_hash <- function(x) {
  feature_hashes <- sort(get_tiger_mosquito_feature_hashes(x), method = "radix")
  digest::digest(
    jsonlite::toJSON(
      list(type = "FeatureCollection", feature_hashes = feature_hashes),
      auto_unbox = TRUE,
      null = "null"
    ),
    algo = "sha256",
    serialize = FALSE
  )
}

parse_tiger_mosquito_update_date <- function(page) {
  pattern <- "la carte a .{0,30} actualis.{0,20} le\\s*([0-9]{2}/[0-9]{2}/[0-9]{4})"
  match <- regexec(pattern, page, ignore.case = TRUE, perl = TRUE)
  value <- regmatches(page, match)[[1]]
  if (length(value) < 2) {
    warning("Could not parse the official source update date.", call. = FALSE)
    return(NA_character_)
  }
  as.character(as.Date(value[[2]], format = "%d/%m/%Y"))
}

read_geojson_input <- function(x) {
  if (!is.character(x) || length(x) != 1) {
    stop("`x` must be a GeoJSON string or a path to a GeoJSON file.", call. = FALSE)
  }
  text <- if (file.exists(x)) {
    paste(readLines(x, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
  } else {
    x
  }
  jsonlite::fromJSON(text, simplifyVector = FALSE)
}

canonicalise_feature <- function(feature) {
  list(
    type = "Feature",
    properties = canonicalise_properties(feature$properties),
    geometry = canonicalise_json(feature$geometry)
  )
}

canonicalise_properties <- function(properties) {
  excluded <- c(
    "feature_hash",
    "source_url",
    "source_official_update_date",
    "fetched_at",
    "data_canonical_sha256",
    "previous_data_canonical_sha256"
  )
  if (is.null(properties)) {
    return(list())
  }
  canonicalise_json(properties[setdiff(names(properties), excluded)])
}

canonicalise_json <- function(x) {
  if (!is.list(x)) {
    return(x)
  }
  nms <- names(x)
  if (!is.null(nms)) {
    x <- x[order(nms, method = "radix")]
  }
  lapply(x, canonicalise_json)
}
