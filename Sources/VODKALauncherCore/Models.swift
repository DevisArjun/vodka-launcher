import Foundation

public enum ConsoleProfile: String, CaseIterable, Codable, Identifiable, Sendable {
    case seriesS = "series-s"
    case seriesX = "series-x"

    public var id: String { rawValue }
    public var label: String {
        switch self {
        case .seriesS: "Xbox Series S"
        case .seriesX: "Xbox Series X"
        }
    }
}

public enum OutputResolution: String, CaseIterable, Codable, Identifiable, Sendable {
    case p720 = "720p"
    case p1080 = "1080p"
    case p4k = "4k"
    case auto = "auto"

    public var id: String { rawValue }
    public var label: String {
        switch self {
        case .p720: "720p (1280×720)"
        case .p1080: "1080p (1920×1080)"
        case .p4k: "4K (3840×2160)"
        case .auto: "Auto (Display Match)"
        }
    }
}

public enum RenderMode: String, CaseIterable, Codable, Identifiable, Sendable {
    case native = "native"
    case ultraQuality = "ultra-quality"
    case quality = "quality"
    case balanced = "balanced"
    case performance = "performance"
    case ultraPerformance = "ultra-performance"

    public var id: String { rawValue }
    public var label: String {
        switch self {
        case .native: "Native (100%)"
        case .ultraQuality: "Ultra Quality (77%)"
        case .quality: "Quality (67%)"
        case .balanced: "Balanced (58%)"
        case .performance: "Performance (50%)"
        case .ultraPerformance: "Ultra Performance (33%)"
        }
    }

    public var scaleValue: String {
        switch self {
        case .native: "1.0"
        case .ultraQuality: "0.77"
        case .quality: "0.66666667"
        case .balanced: "0.58"
        case .performance: "0.5"
        case .ultraPerformance: "0.33333334"
        }
    }

    public var isSetupCLIArgument: Bool {
        switch self {
        case .native, .ultraQuality, .quality: true
        case .balanced, .performance, .ultraPerformance: false
        }
    }
}

public enum UpscalerBackend: String, CaseIterable, Codable, Identifiable, Sendable {
    case metalfx = "dlss"
    case fsr = "fsr"
    case xess = "xess"
    case off = "off"

    public var id: String { rawValue }
    public var label: String {
        switch self {
        case .metalfx: "MetalFX / FSR 4 Hook (Mac Native — DLSS Bridge)"
        case .fsr: "AMD FSR DLL (Needs amd_fidelityfx_*.dll)"
        case .xess: "Intel XeSS DLL (Needs libxess.dll)"
        case .off: "Off (Title TAAU)"
        }
    }
}

public enum UpscalerSharpener: String, CaseIterable, Codable, Identifiable, Sendable {
    case rcas = "rcas"
    case cas = "cas"

    public var id: String { rawValue }
    public var label: String {
        switch self {
        case .rcas: "AMD RCAS (Anti-Ringing)"
        case .cas: "AMD CAS (Micro-Contrast)"
        }
    }
}

public enum FPSLimit: String, CaseIterable, Codable, Identifiable, Sendable {
    case f20 = "20"
    case f25 = "25"
    case f30 = "30"
    case f40 = "40"
    case f60 = "60"

    public var id: String { rawValue }
    public var label: String { "\(rawValue) FPS" }
}

public enum FrameGenMode: String, CaseIterable, Codable, Identifiable, Sendable {
    case off = "off"
    case x2 = "2x"
    case x3 = "3x"
    case x4 = "4x"

    public var id: String { rawValue }
    public var label: String {
        switch self {
        case .off: "Off"
        case .x2: "2× Frame Gen"
        case .x3: "3× (MVFG)"
        case .x4: "4× (MVFG)"
        }
    }
}

public enum FrameGeneratorBackend: String, CaseIterable, Codable, Identifiable, Sendable {
    case metalfx = "dlss"
    case fsr = "fsr"
    case xess = "xess"

    public var id: String { rawValue }
    public var label: String {
        switch self {
        case .metalfx: "MetalFX 2× FG (Mac Native — DLSS-G Bridge)"
        case .fsr: "AMD FSR FG DLL (Needs amd_fidelityfx_fg.dll)"
        case .xess: "Intel XeSS FG DLL (Needs libxess_fg.dll)"
        }
    }
}

public enum FSR4Mode: String, CaseIterable, Codable, Identifiable, Sendable {
    case off = "off"
    case fullRG = "full-rg"
    case full = "full"
    case lossy = "lossy"
    case lite = "lite"
    case liteRG = "lite-rg"

    public var id: String { rawValue }
    public var label: String {
        switch self {
        case .off: "Off"
        case .fullRG: "FSR 4.1.1 Full Reduced Grid (Recommended)"
        case .full: "FSR 4.1.1 Full (Exact Fast)"
        case .lossy: "FSR 4.1.1 Lossy"
        case .lite: "FSR 4.1.2 INT8 Lite"
        case .liteRG: "FSR 4.1.2 INT8 Lite Reduced Grid"
        }
    }

    public var requiresLiteWeights: Bool {
        self == .lite || self == .liteRG
    }
}

public enum StartMode: String, CaseIterable, Codable, Identifiable, Sendable {
    case quickStart = "quick-start"
    case skipIntro = "skip-intro"
    case fullIntro = "full-intro"

    public var id: String { rawValue }
    public var label: String {
        switch self {
        case .quickStart: "Quick Start"
        case .skipIntro: "Skip Intro"
        case .fullIntro: "Full Intro"
        }
    }
}

public enum DisplayMode: String, CaseIterable, Codable, Identifiable, Sendable {
    case windowed = "windowed"
    case borderless = "borderless"

    public var id: String { rawValue }
    public var label: String {
        switch self {
        case .windowed: "Windowed"
        case .borderless: "Borderless"
        }
    }
}

public enum MetalBackendMode: String, CaseIterable, Codable, Identifiable, Sendable {
    case metal3 = "0"
    case metal4 = "1"

    public var id: String { rawValue }
    public var label: String {
        switch self {
        case .metal3: "Metal 3 (D3DM_MTL4=0)"
        case .metal4: "Metal 4 (D3DM_MTL4=1)"
        }
    }
}

public enum LaunchAction: String, CaseIterable, Identifiable, Sendable {
    case launch
    case check
    case setup
    case prewarm
    case probeGPU
    case probeLighting

    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .launch: "Launch Game"
        case .check: "Run Preflight Check"
        case .setup: "Setup & Build"
        case .prewarm: "Prewarm Shaders & Launch"
        case .probeGPU: "Probe GPU & D3D12"
        case .probeLighting: "Probe Lighting Views"
        }
    }
}

public struct LauncherConfig: Codable, Equatable, Sendable {
    public var repoPath: String
    public var gamePath: String
    public var winePath: String
    public var gptkPath: String
    public var console: ConsoleProfile
    public var output: OutputResolution
    public var renderMode: RenderMode
    public var upscaler: UpscalerBackend
    public var sharpening: Double
    public var sharpener: UpscalerSharpener
    public var fps: FPSLimit
    public var displayMode: DisplayMode
    public var startMode: StartMode
    public var metalMode: MetalBackendMode
    public var perfOverlay: Bool
    public var skipBuild: Bool

    // Frame Generation
    public var frameGen: FrameGenMode
    public var frameGenerator: FrameGeneratorBackend
    public var inlineFrameGen: Bool
    public var vsyncEnabled: Bool

    // FSR 4 Native Hook (vodka-macos-expanded)
    public var fsr4: FSR4Mode
    public var fsr4SrcPath: String
    public var fsr4RCAS: Bool
    public var fsr4Model: String

    // Expanded tuning & HDR
    public var enableHDR: Bool
    public var enableWorkerTuning: Bool
    public var subrenderWorkers: Int
    public var dstorageWorkers: Int
    public var customEnv: String

    public init(
        repoPath: String = "",
        gamePath: String = "",
        winePath: String = "/Applications/CrossOver.app",
        gptkPath: String = "",
        console: ConsoleProfile = .seriesS,
        output: OutputResolution = .p1080,
        renderMode: RenderMode = .quality,
        upscaler: UpscalerBackend = .metalfx,
        sharpening: Double = 0.0,
        sharpener: UpscalerSharpener = .rcas,
        fps: FPSLimit = .f30,
        displayMode: DisplayMode = .windowed,
        startMode: StartMode = .quickStart,
        metalMode: MetalBackendMode = .metal3,
        perfOverlay: Bool = true,
        skipBuild: Bool = true,
        frameGen: FrameGenMode = .x2,
        frameGenerator: FrameGeneratorBackend = .metalfx,
        inlineFrameGen: Bool = true,
        vsyncEnabled: Bool = true,
        fsr4: FSR4Mode = .off,
        fsr4SrcPath: String = "",
        fsr4RCAS: Bool = false,
        fsr4Model: String = "auto",
        enableHDR: Bool = false,
        enableWorkerTuning: Bool = true,
        subrenderWorkers: Int = 5,
        dstorageWorkers: Int = 8,
        customEnv: String = ""
    ) {
        self.repoPath = repoPath
        self.gamePath = gamePath
        self.winePath = winePath
        self.gptkPath = gptkPath
        self.console = console
        self.output = output
        self.renderMode = renderMode
        self.upscaler = upscaler
        self.sharpening = sharpening
        self.sharpener = sharpener
        self.fps = fps
        self.displayMode = displayMode
        self.startMode = startMode
        self.metalMode = metalMode
        self.perfOverlay = perfOverlay
        self.skipBuild = skipBuild
        self.frameGen = frameGen
        self.frameGenerator = frameGenerator
        self.inlineFrameGen = inlineFrameGen
        self.vsyncEnabled = vsyncEnabled
        self.fsr4 = fsr4
        self.fsr4SrcPath = fsr4SrcPath
        self.fsr4RCAS = fsr4RCAS
        self.fsr4Model = fsr4Model
        self.enableHDR = enableHDR
        self.enableWorkerTuning = enableWorkerTuning
        self.subrenderWorkers = subrenderWorkers
        self.dstorageWorkers = dstorageWorkers
        self.customEnv = customEnv
    }
}

public struct LauncherJSON: Codable, Equatable, Sendable {
    public var game: String?
    public var wine: String?
    public var gptk: String?

    public init(game: String? = nil, wine: String? = nil, gptk: String? = nil) {
        self.game = game
        self.wine = wine
        self.gptk = gptk
    }
}

public enum RepoKind: String, Equatable, Sendable {
    case expanded
    case standard
    case unknown
}

public struct RepoInspection: Equatable, Sendable {
    public var path: String
    public var exists: Bool
    public var hasStartScript: Bool
    public var kind: RepoKind
    public var releaseBinaryPath: String?
    public var macdevBinaryPath: String?
    public var supportsFSR4: Bool
    public var supportsFrameGen: Bool
    public var supportsNoQuickStart: Bool
    public var branch: String?
    public var commit: String?

    public var hasAnyBuiltBinary: Bool {
        releaseBinaryPath != nil || macdevBinaryPath != nil
    }

    public var preferredBuiltBinaryPath: String? {
        switch kind {
        case .expanded: releaseBinaryPath ?? macdevBinaryPath
        case .standard, .unknown: macdevBinaryPath ?? releaseBinaryPath
        }
    }
}

public struct GameInspection: Equatable, Sendable {
    public var inputPath: String
    public var resolvedExecutable: String?
    public var missingCompanionFiles: [String]
    public var isValid: Bool
    public var message: String
}

public struct D3DMetalVersion: Comparable, Equatable, Sendable {
    public var major: Int
    public var minor: Int
    public var beta: Int?

    public init(major: Int, minor: Int, beta: Int? = nil) {
        self.major = major
        self.minor = minor
        self.beta = beta
    }

    public var displayString: String {
        if let beta {
            return "\(major).\(minor)b\(beta)"
        }
        return "\(major).\(minor)"
    }

    public static func < (lhs: D3DMetalVersion, rhs: D3DMetalVersion) -> Bool {
        let l = (lhs.major, lhs.minor, lhs.beta ?? Int.max)
        let r = (rhs.major, rhs.minor, rhs.beta ?? Int.max)
        return l < r
    }
}

public struct GPTKInspection: Equatable, Sendable {
    public var inputPath: String
    public var resolvedLibPath: String?
    public var version: D3DMetalVersion?
    public var hasX64Wine: Bool
    public var hasArm64Wine: Bool
    public var hasDXCompiler: Bool
    public var hasD3DShared: Bool
    public var isValid: Bool
    public var message: String
}

public struct WineInspection: Equatable, Sendable {
    public var inputPath: String
    public var resolvedWineExecutable: String?
    public var crossOverRoot: String?
    public var appVersion: String?
    public var bundleBuild: String?
    public var isBundle: Bool
    public var hasX64Wineloader: Bool
    public var hasArm64CrossArchLoader: Bool
    public var hasArm64AppleGPTKSupport: Bool
    public var bundledGPTK: GPTKInspection?
    public var isValid: Bool
    public var message: String
}

public struct FSR4Inspection: Equatable, Sendable {
    public var sourcePath: String?
    public var hasBuildScript: Bool
    public var hasLiteWeights: Bool
    public var hasCachedRuntime: Bool
    public var cachedRuntimePath: String?
    public var message: String
}

public enum DiagnosticSeverity: String, Equatable, Sendable {
    case info
    case warning
    case blocker
}

public struct CompatibilityDiagnostic: Identifiable, Equatable, Sendable {
    public var id: String
    public var severity: DiagnosticSeverity
    public var title: String
    public var detail: String
    public var suggestedAction: SuggestedFix?

    public enum SuggestedFix: Equatable, Sendable {
        case switchToCrossOver(path: String)
        case useExtractedGPTK(path: String)
        case switchToMetal3
        case clearTestPrefix(path: String)
        case cloneFSR4Source
        case enableMetalFXUpscaler
        case useMetalFXFrameGenerator
        case switchFSR4ToFullRG
        case setFrameGen2x
        case optimizeFor40b3FPS
    }
}

public struct WinePrefixInfo: Identifiable, Equatable, Sendable {
    public var id: String { name }
    public var name: String
    public var path: String
    public var arch: String
    public var exists: Bool
    public var sizeBytes: UInt64
}

public struct SystemChecks: Equatable, Sendable {
    public var hasXcodeCLT: Bool
    public var hasRosetta: Bool
    public var missingHomebrewPackages: [String]
    public var hasRustup: Bool
    public var hasCompilerDLL: Bool
    public var compilerPath: String
    public var cacheHome: String
}

public struct LaunchCommandSpec: Equatable, Sendable {
    public var workingDirectory: String
    public var executable: String
    public var arguments: [String]
    public var environment: [String: String]
    public var displayCommand: String

    public init(
        workingDirectory: String,
        executable: String,
        arguments: [String],
        environment: [String: String],
        displayCommand: String
    ) {
        self.workingDirectory = workingDirectory
        self.executable = executable
        self.arguments = arguments
        self.environment = environment
        self.displayCommand = displayCommand
    }
}
