# SPECIFICATION.md

> Audience: reviewer, tester, downstream user. What the contract is, not why.

## Scope

LAZ 1.4 (OGC 24-070r1 / LAZ R1) decompression layer on `las_spot`:

- LAZ Special VLR decode (`laszip encoded` / 22204): compressor, coder,
  version, options, chunk size, item records.
- Item combination checks against point format + record length
  (LAZ R1 Tables 12-14) and per-item version rules.
- Chunking-parameter checks (adaptive chunking only for PDRF 6-10).
- Arithmetic core (R1 clauses 9-10.4): range-coder stream, generic
  symbol / single-bit / raw codecs, encode + decode, `Ok`-flagged.
- Integer compressor (R1 clause 10.5): 8/16/32-bit differences with
  wrap mappings, encode + decode.

Out of scope for v0.1: chunk-table decode, layer decode, point
decompression, LAZ writing. Those are Next slices.

## Contracts

- All public packages `SPARK_Mode => On`.
- LAS structures come from `las_spot`; this crate never re-parses them.
- Malformed input returns `False`/empty results, never raises unhandled
  exceptions across the API boundary.
- Layouts match LAZ 1.4 R1 little-endian structs. Parse/serialize
  round-trips are bit-identical.
- `gnatprove --mode=silver` clean. AUnit + E2E vector tests on every change.

## References

- OGC LAZ 1.4 Community Standard 24-070r1.
- LAZ Specification 1.4 R1 (rapidlasso,
  https://downloads.rapidlasso.de/doc/LAZ_Specification_1.4_R1.pdf)
  Tables 8-14, chunk format clauses 11.5-11.7.
- ASPRS LAS 1.4-R15 via `las_spot`.

## Versioning

SemVer. Any wire-format behavior change is minor/major with `CHANGELOG.md` entry.
