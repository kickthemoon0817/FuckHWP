mod convert;
mod formats;
mod types;
mod utils;

use crate::convert::convert;
use std::env;
use std::path::Path;

fn main() {
    let path = env::args().nth(1).unwrap_or_else(|| {
        eprintln!("Usage: hwpx2html <file.hwpx|file.hwp>");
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
