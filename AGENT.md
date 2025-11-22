# HWP/HWPX Viewer – Lightweight macOS-First Design

## Goal
Ultra-light macOS viewer for HWPX (XML-in-zip) with basic text rendering; HWP (binary) support deferred/optional. Bias toward tiny binaries and fast startup.

## User Flows
- Open `.hwpx` via double-click (file association) or `File > Open…`.
- See rendered content (paragraphs/headings/bold/italic); if parsing fails, show bundled preview image or preview text.
- Drag-and-drop file onto the window to load it.

## Architecture
- **Core converter (Rust single binary)**: input `.hwpx` path → outputs JSON: `{ html, title, meta }`.
  - Uses `zip` + streaming XML (`quick-xml`), no dynamic runtime, target size ~1–3 MB, cold start ~tens of ms.
- **Viewer** (SwiftUI macOS app):
  - Uses `WKWebView` to display a local HTML template with injected converter output.
  - Handles open panel, drag/drop, light/dark mode, error banner, and fallback rendering.
- **Bridge**:
  - Call converter via `Process`; read stdout JSON. Bundle Rust binary inside the app.
  - Subprocess isolates crashes/hangs; on iOS a static lib would replace the subprocess approach.
  - Disable remote loads in `WKWebView`; serve content from `about:blank`/data URL only.

## Parsing Strategy (HWPX)
- Read `Contents/section*.xml` with streaming parser (SAX-like) to keep memory small.
- Map `hp:p` → `<p>`; collect `hp:t` text nodes.
- Heading detection: use `styleIDRef`/`header.xml` to map to `<h1-3>` when styles indicate titles.
- Inline styles: map bold/italic/underline when `charPr` flags are set; otherwise plain text.
- Ignore complex objects initially (tables, shapes, equations). Optionally render inline images referenced in `BinData` if easily addressable.
- Sanitization: strip scripts/unknown tags; escape text; whitelist minimal CSS.
- Fallbacks: if parsing errors, use `Preview/PrvImage.png` or `Preview/PrvText.txt` (typically first-page only).

## Minimal HTML Template
- Container max-width ~760px; font `-apple-system`, 16px, 1.6 line height.
- Headings sized down for readability; links inherit color; monospace for pre blocks.
- Inline CSS only; no external assets.

## Error Handling
- Non-zero converter exit → show banner: “Couldn’t parse; showing preview”.
- Log stderr to unified app log for debugging.
- Converter should return structured error codes (parse error, missing file, unsupported feature).

## Performance
- In-memory for normal docs; stream XML to keep usage flat.
- Zip read only; no temp files unless image extraction is added.

## Security
- Ignore `Scripts/*.js` inside HWPX.
- Sanitize HTML before injecting; disable remote loads; no network fetches.
- Disable JavaScript in `WKWebView`; treat document as untrusted input.

## Packaging
- Ship macOS app bundle with embedded Rust converter binary (tiny footprint).
- Include CLI `hwpx2html` for automation/testing (the same Rust binary).
- Codesign/notarize later if distributing broadly.

## Extensibility
- Add HWP (binary) support via optional external converter (e.g., `hwp5txt`/`libhwp`) behind “Install HWP support” prompt.
- Add tables/images rendering by mapping relevant tags.
- Port to iOS/iPadOS by reusing SwiftUI + WKWebView layer.
