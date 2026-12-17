# PDFBox design notes

This directory holds design documents for the PDFBox engine. Today
there is only the top-level plan (`../PDFBOX.md`). New docs will land
here as the engine moves through its stages.

## Planned docs

- `text.md` — text extraction pipeline (PDFTextStripper, position
  metadata, search ranking).
- `outline.md` — outline/bookmark architecture, persistence model.
- `forms.md` — PDF form rendering, focus, save.
- `signatures.md` — PKCS#7 signing, AndroidKeyStore, signature
  validation.
- `cache.md` — pre-render of adjacent pages, bitmap cache eviction,
  memory cap.
- `embedder.md` — Flutter plugin API, MethodChannel surface, future
  FFI path for the Rust engine.

If you write a doc, add it to the list above.
