PDFBox is the PDF rendering engine that powers Colibry PDF.

The current build is stage 0 (foundation). The Kotlin `PdfPlatformView`
wraps `PDDocument` + `PDFRenderer` and the Dart side has a working
reader with open, navigate, zoom, and jump-to-page.

To follow the plan, read [PDFBOX.md](PDFBOX.md). The next piece of
work is text search (stage 1), then outlines and bookmarks (stage 2).
