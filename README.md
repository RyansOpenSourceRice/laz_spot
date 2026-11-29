# laz_spot

[![License](https://img.shields.io/badge/license-Apache--2.0-blue?style=flat-square)](LICENSE)
[![SPARK](https://img.shields.io/badge/SPARK-Silver-green?style=flat-square)](SPECIFICATION.md)
[![CI](https://img.shields.io/badge/CI-pre--commit%20%7C%20test%20%7C%20OpenGrep-orange?style=flat-square)](.github/workflows/ci.yml)

Independent Ada/SPARK LAZ 1.4 layer on [`las_spot`](https://github.com/RyansOpenSourceRice/las_spot): clean-room decompression for point-cloud data compatible with the publicly available LAZ 1.4 format (OGC 24-070r1).

Scope is LAZ only: Special VLR parameters, item records, chunk/layer decode. LAS parsing (header, VLRs, point formats, validation) lives in `las_spot`, which this crate depends on.

Unofficial implementation. No affiliation with, endorsement by, or ownership claim over the Ada language stewards, AdaCore, ASPRS, OGC, or LAStools/rapidlasso/LASzip authors.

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

## Minimal example

```ada
with Las_Spot.IO;       -- header + VLR walking, from las_spot
with Las_Spot.Validate; -- LAZ-marker detection, from las_spot
with Laz_Spot.Special_Vlr; -- parameter decode, from this crate
```

Full contract in `SPECIFICATION.md`. Design rationale in `DESIGN.md`.

## Development

Prerequisites: [Alire](https://alire.ada.dev) with a GNAT + GPRbuild
toolchain (`alr toolchain --select`). Then one command does everything
the CI `test` job does:

```sh
./check.sh   # library build + tests build + AUnit/E2E run
```
