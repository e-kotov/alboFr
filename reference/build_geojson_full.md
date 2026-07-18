# Build a full GeoJSON FeatureCollection

Build a full GeoJSON FeatureCollection

## Usage

``` r
build_geojson_full(features)
```

## Arguments

- features:

  A `character` vector with the `GeoJSON` features.

## Value

A `character` vector of length 1 with the full GeoJSON FeatureCollection
that can be read with
[st_read](https://r-spatial.github.io/sf/reference/st_read.html)/[read_sf](https://r-spatial.github.io/sf/reference/st_read.html).
