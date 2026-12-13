# AGENTS.md — laz_spot

This is the validated AI-guidance subset for this repo, plus agent behavior notes. `DESIGN.md` is the why, `SPECIFICATION.md` is the what.

- Ada/SPARK Silver: `SPARK_Mode => On`, `gnatprove --mode=silver --level=2 --checks-as-errors=on`.
- AUnit required alongside proof. E2E with real-structure `.laz` vectors wherever practical; unit-only needs a reason.
- Alire crate at root, tagged releases, Alire-index ready. SemVer. Depends on sibling `las_spot` (`[[depends-on]]` + dev-only path `[[pins]]`, dropped at publish).
- Release cadence: every push is a release. Bump the minor (`v0.<n+1>.0`) in `alire.toml` and `CITATION.cff`, date the `CHANGELOG.md` section, and tag the pushed commit with an annotated `v0.<n+1>.0`.
- Pre-commit gate incl. Betterleaks + Codespell. SAST is OpenGrep. No Trivy/Nyx/Plumbline on this lib — reasons in `DESIGN.md`.
- Arithmetic coder is clean-room Ada from the published algorithm description. No LASzip code, no bindings. Patent-adjacent history stays isolated here, never in `las_spot`.
- Library README is for importing devs: install, minimal example, API surface.
- Neutral tool voice in shipped text. No personhood claims. First-name only Ryan, except `CITATION.cff` which carries the full name by operator direction.
- Disclose assistance with `Co-authored-by:` naming the actual tool used.
- Public API change = `SPECIFICATION.md` delta + `CHANGELOG.md` entry in the same change.
- Never write code a library import already provides. No new schedules on shared runners.
