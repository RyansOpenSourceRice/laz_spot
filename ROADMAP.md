# Roadmap

Living direction doc. Updated as part of the change that shifts direction.

## Now (laz_spot v0.1)

- LAZ Special VLR decode + item validation, SPARK Silver, AUnit + E2E vectors.
- Arithmetic core + integer compressor (encode + decode), round-trip tested.
- Chunk table decode (adaptive + non-adaptive) + chunk offset math.
- Chunk payload framing: first-record split, layer-table decode
  for formats 6-10 (Table 32).
- Point10-item decode (R1 13.1) with encode mirror for tests.
- GPSTime11-item decode (R1 13.2) with encode mirror for tests.
- RGB12-item decode (R1 13.3) with encode mirror for tests.
- las_spot path dependency (dev pin; index dependency at publish).
- Alire publish-ready metadata, tagged `v0.1.0`.

## Next

- Remaining 0-5 items: Byte (13.4), Wavepacket13 (13.5).
- Point14-family items with 4-context machinery (R1 12.2/14.1).
- Layered decode for PDRF 6-10.
- Streaming point decompression API over `Las_Spot.IO` geometry.
- `laz validate` coherence checks + fuzz corpus for chunk shapes.
- Example tools; publish `las_spot` then `laz_spot` to the Alire index.

## Non-goals

- No LAS parsing here (that is `las_spot`).
- No LAZ writing in v0.1.
- No reprojection, tiling, or viewer.
- No premium tier.
