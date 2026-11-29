# DESIGN.md

> Audience: next maintainer re-deriving the architecture. Why, not what (`SPECIFICATION.md`).

## What this is

`laz_spot` is the LAZ 1.4 layer: decompression on top of the sibling `las_spot` crate (`with las_spot;`). LAS parsing never re-enters here; point-record layouts, VLR walking, and validation come from `las_spot`.

## Why this shape

- **One Alire crate per repo.** Separate versioning and risk: the entropy coder iterates while `las_spot` stays stable. Cross-crate types (`Las_Spot.Types.Byte_Buffer`) keep the boundary buffer-exact.
- **Split from day one.** ◪ LAZ carries its own arithmetic coder and patent-adjacent history (LASzip lineage). Isolation keeps attribution, risk, and licensing clean per the original project split.
- **Clean-room coder.** No LASzip code, no bindings. The arithmetic decoder is written from the published algorithm description against the LAZ item/layer tables, which keeps SPARK provability possible.
- **SPARK Silver first.** Payload structs (Special VLR, item records, chunk tables) are bounds-checkable without pointers, same as the LAS side.
- **Apache-2.0.** Same as `las_spot`, for corporate reuse.
- **Dev-only path pin.** Root `alire.toml` pins `las_spot` to `../las_spot` so sibling checkouts build today; the pin section is dropped when both crates are on the Alire index.
- **Codec state is value-sized, not heap-bound.** Symbol storage is discriminant-sized and every table is explicitly constrained (`Symbols => 256`), because unconstrained discriminated objects allocate the maximum - 768 full-size codecs overflowed the test stack. The bound itself is spec-fixed at 516 (GPSTime case arrays, R1 13.2 Table 38); counts stay `Natural`, distributions stay 32-bit.
- **4-context items share field logic, not state.** RGB14/NIR14/Byte14/Wave14 reuse the 0-5 codecs through one switch block each implementing R1 12.2 (copy-on-first-use, quirk-on-revisit). Point14's GPS duplicates the GPSTime11 algorithm with the V14 value map because the 515-symbol distribution is arithmetically different - sharing the codec would desync real files.
- **Caller-sized outputs.** Decoders fill caller-provided arrays and fail cleanly when they do not fit, instead of allocating. No pointers, no heap, no secondary stack surprises under SPARK.
- **No hangs on corrupt input.** Zero-width intervals (impossible on valid streams, possible on corrupt ones) fail via `Ok = False` instead of looping the renormalizer; every byte read/write is bounds-checked.
- **Root overflow documented.** Same §29 note as `las_spot`: Alire + GPR + CI + planning docs exceed the soft file budget by design.

## Skipped CI jobs

- `container` Trivy: no container image or Helm chart.
- `dynamic` Nyx: no network runtime. Revisit with a chunk-fuzz harness.
- `reliability` Plumbline: no LLM/agent code.

## Rejected

- LAS+LAZ monorepo: rejected, couples stable LAS core to the experimental coder.
- C++ LASzip binding: rejected for v1, clean-room Ada keeps SPARK provability.
- Decoding inside `las_spot`: rejected, detection-only there by design.
