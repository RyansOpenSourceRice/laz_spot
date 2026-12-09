# THIRD_PARTY_NOTICES.md

Runtime dependency (sibling crate, Apache-2.0):

- `las_spot` (LAS 1.4 core) — same steward, path-pinned in development,
  Alire-index dependency at publish.

No third-party Ada code vendored as of v0.1.0.

Reference specs (not bundled code):

- OGC LAZ 1.4 Community Standard 24-070r1
- LAZ Specification 1.4 R1 (rapidlasso) — layout tables consulted
- ASPRS LAS 1.4-R15 (via `las_spot`)
- LASzip reference (Apache-2.0, by rapidlasso) — consulted as spec, not vendored.

Test vectors (`tests/vectors`, development data, not shipped code):

- LASzip reference writer (Apache-2.0, rapidlasso/LASzip) generated
  the format 0-10 `.laz`/`.las` pairs. The one-off generator source is
  in `tests/vectors/generate.cpp`.
- `extra.laz` / `extrabytes.las` are from the laspy test corpus
  (BSD-3-Clause, laspy contributors).
- The vectors contain synthetic point data only.
