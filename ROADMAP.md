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
  it too: replace the discriminant-sized codec arrays in the decoder
  contexts with fixed-size storage (or redesign the context state),
  then prove the unit at `--level=2`. The rest of the units are green
  behind the blocking gate.
- Revisit additional regression vectors for third-party writer quirks
  as they are reported.

## Non-goals

- No LAS parsing here (that is `las_spot`).
- No LAZ writing in v0.1.
- No reprojection, tiling, or viewer.
- No premium tier.
