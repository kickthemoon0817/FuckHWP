use std::path::Path;

use crate::formats::{convert_hwp, convert_hwpx};
use crate::types::Output;

pub fn convert(path: &Path) -> Result<Output, Box<dyn std::error::Error>> {
    let ext = path
        .extension()
        .and_then(|e| e.to_str())
        .map(|s| s.to_ascii_lowercase());

    if matches!(ext.as_deref(), Some("hwp")) {
        return convert_hwp(path);
    }

    convert_hwpx(path)
}
