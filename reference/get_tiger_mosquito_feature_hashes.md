# Compute canonical feature hashes for tiger mosquito GeoJSON data

Compute one SHA-256 hash per GeoJSON feature after normalising JSON
object ordering and excluding archive-added fields.

## Usage

``` r
get_tiger_mosquito_feature_hashes(x)
```

## Arguments

- x:

  A GeoJSON string or path to a GeoJSON file.

## Value

A character vector of SHA-256 hashes, one per feature.
