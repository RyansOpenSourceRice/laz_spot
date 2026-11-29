# Roadmap

Living direction doc. Updated as part of the change that shifts direction.

## Now (laz_spot v0.1)

- LAZ Special VLR decode + item combination checks, SPARK Silver, AUnit + E2E vectors.
- las_spot path dependency (dev pin; index dependency at publish).
- Alire publish-ready metadata, tagged `v0.1.0`.

## Next

- Arithmetic decoder (clean-room, from the published algorithm description).
- Chunk-table decode (chunked compressors) + single-chunk fast path.
- Layered decode for PDRF 6-10.
- Streaming point decompression API over `Las_Spot.IO` geometry.
- `laz validate` coherence checks + fuzz corpus for chunk shapes.
- Example tools; publish `las_spot` then `laz_spot` to the Alire index.

## Non-goals

- No LAS parsing here (that is `las_spot`).
- No LAZ writing in v0.1.
- No reprojection, tiling, or viewer.
- No premium tier.
