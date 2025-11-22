use base64::engine::general_purpose::STANDARD as BASE64;
use base64::Engine;
use cfb::CompoundFile;
use std::fs::File;
use std::io::{Read, Seek};
use std::path::Path;

use crate::types::{Meta, Output};
use crate::utils::escape_html;

pub fn convert_hwp(path: &Path) -> Result<Output, Box<dyn std::error::Error>> {
    // HWP (OLE) files don't expose full markup here; we fall back to the bundled preview.
    let mut file = File::open(path)?;
    let mut ole = CompoundFile::open(&mut file)?;

    if let Some(text) = read_hwp_preview_text(&mut ole)? {
        let paragraphs = normalize_paragraphs(&text);
        let mut html = String::new();
        html.push_str("<p class='fallback-note'>Preview text fallback (HWP)</p>");
        html.push_str("<pre class='fallback-pre' style='white-space:pre-wrap;font-family:ui-monospace,Menlo,monospace;line-height:1.5;background:#f8f8f8;border-radius:12px;padding:12px;border:1px solid #eee;'>");
        html.push_str(&escape_html(text.trim_end()));
        html.push_str("</pre>");

        return Ok(Output {
            html,
            title: None,
            meta: Meta {
                paragraphs: paragraphs.len(),
                fallback: true,
            },
        });
    }

    if let Some(image_b64) = read_hwp_preview_image(&mut ole)? {
        let mut html = String::new();
        html.push_str("<p class='fallback-note'>Preview image fallback (HWP)</p>");
        html.push_str("<img alt='Preview' style='max-width:100%;height:auto;border-radius:12px;box-shadow:0 10px 30px rgba(0,0,0,0.15);' src='data:image/png;base64,");
        html.push_str(&image_b64);
        html.push_str("'/>");

        return Ok(Output {
            html,
            title: None,
            meta: Meta {
                paragraphs: 0,
                fallback: true,
            },
        });
    }

    Err("No preview text or image found in .hwp file".into())
}

fn normalize_paragraphs(text: &str) -> Vec<String> {
    let mut paragraphs = Vec::new();
    let mut current = String::new();

    for line in text.lines() {
        if line.trim().is_empty() {
            if !current.trim().is_empty() {
                paragraphs.push(current.trim().to_string());
                current.clear();
            }
        } else {
            if !current.is_empty() {
                current.push(' ');
            }
            current.push_str(line.trim());
        }
    }

    if !current.trim().is_empty() {
        paragraphs.push(current.trim().to_string());
    }

    if paragraphs.is_empty() && !text.trim().is_empty() {
        paragraphs.push(text.trim().to_string());
    }

    paragraphs
}

fn read_hwp_preview_text<R: Read + Seek>(
    ole: &mut CompoundFile<R>,
) -> Result<Option<String>, Box<dyn std::error::Error>> {
    if !ole.exists("PrvText") {
        return Ok(None);
    }

    let mut stream = ole.open_stream("PrvText")?;
    let mut buf = Vec::new();
    stream.read_to_end(&mut buf)?;

    let Some(decoded) = decode_preview_text(&buf) else {
        return Ok(None);
    };

    let trimmed = decoded.trim();
    if trimmed.is_empty() {
        return Ok(None);
    }

    Ok(Some(trimmed.to_string()))
}

fn read_hwp_preview_image<R: Read + Seek>(
    ole: &mut CompoundFile<R>,
) -> Result<Option<String>, Box<dyn std::error::Error>> {
    if !ole.exists("PrvImage") {
        return Ok(None);
    }

    let mut stream = ole.open_stream("PrvImage")?;
    let mut buf = Vec::new();
    stream.read_to_end(&mut buf)?;
    if buf.is_empty() {
        return Ok(None);
    }

    Ok(Some(BASE64.encode(buf)))
}

fn decode_preview_text(bytes: &[u8]) -> Option<String> {
    if bytes.is_empty() {
        return None;
    }

    if bytes.len() >= 2 && bytes[0] == 0xFF && bytes[1] == 0xFE {
        let utf16: Vec<u16> = bytes[2..]
            .chunks(2)
            .map(|c| u16::from_le_bytes([c[0], *c.get(1).unwrap_or(&0)]))
            .collect();
        return Some(String::from_utf16_lossy(&utf16));
    }

    if bytes.len() >= 2 && bytes[0] == 0xFE && bytes[1] == 0xFF {
        let utf16: Vec<u16> = bytes[2..]
            .chunks(2)
            .map(|c| u16::from_be_bytes([c[0], *c.get(1).unwrap_or(&0)]))
            .collect();
        return Some(String::from_utf16_lossy(&utf16));
    }

    if bytes.len() % 2 == 0 && bytes.iter().any(|b| *b == 0) {
        let utf16: Vec<u16> = bytes
            .chunks(2)
            .map(|c| u16::from_le_bytes([c[0], *c.get(1).unwrap_or(&0)]))
            .collect();
        let decoded = String::from_utf16_lossy(&utf16);
        if decoded.trim_matches('\u{0}').len() > 0 {
            return Some(decoded);
        }
    }

    String::from_utf8(bytes.to_vec()).ok()
}
