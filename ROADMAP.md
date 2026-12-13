# Roadmap

Living direction doc. Updated as part of the change that shifts direction.

## Now (laz_spot v0.1)

- LAZ Special VLR decode + item validation, AUnit + E2E vectors.
- Arithmetic core + integer compressor (encode + decode), round-trip tested.
- Chunk table decode (adaptive + non-adaptive) + chunk offset math.
- Chunk payload framing: first-record split, layer-table decode
  for formats 6-10 (Table 32).
- Point10-item decode (R1 13.1) with encode mirror for tests.
- GPSTime11-item decode (R1 13.2) with encode mirror for tests.
- RGB12-item decode (R1 13.3) with encode mirror for tests.
- Byte-item (13.4) and Wavepacket13-item (13.5) decode.
- Point14-item decode (R1 14.1) with encode mirror for tests.
- RGB14 / RGBNIR14 / Byte14 / Wavepacket14 (R1 14.2-14.5).
- Chunk-to-point assembly (`Laz_Spot.Assembly`) for first records +
  layer payloads into flat LAS records.
- End-to-end decode of LASzip reference files for formats 0-10,
  extra bytes, and multi-chunk files (`tests/vectors`, byte-for-byte).
- Layered decode for PDRF 6-10.
- Streaming point decompression API over `Las_Spot.IO` geometry
  (`Laz_Spot.Reader`) with caller-sized chunk capacity.
- `Laz_Spot.Coherence` validation plus `fuzz/seeds` chunk-shape corpus.
- Example tools: `laz_info`, `laz_validate`, `laz_decode`,
  `laz_decompress`.
- las_spot path dependency (dev pin; index dependency at publish).
- Alire publish-ready metadata, tagged `v0.1.0`.

## Next

- Publish `las_spot` then `laz_spot` to the Alire index (operator-only;
  outside the v0.1 implementation gate).
- Clear the `Laz_Spot.Assembly` Silver proof debt so the gate covers
  it too. Status (2026-12-12): `Copy_Layer` plus static-bound codec
  subtypes take the 6-10 entity from 38.5 MB to 29.8 MB (-23%), and a
  full run now terminates at 903/1006 checks with 68 unproved in
  3h15 (shared machine). The remaining work, in order:
  1. checked-add helper for `FPos + Off` and `Off + k` so the offset
     arithmetic carries a proved guard instead of a config invariant;
  2. `Payload_Complete`/`Header_Length` preconditions on the local
     chunk decoders and their callers, plus `Points'First = 0`;
  3. loop invariants for the rebuild offsets (`Off <= Rec_Len`) and
     the layer index (`L <= Sizes'Last`), including the `Byte_N`
     maximum;
  4. re-prove the two chunk decoders at `--timeout=60 --steps=200000`
     (the hardest proved check already needs 13 s), then the unit.
  If the last step still does not fit the 180-minute CI budget, split
  the two chunk decoders into child packages and prove them in
  parallel.
- Make the proof gate independent of gnatprove 16.2.0 (an intermediate
  SPARK build) by retiring the layer-buffer `Buf'First = 0`
  preconditions, either through First-agnostic primitive contracts or
  the same discriminant-free codec work.
- Revisit additional regression vectors for third-party writer quirks
  as they are reported.

## Non-goals

- No LAS parsing here (that is `las_spot`).
- No LAZ writing in v0.1.
- No reprojection, tiling, or viewer.
- No premium tier.
