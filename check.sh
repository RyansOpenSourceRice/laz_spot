#!/bin/sh
# One-command local verification for laz_spot.
# Builds the library, builds the AUnit + E2E suite, runs it.
# Same steps the CI `test` job runs. Expects the las_spot sibling
# checkout at ../las_spot (dev path pin in alire.toml).
set -eu

if [ -z "${ALIRE:-}" ]; then
    # shellcheck disable=SC1091
    eval "$(alr printenv)"
fi

alr build

cd tests
alr build
./bin/runner
