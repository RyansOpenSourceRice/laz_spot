#!/bin/sh
# Silver proof for laz_spot units. The sibling las_spot proof debt is
# tracked separately; this script keeps the target list explicit so
# the prover does not silently prove the dependency instead.
set -eu

if ! command -v gnatprove >/dev/null 2>&1; then
    export PATH="${HOME}/.alire/bin:${PATH}"
fi

if [ -z "${GPR_PROJECT_PATH:-}" ]; then
    export GPR_PROJECT_PATH="$(cd .. && pwd)/las_spot"
fi

units=$(find src -name '*.adb' -printf '%f ')
# shellcheck disable=SC2086
exec gnatprove -P laz_spot.gpr -u $units \
    --mode=silver --level=2 --checks-as-errors=on --timeout=60 "$@"
