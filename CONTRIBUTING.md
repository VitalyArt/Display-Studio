# Contributing

Use English for code, issues and pull requests. Include matching English and Russian UI strings. Keep machine-readable feature IDs stable. Describe the model, operating system, connection and firmware used for hardware testing. Remove identifiers from fixtures.

Run `cargo fmt --check`, `make test` and `python3 -m unittest discover -s scripts/release`. On Apple silicon also run `make smoke render-test dmg`. Prefer simulated transports for automated tests. Never send physical writes during discovery. Include a regression test for changes to command parsing, routing or profile migration.
