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
# Proof debt: Laz_Spot.Assembly declares the five per-item decoder
# contexts as locals, and each context type carries discriminant-
# sized codec arrays whose default initialisation is unrolled into
# the Why3 task (~12 MB of axioms for that entity alone). Every
# check in the unit then pays that context cost, so a Silver run
# does not finish in bounded time. The unit is flow-verified here
# and its Silver proof is tracked in SPECIFICATION.md. Set
# PROVE_SILVER_ALL=1 to attempt the full Silver proof as well.
set -u

if ! command -v gnatprove >/dev/null 2>&1; then
    export PATH="${HOME}/.alire/bin:${PATH}"
fi

if [ -z "${GPR_PROJECT_PATH:-}" ]; then
    export GPR_PROJECT_PATH="$(cd .. && pwd)/las_spot"
fi

# Keep prover temporaries off small /tmp tmpfs mounts.
proof_tmp="${PROVE_TMPDIR:-$PWD/obj/proof-tmp}"
export TMPDIR="$proof_tmp"

silver_debt="laz_spot-assembly.adb"

# Units with a larger per-check budget. Point14's encode side keeps
# nine layer buffers in scope, so its precondition checks on those
# buffers are context-bound and need more prover time than the rest
# of the crate on a slower runner.
slow_units="laz_spot-point14.adb"

# Units intentionally outside SPARK (IO/streaming glue and header
# normalisation, SPECIFICATION.md). gnatprove reports "no checks
# generated" for them, which it treats as a failure for an
# explicitly requested unit, so they are skipped. The check below
# fails if a listed unit stops being SPARK_Mode => Off, so the list
# cannot silently hide analysable code.
spark_off="laz_spot-coherence.adb laz_spot-file_info.adb laz_spot-reader.adb"

is_silver_debt() {
    case " ${silver_debt} " in
        *" $1 "*) return 0 ;;
    esac
    return 1
}

is_slow_unit() {
    case " ${slow_units} " in
        *" $1 "*) return 0 ;;
    esac
    return 1
}

is_spark_off() {
    case " ${spark_off} " in
        *" $1 "*) return 0 ;;
    esac
    return 1
}

status=0
for src in $(find src -name '*.adb' | sort); do
    unit=$(basename "$src")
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
    if is_silver_debt "$unit" && [ "${PROVE_SILVER_ALL:-0}" != "1" ]; then
        printf '== flow analysis %s (Silver proof is documented debt)\n' "$unit"
        if ! timeout -k 30 900 gnatprove -P laz_spot.gpr -u "$unit" -j0 \
            --mode=flow "$@"; then
            status=1
        fi
        continue
    fi
    per_check_timeout=20
    if is_slow_unit "$unit"; then
        per_check_timeout=60
    fi
    printf '== proving %s\n' "$unit"
    if ! timeout -k 30 3600 gnatprove -P laz_spot.gpr -u "$unit" -j0 \
        --mode=silver --level=2 --checks-as-errors=on \
        --timeout="$per_check_timeout" --steps=100000 --no-inlining "$@"; then
        status=1
    fi
done

exit "$status"
