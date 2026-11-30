# Changelog

All notable changes follow [Keep a Changelog](https://keepachangelog.com/) (`Added`, `Changed`, `Deprecated`, `Removed`, `Fixed`, `Security`). Updated as part of the change.

## [Unreleased]

### Added
- Repo bootstrap mirroring `las_spot` standards: `alire.toml` (depends on
  `las_spot`, dev-only path pin), `laz_spot.gpr`, `src/` stub, planning
  docs, CI skeleton, `GOVERNANCE.md` with open maintainership and succession.
- `CITATION.cff` with full author name by operator direction.
- `check.sh`: one-command local verify (lib build + tests build +
  AUnit/E2E run), also used by the CI `test` job.
- Slice 1 LAZ Special VLR: `Laz_Spot.Special_Vlr` (Table 8 payload,
  item records, version/option/chunking predicates, Table 14
  combination checks vs point format + record length). E2E builds a
  LAZ-marker file with `las_spot` IO, detects it with `las_spot`
  Validate, decodes the parameters here.
- Slice 2 codec foundation: `Laz_Spot.Arithmetic` (range-coder stream,
  generic symbol / single-bit / raw codecs, R1 clauses 9-10.4, encode
  + decode with `Ok`-flagged buffers) and `Laz_Spot.Integers`
  (8/16/32-bit IDiff/ISum wrap mappings, k-selection, corrector +
  raw fields, R1 clause 10.5). Round-trip tests incl. extremes,
  determinism, and clean `Ok = False` on truncated input (never a
  raise, never a hang). 13/13 passing, warning-free.
- Slice 3 framing: `Laz_Spot.Chunks` (R1 11.2/11.5/11.6) decodes the
  chunk table (raw version + count, then one 32-bit integer
  compressor with 2 instances) in adaptive and non-adaptive modes,
  and computes chunk file offsets (pointwise chunks start at the
  point-data offset; chunked chunks after the 8-byte position field).
  Rejects version /= 0, empty chunks, negative sizes, short input,
  and undersized caller buffers via `Ok` (never raises). 21/21
  passing, warning-free.
- Spec fix: integer-compressor instances share ONE corrector bank
  and own only their k distribution (R1 10.5.1); the previous
  per-codec bank was inverted. `Laz_Spot.Integers` now exposes
  `Corrector_Bank` + `Integer_Instance`.
- Slice 4 framing: `Laz_Spot.Framing` (R1 11.7) splits the
  uncompressed first record per VLR item and decodes the Table 32
  layer table (chunk size + 9 Point14 layers + present-item layers,
  one entry per Byte14 byte) with payload offsets. Empty layers skip
  positionally. Rejects non-layered VLRs, zero chunk sizes, short
  tables, and undersized buffers via `Ok`. 25/25 passing,
  warning-free.
- Slice 5 item decode: `Laz_Spot.Point10` (R1 13.1) with changed-bits
  gating, m/l return maps, streaming medians, k-chained dY/dZ
  instances, and wrap-safe coordinate math (modular add/sub via
  unchecked conversion - plain `+`/`-` raises near +/-2**31).
  `Encode_Next` mirrors the field order for synthetic round-trips.
  29/29 passing, warning-free.
- Footprint fixes: `Symbol_Codec` storage is discriminant-sized
  (unconstrained objects allocate the maximum, which overflowed the
  stack at 768 codecs x 2 contexts); all Point10 tables and banks
  are now explicitly constrained, and `Max_Symbols` is 516 - the
  spec's largest alphabet (GPSTime case arrays, R1 13.2 Table 38;
  the 256 cap first committed here was wrong).
- Slice 6 item decode: `Laz_Spot.Gpstime` (R1 13.2) with four
  prediction reference frames, case/case_0delta selection, nine
  low-32-bit instances over one bank, the raw full store, and frame
  switches. `Encode_Next` mirrors the cases (preferring the current
  frame, then successors) for synthetic round-trips covering mults,
  counter adaptation, full stores, and a 515 switch (size-verified:
  6 interleaved points in 26 bytes). 34/34 passing, warning-free.
- Encode-side hardening: the wire difference is derived in wrapping
  64-bit patterns (`Wire_Diff`) so unrepresentable gaps fail via
  `Ok` instead of raising; mult paths only trigger when the gap is
  exactly expressible.
- Slice 7 item decode: `Laz_Spot.Rgb` (R1 13.3) with per-byte
  changed bits, red deltas, green riding the red delta, blue riding
  the truncated mean (clamped at 255), and gray collapse onto red.
  `Encode_Next` mirrors the predictions for synthetic round-trips
  covering wraps, clamp corners, and gray/color transitions.   38/38
  passing, warning-free.
- Slice 8 items: `Laz_Spot.Byte_Item` (R1 13.4, discriminated
  n-byte context, always constrained) and `Laz_Spot.Wave13`
  (R1 13.5, offset-diff types with chained small diffs,
  pattern-based field diffs).
- Slice 9 item: `Laz_Spot.Point14` (R1 14.1) with four
  scanner-channel contexts, m/l/cpr maps, nine layer streams with
  absent-layer fallback to the chunk-first item, and the V14 GPS
  value map over per-context frame sets.
- Slice 10 wrappers: `Laz_Spot.Rgb14`, `.RgbNir14`, `.Byte14`,
  `.Wave14` (R1 14.2-14.5) reusing the 0-5 field logic under the
  12.2 copy/quirk rules. 53/53 passing, warning-free.
- Assembly: `Laz_Spot.Assembly` decodes the chunk table + layer
  payloads into flat LAS records (lead verbatim, followers in VLR
  order). Follower items use the fed context, matching
  `LASreadPoint`/`LASwritePoint` (fresh `U32 context = 0` per
  point; new channel on a change, 0 otherwise). R1 14.x contexts
  start from the chunk-lead scanner channel with pre-switch
  previous-packet restore per slot.
- E2E vs the LASzip C++ reference writer: 8/8 clean files PASS
  (formats 9/10 incl. extra bytes) plus 17/17 regression vectors
  green. Rotating-channel wave files written by lazrs 0.8.2 diverge
  from the spec wire order (its own reader disagrees with its
  writer; the reference reader agrees with this crate), so those
  inputs stay red by design.
