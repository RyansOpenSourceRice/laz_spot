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
- **Streaming is chunk-sized, not file-sized.** `Laz_Spot.Reader` holds one compressed chunk and one decoded chunk at a time; `Assembly` remains the whole-buffer convenience path. The Reader's capacities are explicit discriminants so callers choose their memory/throughput tradeoff and can heap-allocate the large object.
- **Compression bits are a LAZ boundary concern.** `las_spot` stays raw-LAS-only. `Laz_Spot.File_Info` reads the public header, masks bits 6-7 of the PDRF, and keeps the marker as a separate flag. This is idempotent if `las_spot` later masks the same bits.
- **Vectors are generated, not hand-waved.** Small LASzip-written pairs cover formats 0-10, extra bytes, and multi-chunk files; the generator source and hashes live beside them. This is what turns the dX instance-order and 12.2 quirk claims into a reproducible test.
- **Validation is separate from decoding.** `Coherence` checks geometry, counts, and layer-table fit without touching point codecs; the fuzz corpus exercises both layers with bounded buffers.
- **No hangs on corrupt input.** Zero-width intervals (impossible on valid streams, possible on corrupt ones) fail via `Ok = False` instead of looping the renormalizer; every byte read/write is bounds-checked. The `fuzz/seeds` corpus drives `File_Info`, `Coherence`, and `Reader` with bounded caps.
- **Proof debt is visible and measured.** Silver is the target and
  `./prove.sh` is the blocking gate for every unit except
  `Laz_Spot.Assembly`, which is flow-verified and tracked in
  `SPECIFICATION.md`. Assembly is the hard case because its five
  decoder contexts stay live across the chunk loops: the 6-10 path
  translated to 38.5 MB of Why3 declarations. Two structural changes
  cut that to 29.8 MB (-23%) without changing behaviour: the nine
  element-by-element layer copies moved into `Copy_Layer`, and every
  codec use constrained to a static-bound subtype (`Codec_2` ..
  `Codec_516`) so array elements no longer carry a dynamic
  discriminant. A full Silver run now terminates at 903/1006 proved
  checks with 68 unproved in 3h15 on this shared machine; previously
  it did not finish in three hours. The remaining obligations are
  offset arithmetic, VLR payload preconditions, and layer-index
  invariants, not the coder core. Earlier variants were measured and
  rejected: fixed `0 .. Max_Symbols` arrays shrink the entity by only
  28% at ~10x context memory, and relaxed initialisation changes
  nothing. The exact remaining checks are listed in `ROADMAP.md`.
- **Root overflow documented.** Same §29 note as `las_spot`: Alire + GPR + CI + planning docs exceed the soft file budget by design.

## Skipped CI jobs

- `container` Trivy: no container image or Helm chart.
- `dynamic` Nyx: no network runtime. The chunk-shape fuzz corpus now exists; Nyx can be revisited if a network-facing harness appears.
- `reliability` Plumbline: no LLM/agent code.

## Rejected

- LAS+LAZ monorepo: rejected, couples stable LAS core to the experimental coder.
- C++ LASzip binding: rejected for v1, clean-room Ada keeps SPARK provability.
- Decoding inside `las_spot`: rejected, detection-only there by design.
