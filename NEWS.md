# alboFr 0.0.0.9000

* `canonicalise_json()` and `get_tiger_mosquito_dataset_hash()` now use `method = "radix"` for deterministic, byte-wise C-locale key and hash ordering across platforms and locales (#1).
* Documented the 15-digit coordinate precision contract and stability guarantees for `get_tiger_mosquito_feature_hashes()` and `get_tiger_mosquito_dataset_hash()` (#2).
* Added helpers to extract source metadata and compute canonical hashes for tiger mosquito GeoJSON data.
* Initial CRAN submission.
