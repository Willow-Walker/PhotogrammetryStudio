import Foundation
import RealityKit
import SwiftUI
import Observation
import USDZToGLB

@MainActor
@Observable
final class PhotogrammetryProcessor {
    var isProcessing = false
    var progress: Double = 0
    var log: [LogEntry] = []
    var isComplete = false
    var completedOutputURL: URL? = nil
    // for .glb
    var isConverting = false
    var glbOutputURL: URL? = nil
    var webUsdzURL: URL? = nil
    var webGlbURL:  URL? = nil
    
    // MARK: - Private

    private var session: PhotogrammetrySession?
    private var processingTask: Task<Void, Never>?

    // MARK: - Log Entry

    struct LogEntry: Identifiable {
        let id = UUID()
        let timestamp: Date = .now
        let message: String
        let kind: Kind

        enum Kind { case info, warning, error, success }

        var color: Color {
            switch kind {
            case .info:    return .secondary
            case .warning: return .orange
            case .error:   return .red
            case .success: return .green
            }
        }

        var symbol: String {
            switch kind {
            case .info:    return "arrow.right.circle"
            case .warning: return "exclamationmark.triangle"
            case .error:   return "xmark.circle"
            case .success: return "checkmark.circle"
            }
        }
    }

    // MARK: - Public API

    func startProcessing(
        inputURL: URL,
        outputURL: URL,
        detail: PhotogrammetrySession.Request.Detail,
        sampleOrdering: PhotogrammetrySession.Configuration.SampleOrdering,
        featureSensitivity: PhotogrammetrySession.Configuration.FeatureSensitivity,
        exportWebVersion: Bool = false
    ) {
        guard !isProcessing else { return }
        isProcessing = true
        isComplete = false
        progress = 0
        log = []
        completedOutputURL = nil
        glbOutputURL = nil
        webUsdzURL = nil
        webGlbURL = nil

        processingTask = Task {
            await runSession(
                inputURL: inputURL,
                outputURL: outputURL,
                detail: detail,
                sampleOrdering: sampleOrdering,
                featureSensitivity: featureSensitivity
            )

            guard exportWebVersion,
                  FileManager.default.fileExists(atPath: outputURL.path) else { return }

            // Full session complete — now run web version
            let stem   = outputURL.deletingPathExtension().lastPathComponent
            let dir    = outputURL.deletingLastPathComponent()
            let webUsdz = dir.appendingPathComponent("\(stem)-web.usdz")

            appendLog("Starting web-optimised export (medium detail)…", kind: .info)
            isComplete = false
            progress = 0

            await runSession(
                inputURL: inputURL,
                outputURL: webUsdz,
                detail: .medium,
                sampleOrdering: sampleOrdering,
                featureSensitivity: featureSensitivity
            )

            if FileManager.default.fileExists(atPath: webUsdz.path) {
                webUsdzURL = webUsdz
                let webGlb = dir.appendingPathComponent("\(stem)-web.glb")
                appendLog("Converting web version to GLB…", kind: .info)
                do {
                    try USDZToGLBConverter().convert(from: webUsdz, to: webGlb)
                    webGlbURL = webGlb
                    appendLog("Web GLB ready: \(webGlb.lastPathComponent)", kind: .success)
                } catch {
                    appendLog("Web GLB conversion failed: \(error.localizedDescription)", kind: .error)
                }
            }
        }
    }
    
    func cancelProcessing() {
        processingTask?.cancel()
        processingTask = nil
        session = nil
        isProcessing = false
        appendLog("Processing cancelled by user.", kind: .warning)
    }

    // MARK: - Private Session Logic

    private func runSession(
        inputURL: URL,
        outputURL: URL,
        detail: PhotogrammetrySession.Request.Detail,
        sampleOrdering: PhotogrammetrySession.Configuration.SampleOrdering,
        featureSensitivity: PhotogrammetrySession.Configuration.FeatureSensitivity
    ) async {
        guard PhotogrammetrySession.isSupported else {
            appendLog("Object Capture is not supported on this hardware. Requires Apple Silicon or a Mac with a Neural Engine.", kind: .error)
            isProcessing = false
            return
        }

        // Remove any existing output file — PhotogrammetrySession refuses to overwrite
        if FileManager.default.fileExists(atPath: outputURL.path) {
            try? FileManager.default.removeItem(at: outputURL)
        }
        
        var configuration = PhotogrammetrySession.Configuration()
        configuration.sampleOrdering = sampleOrdering
        configuration.featureSensitivity = featureSensitivity

        do {
            let newSession = try PhotogrammetrySession(input: inputURL, configuration: configuration)
            self.session = newSession
            appendLog("Session initialised. Reading images from \(inputURL.lastPathComponent)/…", kind: .info)

            let request = PhotogrammetrySession.Request.modelFile(url: outputURL, detail: detail)
            try newSession.process(requests: [request])
            appendLog("Processing pipeline started.", kind: .info)

            for try await output in newSession.outputs {
                if Task.isCancelled { break }

                switch output {
                case .processingComplete:
                    appendLog("Processing complete.", kind: .success)
                    completedOutputURL = outputURL
                    isComplete = true
                    isProcessing = false
                    return

                case .requestError(_, let error):
                    appendLog("Request error: \(error.localizedDescription)", kind: .error)

                case .requestComplete(_, _):
                    appendLog("Model written to \(outputURL.lastPathComponent).", kind: .success)

                case .requestProgress(_, let fraction):
                    progress = fraction

                case .requestProgressInfo(_, let info):
                    if let remaining = info.estimatedRemainingTime, progress > 0.15 {
                        appendLog("Est. time remaining: \(formatDuration(remaining))", kind: .info)
                    }
                    
                case .inputComplete:
                    appendLog("Image ingestion complete. Building 3D model…", kind: .info)

                case .invalidSample(let id, let reason):
                    appendLog("Invalid sample #\(id): \(reason)", kind: .warning)

                case .skippedSample(let id):
                    appendLog("Skipped sample #\(id).", kind: .warning)

                case .automaticDownsampling:
                    appendLog("Automatic downsampling applied — detail reduced due to memory constraints.", kind: .warning)

                case .processingCancelled:
                    appendLog("Session reported processing cancelled.", kind: .warning)
                    isProcessing = false
                    return

                case .stitchingIncomplete:
                    appendLog("Stitching incomplete — output model may be partial.", kind: .warning)

                @unknown default:
                    appendLog("Unknown session output received.", kind: .warning)
                }
            }
        } catch is CancellationError {
            appendLog("Processing task was cancelled.", kind: .warning)
            isProcessing = false
        } catch {
            appendLog("Error: \(error.localizedDescription)", kind: .error)
            isProcessing = false
        }

        session = nil
    }
    
    // MARK: - .glb converter fns
    func convertToGLB(from usdzURL: URL) {
        isConverting = true
        let glbURL = usdzURL.deletingPathExtension().appendingPathExtension("glb")
        appendLog("Converting to GLB…", kind: .info)

        Task.detached(priority: .userInitiated) {
            do {
                let converter = USDZToGLBConverter()
                try converter.convert(from: usdzURL, to: glbURL)
                await MainActor.run {
                    self.glbOutputURL = glbURL
                    self.appendLog("GLB exported: \(glbURL.lastPathComponent)", kind: .success)
                    self.isConverting = false
                }
            } catch {
                await MainActor.run {
                    self.appendLog("Conversion failed: \(error.localizedDescription)", kind: .error)
                    self.isConverting = false
                }
            }
        }
    }
    
    func loadExisting(usdzURL: URL) {
        log = []
        progress = 1.0
        isComplete = true
        isProcessing = false
        completedOutputURL = usdzURL
        glbOutputURL = nil

        // Check if a GLB already exists alongside the USDZ
        let glbURL = usdzURL.deletingPathExtension().appendingPathExtension("glb")
        if FileManager.default.fileExists(atPath: glbURL.path) {
            glbOutputURL = glbURL
            appendLog("Loaded existing USDZ and GLB.", kind: .success)
        } else {
            appendLog("Loaded existing USDZ. GLB not yet generated.", kind: .info)
        }
    }

    // MARK: - Helpers

    private func appendLog(_ message: String, kind: LogEntry.Kind) {
        log.append(LogEntry(message: message, kind: kind))
    }

    private func formatDuration(_ seconds: TimeInterval) -> String {
        let mins = Int(seconds) / 60
        let secs = Int(seconds) % 60
        return mins > 0 ? "\(mins)m \(secs)s" : "\(secs)s"
    }
}
