#!/bin/sh
# Silver proof for laz_spot units. The sibling las_spot proof debt is
# tracked separately; this script keeps the target list explicit so
# the prover does not silently prove the dependency instead.
#
# Each unit is proved in its own gnatprove invocation with a clean
# prover state. Proving every unit in one call is slower here and can
# stall on a single large unit; per-unit runs also report the exact
# failing unit and stay within a CI job timeout.
#
# Every SPARK unit is Silver-proved, including Laz_Spot.Assembly. The
# assembly unit needs a longer budget than the others, so CI runs it
# in a second job via PROVE_ONLY=laz_spot-assembly.adb; the default
# invocation proves everything.
set -u

if ! command -v gnatprove >/dev/null 2>&1; then
    export PATH="${HOME}/.alire/bin:${PATH}"
fi

if [ -z "${GPR_PROJECT_PATH:-}" ]; then
    export GPR_PROJECT_PATH="$(cd .. && pwd)/las_spot"
fi

# Keep prover temporaries off small /tmp tmpfs mounts.
proof_tmp="${PROVE_TMPDIR:-$PWD/obj/proof-tmp}"
# mktemp in assumptions.sh uses TMPDIR, which must exist before the loop.
mkdir -p "$proof_tmp"
export TMPDIR="$proof_tmp"

# Proof policy: no unjustified `pragma Assume` may land in a SPARK unit.
./assumptions.sh || exit 1

# Units intentionally outside SPARK (IO/streaming glue and header
# normalisation, SPECIFICATION.md). gnatprove reports "no checks
# generated" for them, which it treats as a failure for an
# explicitly requested unit, so they are skipped. The check below
# fails if a listed unit stops being SPARK_Mode => Off, so the list
# cannot silently hide analysable code.
spark_off="laz_spot-coherence.adb laz_spot-file_info.adb laz_spot-reader.adb"

is_spark_off() {
    case " ${spark_off} " in
        *" $1 "*) return 0 ;;
    esac
    return 1
}

# Wall-clock budget per unit. Assembly carries the five decoder
# contexts and takes well over the default; CI gives it its own job.
unit_budget() {
    case "$1" in
        laz_spot-assembly.adb) printf '9600' ;;
        *) printf '3600' ;;
    esac
}

status=0
for src in $(find src -name '*.adb' | sort); do
    unit=$(basename "$src")
    if [ -n "${PROVE_ONLY:-}" ] && [ "$unit" != "${PROVE_ONLY}" ]; then
        continue
    fi
    if [ "${PROVE_SKIP_ASSEMBLY:-0}" = "1" ] \
        && [ "$unit" = "laz_spot-assembly.adb" ]; then
        continue
    fi
    rm -rf "$proof_tmp" obj/gnatprove
    mkdir -p "$proof_tmp"
    if is_spark_off "$unit"; then
        if ! grep -q 'SPARK_Mode => Off' "$src"; then
            printf 'error: %s is listed as SPARK_Mode => Off but is not\n' \
                "$unit"
            status=1
            continue
        fi
        printf '== skipping %s (SPARK_Mode => Off)\n' "$unit"
        continue
    fi
    printf '== proving %s\n' "$unit"
    if ! timeout -k 30 "$(unit_budget "$unit")" \
        gnatprove -P laz_spot.gpr -u "$unit" -j0 \
        --mode=silver --level=2 --checks-as-errors=on \
        --timeout=20 --steps=100000 --no-inlining "$@"; then
        status=1
    fi
done

exit "$status"
