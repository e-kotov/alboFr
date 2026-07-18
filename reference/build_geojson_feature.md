# Build a single GeoJSON feature

This function creates a feature with the fixed coordinates and includes
the "toujours_signaler" field from the item as a property.

## Usage

``` r
build_geojson_feature(cleaned_coords, item)
```

## Arguments

- cleaned_coords:

  A `character` vector of length 1 with the fixed coordinates.

- item:

  A `list` with the item data.

## Value

A GeoJSON feature in a `character` vector of length 1.
