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

  expect_false(
    identical(
      get_tiger_mosquito_dataset_hash(geojson_a),
      get_tiger_mosquito_dataset_hash(geojson_b)
    )
  )
})

test_that("archive-added properties are excluded from feature identity", {
  geojson_a <- '{"type":"FeatureCollection","features":[{"type":"Feature","properties":{"toujours_signaler":true},"geometry":{"type":"Polygon","coordinates":[[[0,0],[1,0],[1,1],[0,0]]]}}]}'
  geojson_b <- '{"type":"FeatureCollection","features":[{"type":"Feature","properties":{"toujours_signaler":true,"feature_hash":"abc","source_url":"https://example.com","source_official_update_date":"2026-01-01","fetched_at":"2026-01-01T00:00:00Z","data_canonical_sha256":"def","previous_data_canonical_sha256":"ghi"},"geometry":{"type":"Polygon","coordinates":[[[0,0],[1,0],[1,1],[0,0]]]}}]}'

  expect_identical(
    get_tiger_mosquito_dataset_hash(geojson_a),
    get_tiger_mosquito_dataset_hash(geojson_b)
  )
})

test_that("canonicalise_json uses radix sorting for mixed-case and non-ASCII keys", {
  input <- list(b = 1, B = 2, a = 3, A = 4, "\u00e9" = 5, e = 6)
  canonical <- canonicalise_json(input)
  # Radix order (ASCII byte order): "A", "B", "a", "b", "e", "\u00e9"
  expect_identical(names(canonical), c("A", "B", "a", "b", "e", "\u00e9"))
})

test_that("canonicalise_json recursively sorts nested objects", {
  input <- list(z = list(b = 1, a = 2), a = list(y = 3, x = 4))
  canonical <- canonicalise_json(input)

  expect_identical(names(canonical), c("a", "z"))
  expect_identical(names(canonical$a), c("x", "y"))
  expect_identical(names(canonical$z), c("a", "b"))
})

test_that("canonicalise_json preserves unnamed lists (arrays) and applies recursion", {
  input <- list(
    list(b = 1, a = 2),
    list(d = 3, c = 4)
  )
  canonical <- canonicalise_json(input)

  expect_null(names(canonical))
  expect_length(canonical, 2)
  expect_identical(names(canonical[[1]]), c("a", "b"))
  expect_identical(names(canonical[[2]]), c("c", "d"))
})

test_that("dataset hash is stable across mixed-case and accented property ordering", {
  geojson_a <- '{"type":"FeatureCollection","features":[{"type":"Feature","properties":{"\u00e9":1,"e":2,"B":3,"b":4},"geometry":{"type":"Point","coordinates":[1.12345678901234,2.12345678901234]}}]}'
  geojson_b <- '{"type":"FeatureCollection","features":[{"type":"Feature","properties":{"b":4,"B":3,"e":2,"\u00e9":1},"geometry":{"type":"Point","coordinates":[1.12345678901234,2.12345678901234]}}]}'

  expect_identical(
    get_tiger_mosquito_dataset_hash(geojson_a),
    get_tiger_mosquito_dataset_hash(geojson_b)
  )
})

test_that("feature hashes preserve 15-digit coordinate precision contract", {
  geojson_15 <- '{"type":"FeatureCollection","features":[{"type":"Feature","properties":{"toujours_signaler":true},"geometry":{"type":"Point","coordinates":[43.191012647713997,5.37890123456789]}}]}'
  geojson_15_alt <- '{"type":"FeatureCollection","features":[{"type":"Feature","properties":{"toujours_signaler":true},"geometry":{"type":"Point","coordinates":[43.191012647714000,5.37890123456789]}}]}'

  hash_15 <- get_tiger_mosquito_feature_hashes(geojson_15)
  expect_type(hash_15, "character")
  expect_length(hash_15, 1)

  expect_identical(
    get_tiger_mosquito_feature_hashes(geojson_15),
    get_tiger_mosquito_feature_hashes(geojson_15_alt)
  )
})

test_that("golden hash pinning: deterministic SHA-256 digests match expected values", {
  geojson <- '{"type":"FeatureCollection","features":[{"type":"Feature","properties":{"nom":"Ain","code":"01"},"geometry":{"type":"Polygon","coordinates":[[[5,46],[5.1,46],[5.1,46.1],[5,46]]]}}]}'

  expected_feature_hash <- "85f1e8956c65de0e3e1804536cfe0d5a490ac730a25064591b98c15543669f03"
  expected_dataset_hash <- "ee6b3cc81f8c04f03991d413eacf55faecbb5f8a27c6e0758d94192c5e226b1d"

  expect_identical(
    get_tiger_mosquito_feature_hashes(geojson),
    expected_feature_hash
  )
  expect_identical(
    get_tiger_mosquito_dataset_hash(geojson),
    expected_dataset_hash
  )
})


