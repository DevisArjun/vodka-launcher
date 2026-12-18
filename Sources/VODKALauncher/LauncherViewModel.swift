import AppKit
import Foundation
import SwiftUI
import UniformTypeIdentifiers
import VODKALauncherCore

@MainActor
public final class LauncherViewModel: ObservableObject {
    @Published public var config: LauncherConfig {
        didSet {
            saveConfig()
            refreshCommandPreview()
        }
    }

    @Published public private(set) var discoveredRepos: [RepoInspection] = []
    @Published public private(set) var discoveredWineApps: [String] = []
    @Published public private(set) var repoInspection: RepoInspection
    @Published public private(set) var gameInspection: GameInspection
    @Published public private(set) var wineInspection: WineInspection
    @Published public private(set) var gptkInspection: GPTKInspection
    @Published public private(set) var fsr4Inspection: FSR4Inspection
    @Published public private(set) var systemChecks: SystemChecks
    @Published public private(set) var prefixes: [WinePrefixInfo] = []
    @Published public private(set) var diagnostics: [CompatibilityDiagnostic] = []
    @Published public private(set) var commandPreview: String = ""

    @Published public var isRunning: Bool = false
    @Published public var activeActionTitle: String = ""
    @Published public var lastExitCode: Int32?
    @Published public var logVersion: UInt64 = 0
    @Published public var pendingAppendChunk: String = ""
    @Published public var fullLogText: String = ""

    @Published public var inputLine: String = ""
    @Published public var statusBanner: String?
    @Published public var crashLogText: String = ""
    @Published public var stallLogText: String = ""
    @Published public var fsr4HookLogText: String = ""

    @Published public var pendingSLADMGPath: String?
    @Published public var pendingOuterMount: String?
    @Published public var showSLASheet: Bool = false
    @Published public var alertMessage: String?
    @Published public var showAlert: Bool = false

    private let runner = ProcessRunner()
    private static let defaultsKey = "VODKALauncherConfig.v2"
    private let maxLogCharacters = 500_000

    public init() {
        let initialConfig = Self.loadOrAutoDetectConfig()
        self.config = initialConfig
        let repo = Inspector.inspectRepo(at: initialConfig.repoPath)
        self.repoInspection = repo
        self.gameInspection = Inspector.inspectGame(at: initialConfig.gamePath)
        self.wineInspection = Inspector.inspectWine(at: initialConfig.winePath)
        self.gptkInspection = Inspector.inspectGPTK(at: initialConfig.gptkPath)
        self.fsr4Inspection = Inspector.inspectFSR4(sourceInput: initialConfig.fsr4SrcPath, repoPath: repo.path)
        self.systemChecks = Inspector.inspectSystem()
        refreshAll()
    }

    private static func loadOrAutoDetectConfig() -> LauncherConfig {
        if let data = UserDefaults.standard.data(forKey: defaultsKey),
           let decoded = try? JSONDecoder().decode(LauncherConfig.self, from: data) {
            return decoded
        }

        // Migrate v1 config if present
        if let legacy = UserDefaults.standard.data(forKey: "VODKALauncherConfig.v1"),
           let decoded = try? JSONDecoder().decode(LauncherConfig.self, from: legacy) {
            return decoded
        }

        let repos = Inspector.discoverRepos()
        let preferredRepo = repos.first(where: { $0.kind == .expanded }) ?? repos.first
        let wineApps = Inspector.discoverWineInstallations()
        let wineChoice: String
        if wineApps.contains("/Applications/CrossOver.app") {
            wineChoice = "/Applications/CrossOver.app"
        } else if let preview = wineApps.first(where: { $0.contains("Preview") }) {
            wineChoice = preview
        } else {
            wineChoice = "/Applications/CrossOver.app"
        }

        let wineInfo = Inspector.inspectWine(at: wineChoice)
        let gptkChoice = Inspector.discoverGPTKPath(wineInspection: wineInfo) ?? ""
        let gameChoice = Inspector.discoverGamePath() ?? ""

        var cfg = LauncherConfig(
            repoPath: preferredRepo?.path ?? "",
            gamePath: gameChoice,
            winePath: wineChoice,
            gptkPath: gptkChoice
        )
        let ramGiB = Int((ProcessInfo.processInfo.physicalMemory + (1 << 29)) >> 30)
        if ramGiB <= 18 {
            cfg.subrenderWorkers = 3
            cfg.dstorageWorkers = 3
        } else if ramGiB <= 28 {
            cfg.subrenderWorkers = 4
            cfg.dstorageWorkers = 4
        } else {
            cfg.subrenderWorkers = 5
            cfg.dstorageWorkers = 6
        }
        cfg.rayTracing = .auto
        cfg.mipBias = .auto
        cfg.mvfgFallback = false
        if preferredRepo?.kind == .expanded {
            cfg.console = .seriesX
            cfg.enableWorkerTuning = true
            cfg.skipBuild = preferredRepo?.preferredBuiltBinaryPath != nil
        } else {
            cfg.skipBuild = preferredRepo?.macdevBinaryPath != nil
        }
        return cfg
    }

    private func saveConfig() {
        if let data = try? JSONEncoder().encode(config) {
            UserDefaults.standard.set(data, forKey: Self.defaultsKey)
        }
    }

    public func refreshAll() {
        discoveredRepos = Inspector.discoverRepos()
        discoveredWineApps = Inspector.discoverWineInstallations()
        repoInspection = Inspector.inspectRepo(at: config.repoPath)
        gameInspection = Inspector.inspectGame(at: config.gamePath)
        wineInspection = Inspector.inspectWine(at: config.winePath)

        if config.gptkPath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
           let autoGPTK = Inspector.discoverGPTKPath(wineInspection: wineInspection) {
            config.gptkPath = autoGPTK
        }
        gptkInspection = Inspector.inspectGPTK(at: config.gptkPath)
        fsr4Inspection = Inspector.inspectFSR4(sourceInput: config.fsr4SrcPath, repoPath: repoInspection.path)
        prefixes = Inspector.inspectPrefixes()
        systemChecks = Inspector.inspectSystem()
        diagnostics = Inspector.compatibilityAdvice(
            repo: repoInspection,
            wine: wineInspection,
            gptk: gptkInspection,
            fsr4: fsr4Inspection,
            config: config,
            prefixes: prefixes
        )
        refreshLogs()
        refreshCommandPreview()
    }

    public func refreshCommandPreview() {
        let spec = CommandBuilder.build(
            action: .launch,
            config: config,
            repo: repoInspection,
            wine: wineInspection,
            gptk: gptkInspection
        )
        commandPreview = spec.displayCommand
    }

    public func refreshLogs() {
        let dataRoot = "\(systemChecks.cacheHome)/data"
        let crashesPath = "\(dataRoot)/7952987A/crashes.log"
        let stallsPath = "\(dataRoot)/stalls.log"
        let fsr4Path = "\(systemChecks.cacheHome)/fsr4-hook.log"
        crashLogText = (try? String(contentsOfFile: crashesPath, encoding: .utf8)) ?? "No crashes.log recorded."
        stallLogText = (try? String(contentsOfFile: stallsPath, encoding: .utf8)) ?? "No stalls.log recorded."
        fsr4HookLogText = (try? String(contentsOfFile: fsr4Path, encoding: .utf8)) ?? "No fsr4-hook.log recorded yet."
    }

    public var hasBlockers: Bool {
        diagnostics.contains { $0.severity == .blocker }
            || !repoInspection.hasStartScript
            || !gameInspection.isValid
            || !wineInspection.isValid
    }

    public func runAction(_ action: LaunchAction) {
        guard !isRunning else { return }
        refreshAll()

        if !repoInspection.hasStartScript {
            presentError("Select a valid vodka-macos or vodka-macos-expanded repository containing start-macos.sh.")
            return
        }
        if !wineInspection.isValid {
            presentError(wineInspection.message)
            return
        }
        if !gptkInspection.isValid {
            presentError(gptkInspection.message)
            return
        }
        if action != .probeGPU && action != .probeLighting && !gameInspection.isValid {
            presentError(gameInspection.message)
            return
        }

        if wineInspection.isMetalSharpCrossArch, action == .launch || action == .prewarm {
            // The CrossArch preset takes the game from launcher.json rather than argv.
            Inspector.syncLauncherGamePath(config.gamePath, cacheHome: systemChecks.cacheHome)
        }

        let spec = CommandBuilder.build(
            action: action,
            config: config,
            repo: repoInspection,
            wine: wineInspection,
            gptk: gptkInspection
        )

        startRunner(title: action.title, spec: spec)
    }

    public func cloneFSR4Repo() {
        guard !isRunning else { return }
        let target = "\(NSHomeDirectory())/fsr4-native-macos"
        if FileManager.default.fileExists(atPath: target) {
            presentError("Directory already exists at \(target). Browse to it or remove it first.")
            return
        }
        let spec = LaunchCommandSpec(
            workingDirectory: NSHomeDirectory(),
            executable: "/usr/bin/git",
            arguments: ["clone", "https://github.com/pikandchute/fsr4-native-macos.git", target],
            environment: ["PATH": "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin"],
            displayCommand: "git clone https://github.com/pikandchute/fsr4-native-macos.git \(target)"
        )
        startRunner(title: "Clone fsr4-native-macos", spec: spec) { [weak self] code in
            guard let self, code == 0 else { return }
            self.config.fsr4SrcPath = target
            self.statusBanner = "Cloned fsr4-native-macos to \(target)."
        }
    }

    private func startRunner(
        title: String,
        spec: LaunchCommandSpec,
        completion: (@MainActor (Int32) -> Void)? = nil
    ) {
        isRunning = true
        activeActionTitle = title
        lastExitCode = nil
        appendLog("\n=== \(title) ===\n$ \(spec.displayCommand)\n\n")

        do {
            try runner.start(
                spec: spec,
                onOutput: { [weak self] chunk in
                    DispatchQueue.main.async {
                        self?.appendLog(chunk)
                    }
                },
                onExit: { [weak self] code in
                    DispatchQueue.main.async {
                        guard let self else { return }
                        self.isRunning = false
                        self.lastExitCode = code
                        self.appendLog("\n[Process exited with code \(code)]\n")
                        completion?(code)
                        self.refreshAll()
                    }
                }
            )
        } catch {
            isRunning = false
            appendLog("\n[Failed to start: \(error.localizedDescription)]\n")
            presentError(error.localizedDescription)
        }
    }

    public func stopRunning() {
        guard isRunning else { return }
        appendLog("\n[Sending SIGTERM to process group...]\n")
        runner.stop()
    }

    public func sendInteractiveInput(_ text: String? = nil) {
        let payload = text ?? (inputLine + "\n")
        runner.sendInput(payload)
        if text == nil {
            inputLine = ""
        }
    }

    public func clearLog() {
        fullLogText = ""
        pendingAppendChunk = ""
        logVersion &+= 1
    }

    public func copyLogToClipboard() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(fullLogText, forType: .string)
        statusBanner = "Copied console log to clipboard."
    }

    public func copyCommandToClipboard() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(commandPreview, forType: .string)
        statusBanner = "Copied launch command to clipboard."
    }

    public func applyFix(_ fix: CompatibilityDiagnostic.SuggestedFix) {
        switch fix {
        case .switchToCrossOver(let path):
            config.winePath = path
            let extracted = "\(systemChecks.cacheHome)/gptk/redist/lib"
            if Inspector.inspectGPTK(at: extracted).isValid {
                config.gptkPath = extracted
            }
            if let ver = Inspector.inspectGPTK(at: config.gptkPath).version,
               ver < D3DMetalVersion(major: 4, minor: 0, beta: 4) {
                config.metalMode = .metal3
            }
            statusBanner = "Switched Wine to \(path)."
        case .useExtractedGPTK(let path):
            config.gptkPath = path
            statusBanner = "Selected extracted GPTK at \(path)."
        case .switchToMetal3:
            config.metalMode = .metal3
            statusBanner = "Switched to Metal 3 (D3DM_MTL4=0)."
        case .clearTestPrefix(let path):
            do {
                if FileManager.default.fileExists(atPath: path) {
                    try FileManager.default.removeItem(atPath: path)
                }
                statusBanner = "Cleared \(URL(fileURLWithPath: path).lastPathComponent)."
            } catch {
                presentError("Failed to remove \(path): \(error.localizedDescription)")
            }
        case .cloneFSR4Source:
            cloneFSR4Repo()
            return
        case .enableMetalFXUpscaler:
            config.upscaler = .metalfx
            if config.frameGen != .off {
                config.frameGenerator = .metalfx
            }
            statusBanner = "Enabled MetalFX (DLSS NGX Bridge) upscaling."
        case .useMetalFXFrameGenerator:
            config.upscaler = .metalfx
            config.frameGenerator = .metalfx
            if config.frameGen == .off {
                config.frameGen = .x2
            }
            statusBanner = "Switched Upscaler & Frame Gen to Mac-native MetalFX Bridge."
        case .switchFSR4ToFullRG:
            config.fsr4 = .fullRG
            statusBanner = "Switched FSR 4 mode to Full Reduced Grid (4.1.1)."
        case .setFrameGen2x:
            config.frameGen = .x2
            statusBanner = "Set Frame Generation to 2×."
        case .optimizeFor40b3FPS:
            config.console = .seriesS
            config.output = .p1080
            config.renderMode = .quality
            config.upscaler = .metalfx
            config.frameGenerator = .metalfx
            config.frameGen = .x2
            config.fps = .f30
            config.fsr4 = .off
            config.metalMode = .metal3
            config.inlineFrameGen = true
            config.vsyncEnabled = true
            config.rayTracing = .auto
            config.mipBias = .auto
            config.mvfgFallback = false
            statusBanner = "Applied optimal Rosetta + 4.0b3 FPS settings (Series S · 30→60 FG)."
        case .setRayTracingAuto:
            config.rayTracing = .auto
            statusBanner = "Set Ray Tracing to Auto (Off on ≤18 GB Macs, Hardware on 24+ GB)."
        }
        refreshAll()
    }

    public func clearPrefix(_ prefix: WinePrefixInfo) {
        guard prefix.exists else { return }
        do {
            try FileManager.default.removeItem(atPath: prefix.path)
            statusBanner = "Removed \(prefix.name)."
            refreshAll()
        } catch {
            presentError("Failed to remove \(prefix.name): \(error.localizedDescription)")
        }
    }

    public func applyRecommendedPreset() {
        config.output = .p1080
        config.renderMode = .quality
        config.upscaler = .metalfx
        config.fps = .f30
        config.perfOverlay = true
        config.startMode = .quickStart
        config.frameGen = .x2
        config.frameGenerator = .metalfx
        config.inlineFrameGen = true
        config.vsyncEnabled = true

        if repoInspection.kind == .expanded {
            config.console = systemChecks.physicalMemoryGiB <= 18 ? .seriesS : .seriesX
            config.enableWorkerTuning = true
            if systemChecks.physicalMemoryGiB <= 18 {
                config.subrenderWorkers = 3
                config.dstorageWorkers = 3
            } else if systemChecks.physicalMemoryGiB <= 28 {
                config.subrenderWorkers = 4
                config.dstorageWorkers = 4
            } else {
                config.subrenderWorkers = 5
                config.dstorageWorkers = 6
            }
            config.rayTracing = .auto
            config.mipBias = .auto
            config.mvfgFallback = false
            if let ver = gptkInspection.version, ver >= D3DMetalVersion(major: 4, minor: 0, beta: 4) {
                config.metalMode = .metal4
                config.fsr4 = fsr4Inspection.hasBuildScript ? .fullRG : .off
                config.enableHDR = true
            } else {
                config.metalMode = .metal3
                config.fsr4 = .off
                config.enableHDR = false
            }
        } else {
            config.console = .seriesS
            config.metalMode = .metal3
            config.rayTracing = .auto
            config.mipBias = .auto
            config.mvfgFallback = false
        }
        refreshAll()
        statusBanner = "Applied recommended preset for your detected runtime."
    }

    public func applySmooth60Preset() {
        config.console = .seriesS
        config.output = .p1080
        config.renderMode = .quality
        config.upscaler = .metalfx
        config.frameGenerator = .metalfx
        config.frameGen = .x2
        config.fps = .f30
        config.fsr4 = .off
        config.inlineFrameGen = true
        config.vsyncEnabled = true
        config.perfOverlay = true
        config.startMode = .quickStart
        config.rayTracing = .off
        config.mipBias = .auto
        config.mvfgFallback = false
        if systemChecks.physicalMemoryGiB <= 18 {
            config.subrenderWorkers = 3
            config.dstorageWorkers = 3
        }
        if let ver = gptkInspection.version, ver < D3DMetalVersion(major: 4, minor: 0, beta: 4) {
            config.metalMode = .metal3
        }
        refreshAll()
        statusBanner = "Applied Smooth 60 preset (Series S · RT Off · 30→60 MetalFX FG)."
    }

    public func applyFSR4BalancedPreset() {
        config.console = (repoInspection.kind == .expanded && systemChecks.physicalMemoryGiB > 18) ? .seriesX : .seriesS
        config.output = .p1080
        config.renderMode = .quality
        config.upscaler = .metalfx
        config.frameGenerator = .metalfx
        config.frameGen = .x2
        config.fps = .f30
        config.inlineFrameGen = true
        config.vsyncEnabled = true
        config.perfOverlay = true
        config.rayTracing = .auto
        config.mipBias = .auto
        config.mvfgFallback = false
        if repoInspection.supportsFSR4 && fsr4Inspection.hasBuildScript {
            config.fsr4 = .fullRG
        }
        refreshAll()
        statusBanner = "Applied FSR 4 Balanced preset (MetalFX bridge + Full RG + Auto Mip Bias)."
    }

    public func browseRepo() {
        if let url = pickPath(title: "Select vodka-macos or vodka-macos-expanded repository", directories: true, files: false) {
            config.repoPath = url.path
            let info = Inspector.inspectRepo(at: url.path)
            config.skipBuild = info.preferredBuiltBinaryPath != nil
            refreshAll()
        }
    }

    public func browseGame() {
        if let url = pickPath(title: "Select game folder, game_scarlett_master.exe, MicrosoftGame.config, or .rpf", directories: true, files: true) {
            config.gamePath = url.path
            refreshAll()
        }
    }

    public func browseWine() {
        if let url = pickPath(title: "Select CrossOver.app, CrossOver Preview.app, or bin/wine", directories: true, files: true) {
            config.winePath = url.path
            refreshAll()
        }
    }

    public func browseGPTK() {
        if let url = pickPath(title: "Select GPTK redist/lib folder", directories: true, files: false) {
            config.gptkPath = url.path
            refreshAll()
        }
    }

    public func browseFSR4Source() {
        if let url = pickPath(title: "Select pikandchute/fsr4-native-macos checkout", directories: true, files: false) {
            config.fsr4SrcPath = url.path
            refreshAll()
        }
    }

    public func importGPTKFromDMG() {
        guard let url = pickPath(
            title: "Select Apple Game Porting Toolkit .dmg or redist folder",
            directories: true,
            files: true,
            allowedExtensions: ["dmg"]
        ) else {
            return
        }

        appendLog("\nImporting GPTK from \(url.path)...\n")
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            do {
                let outcome = try DMGHelper.importGPTK(fromPath: url.path)
                DispatchQueue.main.async {
                    guard let self else { return }
                    switch outcome {
                    case .imported(let libPath):
                        self.config.gptkPath = libPath
                        self.refreshAll()
                        self.appendLog("Imported GPTK into \(libPath)\n")
                        self.statusBanner = "GPTK imported to \(libPath)."
                    case .needsUserLicenseAgreement(let dmgPath, let outerMount):
                        self.pendingSLADMGPath = dmgPath
                        self.pendingOuterMount = outerMount
                        self.showSLASheet = true
                    }
                }
            } catch {
                DispatchQueue.main.async {
                    self?.presentError(error.localizedDescription)
                }
            }
        }
    }

    public func completeSLAImport() {
        let outer = pendingOuterMount
        showSLASheet = false
        appendLog("Checking /Volumes for accepted Evaluation environment volume...\n")
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            do {
                let libPath = try DMGHelper.importFromMountedEvaluationVolume(outerMountToEject: outer)
                DispatchQueue.main.async {
                    guard let self else { return }
                    self.pendingSLADMGPath = nil
                    self.pendingOuterMount = nil
                    self.config.gptkPath = libPath
                    self.refreshAll()
                    self.appendLog("Imported GPTK into \(libPath)\n")
                    self.statusBanner = "GPTK imported to \(libPath)."
                }
            } catch {
                DispatchQueue.main.async {
                    self?.presentError(error.localizedDescription)
                }
            }
        }
    }

    public func openInFinder(_ path: String) {
        let expanded = Inspector.expandPath(path)
        NSWorkspace.shared.selectFile(nil, inFileViewerRootedAtPath: expanded)
    }

    private func pickPath(
        title: String,
        directories: Bool,
        files: Bool,
        allowedExtensions: [String]? = nil
    ) -> URL? {
        let panel = NSOpenPanel()
        panel.message = title
        panel.canChooseDirectories = directories
        panel.canChooseFiles = files
        panel.allowsMultipleSelection = false
        panel.treatsFilePackagesAsDirectories = false
        if let allowedExtensions, !allowedExtensions.isEmpty {
            panel.allowedContentTypes = allowedExtensions.compactMap { UTType(filenameExtension: $0) }
        }
        return panel.runModal() == .OK ? panel.url : nil
    }

    private func appendLog(_ chunk: String) {
        guard !chunk.isEmpty else { return }
        fullLogText.append(chunk)
        if fullLogText.count > maxLogCharacters {
            let dropCount = fullLogText.count - maxLogCharacters + 50_000
            fullLogText.removeFirst(min(dropCount, fullLogText.count))
        }
        pendingAppendChunk = chunk
        logVersion &+= 1
    }

    private func presentError(_ message: String) {
        alertMessage = message
        showAlert = true
    }
}
