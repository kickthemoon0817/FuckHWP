use base64::engine::general_purpose::STANDARD as BASE64;
use base64::Engine;
use quick_xml::events::Event;
use quick_xml::Reader;
use serde::Serialize;
use std::env;
use std::fs::File;
use std::io::Read;
use std::path::Path;
use zip::read::ZipArchive;

#[derive(Serialize)]
struct Meta {
    paragraphs: usize,
    fallback: bool,
}

#[derive(Serialize)]
struct Output {
    html: String,
    title: Option<String>,
    meta: Meta,
}

fn main() {
    let path = env::args().nth(1).unwrap_or_else(|| {
        eprintln!("Usage: hwpx2html <file.hwpx>");
        std::process::exit(1);
    });

    match convert(Path::new(&path)) {
        Ok(out) => {
            let _ = serde_json::to_writer(std::io::stdout(), &out);
        }
        Err(err) => {
            eprintln!("error: {}", err);
            std::process::exit(1);
        }
    }
}

fn convert(path: &Path) -> Result<Output, Box<dyn std::error::Error>> {
    let file = File::open(path)?;
    let mut archive = ZipArchive::new(file)?;

    let mut paragraphs = Vec::new();
    let mut section_names: Vec<String> = archive
        .file_names()
        .filter(|name| name.starts_with("Contents/section") && name.ends_with(".xml"))
        .map(|s| s.to_string())
        .collect();
    section_names.sort();

    for name in section_names {
        let mut file = archive.by_name(&name)?;
        let mut xml = String::new();
        file.read_to_string(&mut xml)?;
        paragraphs.extend(parse_section(&xml));
    }

    let mut fallback_used = false;
    let mut html_body = String::new();

    if paragraphs.is_empty() {
        fallback_used = true;
        if let Some(preview_text) = read_preview_text(&mut archive) {
            html_body.push_str("<p class='fallback-note'>Preview text fallback</p>");
            html_body.push_str("<pre>");
            html_body.push_str(&escape_html(&preview_text));
            html_body.push_str("</pre>");
        } else if let Some(preview_img) = read_preview_image(&mut archive) {
            html_body.push_str("<p class='fallback-note'>Preview image fallback</p>");
            html_body.push_str("<img alt='Preview' style='max-width:100%;height:auto;border-radius:12px;box-shadow:0 10px 30px rgba(0,0,0,0.15);' src='data:image/png;base64,");
            html_body.push_str(&preview_img);
            html_body.push_str("'/>");
        } else {
            html_body.push_str("<p>No content found in this file.</p>");
        }
    } else {
        html_body.push_str("<article>");
        for p in &paragraphs {
            html_body.push_str("<p>");
            html_body.push_str(&escape_html(&p));
            html_body.push_str("</p>");
        }
        html_body.push_str("</article>");
    }

    let output = Output {
        html: html_body,
        title: None,
        meta: Meta {
            paragraphs: paragraphs.len(),
            fallback: fallback_used,
        },
    };

    Ok(output)
}

fn parse_section(xml: &str) -> Vec<String> {
    let mut reader = Reader::from_str(xml);
    reader.trim_text(true);
    let mut buf = Vec::new();
    let mut paragraphs = Vec::new();
    let mut current = String::new();
    let mut in_paragraph = false;

    loop {
        match reader.read_event_into(&mut buf) {
            Ok(Event::Start(e)) => {
                if e.name().as_ref().ends_with(b"p") {
                    in_paragraph = true;
                    current.clear();
                }
            }
            Ok(Event::End(e)) => {
                if e.name().as_ref().ends_with(b"p") {
                    if !current.trim().is_empty() {
                        paragraphs.push(current.trim().to_string());
                    }
                    current.clear();
                    in_paragraph = false;
                }
            }
            Ok(Event::Text(e)) => {
                if in_paragraph {
                    if let Ok(text) = e.unescape() {
                        current.push_str(&text);
                    }
                }
            }
            Ok(Event::Eof) => break,
            Err(_) => break,
            _ => {}
        }
        buf.clear();
    }

    paragraphs
}

fn read_preview_text(
    archive: &mut ZipArchive<File>,
) -> Option<String> {
    let mut file = archive.by_name("Preview/PrvText.txt").ok()?;
    let mut text = String::new();
    file.read_to_string(&mut text).ok()?;
    if text.trim().is_empty() {
        None
    } else {
        Some(text)
    }
}

fn read_preview_image(
    archive: &mut ZipArchive<File>,
) -> Option<String> {
    let mut file = archive.by_name("Preview/PrvImage.png").ok()?;
    let mut buf = Vec::new();
    file.read_to_end(&mut buf).ok()?;
    Some(BASE64.encode(buf))
}

fn escape_html(input: &str) -> String {
    let mut escaped = String::with_capacity(input.len());
    for c in input.chars() {
        match c {
            '&' => escaped.push_str("&amp;"),
            '<' => escaped.push_str("&lt;"),
            '>' => escaped.push_str("&gt;"),
            '"' => escaped.push_str("&quot;"),
            '\'' => escaped.push_str("&#39;"),
            _ => escaped.push(c),
        }
    }
    escaped
}
