CONVERTER_DIR := src/converter
VIEWER_DIR := src/viewer
CONVERTER_BIN := $(CONVERTER_DIR)/target/release/hwpx2html
SWIFT_FLAGS := -Xswiftc -parse-as-library

.PHONY: all converter viewer viewer-run clean

all: converter viewer

converter:
	@cd $(CONVERTER_DIR) && cargo build --release

viewer:
	@cd $(VIEWER_DIR) && swift build -c release $(SWIFT_FLAGS)

viewer-run: converter
	@cd $(VIEWER_DIR) && HWPX_CONVERTER_PATH=$(abspath $(CONVERTER_BIN)) swift run -c release $(SWIFT_FLAGS)

clean:
	@cd $(CONVERTER_DIR) && cargo clean
	@cd $(VIEWER_DIR) && swift package clean
