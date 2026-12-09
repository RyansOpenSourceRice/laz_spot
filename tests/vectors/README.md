# LAZ test vectors

Small, deterministic LAS 1.4 / LAZ 1.4 pairs used by `E2E_Tests` and
`Reader_Tests`. Each `fNN.laz` is compared byte-for-byte with its
`fNN.las` reference after decompression. `extra.laz` exercises the
legacy compressed point format 3 with an extra-bytes item.

## Provenance

- `f00` .. `f10`: written by the LASzip reference C++ writer
  (`LASzip` master, `liblaszip` 8.0.6), 23 points, 8 points per chunk.
  The same point data is written uncompressed to `fNN.las`.
  `tests/vectors/generate.cpp` is the exact generator source. Build
  it against LASzip and run:

  ```sh
  ./gen FORMAT 23 8 OUTBASE
  ```

  `OUTBASE.laz` and `OUTBASE.las` are written together. Formats 4/5
  cover Wavepacket13; formats 9/10 cover Wavepacket14.
- `extra.laz` / `extrabytes.las`: from the laspy test corpus
  (`tests/data/extra.laz` and `tests/data/extrabytes.las`,
  laspy 2.7.0). The LAZ file uses format 3, compressor 2, and a
  Byte item for the extra bytes.

The `.laz` point-format byte retains the LAZ compression bits
(0x80 | logical format). `Laz_Spot.File_Info` normalizes those bits;
the vectors are otherwise unmodified.

## Hashes

See `SHA256SUMS`.

- `evlr.laz` / `evlr.las`: LAS 1.4 format 6 with two VLRs and an
  EVLR, from the laspy test corpus (`tests/data/1_4_w_evlr.*`,
  laspy 2.7.0). Used to exercise EVLR copying in `laz_decompress`.
