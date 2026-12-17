import SwiftUI
import UniformTypeIdentifiers
import VODKALauncherCore

struct ContentView: View {
    @ObservedObject var vm: LauncherViewModel
    @State private var selectedConsoleTab: ConsoleTab = .live
    @State private var showPrefixesPopover: Bool = false

    enum ConsoleTab: String, CaseIterable, Identifiable {
        case live = "Live Output"
        case fsr4 = "FSR 4 Hook"
        case crashes = "Crashes"
        case stalls = "Stalls"

        var id: String { rawValue }
    }

    var body: some View {
        VStack(spacing: 0) {
            headerBar
            Divider()
            HSplitView {
                configurationPane
                    .frame(minWidth: 440, idealWidth: 490, maxWidth: 560)
                consolePane
                    .frame(minWidth: 480)
            }
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .preferredColorScheme(.dark)
        .onChange(of: vm.config) { _, _ in
            vm.refreshAll()
        }
        .alert("VODKA Launcher", isPresented: $vm.showAlert) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(vm.alertMessage ?? "")
        }
        .sheet(isPresented: $vm.showSLASheet) {
            slaImportSheet
        }
    }

    // MARK: - Top Action Bar

    private var headerBar: some View {
        HStack(spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: "gamecontroller.fill")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(.linearGradient(colors: [.cyan, .blue], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 34, height: 34)
                    .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 8) {
                        Text("VODKA Launcher")
                            .font(.headline)
                        statusPill
                    }
                    if let banner = vm.statusBanner {
                        Text(banner)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    } else {
                        Text(repoSubtitle)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
            }

            Spacer()

            HStack(spacing: 8) {
                Button {
                    vm.refreshAll()
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .help("Rescan repositories, runtimes, prefixes, and logs")

                Button("Check") {
                    vm.runAction(.check)
                }
                .disabled(vm.isRunning)

                Menu("Tools") {
                    Button("Probe GPU & D3D12 (probe.sh)") { vm.runAction(.probeGPU) }
                        .disabled(vm.isRunning)
                    Button("Probe Lighting Views") { vm.runAction(.probeLighting) }
                        .disabled(vm.isRunning)
                    Divider()
                    Button("Setup & Build Only (--setup)") { vm.runAction(.setup) }
                        .disabled(vm.isRunning)
                    Button("Prewarm Shaders & Launch") { vm.runAction(.prewarm) }
                        .disabled(vm.isRunning)
                    if !vm.fsr4Inspection.hasBuildScript {
                        Divider()
                        Button("Clone fsr4-native-macos to ~/fsr4-native-macos") {
                            vm.cloneFSR4Repo()
                        }
                        .disabled(vm.isRunning)
                    }
                    Divider()
                    Button("Open Cache Folder (~/.cache/vodka-macos)") {
                        vm.openInFinder(vm.systemChecks.cacheHome)
                    }
                    if vm.repoInspection.exists {
                        Button("Open Repo Folder") {
                            vm.openInFinder(vm.repoInspection.path)
                        }
                    }
                }
                .disabled(vm.isRunning)

                if vm.isRunning {
                    Button(role: .destructive) {
                        vm.stopRunning()
                    } label: {
                        Label("Stop", systemImage: "stop.fill")
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.red)
                } else {
                    Button {
                        vm.runAction(.launch)
                    } label: {
                        Label("Launch", systemImage: "play.fill")
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.blue)
                    .disabled(vm.hasBlockers)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color(nsColor: .controlBackgroundColor).opacity(0.6))
    }

    private var repoSubtitle: String {
        if !vm.repoInspection.hasStartScript {
            return "Select a vodka-macos repository to begin"
        }
        let kindLabel = vm.repoInspection.kind == .expanded ? "Expanded" : "Standard"
        let gitLabel = [vm.repoInspection.branch, vm.repoInspection.commit].compactMap { $0 }.joined(separator: " @ ")
        let binLabel = vm.repoInspection.preferredBuiltBinaryPath != nil ? "vodka.exe built" : "not built yet"
        return [kindLabel, gitLabel.isEmpty ? nil : gitLabel, binLabel].compactMap { $0 }.joined(separator: " · ")
    }

    @ViewBuilder
    private var statusPill: some View {
        if vm.isRunning {
            pill(text: vm.activeActionTitle, color: .blue)
        } else if vm.hasBlockers {
            pill(text: "Needs Attention", color: .red)
        } else if vm.diagnostics.contains(where: { $0.severity == .warning }) {
            pill(text: "Ready (Warnings)", color: .orange)
        } else {
            pill(text: "Ready", color: .green)
        }
    }

    private func pill(text: String, color: Color) -> some View {
        Text(text)
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(color.opacity(0.18), in: Capsule())
            .foregroundStyle(color)
    }

    // MARK: - Left Configuration Pane

    private var configurationPane: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if !vm.diagnostics.isEmpty {
                    diagnosticsSection
                }

                pathsSection
                graphicsSection
                upscalingAndFrameGenSection
                if vm.repoInspection.kind == .expanded {
                    expandedTuningSection
                }
                startupAndCommandSection
            }
            .padding(16)
        }
    }

    private var diagnosticsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(vm.diagnostics) { item in
                let accent: Color = switch item.severity {
                case .blocker: .red
                case .warning: .orange
                case .info: .blue
                }
                let symbol: String = switch item.severity {
                case .blocker: "xmark.octagon.fill"
                case .warning: "exclamationmark.triangle.fill"
                case .info: "speedometer"
                }
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: symbol)
                        .foregroundStyle(accent)
                        .font(.system(size: 14))
                        .padding(.top, 2)

                    VStack(alignment: .leading, spacing: 4) {
                        Text(item.title)
                            .font(.subheadline.weight(.semibold))
                        Text(item.detail)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)

                        if let fix = item.suggestedAction {
                            Button(fixButtonTitle(fix)) {
                                vm.applyFix(fix)
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .disabled(vm.isRunning)
                            .padding(.top, 2)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .padding(10)
                .background(
                    accent.opacity(0.10),
                    in: RoundedRectangle(cornerRadius: 10)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(accent.opacity(0.35), lineWidth: 1)
                )
            }
        }
    }

    private func fixButtonTitle(_ fix: CompatibilityDiagnostic.SuggestedFix) -> String {
        switch fix {
        case .switchToCrossOver: "Switch to CrossOver 26.3"
        case .useExtractedGPTK: "Use Extracted GPTK"
        case .switchToMetal3: "Switch to Metal 3 (0)"
        case .clearTestPrefix: "Clear Stale Test Prefix"
        case .cloneFSR4Source: "Clone fsr4-native-macos"
        case .enableMetalFXUpscaler: "Switch Upscaler to MetalFX"
        case .useMetalFXFrameGenerator: "Use Mac-Native MetalFX Bridge"
        case .switchFSR4ToFullRG: "Switch FSR 4 to Full RG"
        case .setFrameGen2x: "Switch Frame Gen to 2×"
        case .optimizeFor40b3FPS: "Apply Best FPS Settings (Series S · 30→60)"
        }
    }

    private var pathsSection: some View {
        card(title: "Paths & Runtimes", icon: "folder.badge.gearshape") {
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text("VODKA Repository")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                        Spacer()
                        ForEach(vm.discoveredRepos, id: \.path) { repo in
                            Button(URL(fileURLWithPath: repo.path).lastPathComponent) {
                                vm.config.repoPath = repo.path
                                vm.config.skipBuild = repo.preferredBuiltBinaryPath != nil
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.mini)
                            .tint(vm.config.repoPath == repo.path ? .blue : .secondary)
                        }
                    }
                    HStack(spacing: 6) {
                        TextField("Path to vodka-macos or vodka-macos-expanded", text: $vm.config.repoPath)
                            .textFieldStyle(.roundedBorder)
                        Button("Browse…") { vm.browseRepo() }
                    }
                    validationRow(
                        ok: vm.repoInspection.hasStartScript,
                        text: vm.repoInspection.hasStartScript
                            ? "\(vm.repoInspection.kind == .expanded ? "Expanded" : "Standard") checkout · \(vm.repoInspection.preferredBuiltBinaryPath != nil ? "vodka.exe ready" : "needs build")"
                            : "start-macos.sh not found"
                    )
                }

                Divider()

                VStack(alignment: .leading, spacing: 5) {
                    Text("Game Folder or Executable (1.0.2.1)")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                    HStack(spacing: 6) {
                        TextField("Drag game folder or game_scarlett_master.exe", text: $vm.config.gamePath)
                            .textFieldStyle(.roundedBorder)
                            .onDrop(of: [.fileURL], isTargeted: nil) { providers in
                                handleDrop(providers) { vm.config.gamePath = $0 }
                            }
                        Button("Browse…") { vm.browseGame() }
                    }
                    validationRow(ok: vm.gameInspection.isValid, text: vm.gameInspection.message)
                }

                Divider()

                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text("Wine / CrossOver")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                        Spacer()
                        ForEach(vm.discoveredWineApps, id: \.self) { app in
                            Button(URL(fileURLWithPath: app).deletingPathExtension().lastPathComponent) {
                                vm.config.winePath = app
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.mini)
                            .tint(vm.config.winePath == app ? .blue : .secondary)
                        }
                    }
                    HStack(spacing: 6) {
                        TextField("/Applications/CrossOver.app", text: $vm.config.winePath)
                            .textFieldStyle(.roundedBorder)
                        Button("Browse…") { vm.browseWine() }
                    }
                    let wineDetail: String = {
                        guard vm.wineInspection.isValid else { return vm.wineInspection.message }
                        let mode = vm.wineInspection.hasArm64CrossArchLoader ? "ARM64 CrossArch" : "x86_64 Rosetta"
                        let d3d = vm.wineInspection.bundledGPTK?.version?.displayString ?? "no bundled GPTK4"
                        return "\(vm.wineInspection.message) · \(mode) · bundled D3DMetal \(d3d)"
                    }()
                    validationRow(
                        ok: vm.wineInspection.isValid && !(vm.wineInspection.hasArm64CrossArchLoader && !vm.wineInspection.hasArm64AppleGPTKSupport),
                        text: wineDetail
                    )
                }

                Divider()

                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text("GPTK (redist/lib)")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button("Extract from DMG…") {
                            vm.importGPTKFromDMG()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.mini)
                    }
                    HStack(spacing: 6) {
                        TextField("Path to GPTK redist/lib", text: $vm.config.gptkPath)
                            .textFieldStyle(.roundedBorder)
                            .onDrop(of: [.fileURL], isTargeted: nil) { providers in
                                handleDrop(providers) { vm.config.gptkPath = $0 }
                            }
                        Button("Browse…") { vm.browseGPTK() }
                    }
                    validationRow(ok: vm.gptkInspection.isValid, text: vm.gptkInspection.message)
                }
            }
        }
    }

    private var graphicsSection: some View {
        card(
            title: "Display & Graphics",
            icon: "display",
            trailing: AnyView(
                Button("Recommended Preset") {
                    vm.applyRecommendedPreset()
                }
                .buttonStyle(.bordered)
                .controlSize(.mini)
            )
        ) {
            VStack(alignment: .leading, spacing: 10) {
                Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 10) {
                    GridRow {
                        Text("Console").font(.caption).foregroundStyle(.secondary)
                        Picker("", selection: $vm.config.console) {
                            ForEach(ConsoleProfile.allCases) { item in
                                Text(item.label).tag(item)
                            }
                        }
                        .labelsHidden()
                    }

                    GridRow {
                        Text("Output").font(.caption).foregroundStyle(.secondary)
                        Picker("", selection: $vm.config.output) {
                            ForEach(OutputResolution.allCases) { item in
                                Text(item.label).tag(item)
                            }
                        }
                        .labelsHidden()
                    }

                    GridRow {
                        Text("FPS Cap").font(.caption).foregroundStyle(.secondary)
                        Picker("", selection: $vm.config.fps) {
                            ForEach(FPSLimit.allCases) { item in
                                Text(item.label).tag(item)
                            }
                        }
                        .labelsHidden()
                    }

                    GridRow {
                        Text("Display").font(.caption).foregroundStyle(.secondary)
                        Picker("", selection: $vm.config.displayMode) {
                            ForEach(DisplayMode.allCases) { item in
                                Text(item.label).tag(item)
                            }
                        }
                        .labelsHidden()
                    }

                    GridRow {
                        Text("Metal API").font(.caption).foregroundStyle(.secondary)
                        Picker("", selection: $vm.config.metalMode) {
                            ForEach(MetalBackendMode.allCases) { item in
                                Text(item.label).tag(item)
                            }
                        }
                        .labelsHidden()
                    }
                }

                Toggle("Enable F9 Performance Overlay (LARP_PERF_OVERLAY=1)", isOn: $vm.config.perfOverlay)
                    .font(.caption)
            }
        }
    }

    private var upscalingAndFrameGenSection: some View {
        card(title: "Upscaling, FSR & Frame Generation", icon: "wand.and.stars") {
            VStack(alignment: .leading, spacing: 12) {
                // Upscaling controls
                Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 10) {
                    GridRow {
                        Text("Upscaler").font(.caption).foregroundStyle(.secondary)
                        Picker("", selection: $vm.config.upscaler) {
                            ForEach(UpscalerBackend.allCases) { item in
                                Text(item.label).tag(item)
                            }
                        }
                        .labelsHidden()
                    }

                    GridRow {
                        Text("Render Scale").font(.caption).foregroundStyle(.secondary)
                        Picker("", selection: $vm.config.renderMode) {
                            ForEach(RenderMode.allCases) { item in
                                Text(item.label).tag(item)
                            }
                        }
                        .labelsHidden()
                        .disabled(vm.config.output == .p720)
                    }

                    GridRow {
                        Text("Sharpener").font(.caption).foregroundStyle(.secondary)
                        Picker("", selection: $vm.config.sharpener) {
                            ForEach(UpscalerSharpener.allCases) { item in
                                Text(item.label).tag(item)
                            }
                        }
                        .labelsHidden()
                        .disabled(vm.config.upscaler == .off)
                    }
                }

                HStack(spacing: 10) {
                    Text("Sharpening")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(width: 72, alignment: .leading)
                    Slider(value: $vm.config.sharpening, in: 0...1, step: 0.1)
                        .disabled(vm.config.upscaler == .off)
                    Text(vm.config.sharpening < 0.05 ? "Off" : String(format: "%.1f", vm.config.sharpening))
                        .font(.system(.caption, design: .monospaced))
                        .frame(width: 34, alignment: .trailing)
                }

                Divider()

                // Frame Generation controls
                Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 10) {
                    GridRow {
                        Text("Frame Gen").font(.caption).foregroundStyle(.secondary)
                        Picker("", selection: $vm.config.frameGen) {
                            ForEach(FrameGenMode.allCases) { item in
                                if vm.repoInspection.supportsFrameGen || item == .off || item == .x2 {
                                    Text(item.label).tag(item)
                                }
                            }
                        }
                        .labelsHidden()
                    }

                    GridRow {
                        Text("Generator").font(.caption).foregroundStyle(.secondary)
                        Picker("", selection: $vm.config.frameGenerator) {
                            ForEach(FrameGeneratorBackend.allCases) { item in
                                Text(item.label).tag(item)
                            }
                        }
                        .labelsHidden()
                        .disabled(vm.config.frameGen == .off)
                    }
                }

                HStack(spacing: 16) {
                    Toggle("Inline HUD FG Blend", isOn: $vm.config.inlineFrameGen)
                        .font(.caption)
                        .help("LARP_MACOS_INLINE_FG=1: fuses scene copy and HUD blend on 2× frames")
                    Toggle("VSync Pacing", isOn: $vm.config.vsyncEnabled)
                        .font(.caption)
                        .help("LARP_VSYNC=1: prevents WindowServer coalescing on 120 Hz ProMotion displays")
                }

                if vm.repoInspection.supportsFSR4 {
                    Divider()

                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("FSR 4 Native Hook (MetalFX Interposer)")
                                .font(.caption.weight(.semibold))
                            Spacer()
                            if vm.fsr4Inspection.hasCachedRuntime {
                                pill(text: "Hook Cached", color: .green)
                            }
                        }

                        Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 10) {
                            GridRow {
                                Text("FSR 4 Mode").font(.caption).foregroundStyle(.secondary)
                                Picker("", selection: $vm.config.fsr4) {
                                    ForEach(FSR4Mode.allCases) { item in
                                        Text(item.label).tag(item)
                                    }
                                }
                                .labelsHidden()
                            }
                        }

                        if vm.config.fsr4 != .off {
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text("fsr4-native-macos Repo")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                    Spacer()
                                    if !vm.fsr4Inspection.hasBuildScript {
                                        Button("Clone Repo") {
                                            vm.cloneFSR4Repo()
                                        }
                                        .buttonStyle(.bordered)
                                        .controlSize(.mini)
                                        .disabled(vm.isRunning)
                                    }
                                }
                                HStack(spacing: 6) {
                                    TextField("Auto (~/fsr4-native-macos) or custom path", text: $vm.config.fsr4SrcPath)
                                        .textFieldStyle(.roundedBorder)
                                        .font(.caption)
                                    Button("Browse…") { vm.browseFSR4Source() }
                                }
                                validationRow(ok: vm.fsr4Inspection.hasBuildScript, text: vm.fsr4Inspection.message)

                                HStack(spacing: 12) {
                                    Toggle("FSR4 RCAS Sharpen", isOn: $vm.config.fsr4RCAS)
                                        .font(.caption)
                                    HStack(spacing: 4) {
                                        Text("Model").font(.caption).foregroundStyle(.secondary)
                                        TextField("auto", text: $vm.config.fsr4Model)
                                            .textFieldStyle(.roundedBorder)
                                            .font(.system(.caption, design: .monospaced))
                                            .frame(width: 74)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private var expandedTuningSection: some View {
        card(title: "Expanded HDR & Worker Tuning", icon: "sparkles") {
            VStack(alignment: .leading, spacing: 10) {
                Toggle("Enable HDR10 (D3DM_ENABLE_HDR=1 LARP_HDR=1)", isOn: $vm.config.enableHDR)
                    .font(.caption)

                Toggle("Apple Silicon Worker & Priority Tuning", isOn: $vm.config.enableWorkerTuning)
                    .font(.caption)

                if vm.config.enableWorkerTuning {
                    HStack(spacing: 16) {
                        Stepper("Subrender: \(vm.config.subrenderWorkers)", value: $vm.config.subrenderWorkers, in: 1...12)
                            .font(.caption)
                        Stepper("DirectStorage: \(vm.config.dstorageWorkers)", value: $vm.config.dstorageWorkers, in: 1...16)
                            .font(.caption)
                    }
                }
            }
        }
    }

    private var startupAndCommandSection: some View {
        card(title: "Startup & Command", icon: "terminal") {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Intro Mode").font(.caption).foregroundStyle(.secondary)
                    Picker("", selection: $vm.config.startMode) {
                        ForEach(StartMode.allCases) { item in
                            Text(item.label).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }

                Toggle("Skip Cargo Rebuild When Binary Exists (VODKA_SKIP_BUILD=1)", isOn: $vm.config.skipBuild)
                    .font(.caption)

                VStack(alignment: .leading, spacing: 4) {
                    Text("Extra Environment Variables (SPACE or NEWLINE separated KEY=VALUE)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    TextField("e.g. MTL_HUD_ENABLED=1 WINEDEBUG=-all", text: $vm.config.customEnv)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(.caption, design: .monospaced))
                }

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Generated Launch Command")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button("Copy Command") {
                            vm.copyCommandToClipboard()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.mini)
                    }
                    Text(vm.commandPreview)
                        .font(.system(size: 11, design: .monospaced))
                        .textSelection(.enabled)
                        .padding(8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.black.opacity(0.35), in: RoundedRectangle(cornerRadius: 6))
                }
            }
        }
    }

    // MARK: - Right Console & Health Pane

    private var consolePane: some View {
        VStack(spacing: 0) {
            healthAndPrefixesBar
            Divider()
            consoleHeaderBar
            Divider()

            Group {
                switch selectedConsoleTab {
                case .live:
                    ConsoleTextView(text: vm.fullLogText, version: vm.logVersion)
                case .fsr4:
                    ConsoleTextView(text: vm.fsr4HookLogText, version: UInt64(vm.fsr4HookLogText.hashValue & 0x7FFF_FFFF))
                case .crashes:
                    ConsoleTextView(text: vm.crashLogText, version: UInt64(vm.crashLogText.hashValue & 0x7FFF_FFFF))
                case .stalls:
                    ConsoleTextView(text: vm.stallLogText, version: UInt64(vm.stallLogText.hashValue & 0x7FFF_FFFF))
                }
            }

            if selectedConsoleTab == .live {
                Divider()
                interactiveInputBar
            }
        }
    }

    private var healthAndPrefixesBar: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                systemBadge("Xcode CLT", ok: vm.systemChecks.hasXcodeCLT)
                systemBadge("Rosetta 2", ok: vm.systemChecks.hasRosetta)
                systemBadge("Brew Tools", ok: vm.systemChecks.missingHomebrewPackages.isEmpty)
                systemBadge("Rustup", ok: vm.systemChecks.hasRustup)
                systemBadge("d3dcompiler_47.dll", ok: vm.systemChecks.hasCompilerDLL)

                Spacer()

                Button {
                    showPrefixesPopover.toggle()
                } label: {
                    let count = vm.prefixes.filter(\.exists).count
                    Label("Prefixes (\(count))", systemImage: "externaldrive.connected.to.line.below")
                        .font(.caption)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .popover(isPresented: $showPrefixesPopover, arrowEdge: .bottom) {
                    prefixesPopover
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color(nsColor: .controlBackgroundColor).opacity(0.45))
    }

    private var prefixesPopover: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Wine Prefixes (~/.cache/vodka-macos)")
                .font(.headline)
            ForEach(vm.prefixes) { prefix in
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(prefix.name)
                                .font(.system(.caption, design: .monospaced).weight(.semibold))
                            if prefix.exists {
                                pill(
                                    text: prefix.arch,
                                    color: prefix.arch == "arm64" ? .purple : .blue
                                )
                            } else {
                                pill(text: "empty", color: .secondary)
                            }
                        }
                        if prefix.exists {
                            Text(ByteCountFormatter.string(fromByteCount: Int64(prefix.sizeBytes), countStyle: .file))
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    if prefix.exists {
                        Button("Clear", role: .destructive) {
                            vm.clearPrefix(prefix)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.mini)
                    }
                }
                Divider()
            }
            HStack {
                Spacer()
                Button("Refresh") { vm.refreshAll() }
                    .controlSize(.small)
            }
        }
        .padding(14)
        .frame(width: 340)
    }

    private var consoleHeaderBar: some View {
        HStack {
            Picker("", selection: $selectedConsoleTab) {
                ForEach(ConsoleTab.allCases) { tab in
                    Text(tab.rawValue).tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .frame(maxWidth: 340)

            Spacer()

            if let exitCode = vm.lastExitCode, !vm.isRunning {
                pill(
                    text: exitCode == 0 ? "Exit 0" : "Exit \(exitCode)",
                    color: exitCode == 0 ? .green : .red
                )
            }

            Button("Refresh Logs") { vm.refreshLogs() }
                .buttonStyle(.bordered)
                .controlSize(.small)

            Button("Copy") { vm.copyLogToClipboard() }
                .buttonStyle(.bordered)
                .controlSize(.small)

            Button("Clear") { vm.clearLog() }
                .buttonStyle(.bordered)
                .controlSize(.small)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private var interactiveInputBar: some View {
        HStack(spacing: 8) {
            TextField("Send input to running process (e.g. y for prompts)...", text: $vm.inputLine)
                .textFieldStyle(.roundedBorder)
                .font(.system(.caption, design: .monospaced))
                .disabled(!vm.isRunning)
                .onSubmit {
                    vm.sendInteractiveInput()
                }

            Button("Yes (y)") {
                vm.sendInteractiveInput("y\n")
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .disabled(!vm.isRunning)

            Button("Send") {
                vm.sendInteractiveInput()
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .disabled(!vm.isRunning || vm.inputLine.isEmpty)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color(nsColor: .controlBackgroundColor).opacity(0.45))
    }

    // MARK: - DMG SLA Guided Sheet

    private var slaImportSheet: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: "doc.badge.gearshape")
                    .font(.title2)
                    .foregroundStyle(.blue)
                Text("Accept Apple GPTK License Agreement")
                    .font(.headline)
            }

            Text("Apple's Evaluation Environment disk image requires accepting the Software License Agreement before macOS mounts it:")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            VStack(alignment: .leading, spacing: 6) {
                Text("1. Click **Agree** in Apple's disk image window that opened.")
                Text("2. Wait until \"Evaluation environment for Windows games\" mounts.")
                Text("3. Click **Import Mounted Volume** below to copy `redist` into `~/.cache/vodka-macos/gptk/` and eject the DMGs.")
            }
            .font(.caption)

            if let path = vm.pendingSLADMGPath {
                Text(path)
                    .font(.system(.caption2, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }

            HStack {
                if let dmg = vm.pendingSLADMGPath {
                    Button("Reopen DMG") {
                        try? DMGHelper.openDMGInFinder(dmg)
                    }
                }
                Spacer()
                Button("Cancel", role: .cancel) {
                    vm.showSLASheet = false
                }
                Button("Import Mounted Volume") {
                    vm.completeSLAImport()
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(20)
        .frame(width: 470)
    }

    // MARK: - Helpers

    private func card<Content: View>(
        title: String,
        icon: String,
        trailing: AnyView? = nil,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(title, systemImage: icon)
                    .font(.subheadline.weight(.semibold))
                Spacer()
                if let trailing {
                    trailing
                }
            }
            content()
        }
        .padding(12)
        .background(Color(nsColor: .controlBackgroundColor).opacity(0.65), in: RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(Color.white.opacity(0.08), lineWidth: 1)
        )
    }

    private func validationRow(ok: Bool, text: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: ok ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                .foregroundStyle(ok ? .green : .orange)
                .font(.caption)
            Text(text)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func systemBadge(_ label: String, ok: Bool) -> some View {
        HStack(spacing: 4) {
            Image(systemName: ok ? "checkmark.circle.fill" : "xmark.circle.fill")
                .foregroundStyle(ok ? .green : .orange)
                .font(.caption2)
            Text(label)
                .font(.caption2.weight(.medium))
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(Color.white.opacity(0.06), in: Capsule())
    }

    private func handleDrop(_ providers: [NSItemProvider], assign: @escaping @MainActor (String) -> Void) -> Bool {
        guard let provider = providers.first else { return false }
        provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
            guard let data = item as? Data,
                  let url = URL(dataRepresentation: data, relativeTo: nil)
            else { return }
            DispatchQueue.main.async {
                assign(url.path)
            }
        }
        return true
    }
}
