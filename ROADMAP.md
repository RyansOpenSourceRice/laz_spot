# Roadmap

Living direction doc. Updated as part of the change that shifts direction.

## Now (laz_spot v0.1)

- LAZ Special VLR decode + item validation, SPARK Silver, AUnit + E2E vectors.
- Arithmetic core + integer compressor (encode + decode), round-trip tested.
- Chunk table decode (adaptive + non-adaptive) + chunk offset math.
- las_spot path dependency (dev pin; index dependency at publish).
- Alire publish-ready metadata, tagged `v0.1.0`.

## Next

- Chunk payload framing: first-record split per item, layer table
  decode for formats 6-10 (R1 11.7).
- Item layer decode, starting with Point10 (R1 13.1).
- Layered decode for PDRF 6-10.
- Streaming point decompression API over `Las_Spot.IO` geometry.
- `laz validate` coherence checks + fuzz corpus for chunk shapes.
- Example tools; publish `las_spot` then `laz_spot` to the Alire index.

## Non-goals

- No LAS parsing here (that is `las_spot`).
- No LAZ writing in v0.1.
- No reprojection, tiling, or viewer.
- No premium tier.
