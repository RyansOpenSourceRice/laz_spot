# Malformed LAZ seeds

Small mutations of the reference vectors used by `Fuzz_Tests`. Every
seed must be accepted by `File_Info`, `Coherence`, and `Reader` without
an escaping exception or an unbounded loop; `Ok = False` is a valid
outcome.

- `empty.laz`, `short.laz`, `garbage.laz`, `bad_sig.laz` — truncation
  and signature failures.
- `bad_format.laz`, `zero_record_length.laz` — header geometry.
- `truncated_vlr.laz`, `bad_item_version.laz` — Special VLR failures.
- `table_past_eof.laz`, `truncated_chunk.laz` — chunk-table failures.
- `bad_chunk_marker.laz` — adaptive marker inconsistent with the table.
- `huge_count.laz` — header count larger than the decoded chunks; the
  Reader must stop with `Ok = False`, not loop.

The corpus is derived from `tests/vectors/f00.laz` and `f06.laz` only;
no third-party point data is added.
