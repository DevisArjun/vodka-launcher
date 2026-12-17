import Foundation
import XCTest
@testable import VODKALauncherCore

final class VODKALauncherCoreTests: XCTestCase {
    func testParseD3DMetalVersions() {
        let b3 = Inspector.parseD3DMetalVersion("4.0b3")
        let b4 = Inspector.parseD3DMetalVersion("4.0b4")
        let final40 = Inspector.parseD3DMetalVersion("4.0")
        let v30 = Inspector.parseD3DMetalVersion("3.0")

        XCTAssertNotNil(b3)
        XCTAssertNotNil(b4)
        XCTAssertNotNil(final40)
        XCTAssertNotNil(v30)
        XCTAssertTrue(v30! < b3!)
        XCTAssertTrue(b3! < b4!)
        XCTAssertTrue(b4! < final40!)
        XCTAssertEqual(b3!.displayString, "4.0b3")
        XCTAssertEqual(final40!.displayString, "4.0")
        XCTAssertNil(Inspector.parseD3DMetalVersion("invalid"))
    }

    func testGPTKAndWineInspectionAndDiagnostics() throws {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("vodka-test-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmp) }

        let gptkLib = tmp.appendingPathComponent("gptk/redist/lib")
        let res = gptkLib.appendingPathComponent("external/D3DMetal.framework/Versions/A/Resources")
        let x64Wine = gptkLib.appendingPathComponent("wine/x86_64-windows")
        try FileManager.default.createDirectory(at: res, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: x64Wine, withIntermediateDirectories: true)
        try NSDictionary(dictionary: ["CFBundleShortVersionString": "4.0b3"])
            .write(to: res.appendingPathComponent("Info.plist"))
        try Data().write(to: res.appendingPathComponent("libdxcompiler.dylib"))
        try Data().write(to: gptkLib.appendingPathComponent("external/libd3dshared.dylib"))
        try Data().write(to: x64Wine.appendingPathComponent("d3d12.dll"))
        try Data().write(to: x64Wine.appendingPathComponent("dxgi.dll"))

        let gptk = Inspector.inspectGPTK(at: tmp.appendingPathComponent("gptk").path)
        XCTAssertTrue(gptk.isValid)
        XCTAssertEqual(gptk.version?.displayString, "4.0b3")
        XCTAssertTrue(gptk.hasX64Wine)
        XCTAssertFalse(gptk.hasArm64Wine)

        let previewApp = tmp.appendingPathComponent("CrossOver Preview.app")
        let cxRoot = previewApp.appendingPathComponent("Contents/SharedSupport/CrossOver")
        let binDir = cxRoot.appendingPathComponent("bin")
        let arm64WineMacOS = cxRoot.appendingPathComponent("lib/wine/aarch64-unix/wine.app/Contents/MacOS")
        let arm64Win = cxRoot.appendingPathComponent("lib/wine/aarch64-windows")
        let arm64Unix = cxRoot.appendingPathComponent("lib/wine/aarch64-unix")
        try FileManager.default.createDirectory(at: binDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: arm64WineMacOS, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: arm64Win, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: arm64Unix, withIntermediateDirectories: true)
        try NSDictionary(dictionary: ["CFBundleShortVersionString": "20261111", "CFBundleVersion": "27.0.0.41303"])
            .write(to: previewApp.appendingPathComponent("Contents/Info.plist"))

        let wineBin = binDir.appendingPathComponent("wine")
        let arm64Loader = arm64WineMacOS.appendingPathComponent("wine")
        try Data("#!/bin/sh\n".utf8).write(to: wineBin)
        try Data("#!/bin/sh\n".utf8).write(to: arm64Loader)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: wineBin.path)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: arm64Loader.path)
        try Data().write(to: arm64Win.appendingPathComponent("winewrapper.exe"))
        try Data("stub ntdll without apple gptk".utf8).write(to: arm64Unix.appendingPathComponent("ntdll.so"))

        let wine = Inspector.inspectWine(at: previewApp.path)
        XCTAssertTrue(wine.isValid)
        XCTAssertTrue(wine.hasArm64CrossArchLoader)
        XCTAssertFalse(wine.hasArm64AppleGPTKSupport)
        XCTAssertEqual(wine.appVersion, "20261111")

        let repo = RepoInspection(
            path: tmp.path,
            exists: true,
            hasStartScript: true,
            kind: .expanded,
            releaseBinaryPath: "/tmp/vodka.exe",
            macdevBinaryPath: nil,
            supportsFSR4: true,
            supportsFrameGen: true,
            supportsNoQuickStart: false,
            branch: "main",
            commit: "4b023a8"
        )
        let missingFSR4 = FSR4Inspection(
            sourcePath: nil,
            hasBuildScript: false,
            hasLiteWeights: false,
            hasCachedRuntime: false,
            cachedRuntimePath: nil,
            message: "missing"
        )
        let cfg = LauncherConfig(
            repoPath: tmp.path,
            gamePath: "/tmp/game.exe",
            winePath: previewApp.path,
            gptkPath: gptk.resolvedLibPath!,
            fsr4: .fullRG
        )
        let diags = Inspector.compatibilityAdvice(
            repo: repo,
            wine: wine,
            gptk: gptk,
            fsr4: missingFSR4,
            config: cfg,
            prefixes: []
        )
        XCTAssertTrue(diags.contains(where: { $0.id == "preview-no-arm64-d3dmetal" && $0.severity == .blocker }))
        XCTAssertTrue(diags.contains(where: { $0.id == "fsr4-source-missing" && $0.severity == .blocker }))

        let fsrMissingCfg = LauncherConfig(
            repoPath: tmp.path,
            gamePath: "/tmp/game.exe",
            winePath: previewApp.path,
            gptkPath: gptk.resolvedLibPath!,
            upscaler: .fsr,
            frameGen: .x2,
            frameGenerator: .fsr
        )
        let fsrDiags = Inspector.compatibilityAdvice(
            repo: repo,
            wine: wine,
            gptk: gptk,
            fsr4: missingFSR4,
            config: fsrMissingCfg,
            prefixes: []
        )
        XCTAssertTrue(fsrDiags.contains(where: { $0.id == "fsr-dlls-missing-on-mac" && $0.severity == .warning }))
    }

    func testFSR4InspectionAndCommandBuilder() throws {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("vodka-fsr4-\(UUID().uuidString)")
        let fsr4Src = tmp.appendingPathComponent("fsr4-native-macos")
        let buildTools = fsr4Src.appendingPathComponent("tools/native")
        let cacheHome = tmp.appendingPathComponent("cache")
        let cachedRT = cacheHome.appendingPathComponent("fsr4-runtime-abc123/build")
        try FileManager.default.createDirectory(at: buildTools, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: cachedRT, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmp) }

        try Data().write(to: buildTools.appendingPathComponent("build_runtime.py"))
        try Data().write(to: cacheHome.appendingPathComponent("fsr4-runtime-abc123/libfsr4hook.dylib"))
        try Data().write(to: cachedRT.appendingPathComponent("runtime-msl-v1"))

        let fsr4Info = Inspector.inspectFSR4(
            sourceInput: fsr4Src.path,
            repoPath: tmp.appendingPathComponent("repo").path,
            cacheHome: cacheHome.path,
            homeDirectory: tmp.path
        )
        XCTAssertTrue(fsr4Info.hasBuildScript)
        XCTAssertFalse(fsr4Info.hasLiteWeights)
        XCTAssertTrue(fsr4Info.hasCachedRuntime)

        let expandedRepo = RepoInspection(
            path: "/Users/test/vodka-macos-expanded",
            exists: true,
            hasStartScript: true,
            kind: .expanded,
            releaseBinaryPath: "/Users/test/vodka-macos-expanded/target/x86_64-pc-windows-gnullvm/release/vodka.exe",
            macdevBinaryPath: nil,
            supportsFSR4: true,
            supportsFrameGen: true,
            supportsNoQuickStart: false,
            branch: "main",
            commit: "4b023a8"
        )
        let wine = WineInspection(
            inputPath: "/Applications/CrossOver.app",
            resolvedWineExecutable: "/Applications/CrossOver.app/Contents/SharedSupport/CrossOver/bin/wine",
            crossOverRoot: "/Applications/CrossOver.app/Contents/SharedSupport/CrossOver",
            appVersion: "26.3",
            bundleBuild: "26.3",
            isBundle: true,
            hasX64Wineloader: true,
            hasArm64CrossArchLoader: false,
            hasArm64AppleGPTKSupport: false,
            bundledGPTK: nil,
            isValid: true,
            message: "26.3"
        )
        let gptk = GPTKInspection(
            inputPath: "/Users/test/.cache/vodka-macos/gptk/redist/lib",
            resolvedLibPath: "/Users/test/.cache/vodka-macos/gptk/redist/lib",
            version: D3DMetalVersion(major: 4, minor: 0, beta: 4),
            hasX64Wine: true,
            hasArm64Wine: true,
            hasDXCompiler: true,
            hasD3DShared: true,
            isValid: true,
            message: "ok"
        )

        var cfg = LauncherConfig(
            repoPath: expandedRepo.path,
            gamePath: "/Users/test/Game/game_scarlett_master.exe",
            winePath: "/Applications/CrossOver.app",
            gptkPath: gptk.resolvedLibPath!,
            console: .seriesX,
            output: .p1080,
            renderMode: .balanced,
            upscaler: .fsr,
            sharpening: 0.6,
            sharpener: .cas,
            fps: .f30,
            displayMode: .borderless,
            startMode: .fullIntro,
            metalMode: .metal4,
            perfOverlay: true,
            skipBuild: true,
            frameGen: .x3,
            frameGenerator: .fsr,
            inlineFrameGen: false,
            vsyncEnabled: false,
            fsr4: .fullRG,
            fsr4SrcPath: fsr4Src.path,
            fsr4RCAS: true,
            fsr4Model: "2",
            enableHDR: true,
            enableWorkerTuning: true,
            subrenderWorkers: 5,
            dstorageWorkers: 8
        )

        let spec = CommandBuilder.build(action: .launch, config: cfg, repo: expandedRepo, wine: wine, gptk: gptk)
        XCTAssertEqual(spec.workingDirectory, expandedRepo.path)
        XCTAssertFalse(spec.arguments.contains("--render-mode"))
        XCTAssertEqual(spec.environment["LARP_UPSCALER_SCALE"], "0.58")
        XCTAssertEqual(spec.environment["LARP_UPSCALER"], "fsr")
        XCTAssertEqual(spec.environment["LARP_SHARPENING"], "0.6")
        XCTAssertEqual(spec.environment["LARP_SHARPENER"], "cas")
        XCTAssertEqual(spec.environment["D3DM_ENABLE_METALFX"], "1")
        XCTAssertEqual(spec.environment["LARP_FRAME_GENERATION"], "3x")
        XCTAssertEqual(spec.environment["LARP_FRAME_GENERATOR"], "fsr")
        XCTAssertEqual(spec.environment["LARP_MACOS_INLINE_FG"], "0")
        XCTAssertEqual(spec.environment["LARP_VSYNC"], "0")
        XCTAssertEqual(spec.environment["FSR4_RCAS"], "1")
        XCTAssertEqual(spec.environment["FSR4_MODEL"], "2")
        XCTAssertTrue(spec.arguments.contains("--fsr4"))
        XCTAssertTrue(spec.arguments.contains("--fsr4-src"))

        // Standard repo caps frame gen at 2x, omits --fsr4/--frame-gen, and passes --no-quick-start
        let standardRepo = RepoInspection(
            path: "/Users/test/vodka-macos",
            exists: true,
            hasStartScript: true,
            kind: .standard,
            releaseBinaryPath: nil,
            macdevBinaryPath: "/Users/test/vodka-macos/target/x86_64-pc-windows-gnullvm/macdev/vodka.exe",
            supportsFSR4: false,
            supportsFrameGen: false,
            supportsNoQuickStart: true,
            branch: "main",
            commit: "77f9e80"
        )
        cfg.repoPath = standardRepo.path
        let stdSpec = CommandBuilder.build(action: .launch, config: cfg, repo: standardRepo, wine: wine, gptk: gptk)
        XCTAssertTrue(stdSpec.arguments.contains("--no-quick-start"))
        XCTAssertFalse(stdSpec.arguments.contains("--fsr4"))
        XCTAssertFalse(stdSpec.arguments.contains("--frame-gen"))
        XCTAssertEqual(stdSpec.environment["LARP_FRAME_GENERATION"], "2x")
    }

    func testDetectPrefixArchFromPEHeader() throws {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("vodka-pe-\(UUID().uuidString)")
        let sys32 = tmp.appendingPathComponent("drive_c/windows/system32")
        try FileManager.default.createDirectory(at: sys32, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmp) }

        var pe = Data(repeating: 0, count: 0x90)
        pe[0] = 0x4D
        pe[1] = 0x5A
        pe[0x3C] = 0x80
        pe[0x80] = 0x50
        pe[0x81] = 0x45
        pe[0x84] = 0x64
        pe[0x85] = 0x86
        try pe.write(to: sys32.appendingPathComponent("kernel32.dll"))
        XCTAssertEqual(Inspector.detectPrefixArch(at: tmp.path), "x86_64")

        pe[0x84] = 0x64
        pe[0x85] = 0xAA
        try pe.write(to: sys32.appendingPathComponent("kernel32.dll"))
        XCTAssertEqual(Inspector.detectPrefixArch(at: tmp.path), "arm64")
    }
}
