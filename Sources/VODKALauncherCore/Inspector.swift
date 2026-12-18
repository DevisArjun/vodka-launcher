import Foundation

public enum Inspector {
    public static let defaultCacheHome: String = {
        if let env = ProcessInfo.processInfo.environment["LARP_MACOS_HOME"], !env.isEmpty {
            return (env as NSString).expandingTildeInPath
        }
        return ("~/.cache/vodka-macos" as NSString).expandingTildeInPath
    }()

    public static let requiredGameFiles = [
        "MicrosoftGame.config",
        "XboxBvhBuilder.dll",
        "amd_fidelityfx_loader_xbox.dll",
        "libHttpClient.GDK.dll",
        "Bink2Scarlett.dll",
        "common.rpf",
    ]

    public static let expectedGameBytes: UInt64 = 120_181_760

    public static let crossOverNames = ["CrossOver", "CrossOver Preview", "CrossOver-Preview"]

    public static func discoverRepos(homeDirectory: String = NSHomeDirectory()) -> [RepoInspection] {
        let fm = FileManager.default
        let candidates = [
            "\(homeDirectory)/.gemini/antigravity/scratch/vodka-macos",
            "\(homeDirectory)/vodka-macos-expanded",
            "\(homeDirectory)/vodka-macos",
        ]
        var seen = Set<String>()
        var results: [RepoInspection] = []
        for path in candidates {
            let normalized = URL(fileURLWithPath: path).standardizedFileURL.path
            if seen.insert(normalized).inserted, fm.fileExists(atPath: normalized) {
                let info = inspectRepo(at: normalized)
                if info.hasStartScript {
                    results.append(info)
                }
            }
        }
        return results
    }

    public static func discoverWineInstallations() -> [String] {
        let fm = FileManager.default
        let candidates = [
            "/Applications/CrossOver.app",
            "/Applications/CrossOver Preview.app",
            "/Applications/CrossOver-Preview.app",
        ]
        return candidates.filter { fm.fileExists(atPath: $0) }
    }

    public static func discoverGamePath(homeDirectory: String = NSHomeDirectory(), cacheHome: String = defaultCacheHome) -> String? {
        if let saved = readLauncherJSON(cacheHome: cacheHome)?.game, FileManager.default.fileExists(atPath: saved) {
            return saved
        }
        let known = "\(homeDirectory)/Downloads/Grand Theft Auto VI/game/game_scarlett_master.exe"
        if FileManager.default.fileExists(atPath: known) {
            return known
        }
        return nil
    }

    public static func discoverGPTKPath(cacheHome: String = defaultCacheHome, wineInspection: WineInspection? = nil) -> String? {
        let candidates = [
            "\(cacheHome)/gptk/redist/lib",
            wineInspection?.bundledGPTK?.resolvedLibPath,
        ].compactMap { $0 }
        for path in candidates {
            if inspectGPTK(at: path).isValid {
                return path
            }
        }
        return nil
    }

    public static func inspectRepo(at rawPath: String) -> RepoInspection {
        let path = expandPath(rawPath)
        let fm = FileManager.default
        var isDir: ObjCBool = false
        let exists = fm.fileExists(atPath: path, isDirectory: &isDir) && isDir.boolValue
        let startScript = "\(path)/start-macos.sh"
        let setupPy = "\(path)/tools/macos/setup.py"
        let fsr4Py = "\(path)/tools/macos/fsr4.py"
        let hasStartScript = exists && fm.isExecutableFile(atPath: startScript)

        let releaseBin = "\(path)/target/x86_64-pc-windows-gnullvm/release/vodka.exe"
        let macdevBin = "\(path)/target/x86_64-pc-windows-gnullvm/macdev/vodka.exe"
        let releaseBinaryPath = fm.fileExists(atPath: releaseBin) ? releaseBin : nil
        let macdevBinaryPath = fm.fileExists(atPath: macdevBin) ? macdevBin : nil

        let setupText = (try? String(contentsOfFile: setupPy, encoding: .utf8)) ?? ""
        let supportsFSR4 = fm.fileExists(atPath: fsr4Py) || setupText.contains("--fsr4")
        let supportsFrameGen = setupText.contains("--frame-gen")
        let supportsNoQuickStart = setupText.contains("--no-quick-start")
        let supportsRT = setupText.contains("--rt")
        let vodkaShText = (try? String(contentsOfFile: "\(path)/tools/macos/vodka.sh", encoding: .utf8)) ?? ""
        let supportsMipBias = vodkaShText.contains("LARP_MIP_BIAS")
        let supportsMVFGStrict = vodkaShText.contains("LARP_MVFG_FALLBACK")
            || fileContainsASCII(path: "\(path)/crates/larp-gpu/src/dlssfg.rs", needle: "LARP_MVFG_FALLBACK")

        let kind: RepoKind
        if !exists || !hasStartScript {
            kind = .unknown
        } else if supportsFSR4 || supportsFrameGen {
            kind = .expanded
        } else {
            kind = .standard
        }

        let (branch, commit) = readGitHead(at: path)

        return RepoInspection(
            path: path,
            exists: exists,
            hasStartScript: hasStartScript,
            kind: kind,
            releaseBinaryPath: releaseBinaryPath,
            macdevBinaryPath: macdevBinaryPath,
            supportsFSR4: supportsFSR4,
            supportsFrameGen: supportsFrameGen,
            supportsNoQuickStart: supportsNoQuickStart,
            supportsRT: supportsRT,
            supportsMipBias: supportsMipBias,
            supportsMVFGStrict: supportsMVFGStrict,
            branch: branch,
            commit: commit
        )
    }

    public static func inspectGame(at rawPath: String) -> GameInspection {
        let path = expandPath(rawPath)
        let fm = FileManager.default
        guard !path.isEmpty else {
            return GameInspection(
                inputPath: path,
                resolvedExecutable: nil,
                missingCompanionFiles: [],
                isValid: false,
                message: "Select the unpacked Xbox Series game folder or game_scarlett_master.exe."
            )
        }
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: path, isDirectory: &isDir) else {
            return GameInspection(
                inputPath: path,
                resolvedExecutable: nil,
                missingCompanionFiles: [],
                isValid: false,
                message: "Game path does not exist: \(path)"
            )
        }

        let folder: String
        var candidateExes: [String] = []
        if isDir.boolValue {
            folder = path
            let items = (try? fm.contentsOfDirectory(atPath: path)) ?? []
            if items.contains(where: { $0.caseInsensitiveCompare("game_scarlett_master.exe") == .orderedSame }) {
                if let match = items.first(where: { $0.caseInsensitiveCompare("game_scarlett_master.exe") == .orderedSame }) {
                    candidateExes.append("\(path)/\(match)")
                }
            } else {
                for item in items where item.lowercased().hasSuffix(".exe") {
                    candidateExes.append("\(path)/\(item)")
                }
            }
        } else {
            folder = URL(fileURLWithPath: path).deletingLastPathComponent().path
            candidateExes.append(path)
        }

        let folderItems = Set(((try? fm.contentsOfDirectory(atPath: folder)) ?? []).map { $0.lowercased() })
        let missing = requiredGameFiles.filter { !folderItems.contains($0.lowercased()) }

        var matchedExe: String?
        for exe in candidateExes {
            if let attrs = try? fm.attributesOfItem(atPath: exe),
               let size = attrs[.size] as? UInt64,
               size == expectedGameBytes {
                matchedExe = exe
                break
            }
        }

        if matchedExe == nil {
            return GameInspection(
                inputPath: path,
                resolvedExecutable: nil,
                missingCompanionFiles: missing,
                isValid: false,
                message: "No supported 1.0.2.1 executable (\(expectedGameBytes) bytes) found at this location."
            )
        }

        if !missing.isEmpty {
            return GameInspection(
                inputPath: path,
                resolvedExecutable: matchedExe,
                missingCompanionFiles: missing,
                isValid: false,
                message: "Missing companion files: \(missing.joined(separator: ", "))"
            )
        }

        return GameInspection(
            inputPath: path,
            resolvedExecutable: matchedExe,
            missingCompanionFiles: [],
            isValid: true,
            message: "Verified 1.0.2.1 executable and companion files."
        )
    }

    public static func parseD3DMetalVersion(_ raw: String) -> D3DMetalVersion? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let regex = try? NSRegularExpression(pattern: #"^(\d+)\.(\d+)(?:b(\d+))?$"#),
              let match = regex.firstMatch(in: trimmed, range: NSRange(trimmed.startIndex..., in: trimmed)),
              let r1 = Range(match.range(at: 1), in: trimmed),
              let r2 = Range(match.range(at: 2), in: trimmed),
              let major = Int(trimmed[r1]),
              let minor = Int(trimmed[r2])
        else {
            return nil
        }
        var beta: Int?
        if match.range(at: 3).location != NSNotFound,
           let r3 = Range(match.range(at: 3), in: trimmed) {
            beta = Int(trimmed[r3])
        }
        return D3DMetalVersion(major: major, minor: minor, beta: beta)
    }

    public static func inspectGPTK(at rawPath: String) -> GPTKInspection {
        let path = expandPath(rawPath)
        let fm = FileManager.default
        guard !path.isEmpty else {
            return GPTKInspection(
                inputPath: path,
                resolvedLibPath: nil,
                version: nil,
                hasX64Wine: false,
                hasArm64Wine: false,
                hasDXCompiler: false,
                hasD3DShared: false,
                isValid: false,
                message: "Select GPTK 4.0b3+ redist/lib folder or extract from the DMG."
            )
        }

        var subpaths = [".", "lib", "redist/lib", "lib64/apple_gptk", "lib/apple_gptk"]
        for name in crossOverNames {
            for sub in ["lib64/apple_gptk", "lib/apple_gptk", "lib"] {
                subpaths.append("Contents/SharedSupport/\(name)/\(sub)")
            }
        }

        let minSupported = D3DMetalVersion(major: 4, minor: 0, beta: 3)
        var bestOldVersion: D3DMetalVersion?

        for sub in subpaths {
            let candidate = sub == "." ? path : "\(path)/\(sub)"
            let resolved = URL(fileURLWithPath: candidate).resolvingSymlinksInPath().path
            let resources = "\(resolved)/external/D3DMetal.framework/Versions/A/Resources"
            let plistPath = "\(resources)/Info.plist"
            guard let plist = NSDictionary(contentsOfFile: plistPath),
                  let versionStr = plist["CFBundleShortVersionString"] as? String,
                  let version = parseD3DMetalVersion(versionStr)
            else {
                continue
            }

            let hasDXCompiler = fm.fileExists(atPath: "\(resources)/libdxcompiler.dylib")
            let hasD3DShared = fm.fileExists(atPath: "\(resolved)/external/libd3dshared.dylib")
            let hasX64Wine = fm.fileExists(atPath: "\(resolved)/wine/x86_64-windows/d3d12.dll")
                && fm.fileExists(atPath: "\(resolved)/wine/x86_64-windows/dxgi.dll")
            let hasArm64Wine = fm.fileExists(atPath: "\(resolved)/wine/aarch64-windows/d3d12.dll")
                && fm.fileExists(atPath: "\(resolved)/wine/aarch64-windows/dxgi.dll")

            if version < minSupported {
                bestOldVersion = version
                continue
            }

            if hasDXCompiler && hasD3DShared && hasX64Wine {
                return GPTKInspection(
                    inputPath: path,
                    resolvedLibPath: resolved,
                    version: version,
                    hasX64Wine: hasX64Wine,
                    hasArm64Wine: hasArm64Wine,
                    hasDXCompiler: hasDXCompiler,
                    hasD3DShared: hasD3DShared,
                    isValid: true,
                    message: "D3DMetal \(version.displayString) ready\(hasArm64Wine ? " (x86_64 + arm64)" : " (x86_64)")"
                )
            }
        }

        if let old = bestOldVersion {
            return GPTKInspection(
                inputPath: path,
                resolvedLibPath: nil,
                version: old,
                hasX64Wine: false,
                hasArm64Wine: false,
                hasDXCompiler: false,
                hasD3DShared: false,
                isValid: false,
                message: "Found D3DMetal \(old.displayString), which is too old (4.0b3 or newer required)."
            )
        }

        return GPTKInspection(
            inputPath: path,
            resolvedLibPath: nil,
            version: nil,
            hasX64Wine: false,
            hasArm64Wine: false,
            hasDXCompiler: false,
            hasD3DShared: false,
            isValid: false,
            message: "No complete GPTK 4.0b3+ redist/lib (external + wine) found at \(path)."
        )
    }

    public static func inspectWine(at rawPath: String) -> WineInspection {
        let path = expandPath(rawPath)
        let fm = FileManager.default
        guard !path.isEmpty, fm.fileExists(atPath: path) else {
            return WineInspection(
                inputPath: path,
                resolvedWineExecutable: nil,
                crossOverRoot: nil,
                appVersion: nil,
                bundleBuild: nil,
                isBundle: false,
                hasX64Wineloader: false,
                hasArm64CrossArchLoader: false,
                hasArm64AppleGPTKSupport: false,
                bundledGPTK: nil,
                isValid: false,
                message: "Select CrossOver.app, CrossOver Preview.app, MetalSharp-Wine.app, or a bin/wine executable."
            )
        }

        var candidates: [String] = []
        for name in crossOverNames {
            candidates.append("\(path)/Contents/SharedSupport/\(name)/bin/wine")
        }
        candidates.append("\(path)/bin/wine")
        // MetalSharp Wine is a plain app bundle whose loader is Contents/MacOS/wine.
        candidates.append("\(path)/Contents/MacOS/wine")
        candidates.append(path)

        guard let wineExe = candidates.first(where: { fm.isExecutableFile(atPath: $0) }) else {
            return WineInspection(
                inputPath: path,
                resolvedWineExecutable: nil,
                crossOverRoot: nil,
                appVersion: nil,
                bundleBuild: nil,
                isBundle: false,
                hasX64Wineloader: false,
                hasArm64CrossArchLoader: false,
                hasArm64AppleGPTKSupport: false,
                bundledGPTK: nil,
                isValid: false,
                message: "Could not find executable bin/wine inside \(path)."
            )
        }

        let wineURL = URL(fileURLWithPath: wineExe)
        let cxRootURL = wineURL.deletingLastPathComponent().deletingLastPathComponent()
        let cxRoot = cxRootURL.path
        let isBundle = cxRootURL.deletingLastPathComponent().lastPathComponent == "SharedSupport"
            && crossOverNames.contains(cxRootURL.lastPathComponent)
        let appRootURL = cxRootURL.deletingLastPathComponent()
        let isMetalSharp = cxRootURL.lastPathComponent == "Contents"
            && appRootURL.pathExtension == "app"
            && fm.isExecutableFile(atPath: "\(cxRoot)/MacOS/wine")

        var appVersion: String?
        var bundleBuild: String?
        if isBundle {
            let appPlistPath = cxRootURL
                .deletingLastPathComponent()
                .deletingLastPathComponent()
                .appendingPathComponent("Info.plist").path
            if let plist = NSDictionary(contentsOfFile: appPlistPath) {
                appVersion = plist["CFBundleShortVersionString"] as? String
                bundleBuild = plist["CFBundleVersion"] as? String
            }
        } else if isMetalSharp {
            if let plist = NSDictionary(contentsOfFile: "\(cxRoot)/Info.plist") {
                appVersion = plist["CFBundleShortVersionString"] as? String
                bundleBuild = plist["CFBundleVersion"] as? String
            }
        }

        let hasX64Wineloader = fm.isExecutableFile(atPath: "\(cxRoot)/bin/wineloader")
        let arm64Loader = "\(cxRoot)/lib/wine/aarch64-unix/wine.app/Contents/MacOS/wine"
        let hasArm64CrossArchLoader = fm.isExecutableFile(atPath: arm64Loader)
            && fm.fileExists(atPath: "\(cxRoot)/lib/wine/aarch64-windows/winewrapper.exe")

        let arm64Ntdll = "\(cxRoot)/lib/wine/aarch64-unix/ntdll.so"
        let arm64NtdllHasAppleGPTK = fileContainsASCII(path: arm64Ntdll, needle: "CX_APPLEGPTK")
        let arm64GPTKDll = fm.fileExists(atPath: "\(cxRoot)/lib/apple_gptk/wine/aarch64-windows/d3d12.dll")
        let hasArm64AppleGPTKSupport = arm64NtdllHasAppleGPTK || arm64GPTKDll

        var bundledGPTK: GPTKInspection?
        for sub in ["lib64/apple_gptk", "lib/apple_gptk", "lib"] {
            let candidate = "\(cxRoot)/\(sub)"
            if fm.fileExists(atPath: candidate) {
                let g = inspectGPTK(at: candidate)
                if g.isValid || g.version != nil {
                    bundledGPTK = g
                    break
                }
            }
        }
        if isMetalSharp, bundledGPTK == nil {
            let candidate = "\(cxRoot)/share/metalsharp/runtime/d3dmetal-gptk4-beta4"
            if fm.fileExists(atPath: candidate) {
                bundledGPTK = inspectGPTK(at: candidate)
            }
        }

        let versionLabel = [appVersion, bundleBuild].compactMap { $0 }.joined(separator: " / ")
        let summary: String
        if isMetalSharp {
            summary = "MetalSharp Wine\(versionLabel.isEmpty ? "" : " \(versionLabel)") · ARM64 CrossArch"
        } else {
            summary = versionLabel.isEmpty ? cxRoot : "Version \(versionLabel)"
        }
        return WineInspection(
            inputPath: path,
            resolvedWineExecutable: wineExe,
            crossOverRoot: cxRoot,
            appVersion: appVersion,
            bundleBuild: bundleBuild,
            isBundle: isBundle,
            hasX64Wineloader: hasX64Wineloader,
            hasArm64CrossArchLoader: hasArm64CrossArchLoader,
            hasArm64AppleGPTKSupport: hasArm64AppleGPTKSupport,
            bundledGPTK: bundledGPTK,
            isValid: true,
            message: summary,
            isMetalSharpCrossArch: isMetalSharp
        )
    }

    public static func inspectFSR4(
        sourceInput: String,
        repoPath: String,
        cacheHome: String = defaultCacheHome,
        homeDirectory: String = NSHomeDirectory()
    ) -> FSR4Inspection {
        let fm = FileManager.default
        var candidates: [String] = []
        let explicit = expandPath(sourceInput)
        if !explicit.isEmpty {
            candidates.append(explicit)
        }
        if let envSrc = ProcessInfo.processInfo.environment["VODKA_FSR4_SRC"], !envSrc.isEmpty {
            candidates.append(expandPath(envSrc))
        }
        candidates.append("\(homeDirectory)/fsr4-native-macos")
        let expandedRepo = expandPath(repoPath)
        if !expandedRepo.isEmpty {
            let parent = URL(fileURLWithPath: expandedRepo).deletingLastPathComponent().path
            candidates.append("\(parent)/fsr4-native-macos")
        }

        var foundSource: String?
        for candidate in candidates {
            let resolved = URL(fileURLWithPath: candidate).resolvingSymlinksInPath().path
            if fm.fileExists(atPath: "\(resolved)/tools/native/build_runtime.py") {
                foundSource = resolved
                break
            }
        }

        let hasLiteWeights = foundSource.map { fm.fileExists(atPath: "\($0)/build/fsr412_model/initializers-lite.bin") } ?? false

        var cachedRuntimePath: String?
        if let items = try? fm.contentsOfDirectory(atPath: cacheHome) {
            for item in items where item.hasPrefix("fsr4-runtime-") {
                let dir = "\(cacheHome)/\(item)"
                if fm.fileExists(atPath: "\(dir)/libfsr4hook.dylib") && fm.fileExists(atPath: "\(dir)/build/runtime-msl-v1") {
                    cachedRuntimePath = dir
                    break
                }
            }
        }

        if let foundSource {
            let liteNote = hasLiteWeights ? "with INT8 Lite weights" : "full/lossy/full-rg ready (no Lite weights)"
            let cacheNote = cachedRuntimePath != nil ? " · hook cached" : ""
            return FSR4Inspection(
                sourcePath: foundSource,
                hasBuildScript: true,
                hasLiteWeights: hasLiteWeights,
                hasCachedRuntime: cachedRuntimePath != nil,
                cachedRuntimePath: cachedRuntimePath,
                message: "Found at \(foundSource) (\(liteNote)\(cacheNote))"
            )
        }

        return FSR4Inspection(
            sourcePath: nil,
            hasBuildScript: false,
            hasLiteWeights: false,
            hasCachedRuntime: cachedRuntimePath != nil,
            cachedRuntimePath: cachedRuntimePath,
            message: "pikandchute/fsr4-native-macos not found (expected at ~/fsr4-native-macos or --fsr4-src)."
        )
    }

    public static func compatibilityAdvice(
        repo: RepoInspection,
        wine: WineInspection,
        gptk: GPTKInspection,
        fsr4: FSR4Inspection,
        config: LauncherConfig,
        prefixes: [WinePrefixInfo],
        hostMemoryGiB: Int = Int((ProcessInfo.processInfo.physicalMemory + (1 << 29)) >> 30)
    ) -> [CompatibilityDiagnostic] {
        var diagnostics: [CompatibilityDiagnostic] = []

        if wine.isValid && wine.hasArm64CrossArchLoader && !wine.hasArm64AppleGPTKSupport {
            let crossOverExists = FileManager.default.fileExists(atPath: "/Applications/CrossOver.app")
            diagnostics.append(CompatibilityDiagnostic(
                id: "preview-no-arm64-d3dmetal",
                severity: .blocker,
                title: "CrossOver Preview (\(wine.appVersion ?? "installed")) lacks ARM64 D3DMetal",
                detail: "This CrossOver Preview build has an ARM64 Wine binary, so vodka-macos-expanded enters CrossArch mode, but ntdll.so and apple_gptk lack ARM64 D3DMetal support. Launching with it falls back to vkd3d (0x887A0004). Update to CrossOver Preview 20261211+ or switch to CrossOver 26.3.",
                suggestedAction: crossOverExists ? .switchToCrossOver(path: "/Applications/CrossOver.app") : nil
            ))
        }

        if wine.isValid && wine.isBundle && !wine.hasX64Wineloader && !repo.supportsFSR4 && !wine.hasArm64CrossArchLoader {
            diagnostics.append(CompatibilityDiagnostic(
                id: "standard-missing-wineloader",
                severity: .blocker,
                title: "Selected CrossOver bundle lacks bin/wineloader",
                detail: "Standard vodka-macos requires bin/wineloader (present in CrossOver 26.3) and rejects this CrossOver Preview bundle.",
                suggestedAction: FileManager.default.fileExists(atPath: "/Applications/CrossOver.app")
                    ? .switchToCrossOver(path: "/Applications/CrossOver.app") : nil
            ))
        } else if wine.isValid && wine.isBundle && !wine.hasX64Wineloader && repo.kind == .standard {
            diagnostics.append(CompatibilityDiagnostic(
                id: "standard-preview-mismatch",
                severity: .blocker,
                title: "Standard vodka-macos does not support CrossOver Preview's layout",
                detail: "Select CrossOver.app (26.3) for standard vodka-macos, or switch to vodka-macos-expanded with CrossOver Preview 20261211+.",
                suggestedAction: FileManager.default.fileExists(atPath: "/Applications/CrossOver.app")
                    ? .switchToCrossOver(path: "/Applications/CrossOver.app") : nil
            ))
        }

        let usingRosettaCrossOver = wine.isValid && !wine.hasArm64CrossArchLoader
        if let testPrefix = prefixes.first(where: { $0.name == "wineprefix-test" && $0.exists && $0.arch == "arm64" }),
           usingRosettaCrossOver {
            diagnostics.append(CompatibilityDiagnostic(
                id: "stale-arm64-test-prefix",
                severity: .warning,
                title: "Stale ARM64 wineprefix-test detected",
                detail: "wineprefix-test contains ARM64 DLLs from an earlier CrossOver Preview run. Clear it before running with Rosetta CrossOver so lighting-probe doesn't fail with c000007b.",
                suggestedAction: .clearTestPrefix(path: testPrefix.path)
            ))
        }

        if let ver = gptk.version, ver < D3DMetalVersion(major: 4, minor: 0, beta: 4), config.metalMode == .metal4 {
            diagnostics.append(CompatibilityDiagnostic(
                id: "mtl4-on-4b3",
                severity: .warning,
                title: "Metal 4 enabled on D3DMetal \(ver.displayString)",
                detail: "D3DMetal 4.0b3 can fault in Metal 4 mode (vodka.sh defaults to D3DM_MTL4=0 on 4.0b3). Switch to Metal 3 unless testing 4.0b4+.",
                suggestedAction: .switchToMetal3
            ))
        }

        if !gptk.isValid {
            let extracted = "\(defaultCacheHome)/gptk/redist/lib"
            let extractedValid = inspectGPTK(at: extracted).isValid
            diagnostics.append(CompatibilityDiagnostic(
                id: "gptk-invalid",
                severity: .blocker,
                title: "Valid GPTK 4.0b3+ redist/lib required",
                detail: gptk.message,
                suggestedAction: extractedValid ? .useExtractedGPTK(path: extracted) : nil
            ))
        }

        if repo.supportsFSR4 && config.fsr4 != .off {
            if !fsr4.hasBuildScript {
                diagnostics.append(CompatibilityDiagnostic(
                    id: "fsr4-source-missing",
                    severity: .blocker,
                    title: "FSR 4 source repo (fsr4-native-macos) not found",
                    detail: "tools/macos/fsr4.py builds libfsr4hook.dylib from pikandchute/fsr4-native-macos. Clone it to ~/fsr4-native-macos or set --fsr4-src.",
                    suggestedAction: .cloneFSR4Source
                ))
            } else if config.fsr4.requiresLiteWeights && !fsr4.hasLiteWeights {
                diagnostics.append(CompatibilityDiagnostic(
                    id: "fsr4-lite-weights-missing",
                    severity: .blocker,
                    title: "FSR 4.1.2 INT8 Lite weights missing",
                    detail: "--fsr4 \(config.fsr4.rawValue) requires build/fsr412_model/initializers-lite.bin from amdvkffx64.dll. Use Full RG / Full / Lossy instead, or import the weights.",
                    suggestedAction: .switchFSR4ToFullRG
                ))
            }

            if config.upscaler == .off {
                diagnostics.append(CompatibilityDiagnostic(
                    id: "fsr4-needs-metalfx",
                    severity: .blocker,
                    title: "FSR 4 hook requires MetalFX / DLSS upscaler enabled",
                    detail: "vodka.sh rejects --fsr4 when D3DM_ENABLE_METALFX=0. Switch Upscaler to MetalFX (DLSS NGX Bridge) so D3DMetal calls the hooked MetalFX scaler.",
                    suggestedAction: .enableMetalFXUpscaler
                ))
            } else if config.upscaler != .metalfx {
                diagnostics.append(CompatibilityDiagnostic(
                    id: "fsr4-expects-dlss-path",
                    severity: .warning,
                    title: "FSR 4 hooks MetalFX (DLSS NGX path)",
                    detail: "When Upscaler is set to \(config.upscaler.rawValue), the title uses its \(config.upscaler.rawValue) path instead of D3DMetal's MetalFX scaler unless MetalFX (DLSS NGX Bridge) is selected.",
                    suggestedAction: .enableMetalFXUpscaler
                ))
            }

            if config.metalMode == .metal3 || (gptk.version.map { $0 < D3DMetalVersion(major: 4, minor: 0, beta: 4) } ?? false) {
                diagnostics.append(CompatibilityDiagnostic(
                    id: "fsr4-metal4-note",
                    severity: .warning,
                    title: "FSR 4 hook is built for Metal 4 / D3DMetal 4.0b4+",
                    detail: "D3DMetal 4.0b3 or Metal 3 (D3DM_MTL4=0) may not invoke the Metal 4 temporal scaler descriptors that fsr4-native-macos hooks."
                ))
            }
        }

        if config.frameGen != .off {
            if config.upscaler == .off {
                diagnostics.append(CompatibilityDiagnostic(
                    id: "fg-needs-upscaler",
                    severity: .warning,
                    title: "Frame Generation requires an active upscaler",
                    detail: "Select MetalFX (DLSS NGX Bridge) as the upscaler to generate intermediate frames on Mac.",
                    suggestedAction: .enableMetalFXUpscaler
                ))
            }
            if !repo.supportsFrameGen && (config.frameGen == .x3 || config.frameGen == .x4) {
                diagnostics.append(CompatibilityDiagnostic(
                    id: "fg-3x4x-expanded-only",
                    severity: .warning,
                    title: "3×/4× MVFG is only supported in vodka-macos-expanded",
                    detail: "Standard vodka-macos supports up to 2× Frame Generation. Switch Frame Gen to 2× or select vodka-macos-expanded.",
                    suggestedAction: .setFrameGen2x
                ))
            }
        }

        let hasAMDFSRDlls = hasFidelityFXRuntime(repo: repo, customEnv: config.customEnv)
        if (config.upscaler == .fsr || (config.frameGen != .off && config.frameGenerator == .fsr)) && !hasAMDFSRDlls {
            diagnostics.append(CompatibilityDiagnostic(
                id: "fsr-dlls-missing-on-mac",
                severity: .warning,
                title: "AMD FSR Windows DLLs missing — Frame Gen & MetalFX disabled",
                detail: "Upscaler/Frame Generator is set to AMD FSR DLL (LARP_UPSCALER=fsr / LARP_FRAME_GENERATOR=fsr), which requires Windows amd_fidelityfx_loader_dx12.dll in LARP_FSR_PATH. Without it, Frame Generation does not run and you get ~20 base FPS. Use MetalFX (DLSS NGX Bridge) on Mac instead.",
                suggestedAction: .useMetalFXFrameGenerator
            ))
        }

        if let ver = gptk.version, ver < D3DMetalVersion(major: 4, minor: 0, beta: 4),
           !wine.hasArm64CrossArchLoader,
           (config.console == .seriesX || config.fsr4 != .off || config.fps == .f60) {
            diagnostics.append(CompatibilityDiagnostic(
                id: "rosetta-40b3-fps-tip",
                severity: .info,
                title: "Rosetta + D3DMetal 4.0b3 performance tip",
                detail: "Series X + 60 FPS cap + neural FSR 4 on Rosetta/4.0b3 averages ~20 base FPS. For smoother 40–60 FPS with 2× MetalFX Frame Gen, use Series S, 30 FPS cap, and native MetalFX (FSR 4 Off).",
                suggestedAction: .optimizeFor40b3FPS
            ))
        }

        if hostMemoryGiB > 0 && hostMemoryGiB <= 18 && repo.supportsRT && config.rayTracing == .hardware {
            diagnostics.append(CompatibilityDiagnostic(
                id: "rt-hardware-on-16gb",
                severity: .warning,
                title: "Hardware RT forced on \(hostMemoryGiB) GB unified memory",
                detail: "Forcing Hardware RT (--rt hardware) disables vodka-macos's 16 GB RAM budget protection and can trigger texture blur/stutter or memory pressure. Switch Ray Tracing to Auto or Off for 16 GB M-series Macs.",
                suggestedAction: .setRayTracingAuto
            ))
        }

        if (config.frameGen == .x3 || config.frameGen == .x4) && repo.supportsMVFGStrict && !config.mvfgFallback {
            diagnostics.append(CompatibilityDiagnostic(
                id: "mvfg-strict-fallback-off",
                severity: .info,
                title: "Strict 2× MetalFX Frame Gen active (MVFG fallback disabled)",
                detail: "With 3×/4× selected, MVFG stays off unless you enable MVFG Error Fallback (LARP_MVFG_FALLBACK=1) or run an adapter supporting native multi-frame generation, preventing blurry fallback artifacts.",
                suggestedAction: nil
            ))
        }

        return diagnostics
    }

    public static func hasFidelityFXRuntime(repo: RepoInspection, customEnv: String) -> Bool {
        var custom: [String: String] = [:]
        CommandBuilder.applyCustomEnv(customEnv, into: &custom)
        let fsrPath = custom["LARP_FSR_PATH"] ?? ProcessInfo.processInfo.environment["LARP_FSR_PATH"]
        if let fsrPath, !fsrPath.isEmpty {
            let expanded = expandPath(fsrPath)
            if FileManager.default.fileExists(atPath: "\(expanded)/amd_fidelityfx_loader_dx12.dll") {
                return true
            }
        }
        if let bin = repo.preferredBuiltBinaryPath {
            let dir = URL(fileURLWithPath: bin).deletingLastPathComponent().path
            if FileManager.default.fileExists(atPath: "\(dir)/amd_fidelityfx_loader_dx12.dll") {
                return true
            }
        }
        return false
    }

    public static func inspectPrefixes(cacheHome: String = defaultCacheHome) -> [WinePrefixInfo] {
        let names = ["wineprefix", "wineprefix-crossarch", "wineprefix-test", "wineprefix-crossarch-test"]
        let fm = FileManager.default
        return names.map { name in
            let path = "\(cacheHome)/\(name)"
            let exists = fm.fileExists(atPath: path)
            let arch = exists ? detectPrefixArch(at: path) : "none"
            let size = exists ? directorySize(at: path) : 0
            return WinePrefixInfo(name: name, path: path, arch: arch, exists: exists, sizeBytes: size)
        }
    }

    public static func detectPrefixArch(at prefixPath: String) -> String {
        let kernel32 = "\(prefixPath)/drive_c/windows/system32/kernel32.dll"
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: kernel32), options: .mappedIfSafe),
              data.count >= 0x40,
              data[0] == 0x4D, data[1] == 0x5A
        else {
            return "unknown"
        }
        let peOffset = Int(data[0x3C]) | (Int(data[0x3D]) << 8) | (Int(data[0x3E]) << 16) | (Int(data[0x3F]) << 24)
        guard peOffset >= 0, peOffset + 6 <= data.count,
              data[peOffset] == 0x50, data[peOffset + 1] == 0x45, data[peOffset + 2] == 0, data[peOffset + 3] == 0
        else {
            return "unknown"
        }
        let machine = UInt16(data[peOffset + 4]) | (UInt16(data[peOffset + 5]) << 8)
        switch machine {
        case 0x8664: return "x86_64"
        case 0xAA64: return "arm64"
        case 0x014C: return "i386"
        default: return String(format: "0x%04x", machine)
        }
    }

    public static func inspectSystem(cacheHome: String = defaultCacheHome) -> SystemChecks {
        let fm = FileManager.default
        let hasXcodeCLT = fm.fileExists(atPath: "/Library/Developer/CommandLineTools/usr/bin/clang")
            || fm.fileExists(atPath: "/Applications/Xcode.app/Contents/Developer/usr/bin/clang")

        let rosettaTask = Process()
        rosettaTask.executableURL = URL(fileURLWithPath: "/usr/bin/arch")
        rosettaTask.arguments = ["-x86_64", "/usr/bin/true"]
        rosettaTask.standardOutput = FileHandle.nullDevice
        rosettaTask.standardError = FileHandle.nullDevice
        let hasRosetta = ((try? rosettaTask.run()) != nil) && {
            rosettaTask.waitUntilExit()
            return rosettaTask.terminationStatus == 0
        }()

        let brewChecks = [
            ("llvm", "/opt/homebrew/opt/llvm/bin/clang++"),
            ("lld", "/opt/homebrew/opt/lld/bin/ld.lld"),
            ("mingw-w64", "/opt/homebrew/opt/mingw-w64/toolchain-x86_64/bin/x86_64-w64-mingw32-gcc"),
        ]
        let missingBrew = brewChecks.compactMap { fm.isExecutableFile(atPath: $0.1) ? nil : $0.0 }
        let hasRustup = fm.isExecutableFile(atPath: "/opt/homebrew/opt/rustup/bin/rustup")
            || fm.isExecutableFile(atPath: ("~/.cargo/bin/rustup" as NSString).expandingTildeInPath)
            || fm.isExecutableFile(atPath: "/opt/homebrew/bin/rustup")

        let compilerPath = "\(cacheHome)/bin/d3dcompiler_47.dll"
        let hasCompilerDLL = fm.fileExists(atPath: compilerPath)

        return SystemChecks(
            hasXcodeCLT: hasXcodeCLT,
            hasRosetta: hasRosetta,
            missingHomebrewPackages: missingBrew,
            hasRustup: hasRustup,
            hasCompilerDLL: hasCompilerDLL,
            compilerPath: compilerPath,
            cacheHome: cacheHome
        )
    }

    public static func readLauncherJSON(cacheHome: String = defaultCacheHome) -> LauncherJSON? {
        let url = URL(fileURLWithPath: "\(cacheHome)/launcher.json")
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(LauncherJSON.self, from: data)
    }

    /// The CrossArch play preset reads the game from launcher.json instead of
    /// argv. Keep the launcher's selected game in sync without touching the
    /// saved wine and gptk paths. Returns whether the file changed.
    @discardableResult
    public static func syncLauncherGamePath(_ gamePath: String, cacheHome: String = defaultCacheHome) -> Bool {
        let url = URL(fileURLWithPath: "\(cacheHome)/launcher.json")
        let expanded = expandPath(gamePath)
        guard !expanded.isEmpty,
              let data = try? Data(contentsOf: url),
              var object = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        else { return false }
        if object["game"] as? String == expanded { return false }
        object["game"] = expanded
        guard let updated = try? JSONSerialization.data(
            withJSONObject: object,
            options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        ) else { return false }
        return (try? updated.write(to: url, options: .atomic)) != nil
    }

    public static func readGitHead(at repoPath: String) -> (branch: String?, commit: String?) {
        let headFile = "\(repoPath)/.git/HEAD"
        guard let head = try? String(contentsOfFile: headFile, encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines) else {
            return (nil, nil)
        }
        if head.hasPrefix("ref: ") {
            let ref = String(head.dropFirst(5))
            let branch = ref.split(separator: "/").last.map(String.init)
            let refPath = "\(repoPath)/.git/\(ref)"
            let sha = (try? String(contentsOfFile: refPath, encoding: .utf8))?
                .trimmingCharacters(in: .whitespacesAndNewlines)
            return (branch, sha.map { String($0.prefix(7)) })
        }
        return (nil, String(head.prefix(7)))
    }

    public static func expandPath(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        return (trimmed as NSString).expandingTildeInPath
    }

    private static func fileContainsASCII(path: String, needle: String) -> Bool {
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: path), options: .mappedIfSafe),
              let needleData = needle.data(using: .ascii)
        else {
            return false
        }
        return data.range(of: needleData) != nil
    }

    private static func directorySize(at path: String) -> UInt64 {
        let fm = FileManager.default
        guard let enumerator = fm.enumerator(
            at: URL(fileURLWithPath: path),
            includingPropertiesForKeys: [.fileSizeKey, .isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) else {
            return 0
        }
        var total: UInt64 = 0
        for case let url as URL in enumerator {
            guard let vals = try? url.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey]),
                  vals.isRegularFile == true,
                  let size = vals.fileSize
            else { continue }
            total += UInt64(size)
        }
        return total
    }
}
