import XCTest
@testable import VODKALauncherCore

final class VODKALauncher120Tests: XCTestCase {
    func testInspectorDetectsRTAndMipBiasAndStrictMVFG() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("vodka-120-repo-\(UUID().uuidString)")
        let macosDir = root.appendingPathComponent("tools/macos")
        try fm.createDirectory(at: macosDir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: root) }

        let startSh = root.appendingPathComponent("start-macos.sh")
        try "#!/bin/sh\n".write(to: startSh, atomically: true, encoding: .utf8)
        try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: startSh.path)

        try "parser.add_argument('--fsr4')\nparser.add_argument('--frame-gen')\nparser.add_argument('--rt')\nparser.add_argument('--no-quick-start')\n"
            .write(to: macosDir.appendingPathComponent("setup.py"), atomically: true, encoding: .utf8)
        try "export LARP_MIP_BIAS=\"${LARP_MIP_BIAS:-auto}\"\nexport LARP_MVFG_FALLBACK=0\n"
            .write(to: macosDir.appendingPathComponent("vodka.sh"), atomically: true, encoding: .utf8)

        let info = Inspector.inspectRepo(at: root.path)
        XCTAssertTrue(info.hasStartScript)
        XCTAssertEqual(info.kind, .expanded)
        XCTAssertTrue(info.supportsRT)
        XCTAssertTrue(info.supportsMipBias)
        XCTAssertTrue(info.supportsMVFGStrict)
    }

    func testCommandBuilderPassesRTAndMipBiasAndStrictMVFG() {
        let repo = RepoInspection(
            path: "/Users/dev/vodka-macos",
            exists: true,
            hasStartScript: true,
            kind: .expanded,
            releaseBinaryPath: "/Users/dev/vodka-macos/target/x86_64-pc-windows-gnullvm/release/vodka.exe",
            macdevBinaryPath: nil,
            supportsFSR4: true,
            supportsFrameGen: true,
            supportsNoQuickStart: true,
            supportsRT: true,
            supportsMipBias: true,
            supportsMVFGStrict: true,
            branch: "main",
            commit: "abc1234"
        )
        let wine = WineInspection(
            inputPath: "/Applications/CrossOver.app",
            resolvedWineExecutable: "/Applications/CrossOver.app/Contents/SharedSupport/CrossOver/bin/wine",
            crossOverRoot: "/Applications/CrossOver.app/Contents/SharedSupport/CrossOver",
            appVersion: "26.3.1",
            bundleBuild: "40000",
            isBundle: true,
            hasX64Wineloader: true,
            hasArm64CrossArchLoader: false,
            hasArm64AppleGPTKSupport: false,
            bundledGPTK: nil,
            isValid: true,
            message: "CrossOver 26.3.1"
        )
        let gptk = GPTKInspection(
            inputPath: "/tmp/gptk/redist/lib",
            resolvedLibPath: "/tmp/gptk/redist/lib",
            version: D3DMetalVersion(major: 4, minor: 0, beta: 3),
            hasX64Wine: true,
            hasArm64Wine: false,
            hasDXCompiler: true,
            hasD3DShared: true,
            isValid: true,
            message: "4.0b3"
        )
        var config = LauncherConfig(
            repoPath: repo.path,
            gamePath: "/Users/dev/game/game_scarlett_master.exe",
            winePath: "/Applications/CrossOver.app",
            gptkPath: gptk.inputPath,
            console: .seriesS,
            output: .p1080,
            renderMode: .quality,
            upscaler: .metalfx,
            fps: .f30,
            frameGen: .x2,
            frameGenerator: .metalfx,
            rayTracing: .off,
            mipBias: .autoSoft,
            mvfgFallback: false
        )

        let spec = CommandBuilder.build(action: .launch, config: config, repo: repo, wine: wine, gptk: gptk)
        XCTAssertTrue(spec.arguments.contains("--rt"))
        XCTAssertTrue(spec.arguments.contains("off"))
        XCTAssertEqual(spec.environment["D3DM_SUPPORT_DXR"], "0")
        XCTAssertEqual(spec.environment["LARP_MIP_BIAS"], "auto-soft")
        XCTAssertEqual(spec.environment["LARP_MVFG_FALLBACK"], "0")

        config.frameGen = .x3
        config.mvfgFallback = true
        config.rayTracing = .hardware
        let specMVFG = CommandBuilder.build(action: .launch, config: config, repo: repo, wine: wine, gptk: gptk)
        XCTAssertEqual(specMVFG.environment["D3DM_SUPPORT_DXR"], "1")
        XCTAssertEqual(specMVFG.environment["LARP_MVFG_FALLBACK"], "1")
    }

    func test16GBWarningWhenHardwareRTForced() {
        let repo = RepoInspection(
            path: "/Users/dev/vodka-macos",
            exists: true,
            hasStartScript: true,
            kind: .expanded,
            releaseBinaryPath: nil,
            macdevBinaryPath: nil,
            supportsFSR4: true,
            supportsFrameGen: true,
            supportsNoQuickStart: true,
            supportsRT: true,
            supportsMipBias: true,
            supportsMVFGStrict: true,
            branch: "main",
            commit: nil
        )
        let wine = WineInspection(
            inputPath: "/Applications/CrossOver.app",
            resolvedWineExecutable: "/Applications/CrossOver.app/Contents/SharedSupport/CrossOver/bin/wine",
            crossOverRoot: "/Applications/CrossOver.app/Contents/SharedSupport/CrossOver",
            appVersion: "26.3.1",
            bundleBuild: "40000",
            isBundle: true,
            hasX64Wineloader: true,
            hasArm64CrossArchLoader: false,
            hasArm64AppleGPTKSupport: false,
            bundledGPTK: nil,
            isValid: true,
            message: "CrossOver 26.3.1"
        )
        let gptk = GPTKInspection(
            inputPath: "/tmp/gptk/redist/lib",
            resolvedLibPath: "/tmp/gptk/redist/lib",
            version: D3DMetalVersion(major: 4, minor: 0, beta: 3),
            hasX64Wine: true,
            hasArm64Wine: false,
            hasDXCompiler: true,
            hasD3DShared: true,
            isValid: true,
            message: "4.0b3"
        )
        let fsr4 = FSR4Inspection(
            sourcePath: nil,
            hasBuildScript: false,
            hasLiteWeights: false,
            hasCachedRuntime: false,
            cachedRuntimePath: nil,
            message: "Not found"
        )
        let config = LauncherConfig(rayTracing: .hardware)
        let advice = Inspector.compatibilityAdvice(
            repo: repo,
            wine: wine,
            gptk: gptk,
            fsr4: fsr4,
            config: config,
            prefixes: [],
            hostMemoryGiB: 16
        )
        XCTAssertTrue(advice.contains(where: { $0.id == "rt-hardware-on-16gb" }))

        let advice36 = Inspector.compatibilityAdvice(
            repo: repo,
            wine: wine,
            gptk: gptk,
            fsr4: fsr4,
            config: config,
            prefixes: [],
            hostMemoryGiB: 36
        )
        XCTAssertFalse(advice36.contains(where: { $0.id == "rt-hardware-on-16gb" }))
    }

    func testLauncherConfigDecodesLegacyJSONWithout120Keys() throws {
        let legacyJSON = """
        {
          "repoPath": "/Users/dev/vodka-macos",
          "gamePath": "/Users/dev/game.exe",
          "winePath": "/Applications/CrossOver.app",
          "gptkPath": "",
          "console": "series-s",
          "output": "1080p",
          "renderMode": "quality",
          "upscaler": "dlss",
          "sharpening": 0.0,
          "sharpener": "rcas",
          "fps": "30",
          "displayMode": "windowed",
          "startMode": "quick-start",
          "metalMode": "0",
          "perfOverlay": true,
          "skipBuild": true,
          "frameGen": "2x",
          "frameGenerator": "dlss",
          "inlineFrameGen": true,
          "vsyncEnabled": true,
          "fsr4": "off",
          "fsr4SrcPath": "",
          "fsr4RCAS": false,
          "fsr4Model": "auto",
          "enableHDR": false,
          "enableWorkerTuning": true,
          "subrenderWorkers": 5,
          "dstorageWorkers": 8,
          "customEnv": ""
        }
        """
        let decoded = try JSONDecoder().decode(LauncherConfig.self, from: Data(legacyJSON.utf8))
        XCTAssertEqual(decoded.rayTracing, .auto)
        XCTAssertEqual(decoded.mipBias, .auto)
        XCTAssertFalse(decoded.mvfgFallback)
    }
}
