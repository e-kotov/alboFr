test_that("default_user_agent produces expected format", {
  ua <- alboFr:::default_user_agent()
  expect_type(ua, "character")
  expect_length(ua, 1)
  expect_match(ua, "^alboFr/[0-9]+\\.[0-9]+")
  expect_match(ua, "\\(R [0-9]+\\.[0-9]+")
})

test_that("fetch_tiger_mosquito_page validates input arguments", {
  expect_error(
    fetch_tiger_mosquito_page(url = 123),
    "`url` must be a non-empty character string"
  )
  expect_error(
    fetch_tiger_mosquito_page(url = ""),
    "`url` must be a non-empty character string"
  )
  expect_error(
    fetch_tiger_mosquito_page(timeout = -1),
    "`timeout` must be a positive numeric value"
  )
  expect_error(
    fetch_tiger_mosquito_page(timeout = "fast"),
    "`timeout` must be a positive numeric value"
  )
  expect_error(
    fetch_tiger_mosquito_page(max_retries = 0),
    "`max_retries` must be an integer >= 1"
  )
  expect_error(
    fetch_tiger_mosquito_page(retry_delay = -5),
    "`retry_delay` must be a non-negative numeric value"
  )
  expect_error(
    fetch_tiger_mosquito_page(user_agent = ""),
    "`user_agent` must be a non-empty character string"
  )
})

test_that("fetch_tiger_mosquito_page retries on network error with backoff and jitter", {
  sleep_calls <- numeric(0)
  mock_sleep <- function(time) {
    sleep_calls <<- c(sleep_calls, time)
  }

  # Attempt to connect to an unroutable / invalid domain
  expect_error(
    fetch_tiger_mosquito_page(
      url = "http://127.0.0.1:59999/non-existent-endpoint",
      timeout = 0.5,
      max_retries = 3,
      retry_delay = 1,
      sleep_func = mock_sleep
    ),
    "Failed to fetch 'http://127.0.0.1:59999/non-existent-endpoint' after 3 attempt\\(s\\)"
  )

  # With max_retries = 3, sleep_func is called twice (after attempt 1 and attempt 2)
  expect_length(sleep_calls, 2)
  # First delay: 1 * 2^0 + jitter in [0, 0.5] => [1.0, 1.5]
  expect_gte(sleep_calls[1], 1.0)
  expect_lte(sleep_calls[1], 1.5)
  # Second delay: 1 * 2^1 + jitter in [0, 0.5] => [2.0, 2.5]
  expect_gte(sleep_calls[2], 2.0)
  expect_lte(sleep_calls[2], 2.5)
})

test_that("normalize_page_to_lines splits strings correctly", {
  single_str <- "line 1\nline 2\r\nline 3"
  lines <- alboFr:::normalize_page_to_lines(single_str)
  expect_identical(lines, c("line 1", "line 2", "line 3"))

  vec_lines <- c("line 1", "line 2", "line 3")
  expect_identical(alboFr:::normalize_page_to_lines(vec_lines), vec_lines)
})

test_that("get_tiger_mosquito_colonisation_in_france works with pre-fetched page fixture", {
  page_fixture <- paste(
    "<html>",
    "<body>",
    "<h1>Carte de colonisation</h1>",
    "Attention ! la carte a &eacute;t&eacute; actualis&eacute;e le 15/05/2026",
    "<script>",
    'var result_commune =  [[{"toujours_signaler":true,"coordonnees":"[[[5.0,46.0],[5.1,46.0],[5.1,46.1],[5.0,46.1],[5.0,46.0]]]"}]]',
    "</script>",
    "</body>",
    "</html>",
    sep = "\n"
  )

  # Test single-string input with geojson output
  geojson_res <- get_tiger_mosquito_colonisation_in_france(
    output = "geojson",
    page = page_fixture
  )
  expect_type(geojson_res, "character")
  expect_length(geojson_res, 1)
  expect_match(geojson_res, '"type":"FeatureCollection"')
  expect_match(geojson_res, '"toujours_signaler":true')

  # Test vector of lines input
  lines_fixture <- strsplit(page_fixture, "\n")[[1]]
  geojson_lines_res <- get_tiger_mosquito_colonisation_in_france(
    output = "geojson",
    page = lines_fixture
  )
  expect_identical(geojson_res, geojson_lines_res)

  # Test sf output if sf is installed
  if (requireNamespace("sf", quietly = TRUE)) {
    sf_res <- get_tiger_mosquito_colonisation_in_france(
      output = "sf",
      page = page_fixture
    )
    expect_s3_class(sf_res, "sf")
    expect_equal(nrow(sf_res), 1)
    expect_true(sf_res$toujours_signaler[1])
  }
})

test_that("get_tiger_mosquito_colonisation_in_france errors clearly on malformed page", {
  invalid_page <- "<html><body>No data here</body></html>"
  expect_error(
    get_tiger_mosquito_colonisation_in_france(output = "geojson", page = invalid_page),
    "Could not locate `var result_commune =` in the page content"
  )

  expect_error(
    get_tiger_mosquito_colonisation_in_france(output = "geojson", page = 12345),
    "`page` must be a character string"
  )
})

test_that("get_tiger_mosquito_colonisation_metadata works with pre-fetched page fixture", {
  page_fixture <- "Attention ! la carte a &eacute;t&eacute; actualis&eacute;e le 15/05/2026\nvar result_commune = [];"

  meta <- get_tiger_mosquito_colonisation_metadata(page = page_fixture)
  expect_type(meta, "list")
  expect_named(meta, c("source_url", "source_official_update_date", "fetched_at"))
  expect_identical(meta$source_official_update_date, "2026-05-15")
  expect_match(meta$fetched_at, "^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$")

  expect_error(
    get_tiger_mosquito_colonisation_metadata(page = 12345),
    "`page` must be a character string"
  )
})

test_that("page can be reused across data and metadata extraction", {
  page_fixture <- paste(
    "<html>",
    "Attention ! la carte a &eacute;t&eacute; actualis&eacute;e le 01/06/2026",
    '<script>var result_commune =  [[{"toujours_signaler":false,"coordonnees":"[[[2.0,48.0],[2.1,48.0],[2.1,48.1],[2.0,48.1],[2.0,48.0]]]"}]]</script>',
    "</html>",
    sep = "\n"
  )

  meta <- get_tiger_mosquito_colonisation_metadata(page = page_fixture)
  data <- get_tiger_mosquito_colonisation_in_france(output = "geojson", page = page_fixture)

  expect_identical(meta$source_official_update_date, "2026-06-01")
  expect_match(data, '"toujours_signaler":false')
})

test_that("get_tiger_mosquito_colonisation_in_france handles records with missing/null coordonnees gracefully", {
  page_fixture <- paste(
    "<html><script>",
    'var result_commune =  [[{"toujours_signaler":true,"coordonnees":"[[[5.0,46.0],[5.1,46.0],[5.1,46.1],[5.0,46.1],[5.0,46.0]]]"},{"toujours_signaler":false,"coordonnees":null},{"toujours_signaler":false,"coordonnees":"[]"}]]',
    "</script></html>",
    sep = "\n"
  )

  data <- get_tiger_mosquito_colonisation_in_france(output = "geojson", page = page_fixture)
  expect_type(data, "character")
  expect_match(data, '"toujours_signaler":true')
})

test_that("get_tiger_mosquito_colonisation_in_france errors when no valid geometries exist", {
  page_fixture <- paste(
    "<html><script>",
    'var result_commune =  [[{"toujours_signaler":false,"coordonnees":"[]"}]]',
    "</script></html>",
    sep = "\n"
  )

  expect_error(
    get_tiger_mosquito_colonisation_in_france(output = "geojson", page = page_fixture),
    "No valid geometries found"
  )
})

