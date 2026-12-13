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
- Chunk table decode (R1 11.6): raw version + count header, one
  32-bit integer compressor with 2 instances over a shared corrector
  bank; adaptive (counts + sizes) and non-adaptive (sizes only) modes.
- Chunk offset math (first chunk after the table-position field for
  chunked layouts, at the point-data offset for pointwise R1 11.2;
  later chunks accumulate byte sizes per the 11.6 NOTE).
- Point10-item decode (R1 13.1): changed-bits gating, m/l return
  mapping, per-field symbol/integer codecs, streaming medians,
  k-chained dY/dZ instance selection, wrap-safe coordinate math.
- Chunk payload framing (R1 11.7): uncompressed first-record
  split per VLR item, layer-table decode for formats 6-10 (Table 32
  order: chunk size, 9 Point14 layers, then RGB14 / RGBNIR14 /
  Wavepacket14 / per-byte Byte14 only for present items), layer
  payload offsets. Empty (size-0) layers skip positionally.
- GPSTime11-item decode (R1 13.2): the four prediction reference
  frames, 516-symbol case / 6-symbol case_0delta selection, nine
  shared-bank integer instances for the low 32 bits, the raw
  32-bit full store, and frame switches. A second switch or a full
  store in second position fails the decode (R1 allows both only
  as first entries).
- RGB12-item decode (R1 13.3): per-byte changed bits, red delta,
  green riding the red delta, blue riding the truncated mean (all
  clamped at 255), gray collapse onto red.
- Byte-item decode (R1 13.4): per-byte 256-symbol differences over
  a discriminated n-byte context.
- Wavepacket13-item decode (R1 13.5): descriptor symbol, 4-way
  offset type with chained small diffs, integer-compressed size /
  return / parametric fields on bit patterns.
- Point14-item decode (R1 14.1): four scanner-channel contexts
  with full codec/bank/history/median/GPS-frame copies, m/l/cpr
  maps, k-chained instances, nine layer streams with absent-layer
  fallback to the chunk-first item, V14 GPS value map.
- RGB14 / RGBNIR14 / Byte14 / Wavepacket14 (R1 14.2-14.5): the
  0-5 field logic under four contexts with the 12.2 copy/quirk
  switch rules (quirk predicts from the old context, advances the
  new one's codecs, stores back to the old; Wavepacket14 keeps the
  running offset-diff in the new context). Contexts start from the
  chunk-lead scanner channel (`Lead_Ctx`); each item restores the
  pre-switch previous packet into its slot on entry.
- Chunk-to-point assembly (`Laz_Spot.Assembly`, R1 11-12): chunk
  table + layer payloads into flat LAS records. Lead record is
  emitted verbatim; followers decode Point14 then extras in VLR
  order. Follower items use the fed context, matching
  `LASreadPoint`/`LASwritePoint` (fresh `U32 context = 0` per
  point; the POINT14 item only assigns it on a scanner-channel
  change, so followers see the new channel on a change and 0
  otherwise). `Decode_Chunk` and `Decode_Points` require
  `File'Last < Natural'Last`, matching the `Buf'Last` bound every
  per-item decoder already declares: an image with a
  `Natural'Last`-sized index range has a length that does not fit
  in `Natural`.
- Integer compressor (R1 clause 10.5): 8/16/32-bit differences with
  wrap mappings, encode + decode.
- File discovery and header normalization (`Laz_Spot.File_Info`):
  LAZ stores the logical PDRF with compression bits 6-7 set
  (values 128-138 map to 0-10). This package masks those bits,
  records the compression marker separately, walks the VLR chain,
  and validates the Special VLR against the normalized header.
- Streaming decompression (`Laz_Spot.Reader`): chunk-at-a-time
  decoding over `Las_Spot.IO` geometry into caller-sized point
  batches. Raw (0), pointwise (1), pointwise-chunked (2), and
  layered chunked (3) compressors are supported. Chunked files do
  not require the whole file in memory. Capacity is explicit
  through `Max_Chunk_Bytes`, `Max_Chunk_Points`,
  `Max_Table_Bytes`, and `Max_Point_Bytes`.
- Whole-file coherence (`Laz_Spot.Coherence`): header/VLR checks,
  compressor and adaptive-chunk rules, chunk-table geometry,
  per-chunk size and count consistency, and layered-table fit for
  PDRF 6-10.
- Reference-vector E2E (`tests/vectors`): formats 0-10 and an
  extra-bytes file, written by the LASzip reference writer, are
  decoded through both `Assembly` and `Reader` and compared
  byte-for-byte with the matching uncompressed LAS.
- Malformed-shape corpus (`fuzz/seeds`): truncated headers/VLRs,
  bad item versions, impossible chunk shapes, and garbage must
  fail through `Ok = False` without an escaping exception or an
  unbounded loop.

Out of scope for v0.1: LAZ writing and Alire index publication.

Verification note: R1 names the two dX instances only as "n = 1"
vs "n /= 1" without numbering them. This package uses instance 1
for single-return pulses (matching the dY/dZ +1 rule); confirmed
against LASzip-written reference files (clean-file E2E green).

## Contracts

- Pure packages are `SPARK_Mode => On`. The file-system boundary
  (`Laz_Spot.File_Info`, `Laz_Spot.Reader`, `Laz_Spot.Coherence`) is
  `SPARK_Mode => Off`; all parsing and codec logic behind it stays in
  proved packages.
- LAS structures come from `las_spot`; this crate never re-parses
  them. The one LAZ-specific header transform is masking the
  compression bits in `Laz_Spot.File_Info`.
- Malformed input returns `False`/empty results, never raises unhandled
  exceptions across the API boundary.
- Layouts match LAZ 1.4 R1 little-endian structs. Parse/serialize
  round-trips are bit-identical.
- AUnit + E2E vector tests and the malformed-shape corpus run on every
  change.
- Silver proof is a blocking contract for every `laz_spot` unit except
  `Laz_Spot.Assembly`. CI runs `./prove.sh` at `--level=2` with
  `--checks-as-errors=on`, bounded steps/time (20 s, 100 000 steps) and
  `--no-inlining`, and fails on any unproved check. The gate pins
  `gnat_native=16.1.0` and `gnatprove=16.2.0`: an unpinned runner
  resolves the older stable pair (14.2.1/14.1.1), whose prover accepts
  a different set of checks.
- Documented proof debt: `Laz_Spot.Assembly` is flow-verified in the
  gate but not yet Silver-proven. Its five decoder contexts stay live
  across the chunk loops, and the 6-10 entity was 38.5 MB of Why3
  declarations. Static-bound codec subtypes (`Codec_2` .. `Codec_516`)
  and the `Copy_Layer` helper cut that to 29.8 MB, and a full run now
  terminates at 903/1006 proved checks with 68 unproved in 3h15 on a
  shared machine (previously it exceeded three hours). The remaining
  findings are offset arithmetic, VLR payload preconditions, and
  layer-index invariants; `ROADMAP.md` tracks the pass that closes
  them. `PROVE_SILVER_ALL=1 ./prove.sh` attempts the full run.
- Corrupt stream state (zero-length intervals, out-of-range counters,
  inconsistent codec widths) is rejected with `Ok = False` before any
  narrowing or indexing that could raise. Per-item decoders declare
  `Buf'Last < Natural'Last` on the image buffer, so slice bounds stay
  representable in `Natural`; `Assembly` mirrors that on `File`.

## References

- OGC LAZ 1.4 Community Standard 24-070r1.
- LAZ Specification 1.4 R1 (rapidlasso,
  https://downloads.rapidlasso.de/doc/LAZ_Specification_1.4_R1.pdf)
  Tables 8-14, chunk format clauses 11.5-11.7.
- ASPRS LAS 1.4-R15 via `las_spot`.

## Versioning

SemVer. Any wire-format behavior change is minor/major with `CHANGELOG.md` entry.
