# Granite Design Notes

This directory holds design documents for the Granite engine. Today
there is only the top-level plan (`../ENGINE.md`). New docs will land
here as the engine moves through its stages.

## Conventions for new docs

- One file per concept (e.g. `layout.md`, `paint.md`, `js-embedding.md`).
- Each doc starts with a **Status** line (proposed / accepted /
  implemented) and a **Last reviewed** date.
- Cross-link to the relevant section of `ENGINE.md`.
- Keep examples in pseudo-code; Rust specifics go in the crate
  itself.

## Planned docs

- `pipeline.md` — the Fetch → CSS → Layout → Paint pipeline and how each
  stage is parallelized.
- `layout.md` — how we use Taffy, what we add, what we upstream.
- `paint.md` — the WGSL paint pass, the compositor (stage 4+), and how
  we avoid CPU fallback.
- `js.md` — Boa (stage 3) vs Deno-V8 (stage 4), embedder model, safety
  boundaries.
- `embedder.md` — Flutter plugin API, MethodChannel surface, FFI vs
  channel tradeoffs.
- `security.md` — same-origin policy, CSP, sandbox model (stage 4+).

If you write a doc, add it to the list above and reference the relevant
ENGINE.md section.
