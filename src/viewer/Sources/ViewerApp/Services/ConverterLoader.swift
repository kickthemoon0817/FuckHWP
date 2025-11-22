import Foundation
import SwiftUI

struct ConverterOutput: Decodable {
    let html: String
    let title: String?
    let meta: ConverterMeta
}

struct ConverterMeta: Decodable {
    let paragraphs: Int
    let fallback: Bool
}

final class ConverterLoader: ObservableObject {
    @Published var state: LoadState = .idle
    @Published var currentTitle: String?

    enum LoadState {
        case idle
        case loading
        case loaded(html: String, meta: ConverterMeta)
        case error(String)
    }

    func loadSample() {
        guard let sample = defaultSampleURL() else {
            state = .error("Sample file not found (looked for ref/ref.hwpx).")
            return
        }
        load(url: sample)
    }

    func load(url: URL) {
        state = .loading
        currentTitle = url.lastPathComponent

        DispatchQueue.global(qos: .userInitiated).async {
            let result = self.runConverter(for: url)
            DispatchQueue.main.async {
                switch result {
                case .success(let output):
                    self.state = .loaded(html: output.html, meta: output.meta)
                    self.currentTitle = output.title ?? url.lastPathComponent
                case .failure(let error):
                    self.state = .error(error.localizedDescription)
                }
            }
        }
    }

    func applyEditedHTML(_ html: String, meta: ConverterMeta) {
        DispatchQueue.main.async {
            self.state = .loaded(html: html, meta: meta)
        }
    }

    private func runConverter(for file: URL) -> Result<ConverterOutput, Error> {
        guard let converterURL = defaultConverterURL() else {
            return .failure(NSError(domain: "converter", code: 1, userInfo: [NSLocalizedDescriptionKey: "Converter binary not found. Build it in src/converter (cargo build)."]))
        }

        let process = Process()
        process.executableURL = converterURL
        process.arguments = [file.path]

        let stdoutPipe = Pipe()
        let stderrPipe = Pipe()
        process.standardOutput = stdoutPipe
        process.standardError = stderrPipe

        do {
            try process.run()
        } catch {
            return .failure(error)
        }

        let stdoutData = stdoutPipe.fileHandleForReading.readDataToEndOfFile()
        let stderrData = stderrPipe.fileHandleForReading.readDataToEndOfFile()

        process.waitUntilExit()

        if process.terminationStatus != 0 {
            let stderrMsg = String(data: stderrData, encoding: .utf8) ?? "Unknown converter error"
            return .failure(NSError(domain: "converter", code: Int(process.terminationStatus), userInfo: [NSLocalizedDescriptionKey: stderrMsg]))
        }

        do {
            let decoded = try JSONDecoder().decode(ConverterOutput.self, from: stdoutData)
            return .success(decoded)
        } catch {
            return .failure(error)
        }
    }

    private func defaultConverterURL() -> URL? {
        let explicit = ProcessInfo.processInfo.environment["HWPX_CONVERTER_PATH"].flatMap { URL(fileURLWithPath: $0) }
        if let explicit {
            return explicit
        }

        let cwd = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        let exeDir = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent()

        let candidates = [
            cwd.appendingPathComponent("src/converter/target/debug/hwpx2html"),
            cwd.appendingPathComponent("src/converter/target/release/hwpx2html"),
            cwd.appendingPathComponent("converter/target/debug/hwpx2html"),
            cwd.appendingPathComponent("converter/target/release/hwpx2html"),
            cwd.appendingPathComponent("../converter/target/debug/hwpx2html"),
            cwd.appendingPathComponent("../converter/target/release/hwpx2html"),
            exeDir.appendingPathComponent("../../../converter/target/debug/hwpx2html"),
            exeDir.appendingPathComponent("../../../converter/target/release/hwpx2html"),
            exeDir.appendingPathComponent("../../../../converter/target/debug/hwpx2html"),
            exeDir.appendingPathComponent("../../../../converter/target/release/hwpx2html")
        ].map { $0.standardizedFileURL }

        return candidates.first { FileManager.default.isExecutableFile(atPath: $0.path) }
    }

    private func defaultSampleURL() -> URL? {
        let envPath = ProcessInfo.processInfo.environment["HWPX_SAMPLE_PATH"].flatMap { URL(fileURLWithPath: $0) }
        if let envPath, FileManager.default.fileExists(atPath: envPath.path) {
            return envPath
        }

        let cwd = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        let exeDir = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent()

        let candidates = [
            cwd.appendingPathComponent("ref/ref.hwpx"),
            cwd.appendingPathComponent("src/ref/ref.hwpx"),
            cwd.appendingPathComponent("../ref/ref.hwpx"),
            cwd.appendingPathComponent("ref/ref2.hwp"),
            cwd.appendingPathComponent("src/ref/ref2.hwp"),
            cwd.appendingPathComponent("../ref/ref2.hwp"),
            exeDir.appendingPathComponent("../../../ref/ref.hwpx"),
            exeDir.appendingPathComponent("../../../../ref/ref.hwpx"),
            exeDir.appendingPathComponent("../../../ref/ref2.hwp"),
            exeDir.appendingPathComponent("../../../../ref/ref2.hwp")
        ].map { $0.standardizedFileURL }

        return candidates.first { FileManager.default.fileExists(atPath: $0.path) }
    }
}
