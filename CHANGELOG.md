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
