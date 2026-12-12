#!/bin/sh
# One-command local verification for laz_spot.
# Builds the library, builds/runs the AUnit + E2E/fuzz suite, builds
# the example tools, and smoke-tests them. Expects the las_spot
# sibling checkout at ../las_spot (dev path pin in alire.toml).
set -eu

# Proof policy: no unjustified `pragma Assume` may land in a SPARK unit.
./assumptions.sh

if [ -z "${ALIRE:-}" ]; then
    # shellcheck disable=SC1091
    eval "$(alr printenv)"
fi

alr build

cd tests
alr build
./bin/runner

cd ../examples
alr build
./bin/laz_validate ../tests/vectors/f06.laz ../tests/vectors/extra.laz
./bin/laz_decode ../tests/vectors/f09.laz >/dev/null
tmp="${TMPDIR:-/tmp}/laz_spot_check_f10.las"
trap 'rm -f "$tmp" "${tmp}.evlr"' EXIT
./bin/laz_decompress ../tests/vectors/f10.laz "$tmp" >/dev/null
./bin/laz_decompress ../tests/vectors/evlr.laz "${tmp}.evlr" >/dev/null
