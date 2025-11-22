use base64::engine::general_purpose::STANDARD as BASE64;
use base64::Engine;
use roxmltree::{Document, Node};
use std::fs::File;
use std::io::Read;
use std::path::Path;
use zip::read::ZipArchive;

use crate::types::{Meta, Output};
use crate::utils::escape_html;

pub fn convert_hwpx(path: &Path) -> Result<Output, Box<dyn std::error::Error>> {
    let file = File::open(path)?;
    let mut archive = ZipArchive::new(file)?;

    let mut blocks = Vec::new();
    let mut paragraph_count = 0usize;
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
        let parsed = parse_section(&xml);
        paragraph_count += parsed.paragraphs;
        blocks.extend(parsed.blocks);
    }

    let mut fallback_used = false;
    let mut html_body = String::new();

    if blocks.is_empty() {
        fallback_used = true;
        if let Some(preview_text) = read_hwpx_preview_text(&mut archive) {
            html_body.push_str("<p class='fallback-note'>Preview text fallback</p>");
            html_body.push_str("<pre>");
            html_body.push_str(&escape_html(&preview_text));
            html_body.push_str("</pre>");
        } else if let Some(preview_img) = read_hwpx_preview_image(&mut archive) {
            html_body.push_str("<p class='fallback-note'>Preview image fallback</p>");
            html_body.push_str("<img alt='Preview' style='max-width:100%;height:auto;border-radius:12px;box-shadow:0 10px 30px rgba(0,0,0,0.15);' src='data:image/png;base64,");
            html_body.push_str(&preview_img);
            html_body.push_str("'/>");
        } else {
            html_body.push_str("<p>No content found in this file.</p>");
        }
    } else {
        html_body.push_str("<article>");
        for block in &blocks {
            html_body.push_str(block);
        }
        html_body.push_str("</article>");
    }

    let output = Output {
        html: html_body,
        title: None,
        meta: Meta {
            paragraphs: paragraph_count,
            fallback: fallback_used,
        },
    };

    Ok(output)
}

struct SectionContent {
    blocks: Vec<String>,
    paragraphs: usize,
}

fn parse_section(xml: &str) -> SectionContent {
    let mut content = SectionContent {
        blocks: Vec::new(),
        paragraphs: 0,
    };

    let doc = match Document::parse(xml) {
        Ok(doc) => doc,
        Err(_) => return content,
    };

    let root = doc.root_element();
    for child in root.children().filter(|n| n.is_element()) {
        collect_block(child, &mut content);
    }

    content
}

fn collect_block(node: Node, content: &mut SectionContent) {
    match node.tag_name().name() {
        "p" => {
            if let Some(html) = render_paragraph(&node) {
                content.paragraphs += 1;
                content.blocks.push(html);
            }
        }
        "tbl" => {
            if let Some((html, paras)) = render_table(&node) {
                content.paragraphs += paras;
                content.blocks.push(html);
            }
        }
        _ => {
            for child in node.children().filter(|n| n.is_element()) {
                collect_block(child, content);
            }
        }
    }
}

fn render_paragraph(node: &Node) -> Option<String> {
    let text = collect_text(node);
    if text.trim().is_empty() {
        return None;
    }

    Some(format!("<p>{}</p>", render_text(&text)))
}

fn render_table(node: &Node) -> Option<(String, usize)> {
    let mut html = String::from(
        "<table class='hwpx-table' style='border-collapse:collapse;width:100%;margin:12px 0;border:1px solid #e6e6e6;border-radius:12px;overflow:hidden;'>",
    );
    let mut paragraphs = 0usize;
    let mut has_rows = false;

    for row in node
        .children()
        .filter(|n| n.is_element() && n.tag_name().name() == "tr")
    {
        has_rows = true;
        html.push_str("<tr>");
        for cell in row.children().filter(|c| {
            c.is_element() && (c.tag_name().name() == "tc" || c.tag_name().name() == "td")
        }) {
            let (cell_html, paras) = render_table_cell(&cell);
            paragraphs += paras;
            html.push_str(&cell_html);
        }
        html.push_str("</tr>");
    }

    html.push_str("</table>");

    if has_rows {
        Some((html, paragraphs))
    } else {
        None
    }
}

fn render_table_cell(cell: &Node) -> (String, usize) {
    let mut paragraphs = 0usize;
    let mut parts = Vec::new();

    for p in cell
        .descendants()
        .filter(|n| n.is_element() && n.tag_name().name() == "p")
    {
        if let Some(html) = render_paragraph(&p) {
            paragraphs += 1;
            parts.push(html);
        }
    }

    if parts.is_empty() {
        let text = collect_text(cell);
        if !text.trim().is_empty() {
            paragraphs += 1;
            parts.push(format!("<p>{}</p>", render_text(&text)));
        }
    }

    let colspan = cell.attribute("colSpan").or_else(|| cell.attribute("colspan"));
    let rowspan = cell.attribute("rowSpan").or_else(|| cell.attribute("rowspan"));

    let mut html = String::from("<td");
    if let Some(span) = colspan {
        html.push_str(" colspan=\"");
        html.push_str(&escape_html(span));
        html.push('"');
    }
    if let Some(span) = rowspan {
        html.push_str(" rowspan=\"");
        html.push_str(&escape_html(span));
        html.push('"');
    }
    html.push_str(" style='border:1px solid #e6e6e6;padding:8px;vertical-align:top;white-space:pre-wrap;background:#fff;'>");

    if parts.is_empty() {
        html.push_str("&nbsp;");
    } else {
        for part in &parts {
            html.push_str(part);
        }
    }

    html.push_str("</td>");
    (html, paragraphs)
}

fn collect_text(node: &Node) -> String {
    let mut buf = String::new();
    collect_text_into(node, &mut buf);
    buf
}

fn collect_text_into(node: &Node, buf: &mut String) {
    match node.node_type() {
        roxmltree::NodeType::Text => {
            buf.push_str(node.text().unwrap_or(""));
        }
        roxmltree::NodeType::Element => {
            let name = node.tag_name().name();
            if name == "t" || name == "sym" {
                if let Some(text) = node.text() {
                    buf.push_str(text);
                }
            } else {
                for child in node.children() {
                    collect_text_into(&child, buf);
                }
            }
        }
        _ => {}
    }
}

fn render_text(text: &str) -> String {
    let replaced = text.replace('\t', "    ");
    let escaped = escape_html(&replaced);
    escaped.replace('\n', "<br/>")
}

fn read_hwpx_preview_text(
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

fn read_hwpx_preview_image(
    archive: &mut ZipArchive<File>,
) -> Option<String> {
    let mut file = archive.by_name("Preview/PrvImage.png").ok()?;
    let mut buf = Vec::new();
    file.read_to_end(&mut buf).ok()?;
    Some(BASE64.encode(buf))
}
