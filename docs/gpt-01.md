# HWPX Viewer Design Review

## Goal & Context
- Ultra-light macOS viewer focused on HWPX (XML-in-zip). Binary HWP support is deferred to keep the footprint tiny.
- Gap addressed: Mac lacks a small, fast HWP/HWPX viewer; existing options (e.g., office suites) are heavy.
- Target footprint: ~1–3 MB converter binary, fast startup (tens of milliseconds), no external runtime.

## User Flows & UX
- Open `.hwpx` via double-click (Finder association) or `File > Open…`.
- Drag-and-drop a file onto the window to load it.
- Render text with basic formatting (paragraphs, headings, bold/italic). On parse errors, fall back to the embedded preview image/text with a clear banner (“Couldn’t parse; showing preview”).

## Architecture
- **Rust core converter**: Reads `.hwpx`, streams XML with `quick-xml`, outputs JSON `{ html, title, meta }`. No dynamic runtime; can double as CLI `hwpx2html`.
- **SwiftUI viewer (macOS)**: Uses `WKWebView` to render the HTML template offline (data URL/about:blank). Handles open panel, drag/drop, and light/dark mode.
- **Bridge**: Spawn the Rust binary via `Process`, read stdout JSON. Subprocess isolates crashes/hangs; keep it macOS-only (iOS would need an embedded static lib instead of exec).

## Parsing Strategy (HWPX)
- Stream `Contents/section*.xml` to keep memory low; map `hp:p` → `<p>` and collect `hp:t` text.
- Heading detection via `styleIDRef`/`header.xml` → map to `<h1-3>`.
- Inline styles: bold/italic/underline when `charPr` flags indicate.
- Skip complex objects initially (tables, shapes, equations). Optionally add inline images from `BinData` later.
- Sanitize/escape output; ignore `Scripts/*.js`. On failure, fall back to `Preview/PrvImage.png` or `Preview/PrvText.txt` (typically first-page only).

## HTML Template & Rendering
- Max-width container (~760px); font `-apple-system`, 16px, 1.6 line height.
- Minimal inline CSS; headings scaled; monospace for pre blocks if emitted.
- Content injected directly (data URL/about:blank); no external assets.

## Error Handling & Performance
- Structured errors (parse/missing/unsupported); non-zero exit triggers preview mode with banner.
- Log stderr for diagnostics.
- Streaming parse + tiny binary → low memory and fast cold start; in-memory ZIP read, no temp files unless images added.

## Security
- Ignore embedded scripts/macros; sanitize HTML; disable remote loads and JavaScript in `WKWebView`.
- Treat document as untrusted input; no network access required.

## Packaging
- macOS app bundle includes Rust converter binary; same binary exposed as CLI `hwpx2html` for automation/testing.
- Codesign/notarize for distribution.

## Extensibility & Next Steps
- Add binary HWP support via optional add-on converter (e.g., `libhwp`/`hwp5txt`) without bloating the base app.
- Add tables/images rendering by mapping relevant tags and extracting `BinData`.
- Port to iOS/iPadOS by embedding Rust as a static library and reusing SwiftUI + `WKWebView`.
