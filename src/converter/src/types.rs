use serde::Serialize;

#[derive(Serialize)]
pub struct Meta {
    pub paragraphs: usize,
    pub fallback: bool,
}

#[derive(Serialize)]
pub struct Output {
    pub html: String,
    pub title: Option<String>,
    pub meta: Meta,
}
