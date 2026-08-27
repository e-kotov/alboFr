source_url_tiger_mosquito <- "https://signalement-moustique.anses.fr/signalement_albopictus/colonisees"

#' Default User-Agent string for alboFr
#'
#' @keywords internal
#' @noRd
#' @return A character string formatted as `alboFr/<version> (R <version>; <sysname>)`.
default_user_agent <- function() {
  ver <- tryCatch(
    as.character(utils::packageVersion("alboFr")),
    error = function(e) "0.0.0.9000"
  )
  r_ver <- paste(R.version$major, R.version$minor, sep = ".")
  sys_name <- Sys.info()[["sysname"]]
  sprintf("alboFr/%s (R %s; %s)", ver, r_ver, sys_name)
}

#' Fetch raw HTML page from the ANSES tiger mosquito colonisation map
#'
#' @description
#' Downloads the HTML source code from the official ANSES tiger mosquito map with
#' configurable connection timeout, automatic retries with exponential backoff and jitter,
#' and a descriptive User-Agent header.
#'
#' @param url The URL of the webpage to fetch. Defaults to the official ANSES tiger mosquito colonisation page.
#' @param timeout Connection timeout in seconds. Default is `60`.
#' @param max_retries Maximum number of fetch attempts. Default is `3`.
#' @param retry_delay Base delay in seconds between retries (uses exponential backoff with jitter). Default is `5`.
#' @param user_agent Custom User-Agent header string. Defaults to `alboFr/<version> (R <version>; <platform>)`.
#' @param sleep_func Internal function used for delays during backoff. Defaults to `Sys.sleep`.
#'
#' @return A single character string containing the raw HTML content encoded in UTF-8.
#' @export
#'
#' @examples
#' \dontrun{
#' # Fetch page with custom timeout and retries
#' page_html <- fetch_tiger_mosquito_page(timeout = 30, max_retries = 2)
#'
#' # Reuse fetched page across data and metadata extraction
#' data <- get_tiger_mosquito_colonisation_in_france(page = page_html, output = "geojson")
#' meta <- get_tiger_mosquito_colonisation_metadata(page = page_html)
#' }
fetch_tiger_mosquito_page <- function(
  url = source_url_tiger_mosquito,
  timeout = 60,
  max_retries = 3,
  retry_delay = 5,
  user_agent = NULL,
  sleep_func = Sys.sleep
) {
  if (!is.character(url) || length(url) != 1 || nchar(url) == 0) {
    rlang::abort("`url` must be a non-empty character string")
  }
  if (!is.numeric(timeout) || length(timeout) != 1 || is.na(timeout) || timeout <= 0) {
    rlang::abort("`timeout` must be a positive numeric value in seconds")
  }
  if (!is.numeric(max_retries) || length(max_retries) != 1 || is.na(max_retries) || max_retries < 1) {
    rlang::abort("`max_retries` must be an integer >= 1")
  }
  if (!is.numeric(retry_delay) || length(retry_delay) != 1 || is.na(retry_delay) || retry_delay < 0) {
    rlang::abort("`retry_delay` must be a non-negative numeric value in seconds")
  }
  if (is.null(user_agent)) {
    user_agent <- default_user_agent()
  } else if (!is.character(user_agent) || length(user_agent) != 1 || nchar(user_agent) == 0) {
    rlang::abort("`user_agent` must be a non-empty character string")
  }

  max_retries <- as.integer(max_retries)
  last_error <- NULL

  for (attempt in seq_len(max_retries)) {
    handle <- curl::new_handle()
    curl::handle_setopt(
      handle,
      useragent = user_agent,
      timeout = as.integer(ceiling(timeout)),
      connecttimeout = as.integer(ceiling(min(timeout, 30)))
    )

    res <- tryCatch({
      resp <- curl::curl_fetch_memory(url, handle = handle)
      if (resp$status_code >= 400) {
        is_transient <- resp$status_code %in% c(408L, 429L, 500L, 502L, 503L, 504L)
        err_msg <- sprintf("HTTP request to '%s' failed with status code %d", url, resp$status_code)
        if (is_transient) {
          rlang::abort(err_msg, class = "alboFr_http_transient_error")
        } else {
          rlang::abort(err_msg, class = "alboFr_http_permanent_error")
        }
      }
      resp
    }, alboFr_http_permanent_error = function(e) {
      rlang::cnd_signal(e)
    }, error = function(e) {
      e
    })

    if (!inherits(res, "error")) {
      content_str <- rawToChar(res$content)
      Encoding(content_str) <- "UTF-8"
      return(content_str)
    }

    last_error <- res
    if (attempt < max_retries) {
      jitter <- stats::runif(1, 0, 0.5 * retry_delay)
      backoff <- (retry_delay * (2 ^ (attempt - 1))) + jitter
      sleep_func(backoff)
    }
  }

  rlang::abort(
    sprintf(
      "Failed to fetch '%s' after %d attempt(s). Last error: %s",
      url,
      max_retries,
      conditionMessage(last_error)
    )
  )
}

#' Normalize page input to character vector of lines
#'
#' @keywords internal
#' @noRd
#' @param page A character vector of lines or a single string containing newline characters.
#' @return A character vector where each element is a single line.
normalize_page_to_lines <- function(page) {
  if (length(page) == 1 && grepl("\n", page, fixed = TRUE)) {
    strsplit(page, "\r?\n")[[1]]
  } else {
    as.character(page)
  }
}
