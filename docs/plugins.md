# Extension/Plug-in Support

The viewer now supports lightweight extensions for editing or augmenting rendered documents without baking the features into the core app. Extensions are discovered at runtime and can inject JavaScript/CSS into the `WKWebView`, request the current document, and hand edited HTML back to the host.

## Where extensions live
- Local workspace (good for development): `plugins/<your-extension>/plugin.json`
- User-level install: `~/Library/Application Support/FuckHWP/Plugins/<your-extension>/plugin.json`
- (Optional) Bundled: `ViewerApp.app/Contents/Resources/Plugins/<your-extension>/plugin.json`

Use the `Extensions` menu in the title bar to reload discovery or open the user plugins folder.

## Manifest shape (`plugin.json`)
```jsonc
{
  "id": "com.example.markdown-editor",
  "name": "Markdown Editing",
  "version": "0.1.0",
  "description": "Turns the preview into an editable Markdown-friendly surface.",
  "capabilities": ["editor"],
  "scripts": [
    {
      "id": "editor-ui",
      "file": "editor.js",
      "injectAt": "documentEnd",
      "allowsMessaging": true
    }
  ]
}
```

- `capabilities`: `editor`, `overlay`, `exporter` (metadata only for now; `editor` gates the editing bridge).
- `scripts`: one or more JS files relative to the plugin folder. They are injected at `documentStart` or `documentEnd`. Set `allowsMessaging` to `true` if the script will talk to the host.

## JS bridge API
- Host → plugin: after a script posts `request-document`, the host calls `window.fuckhwpPlugins.receiveDocument({ html, meta })`.
- Plugin → host: post `commit-html` to send updated HTML back to the viewer.

Example client script snippet:
```js
// Ask the host for the current document
window.webkit?.messageHandlers?.fhwpPlugin?.postMessage({ type: "request-document" });

window.fuckhwpPlugins = {
  receiveDocument(payload) {
    // payload.html is the rendered body string; payload.meta holds paragraphs/fallback flags.
    // Toggle contentEditable or mount your own editor here.
  }
};

function pushEdits(newHtml) {
  window.webkit?.messageHandlers?.fhwpPlugin?.postMessage({
    type: "commit-html",
    html: newHtml
  });
}
```

## Runtime behavior
- JavaScript stays disabled unless at least one enabled extension provides a script. Messaging is only wired when a script requests it via `allowsMessaging`.
- Toggling an extension on/off in the `Extensions` menu rebuilds the web view configuration to add/remove injected scripts.
- Edits sent via `commit-html` replace the current rendered document while keeping the converter metadata intact.
