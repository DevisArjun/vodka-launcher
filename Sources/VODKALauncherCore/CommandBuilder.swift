import Foundation

public enum CommandBuilder {
    public static func build(
        action: LaunchAction,
        config: LauncherConfig,
        repo: RepoInspection,
        wine: WineInspection,
        gptk: GPTKInspection
    ) -> LaunchCommandSpec {
        let repoPath = Inspector.expandPath(config.repoPath)
        let gamePath = Inspector.expandPath(config.gamePath)
        let wineInput = Inspector.expandPath(config.winePath)
        let gptkInput = gptk.resolvedLibPath ?? Inspector.expandPath(config.gptkPath)

        var env: [String: String] = [
            "PATH": "/opt/homebrew/opt/rustup/bin:/opt/homebrew/opt/llvm/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin:\(NSHomeDirectory())/.cargo/bin",
        ]

        if let home = ProcessInfo.processInfo.environment["LARP_MACOS_HOME"], !home.isEmpty {
            env["LARP_MACOS_HOME"] = home
        }

        // MetalSharp Wine is ARM64 and only the CrossArch entry point can drive
        // it; the standard setup launcher expects an x64 Wine layout.
        let isMetalSharp = wine.isMetalSharpCrossArch

        if action == .probeGPU || action == .probeLighting {
            if isMetalSharp && action == .probeGPU {
                var args = ["./start-macos.sh", "--compare-runtime", "crossarch"]
                if !wineInput.isEmpty {
                    args += ["--wine", wineInput]
                }
                args.append("--probe")
                applyCustomEnv(config.customEnv, into: &env)
                let display = formatDisplayCommand(workingDirectory: repoPath, executable: "/bin/sh", arguments: args, env: env)
                return LaunchCommandSpec(
                    workingDirectory: repoPath,
                    executable: "/bin/sh",
                    arguments: args,
                    environment: env,
                    displayCommand: display
                )
            }
            if let resolvedWine = wine.resolvedWineExecutable {
                env["WINE"] = resolvedWine
            }
            if !gptkInput.isEmpty {
                env["VODKA_GPTK_LIB"] = gptkInput
            }
            env["D3DM_MTL4"] = config.metalMode.rawValue
            if action == .probeLighting {
                env["LARP_MACOS_LIGHTING_VIEWS"] = "extended"
            }
            applyCustomEnv(config.customEnv, into: &env)

            let args = action == .probeLighting
                ? ["tools/macos/probe.sh", "--lighting"]
                : ["tools/macos/probe.sh"]
            let display = formatDisplayCommand(workingDirectory: repoPath, executable: "/bin/sh", arguments: args, env: env)
            return LaunchCommandSpec(
                workingDirectory: repoPath,
                executable: "/bin/sh",
                arguments: args,
                environment: env,
                displayCommand: display
            )
        }

        if isMetalSharp && (action == .launch || action == .prewarm || action == .check) {
            var args = ["./start-macos.sh", "--compare-runtime", "crossarch"]
            if !wineInput.isEmpty {
                args += ["--wine", wineInput]
            }
            if action == .check {
                args.append("--check")
            } else {
                args += ["--thread-qos", "--output", config.output.rawValue]
                if config.vsyncEnabled {
                    args.append("--vsync")
                }
                if repo.supportsFSR4 && config.fsr4 != .off {
                    args += ["--fsr4", config.fsr4.rawValue]
                    let fsr4Src = Inspector.expandPath(config.fsr4SrcPath)
                    if !fsr4Src.isEmpty {
                        args += ["--fsr4-src", fsr4Src]
                    }
                }
                // The play preset prewarms before running: on-demand pipeline
                // compilation can crash D3DMetal's Metal 4 completion queue.
                args.append("--prewarm")
                args.append("--play")
            }
            applyCustomEnv(config.customEnv, into: &env)
            let display = formatDisplayCommand(workingDirectory: repoPath, executable: "/bin/sh", arguments: args, env: env)
            return LaunchCommandSpec(
                workingDirectory: repoPath,
                executable: "/bin/sh",
                arguments: args,
                environment: env,
                displayCommand: display
            )
        }

        var args = ["./start-macos.sh"]

        // Setup still builds through the saved x64 Wine configuration; only the
        // CrossArch-aware actions above take the MetalSharp app directly.
        if !isMetalSharp {
            if !wineInput.isEmpty {
                args += ["--wine", wineInput]
            }
            if !gptkInput.isEmpty {
                args += ["--gptk", gptkInput]
            }
        }

        switch action {
        case .check:
            args.append("--check")
        case .setup:
            args.append("--setup")
        case .prewarm:
            args.append("--prewarm")
        case .launch:
            break
        case .probeGPU, .probeLighting:
            break
        }

        if action == .launch || action == .prewarm {
            args += ["--console", config.console.rawValue]
            args += ["--output", config.output.rawValue]
            if config.output == .p720 {
                args += ["--render-mode", RenderMode.native.rawValue]
            } else if config.renderMode.isSetupCLIArgument {
                args += ["--render-mode", config.renderMode.rawValue]
            } else {
                // Balanced / Performance / Ultra Performance go via LARP_UPSCALER_SCALE directly.
                env["LARP_UPSCALER_SCALE"] = config.renderMode.scaleValue
            }
            args += ["--fps", config.fps.rawValue]

            // Upscaling & Sharpening
            let needsMetalFX = config.upscaler == .metalfx
                || config.frameGenerator == .metalfx
                || (repo.supportsFSR4 && config.fsr4 != .off)
            env["D3DM_ENABLE_METALFX"] = (config.upscaler == .off && config.frameGen == .off && config.fsr4 == .off)
                ? "0"
                : (needsMetalFX ? "1" : "0")
            env["LARP_UPSCALER"] = config.upscaler.rawValue

            if config.sharpening > 0.001 {
                let rounded = (config.sharpening * 10).rounded() / 10
                env["LARP_SHARPENING"] = rounded >= 0.99 ? "1" : String(format: "%.1f", rounded)
                env["LARP_SHARPENER"] = config.sharpener.rawValue
            } else {
                env["LARP_SHARPENING"] = "off"
            }

            // Frame Generation
            let effectiveFG: FrameGenMode = (!repo.supportsFrameGen && (config.frameGen == .x3 || config.frameGen == .x4))
                ? .x2
                : config.frameGen
            if repo.supportsFrameGen {
                args += ["--frame-gen", effectiveFG.rawValue]
            }
            env["LARP_FRAME_GENERATION"] = effectiveFG.rawValue
            env["LARP_FRAME_GENERATOR"] = config.frameGenerator.rawValue
            env["LARP_MACOS_INLINE_FG"] = config.inlineFrameGen ? "1" : "0"
            env["LARP_VSYNC"] = config.vsyncEnabled ? "1" : "0"

            if repo.supportsRT {
                args += ["--rt", config.rayTracing.rawValue]
                if config.rayTracing == .off {
                    env["D3DM_SUPPORT_DXR"] = "0"
                } else if config.rayTracing == .hardware {
                    env["D3DM_SUPPORT_DXR"] = "1"
                }
            }
            if repo.supportsMipBias {
                env["LARP_MIP_BIAS"] = config.mipBias.rawValue
            }
            if repo.supportsMVFGStrict {
                let wantFallback = config.mvfgFallback && (effectiveFG == .x3 || effectiveFG == .x4)
                env["LARP_MVFG_FALLBACK"] = wantFallback ? "1" : "0"
            }

            // FSR 4 Native Hook (vodka-macos-expanded)
            if repo.supportsFSR4 {
                args += ["--fsr4", config.fsr4.rawValue]
                if config.fsr4 != .off {
                    let fsr4Src = Inspector.expandPath(config.fsr4SrcPath)
                    if !fsr4Src.isEmpty {
                        args += ["--fsr4-src", fsr4Src]
                    }
                    env["FSR4_RCAS"] = config.fsr4RCAS ? "1" : "0"
                    let model = config.fsr4Model.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !model.isEmpty && model != "auto" {
                        env["FSR4_MODEL"] = model
                    }
                }
            }

            switch config.startMode {
            case .quickStart:
                args.append("--quick-start")
            case .skipIntro:
                args.append("--skip-intro")
            case .fullIntro:
                if repo.supportsNoQuickStart {
                    args.append("--no-quick-start")
                }
            }

            env["D3DM_MTL4"] = config.metalMode.rawValue
            env["LARP_DISPLAY_MODE"] = config.displayMode.rawValue
            if config.perfOverlay {
                env["LARP_PERF_OVERLAY"] = "1"
            }

            if repo.kind == .expanded {
                if config.enableHDR {
                    env["D3DM_ENABLE_HDR"] = "1"
                    env["LARP_HDR"] = "1"
                } else {
                    env["D3DM_ENABLE_HDR"] = "0"
                    env["LARP_HDR"] = "0"
                }
                if config.enableWorkerTuning {
                    env["LARP_SUBRENDER_WORKERS"] = String(config.subrenderWorkers)
                    env["LARP_DSTORAGE_WORKERS"] = String(config.dstorageWorkers)
                    env["LARP_THIN_EARLY_PRIORITY"] = "1"
                    env["LARP_THIN_LARGEST_FIRST"] = "1"
                    env["LARP_MACOS_FRAME_PRIORITY"] = "1"
                }
            }

            let targetBin = repo.kind == .expanded ? repo.releaseBinaryPath : repo.macdevBinaryPath
            if config.skipBuild, targetBin != nil {
                env["VODKA_SKIP_BUILD"] = "1"
            }
        }

        if !gamePath.isEmpty {
            args.append(gamePath)
        }

        applyCustomEnv(config.customEnv, into: &env)

        let display = formatDisplayCommand(workingDirectory: repoPath, executable: "/bin/sh", arguments: args, env: env)
        return LaunchCommandSpec(
            workingDirectory: repoPath,
            executable: "/bin/sh",
            arguments: args,
            environment: env,
            displayCommand: display
        )
    }

    public static func applyCustomEnv(_ raw: String, into env: inout [String: String]) {
        for token in splitTokens(raw) {
            guard let eq = token.firstIndex(of: "="), eq != token.startIndex else { continue }
            let key = String(token[..<eq])
            let val = String(token[token.index(after: eq)...])
            env[key] = val
        }
    }

    public static func shellQuote(_ value: String) -> String {
        if value.isEmpty { return "''" }
        let safe = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_./:=~"))
        if value.unicodeScalars.allSatisfy({ safe.contains($0) }) {
            return value
        }
        return "'" + value.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    private static func formatDisplayCommand(
        workingDirectory: String,
        executable: String,
        arguments: [String],
        env: [String: String]
    ) -> String {
        let interestingEnv = env
            .filter { $0.key != "PATH" }
            .sorted { $0.key < $1.key }
            .map { "\($0.key)=\(shellQuote($0.value))" }
        let cmdParts = arguments.map(shellQuote)
        let prefix = interestingEnv.isEmpty ? "" : interestingEnv.joined(separator: " ") + " "
        let cmd = (arguments.first == "./start-macos.sh")
            ? prefix + cmdParts.joined(separator: " ")
            : prefix + ([executable] + cmdParts).map(shellQuote).joined(separator: " ")
        return "cd \(shellQuote(workingDirectory)) && \(cmd)"
    }

    private static func splitTokens(_ raw: String) -> [String] {
        raw.split(whereSeparator: { $0 == "\n" || $0 == " " || $0 == "\t" }).map(String.init)
    }
}
