import SwiftUI
import RealityKit
import UniformTypeIdentifiers

struct ContentView: View {

    @State private var processor = PhotogrammetryProcessor()

    // File selection
    @State private var inputURL: URL? = nil
    @State private var outputURL: URL? = nil
    private enum ActivePicker { case inputFolder, existingUSDZ, posterImage }
    @State private var activePicker: ActivePicker? = nil
    @State private var posterURL: URL? = nil

    // Options — sensible defaults for a stone ruin like Whitby Abbey
    @State private var detail: PhotogrammetrySession.Request.Detail = .full
    @State private var exportWebVersion: Bool = true
    @State private var sampleOrdering: PhotogrammetrySession.Configuration.SampleOrdering = .sequential
    @State private var featureSensitivity: PhotogrammetrySession.Configuration.FeatureSensitivity = .normal

    // for the html snippet generation
    @AppStorage("serverBaseURL") private var serverBaseURL: String = "https://your-website-here/3d-models/"
    @State private var snippetVariant: SnippetVariant = .withAR
    @State private var snippetCopied: Bool = false

    enum SnippetVariant: String, CaseIterable, Identifiable {
        case basic    = "Basic"
        case withAR   = "With AR"
        case withPoster = "With Poster"
        var id: String { rawValue }
    }
    
    private var canProcess: Bool {
        inputURL != nil && outputURL != nil && !processor.isProcessing
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            headerBar
            Divider()
            mainContent
            Divider()
            footerBar
        }
        .frame(minWidth: 580, idealWidth: 640, maxWidth: 720, minHeight: 400)
        .fileImporter(
            isPresented: Binding(
                get: { activePicker != nil },
                set: { _ in }
            ),
            allowedContentTypes: activePicker == .existingUSDZ
                ? [UTType(filenameExtension: "usdz") ?? .data]
                : activePicker == .posterImage
                    ? [.jpeg, .png, .heic]
                    : [.folder],
            allowsMultipleSelection: false
        ) { result in
            defer { activePicker = nil }
            guard case .success(let urls) = result, let url = urls.first else { return }
            _ = url.startAccessingSecurityScopedResource()
            switch activePicker {
            case .inputFolder:
                inputURL = url
            case .existingUSDZ:
                outputURL = url
                processor.loadExisting(usdzURL: url)
            case .posterImage:
                posterURL = url
            case nil:
                break
            }
        }
    }

    // MARK: - Header

    private var headerBar: some View {
        HStack(spacing: 14) {
            Image(nsImage: NSImage(named: "AppIcon") ?? NSImage())
                .resizable()
                .scaledToFit()
                .frame(width: 44, height: 44)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            
            // In headerBar, update the subtitle Text:
            VStack(alignment: .leading, spacing: 2) {
                Text("Photogrammetry Studio")
                    .font(.title2.bold())
                HStack(spacing: 6) {
                    Text("Reconstruct 3D USDZ models from photo sets.")
                    if let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String {
                        Text("v\(version)")
                            .foregroundStyle(.tertiary)
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            
            Spacer()
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
    }

    // MARK: - Main Content

    private var mainContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                filesSection
                optionsSection
                if processor.isProcessing || processor.isComplete || processor.progress > 0 {
                    progressSection
                }
                if !processor.log.isEmpty {
                    logSection
                }
                if processor.isComplete {
                    snippetSection
                }
            }
            .padding(20)
        }
    }

    // MARK: - Files Section

    private var filesSection: some View {
        GroupBox {
            VStack(spacing: 10) {
                filePickerRow(
                    label: "Input Folder",
                    icon: "photo.stack.fill",
                    url: inputURL,
                    placeholder: "Select folder of images…"
                ) {
                    activePicker = .inputFolder
                }

                Divider()

                filePickerRow(
                    label: "Output File",
                    icon: "cube.fill",
                    url: outputURL,
                    placeholder: "Choose save location for .usdz…"
                ) {
                    selectOutputFile()
                }
                
                Divider()

                filePickerRow(
                    label: "Poster Image",
                    icon: "photo",
                    url: posterURL,
                    placeholder: "Optional: shown while 3D model loads…"
                ) {
                    activePicker = .posterImage
                }
            }
            .padding(4)
        } label: {
            Label("Files", systemImage: "folder.fill")
                .font(.headline)
        }
    }

    private func filePickerRow(
        label: String,
        icon: String,
        url: URL?,
        placeholder: String,
        action: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .foregroundStyle(url != nil ? Color.accentColor : .secondary)
                .frame(width: 20)

            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if let url {
                    Text(url.path)
                        .font(.system(.caption, design: .monospaced))
                        .lineLimit(1)
                        .truncationMode(.head)
                } else {
                    Text(placeholder)
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(.tertiary)
                }
            }

            Spacer()

            Button(url != nil ? "Change…" : "Choose…", action: action)
                .disabled(processor.isProcessing)
                .controlSize(.small)
        }
    }

    // MARK: - Options Section

    private var optionsSection: some View {
        GroupBox {
            VStack(spacing: 8) {
                optionRow(
                    label: "Detail Level",
                    hint: detailHint,
                    icon: "slider.horizontal.3"
                ) {
                    Picker("", selection: $detail) {
                        Text("Preview").tag(PhotogrammetrySession.Request.Detail.preview)
                        Text("Reduced").tag(PhotogrammetrySession.Request.Detail.reduced)
                        Text("Medium").tag(PhotogrammetrySession.Request.Detail.medium)
                        Text("Full").tag(PhotogrammetrySession.Request.Detail.full)
                        Text("Raw").tag(PhotogrammetrySession.Request.Detail.raw)
                    }
                    .labelsHidden()
                }
                
                Divider()

                optionRow(
                    label: "Export web version",
                    hint: detail == .medium
                        ? "Using medium detail already — no separate web export needed."
                        : "Also export a medium-detail -web.usdz and -web.glb (~20-40MB) for embedding.",
                    icon: "globe"
                ) {
                    Toggle("", isOn: $exportWebVersion)
                        .labelsHidden()
                        .disabled(detail == .medium)
                }

                Divider()

                optionRow(
                    label: "Sample Ordering",
                    hint: "Sequential is faster if photos were taken in a continuous sweep.",
                    icon: "arrow.triangle.2.circlepath"
                ) {
                    Picker("", selection: $sampleOrdering) {
                        Text("Unordered").tag(PhotogrammetrySession.Configuration.SampleOrdering.unordered)
                        Text("Sequential").tag(PhotogrammetrySession.Configuration.SampleOrdering.sequential)
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                }

                Divider()

                optionRow(
                    label: "Feature Sensitivity",
                    hint: "Use High for low-texture subjects — smooth stone, plain surfaces.",
                    icon: "eye.fill"
                ) {
                    Picker("", selection: $featureSensitivity) {
                        Text("Normal").tag(PhotogrammetrySession.Configuration.FeatureSensitivity.normal)
                        Text("High").tag(PhotogrammetrySession.Configuration.FeatureSensitivity.high)
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                }
            }
            .padding(4)
        } label: {
            Label("Options", systemImage: "gearshape.fill")
                .font(.headline)
        }
        .disabled(processor.isProcessing)
    }

    private var detailHint: String {
        switch detail {
        case .preview:  return "Fastest. Very low-poly mesh — useful for a quick sanity check."
        case .reduced:  return "Low-poly mesh with basic texture."
        case .medium:   return "Balanced quality and processing time."
        case .full:     return "High-poly mesh with full-resolution texture. Recommended."
        case .raw:      return "Unprocessed point cloud and mesh data."
        case .custom:   return "Custom detail level."
        @unknown default: return ""
        }
    }

    private func optionRow<Content: View>(
        label: String,
        hint: String,
        icon: String,
        @ViewBuilder control: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Image(systemName: icon)
                    .foregroundStyle(.secondary)
                    .frame(width: 18)
                Text(label)
                    .frame(minWidth: 160, alignment: .leading)
                Spacer()
                control()
                    .frame(width: 200, alignment: .trailing)  // ← all controls same width
            }
            Text(hint)
                .font(.caption)
                .foregroundStyle(.tertiary)
                .padding(.leading, 26)
        }
    }
    
    // MARK: - Progress Section

    private var progressSection: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(processor.isComplete ? "Complete" : "Processing…")
                        .font(.headline)
                    Spacer()
                    Text("\(Int(processor.progress * 100))%")
                        .font(.system(.body, design: .monospaced).monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                ProgressView(value: processor.progress)
                    .progressViewStyle(.linear)
                    .tint(processor.isComplete ? .green : .accentColor)
                    .animation(.easeInOut, value: processor.progress)
            }
            .padding(4)
        } label: {
            Label("Progress", systemImage: "chart.bar.fill")
                .font(.headline)
        }
    }

    // MARK: - Log Section

    private var logSection: some View {
        GroupBox {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 5) {
                        ForEach(processor.log) { entry in
                            HStack(alignment: .top, spacing: 8) {
                                Image(systemName: entry.symbol)
                                    .font(.system(size: 11))
                                    .foregroundStyle(entry.color)
                                    .frame(width: 14)
                                    .padding(.top, 1)

                                Text(entry.message)
                                    .font(.system(.caption, design: .monospaced))
                                    .textSelection(.enabled)
                                    .foregroundStyle(.primary)

                                Spacer()

                                Text(entry.timestamp, format: .dateTime.hour().minute().second())
                                    .font(.system(.caption2, design: .monospaced).monospacedDigit())
                                    .foregroundStyle(.quaternary)
                            }
                            .id(entry.id)
                        }
                    }
                    .padding(6)
                }
                .frame(maxHeight: 160)
                .background(Color(NSColor.textBackgroundColor).opacity(0.5))
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .onChange(of: processor.log.count) {
                    if let last = processor.log.last {
                        withAnimation(.easeOut(duration: 0.2)) {
                            proxy.scrollTo(last.id, anchor: .bottom)
                        }
                    }
                }
            }
        } label: {
            Label("Session Log", systemImage: "doc.text.fill")
                .font(.headline)
        }
    }

    // MARK: - Footer

    private var footerBar: some View {
        HStack(spacing: 10) {
            Button {
                activePicker = .existingUSDZ
            } label: {
                Label("Load Existing USDZ", systemImage: "square.and.arrow.down")
            }
            .disabled(processor.isProcessing)
            .help("Load a previously processed USDZ to generate GLB or copy the embed snippet")
            
            Spacer()
            
            // Post-completion actions
            
            if processor.isComplete, let url = processor.completedOutputURL {
                Button {
                    NSWorkspace.shared.open(url)
                } label: {
                    Label("Preview", systemImage: "eye")
                }
                .help("Open in Preview or Reality Composer Pro")

                Button {
                    NSWorkspace.shared.activateFileViewerSelecting([url])
                } label: {
                    Label("Show in Finder", systemImage: "folder")
                }
                .help("Open Finder to the output folder")
                
            

                Divider()
                    .frame(height: 16)

                if processor.isConverting {
                    ProgressView()
                        .scaleEffect(0.6)
                    Text("Converting…")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else if processor.glbOutputURL == nil {
                    Button {
                        processor.convertToGLB(from: url)
                    } label: {
                        Label("Export GLB", systemImage: "arrow.triangle.2.circlepath")
                    }
                    .help("Convert to GLB for Android / cross-platform use")
                }
            }

            Spacer()

            if processor.isProcessing {
                ProgressView()
                    .scaleEffect(0.6)
                    .padding(.trailing, 4)

                Button(role: .destructive) {
                    processor.cancelProcessing()
                } label: {
                    Label("Cancel", systemImage: "stop.circle")
                }
            }

            Button {
                guard let input = inputURL, let output = outputURL else { return }
                processor.startProcessing(
                    inputURL: input,
                    outputURL: output,
                    detail: detail,
                    sampleOrdering: sampleOrdering,
                    featureSensitivity: featureSensitivity,
                    exportWebVersion: exportWebVersion && detail != .medium
                )
            } label: {
                Label(
                    processor.isProcessing ? "Processing…" : (processor.isComplete ? "Process Again" : "Begin Processing"),
                    systemImage: processor.isComplete ? "arrow.counterclockwise" : "cube.transparent.fill"
                )
                .frame(minWidth: 150)
            }
            .buttonStyle(.borderedProminent)
            .disabled(!canProcess)
            .keyboardShortcut(.return, modifiers: .command)
            .help("⌘ Return")
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
    }

    // MARK: - Output File Panel

    private func selectOutputFile() {
        DispatchQueue.main.async {
            let panel = NSSavePanel()
            panel.message = "Choose where to save the USDZ model"
            panel.canCreateDirectories = true
            panel.nameFieldLabel = "Filename:"
            panel.nameFieldStringValue = (self.inputURL?.lastPathComponent ?? "model") + ".usdz"

            if let contentType = UTType(filenameExtension: "usdz") {
                panel.allowedContentTypes = [contentType]
            }

            if let inputURL = self.inputURL {
                let twoUp = inputURL.deletingLastPathComponent().deletingLastPathComponent()
                let suggestedOutputs = twoUp.appendingPathComponent("Outputs")
                if FileManager.default.fileExists(atPath: suggestedOutputs.path) {
                    panel.directoryURL = suggestedOutputs
                } else {
                    panel.directoryURL = inputURL.deletingLastPathComponent()
                }
            }

            if panel.runModal() == .OK {
                self.outputURL = panel.url
            }
        }
    }
    
    private var snippetSection: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 10) {

                // Base URL field
                HStack {
                    Image(systemName: "globe")
                        .foregroundStyle(.secondary)
                        .frame(width: 18)
                    TextField("Server base URL", text: $serverBaseURL)
                        .font(.system(.caption, design: .monospaced))
                }

                Divider()

                // Variant picker
                HStack {
                    Image(systemName: "doc.badge.gearshape")
                        .foregroundStyle(.secondary)
                        .frame(width: 18)
                    Text("Style")
                    Spacer()
                    Picker("", selection: $snippetVariant) {
                        ForEach(SnippetVariant.allCases) { v in
                            Text(v.rawValue).tag(v)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .frame(width: 240)
                }

                Divider()

                // Generated snippet
                ScrollView(.horizontal, showsIndicators: false) {
                    Text(generateSnippet())
                        .font(.system(.caption2, design: .monospaced))
                        .textSelection(.enabled)
                        .padding(6)
                }
                .background(Color(NSColor.textBackgroundColor).opacity(0.6))
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .frame(maxHeight: 220)

                // Copy button
                HStack {
                    Spacer()
                    Button {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(generateSnippet(), forType: .string)
                        snippetCopied = true
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { snippetCopied = false }
                    } label: {
                        Label(snippetCopied ? "Copied!" : "Copy to Clipboard",
                              systemImage: snippetCopied ? "checkmark" : "doc.on.doc")
                    }
                    .tint(snippetCopied ? .green : .accentColor)
                }
                
                if posterURL != nil, snippetVariant == .withPoster {
                    HStack(spacing: 6) {
                        Image(systemName: "exclamationmark.triangle")
                            .font(.caption)
                            .foregroundStyle(.orange)
                        Text("Remember to upload \(posterURL!.lastPathComponent) to your website.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.top, 2)
                }
            }
            .padding(4)
        } label: {
            Label("HTML Embed Snippet", systemImage: "chevron.left.forwardslash.chevron.right")
                .font(.headline)
        }
    }

    private func generateSnippet() -> String {
        let base     = serverBaseURL.hasSuffix("/") ? serverBaseURL : serverBaseURL + "/"
        let glbName  = (processor.webGlbURL ?? processor.glbOutputURL)?
                           .lastPathComponent ?? "model.glb"
        let usdzName = (processor.webUsdzURL ?? processor.completedOutputURL)?
                           .lastPathComponent ?? "model.usdz"
        let label    = processor.completedOutputURL?.deletingPathExtension().lastPathComponent ?? "model"

        let arModes  = #"ar-modes="webxr scene-viewer quick-look""#

        let core = """
        src="\(base)\(glbName)"
            ios-src="\(base)\(usdzName)"
            alt="3D model of \(label)"
            camera-controls
            shadow-intensity="1"
            style="width: 100%; height: 500px;"
        """

        let attrs: String
        switch snippetVariant {
            case .basic:
                attrs = core
            case .withAR:
                attrs = core.replacingOccurrences(
                    of: "camera-controls",
                    with: "ar\n    \(arModes)\n    camera-controls"
                )
            case .withPoster:
                let posterSrc: String
                if let posterURL {
                    let stem = posterURL.lastPathComponent
                    let base = serverBaseURL.hasSuffix("/") ? serverBaseURL : serverBaseURL + "/"
                    posterSrc = "\(base)\(stem)"
                } else {
                    posterSrc = "REPLACE_WITH_POSTER_URL"
                }
                attrs = core.replacingOccurrences(
                    of: "camera-controls",
                    with: "ar\n    \(arModes)\n    camera-controls\n    poster=\"\(posterSrc)\""
                )
        }

        return """
    <script type="module" src="https://ajax.googleapis.com/ajax/libs/model-viewer/4.2.0/model-viewer.min.js"></script>

    <model-viewer
        \(attrs)>
    </model-viewer>
    """
    }
}
