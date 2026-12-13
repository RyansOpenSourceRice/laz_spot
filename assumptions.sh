#!/bin/sh
# Proof-policy check: every `pragma Assume` in a SPARK unit must have an
# entry in proof-assumptions.txt, and every entry must still be present.
# This keeps proof weakening visible in review instead of accumulating in
# the sources. Run by prove.sh and check.sh.
set -u

list=proof-assumptions.txt
if [ ! -f "$list" ]; then
    printf 'error: %s is missing\n' "$list" >&2
    exit 1
fi

if [ ! -d src ]; then
    printf 'error: run from the repository root\n' >&2
    exit 1
fi

# TMPDIR may point at the prover scratch, which is created by the
# caller; fall back to /tmp if it is not there yet.
tmproot="${TMPDIR:-/tmp}"
if [ ! -d "$tmproot" ]; then
    tmproot=/tmp
fi
actual=$(mktemp "$tmproot/laz_spot_assumptions.XXXXXX") || exit 1
allowed=$(mktemp "$tmproot/laz_spot_assumptions.XXXXXX") || exit 1
trap 'rm -f "$actual" "$allowed"' EXIT HUP INT TERM

# file<TAB>pragma text, sorted, from the real (non-comment) lines.
grep -rn --include='*.adb' --include='*.ads' 'pragma Assume' src \
  | awk -F: '
      {
         file = $1
         sub(/^[^:]*:[0-9]+:[[:space:]]*/, "", $0)
         if ($0 ~ /^[[:space:]]*--/) next
         sub(/[[:space:]]+$/, "", $0)
         print file "\t" $0
      }' \
  | LC_ALL=C sort > "$actual"

awk -F '\t' '!/^#/ && NF >= 2 { print $1 "\t" $2 }' "$list" \
  | LC_ALL=C sort > "$allowed"

status=0

unjustified=$(LC_ALL=C comm -23 "$actual" "$allowed")
if [ -n "$unjustified" ]; then
    printf 'error: unjustified pragma Assume (add it to %s with a reason,\n' \
        "$list" >&2
    printf '       or remove it):\n' >&2
    printf '%s\n' "$unjustified" >&2
    status=1
fi

stale=$(LC_ALL=C comm -13 "$actual" "$allowed")
if [ -n "$stale" ]; then
    printf 'error: stale entry in %s (no matching source line):\n' \
        "$list" >&2
    printf '%s\n' "$stale" >&2
    status=1
fi

exit "$status"
