test_that("source update date parser matches the official phrase", {
  html <- "Attention ! la carte a &eacute;t&eacute; actualis&eacute;e le 29/04/2026"

  expect_identical(parse_tiger_mosquito_update_date(html), "2026-04-29")
})

test_that("source update date parser ignores unrelated dates", {
  html <- "Une date 01/01/2026 sans la phrase attendue."

  expect_warning(
    value <- parse_tiger_mosquito_update_date(html),
    "Could not parse"
  )
  expect_identical(value, NA_character_)
})

test_that("dataset hash is stable to feature order and property order", {
  geojson_a <- '{"type":"FeatureCollection","features":[{"type":"Feature","properties":{"b":2,"a":1},"geometry":{"type":"Polygon","coordinates":[[[0,0],[1,0],[1,1],[0,0]]]}},{"type":"Feature","properties":{"toujours_signaler":true},"geometry":{"type":"Polygon","coordinates":[[[2,2],[3,2],[3,3],[2,2]]]}}]}'
  geojson_b <- '{"features":[{"geometry":{"coordinates":[[[2,2],[3,2],[3,3],[2,2]]],"type":"Polygon"},"properties":{"toujours_signaler":true},"type":"Feature"},{"geometry":{"coordinates":[[[0,0],[1,0],[1,1],[0,0]]],"type":"Polygon"},"properties":{"a":1,"b":2},"type":"Feature"}],"type":"FeatureCollection"}'

  expect_identical(
    get_tiger_mosquito_dataset_hash(geojson_a),
    get_tiger_mosquito_dataset_hash(geojson_b)
  )
})

test_that("dataset hash changes for geometry changes", {
  geojson_a <- '{"type":"FeatureCollection","features":[{"type":"Feature","properties":{"toujours_signaler":true},"geometry":{"type":"Polygon","coordinates":[[[0,0],[1,0],[1,1],[0,0]]]}}]}'
  geojson_b <- '{"type":"FeatureCollection","features":[{"type":"Feature","properties":{"toujours_signaler":true},"geometry":{"type":"Polygon","coordinates":[[[0,0],[2,0],[1,1],[0,0]]]}}]}'

  expect_no_match(
    get_tiger_mosquito_dataset_hash(geojson_a),
    get_tiger_mosquito_dataset_hash(geojson_b),
    fixed = TRUE
  )
})

test_that("archive-added properties are excluded from feature identity", {
  geojson_a <- '{"type":"FeatureCollection","features":[{"type":"Feature","properties":{"toujours_signaler":true},"geometry":{"type":"Polygon","coordinates":[[[0,0],[1,0],[1,1],[0,0]]]}}]}'
  geojson_b <- '{"type":"FeatureCollection","features":[{"type":"Feature","properties":{"toujours_signaler":true,"feature_hash":"abc","fetched_at":"2026-01-01T00:00:00Z"},"geometry":{"type":"Polygon","coordinates":[[[0,0],[1,0],[1,1],[0,0]]]}}]}'

  expect_identical(
    get_tiger_mosquito_dataset_hash(geojson_a),
    get_tiger_mosquito_dataset_hash(geojson_b)
  )
})
