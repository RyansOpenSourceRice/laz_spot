# laz_spot

[![License](https://img.shields.io/badge/license-Apache--2.0-blue?style=flat-square)](LICENSE)
[![SPARK](https://img.shields.io/badge/SPARK-Silver%20target-orange?style=flat-square)](SPECIFICATION.md)
[![CI](https://img.shields.io/badge/CI-pre--commit%20%7C%20test%20%7C%20OpenGrep-orange?style=flat-square)](.github/workflows/ci.yml)

Independent Ada/SPARK LAZ 1.4 layer on [`las_spot`](https://github.com/RyansOpenSourceRice/las_spot): clean-room decompression for point-cloud data compatible with the publicly available LAZ 1.4 format (OGC 24-070r1).

Scope is LAZ only: Special VLR parameters, item records, chunk/layer decode. LAS parsing (header, VLRs, point formats, validation) lives in `las_spot`, which this crate depends on.

Unofficial implementation. No affiliation with, endorsement by, or ownership claim over the Ada language stewards, AdaCore, ASPRS, OGC, or LAStools/rapidlasso/LASzip authors.

## Status

- PDRF 0-10 item decode, including layered Point14 and the 14.x extras.
- Whole-file assembly (`Laz_Spot.Assembly`) and streaming
  point batches (`Laz_Spot.Reader`).
- Reference-vector E2E for formats 0-10, extra bytes, and
  multi-chunk files, compared byte-for-byte with uncompressed LAS.
- LAZ coherence validation (`Laz_Spot.Coherence`) and a malformed
  chunk-shape fuzz corpus.
- Example tools for inspect, validate, decode-check, and
  `laz_decompress` to a valid LAS 1.4 file.
- Silver proof is a blocking CI gate for every unit except
  `Laz_Spot.Assembly`, which is flow-verified; its remaining proof
  debt is documented in `SPECIFICATION.md`.

## Install

Not yet published to the Alire index. Use from local checkouts (siblings side by side):

```sh
git clone https://github.com/RyansOpenSourceRice/las_spot.git
git clone https://github.com/RyansOpenSourceRice/laz_spot.git
cd laz_spot
eval "$(alr printenv)"   # picks up the Alire-provided GNAT/GPRbuild
alr build                # las_spot resolves via the dev path pin
```

Alire publication (`alr publish`, after `las_spot`) is tracked in `ROADMAP.md`; the `alire.toml` at the root is index-ready apart from the dev-only `[[pins]]` section, which is dropped at publish time.

## API surface

- `Laz_Spot.File_Info` — LAZ marker discovery, compression-bit
  normalization, Special VLR parameters, item list.
- `Laz_Spot.Assembly` — validated item layout plus whole-buffer
  chunk-to-point assembly.
- `Laz_Spot.Reader` — streaming decompression over `Las_Spot.IO`:
  `Open`, `Next_Points`, `Done`, caller-sized chunk capacity.
- `Laz_Spot.Coherence` — header/VLR/compressor/chunk-table/layer
  coherence report for validation tools.
- `Laz_Spot.Special_Vlr`, `.Chunks`, `.Framing`, `.Arithmetic`,
  `.Integers`, and the item packages (`.Point10`, `.Point14`,
  `.Gpstime`, `.Rgb`/`.Rgb14`, `.Byte_Item`/`.Byte14`,
  `.Wave13`/`.Wave14`).

## Minimal example

```ada
with Las_Spot.Types; use Las_Spot.Types;
with Laz_Spot.File_Info;
with Laz_Spot.Reader;

procedure Decode is
   Info : Laz_Spot.File_Info.Info;
   Ok   : Boolean := True;
   R    : Laz_Spot.Reader.Reader
     (Max_Chunk_Bytes  => 2_000_000,
      Max_Chunk_Points => 50_000,
      Max_Table_Bytes  => 1_000_000,
      Max_Point_Bytes  => 15_550_000);
   Buf  : Byte_Buffer (0 .. 65_535) := [others => 0];
   Got  : Natural;
begin
   Laz_Spot.File_Info.Read ("points.laz", Info, Ok);
   Laz_Spot.Reader.Open ("points.laz", R, Ok);
   while Ok loop
      Laz_Spot.Reader.Next_Points (R, Buf, Got, Ok);
      exit when not Ok or else Got = 0;
      --  Buf (0 .. Got * Info.Header.Point_Rec_Length - 1)
      --  holds the next uncompressed LAS records.
   end loop;
end Decode;
```

The `Reader` object is large because it owns the chunk and point
buffers; in a real program allocate it on the heap when the
discriminants are not small.

Full contract in `SPECIFICATION.md`. Design rationale in `DESIGN.md`.

## Examples

```sh
eval "$(alr printenv)"
cd examples
alr build
./bin/laz_info ../tests/vectors/f06.laz
./bin/laz_validate ../tests/vectors/*.laz
./bin/laz_decode ../tests/vectors/f10.laz
./bin/laz_decompress ../tests/vectors/f10.laz /tmp/f10.las
```

See `examples/README.md` for the tool contracts.

## Test vectors

`tests/vectors/` contains small LASzip-written LAS/LAZ pairs for
formats 0-10, an extra-bytes pair, and an EVLR pair. Provenance,
generator source,
and SHA-256 hashes are recorded in `tests/vectors/README.md`.

## Development

Prerequisites: [Alire](https://alire.ada.dev) with a GNAT + GPRbuild
toolchain (`alr toolchain --select`). Then one command does everything
the CI `test` job does:

```sh
./check.sh   # library, tests/E2E/fuzz, examples, example smoke tests
```

`./prove.sh` proves each `laz_spot` unit at Silver (`--level=2`,
`--checks-as-errors=on`, bounded steps/time) and is a blocking CI job.
`Laz_Spot.Assembly` is flow-verified there; its Silver run is
documented debt (see `SPECIFICATION.md`). `PROVE_SILVER_ALL=1
./prove.sh` attempts the full run including that unit.
