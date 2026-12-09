# Examples

Command-line tools showing the `laz_spot` API. They are a separate
Alire crate pinned to the library and `las_spot` by path, so the
published library stays lean.

## Build

From the repository root:

```sh
eval "$(alr printenv)"
cd examples
alr build
```

Binaries land in `examples/bin/`:

- `laz_info FILE.laz` — LAZ Special VLR, format, point count, items.
- `laz_validate FILE.laz [...]` — header/VLR/chunk-table/layer
  coherence. Exit 0 when every file is valid, 1 when any fails,
  2 on missing arguments.
- `laz_decode FILE.laz` — stream every point and print the count
  plus an FNV-1a 64-bit checksum without writing another file.
- `laz_decompress IN.laz OUT.las` — stream-decompress to a valid
  LAS 1.4 file. The LAZ VLR is removed, the compression marker is
  cleared, non-LAZ VLRs/EVLRs are copied, and internal waveform
  packet offsets are preserved.

## Try them

```sh
./bin/laz_info ../tests/vectors/f06.laz
./bin/laz_validate ../tests/vectors/*.laz; echo "exit: $?"
./bin/laz_decode ../tests/vectors/f10.laz
./bin/laz_decompress ../tests/vectors/f10.laz /tmp/f10.las
```
