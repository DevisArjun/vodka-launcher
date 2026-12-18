import SwiftUI
import UniformTypeIdentifiers
import VODKALauncherCore

struct ContentView: View {
    @ObservedObject var vm: LauncherViewModel
    @State private var selectedSection: NavSection = .play
    @State private var selectedConsoleTab: ConsoleTab = .live
    @State private var showConsoleDrawer: Bool = true

    enum NavSection: String, CaseIterable, Identifiable {
        case play = "Play"
        case graphics = "Graphics & FSR"
        case runtimes = "Runtimes & GPTK"
        case settings = "Settings & CLI"

        var id: String { rawValue }
        var icon: String {
            switch self {
            case .play: "play.square.fill"
            case .graphics: "wand.and.stars"
            case .runtimes: "cpu"
            case .settings: "slider.horizontal.3"
            }
        }
    }

    enum ConsoleTab: String, CaseIterable, Identifiable {
        case live = "Live"
        case fsr4 = "FSR 4"
        case crashes = "Crashes"
        case stalls = "Stalls"

        var id: String { rawValue }
    }

    var body: some View {
        HStack(spacing: 0) {
            leftGameRail
                .frame(width: 244)

            Rectangle()
                .fill(VodkaTheme.borderSubtle)
                .frame(width: 1)

            HSplitView {
                mainStage
                    .frame(minWidth: 500)

                if showConsoleDrawer {
                    consoleDrawer
                        .frame(minWidth: 360, idealWidth: 420, maxWidth: 600)
                }
            }
        }
        .background(VodkaTheme.windowBg)
        .tint(VodkaTheme.rockstarGold)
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

    // MARK: - Left Rockstar Game Library Rail

    private var leftGameRail: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Rockstar-inspired VODKA crest header (clears hidden titlebar traffic lights)
            HStack(spacing: 10) {
                RockstarCrestLogo(size: 34)
                VStack(alignment: .leading, spacing: 1) {
                    Text("VODKA")
                        .font(.system(size: 15, weight: .black))
                        .tracking(1.4)
                        .foregroundStyle(.white)
                    Text("GAMES LAUNCHER")
                        .font(.system(size: 9.5, weight: .bold))
                        .tracking(1.1)
                        .foregroundStyle(VodkaTheme.rockstarGold)
                }
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.top, 38)
            .padding(.bottom, 18)

            // Games Library poster tile
            VStack(alignment: .leading, spacing: 8) {
                Text("MY LIBRARY")
                    .font(.system(size: 9.5, weight: .bold))
                    .tracking(1.0)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 16)

                Button {
                    withAnimation(.easeOut(duration: 0.14)) {
                        selectedSection = .play
                    }
                } label: {
                    HStack(spacing: 10) {
                        ZStack(alignment: .bottomLeading) {
                            ViceSunsetBackdrop(compact: true)
                                .frame(width: 44, height: 56)
                                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                            Text("VI")
                                .font(.system(size: 11, weight: .black))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 4)
                                .padding(.vertical, 2)
                                .background(Color.black.opacity(0.65), in: RoundedRectangle(cornerRadius: 3))
                                .padding(3)
                        }
                        .overlay(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .strokeBorder(VodkaTheme.rockstarGold.opacity(0.55), lineWidth: 1)
                        )

                        VStack(alignment: .leading, spacing: 3) {
                            Text("Grand Theft Auto VI")
                                .font(.system(size: 12.5, weight: .bold))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            Text("Xbox Series · 1.0.2.1")
                                .font(.system(size: 10.5))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                            HStack(spacing: 4) {
                                Circle()
                                    .fill(vm.hasBlockers ? VodkaTheme.statusRed : (vm.isRunning ? VodkaTheme.rockstarGold : VodkaTheme.statusGreen))
                                    .frame(width: 6, height: 6)
                                Text(vm.isRunning ? "RUNNING" : (vm.hasBlockers ? "SETUP NEEDED" : "READY TO PLAY"))
                                    .font(.system(size: 9, weight: .bold))
                                    .tracking(0.5)
                                    .foregroundStyle(vm.hasBlockers ? VodkaTheme.statusRed : (vm.isRunning ? VodkaTheme.rockstarGold : VodkaTheme.statusGreen))
                            }
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(8)
                    .background(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(selectedSection == .play ? VodkaTheme.cardElevatedBg : VodkaTheme.cardBg.opacity(0.65))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .strokeBorder(selectedSection == .play ? VodkaTheme.rockstarGold.opacity(0.45) : VodkaTheme.borderSubtle, lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 12)
            }
            .padding(.bottom, 18)

            // Navigation items with Rockstar left vertical gold bar
            Text("LAUNCHER")
                .font(.system(size: 9.5, weight: .bold))
                .tracking(1.0)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 16)
                .padding(.bottom, 6)

            VStack(spacing: 3) {
                ForEach(NavSection.allCases) { section in
                    let isSelected = selectedSection == section
                    Button {
                        withAnimation(.easeOut(duration: 0.14)) {
                            selectedSection = section
                        }
                    } label: {
                        HStack(spacing: 10) {
                            RoundedRectangle(cornerRadius: 1.5)
                                .fill(isSelected ? VodkaTheme.rockstarGold : .clear)
                                .frame(width: 3, height: 18)

                            Image(systemName: section.icon)
                                .font(.system(size: 13, weight: .semibold))
                                .frame(width: 18)
                                .foregroundStyle(isSelected ? VodkaTheme.rockstarGold : .secondary)

                            Text(section.rawValue)
                                .font(.system(size: 13, weight: isSelected ? .bold : .medium))
                                .foregroundStyle(isSelected ? Color.white : Color.secondary)

                            Spacer()

                            if section == .runtimes && hasRuntimeIssues {
                                Circle()
                                    .fill(vm.hasBlockers ? VodkaTheme.statusRed : VodkaTheme.rockstarGold)
                                    .frame(width: 6, height: 6)
                            }
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(isSelected ? Color.white.opacity(0.06) : .clear)
                        )
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)

            Spacer()

            // System readiness matrix
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("ENVIRONMENT")
                        .font(.system(size: 9.5, weight: .bold))
                        .tracking(0.8)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button {
                        vm.refreshAll()
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help("Rescan runtimes")
                }

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                    healthCell("Xcode CLT", ok: vm.systemChecks.hasXcodeCLT)
                    healthCell("Rosetta 2", ok: vm.systemChecks.hasRosetta)
                    healthCell("Brew Tools", ok: vm.systemChecks.missingHomebrewPackages.isEmpty)
                    healthCell("Rustup", ok: vm.systemChecks.hasRustup)
                    healthCell("FXC DLL", ok: vm.systemChecks.hasCompilerDLL)
                    healthCell("Game 1.0.2", ok: vm.gameInspection.isValid)
                }
            }
            .padding(12)
            .background(VodkaTheme.cardBg, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(VodkaTheme.borderSubtle, lineWidth: 1))
            .padding(.horizontal, 12)
            .padding(.bottom, 10)

            Divider().overlay(VodkaTheme.borderSubtle)

            // Rail footer actions
            HStack(spacing: 8) {
                Button {
                    withAnimation(.easeInOut(duration: 0.16)) {
                        showConsoleDrawer.toggle()
                    }
                } label: {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(vm.isRunning ? VodkaTheme.rockstarGold : VodkaTheme.statusGreen)
                            .frame(width: 6, height: 6)
                        Text(showConsoleDrawer ? "Hide Log" : "Show Log")
                            .font(.system(size: 11.5, weight: .semibold))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button {
                    vm.openInFinder(vm.systemChecks.cacheHome)
                } label: {
                    Image(systemName: "folder")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .help("Open ~/.cache/vodka-macos")
            }
            .padding(12)
        }
        .background(VodkaTheme.railBg)
    }

    private var hasRuntimeIssues: Bool {
        vm.diagnostics.contains { $0.severity == .blocker || $0.severity == .warning }
            || !vm.repoInspection.hasStartScript
            || !vm.gameInspection.isValid
            || !vm.wineInspection.isValid
            || !vm.gptkInspection.isValid
    }

    private func healthCell(_ title: String, ok: Bool) -> some View {
        HStack(spacing: 5) {
            Circle()
                .fill(ok ? VodkaTheme.statusGreen : VodkaTheme.rockstarGold)
                .frame(width: 5.5, height: 5.5)
            Text(title)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(ok ? Color.white.opacity(0.85) : VodkaTheme.rockstarGold)
                .lineLimit(1)
            Spacer(minLength: 0)
        }
    }

    // MARK: - Main Stage

    private var mainStage: some View {
        VStack(spacing: 0) {
            if selectedSection != .play {
                subpageTopBar
                Divider().overlay(VodkaTheme.borderSubtle)
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    switch selectedSection {
                    case .play:
                        playHeroPage
                    case .graphics:
                        graphicsPage
                    case .runtimes:
                        runtimesPage
                    case .settings:
                        settingsPage
                    }
                }
                .padding(selectedSection == .play ? 0 : 20)
                .padding(.bottom, selectedSection == .play ? 24 : 0)
            }
        }
        .background(VodkaTheme.windowBg)
    }

    private var subpageTopBar: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(selectedSection.rawValue.uppercased())
                    .font(.system(size: 14, weight: .black))
                    .tracking(1.0)
                    .foregroundStyle(.white)
                Text(vm.statusBanner ?? repoSummaryLine)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            compactPlayButton
        }
        .padding(.horizontal, 20)
        .padding(.top, 16)
        .padding(.bottom, 12)
        .background(VodkaTheme.railBg.opacity(0.85))
    }

    // MARK: - Play Hero Stage

    private var playHeroPage: some View {
        VStack(alignment: .leading, spacing: 18) {
            // Full-bleed Rockstar Hero Banner
            ZStack(alignment: .bottom) {
                ViceSunsetBackdrop(compact: false)
                    .frame(height: 274)
                    .clipped()

                VStack(alignment: .leading, spacing: 0) {
                    // Top action bar inside hero
                    HStack(spacing: 8) {
                        statusBadge

                        Spacer()

                        Button("Check") { vm.runAction(.check) }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .disabled(vm.isRunning)

                        Button("Probe GPU") { vm.runAction(.probeGPU) }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .disabled(vm.isRunning)

                        Menu {
                            Button("Setup & Build (--setup)") { vm.runAction(.setup) }
                                .disabled(vm.isRunning)
                            Button("Prewarm Shaders & Launch (--prewarm)") { vm.runAction(.prewarm) }
                                .disabled(vm.isRunning)
                            Button("Probe Lighting Views") { vm.runAction(.probeLighting) }
                                .disabled(vm.isRunning)
                            if !vm.fsr4Inspection.hasBuildScript {
                                Divider()
                                Button("Clone fsr4-native-macos") { vm.cloneFSR4Repo() }
                                    .disabled(vm.isRunning)
                            }
                            Divider()
                            Button("Open Cache Folder") { vm.openInFinder(vm.systemChecks.cacheHome) }
                            if vm.repoInspection.exists {
                                Button("Open Repo Folder") { vm.openInFinder(vm.repoInspection.path) }
                            }
                        } label: {
                            Image(systemName: "ellipsis")
                        }
                        .menuStyle(.borderedButton)
                        .controlSize(.small)
                        .disabled(vm.isRunning)
                    }
                    .padding(.top, 16)

                    Spacer()

                    // Bottom hero lockup + Giant Rockstar Gold PLAY button
                    HStack(alignment: .bottom, spacing: 16) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("VODKA COMPATIBILITY LAYER  ·  BUILD 1.0.2.1")
                                .font(.system(size: 10.5, weight: .bold))
                                .tracking(1.3)
                                .foregroundStyle(VodkaTheme.rockstarGold)

                            Text("GRAND THEFT AUTO VI")
                                .font(.system(size: 31, weight: .black))
                                .tracking(0.6)
                                .foregroundStyle(.white)
                                .shadow(color: .black.opacity(0.6), radius: 10, y: 3)

                            HStack(spacing: 10) {
                                Text(vm.statusBanner ?? runtimeSummarySubtitle)
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(.white.opacity(0.78))
                                    .lineLimit(1)
                            }
                        }

                        Spacer()

                        heroPlayButton
                    }
                }
                .padding(.horizontal, 22)
                .padding(.bottom, 18)
            }

            // Below-hero dashboard
            VStack(alignment: .leading, spacing: 16) {
                // Telemetry strip
                LazyVGrid(
                    columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())],
                    spacing: 10
                ) {
                    SpecTile(
                        label: "Console",
                        value: vm.config.console.label,
                        icon: "xbox.logo",
                        accent: VodkaTheme.statusGreen
                    )
                    SpecTile(
                        label: "Resolution",
                        value: "\(vm.config.output.rawValue.uppercased()) · \(vm.config.output == .p720 ? "Native" : vm.config.renderMode.rawValue)",
                        icon: "display",
                        accent: VodkaTheme.rockstarGold
                    )
                    SpecTile(
                        label: "Upscaler",
                        value: upscalerSummary,
                        icon: "wand.and.stars",
                        accent: VodkaTheme.vicePink
                    )
                    SpecTile(
                        label: "Frame Gen",
                        value: "\(vm.config.fps.rawValue) FPS · \(vm.config.frameGen.label)",
                        icon: "gauge.with.dots.needle.67percent",
                        accent: VodkaTheme.rockstarGold
                    )
                }

                if !vm.diagnostics.isEmpty {
                    diagnosticsSection
                }

                // 2-Column Rockstar Dashboard
                HStack(alignment: .top, spacing: 14) {
                    RockstarCard(
                        title: "Performance Profiles",
                        subtitle: "One-click verified Mac presets",
                        icon: "bolt.fill"
                    ) {
                        VStack(spacing: 8) {
                            presetRow(
                                title: "Smooth 60 (Recommended)",
                                detail: "Series S · 1080p Quality · 30→60 MetalFX FG",
                                badge: "BEST FPS",
                                badgeColor: VodkaTheme.rockstarGold
                            ) {
                                vm.applySmooth60Preset()
                            }
                            presetRow(
                                title: "FSR 4 Balanced",
                                detail: "MetalFX Bridge · Full Reduced Grid · 2× FG",
                                badge: "FSR 4",
                                badgeColor: VodkaTheme.vicePink
                            ) {
                                vm.applyFSR4BalancedPreset()
                            }
                            presetRow(
                                title: "Auto Detect",
                                detail: "Matches your installed CrossOver & GPTK build",
                                badge: "AUTO",
                                badgeColor: VodkaTheme.statusGreen
                            ) {
                                vm.applyRecommendedPreset()
                            }
                        }
                    }
                    .frame(maxWidth: .infinity)

                    RockstarCard(
                        title: "Runtime Status",
                        subtitle: repoSummaryLine,
                        icon: "cpu",
                        trailing: AnyView(
                            Button("Configure") { selectedSection = .runtimes }
                                .buttonStyle(.bordered)
                                .controlSize(.mini)
                        )
                    ) {
                        VStack(alignment: .leading, spacing: 8) {
                            runtimeRow("Checkout", value: vm.repoInspection.hasStartScript ? URL(fileURLWithPath: vm.repoInspection.path).lastPathComponent : "Missing", ok: vm.repoInspection.hasStartScript)
                            runtimeRow("Wine", value: vm.wineInspection.isValid ? "\(URL(fileURLWithPath: vm.config.winePath).deletingPathExtension().lastPathComponent) (\(vm.wineInspection.appVersion ?? "ok"))" : "Missing", ok: vm.wineInspection.isValid)
                            runtimeRow("D3DMetal", value: vm.gptkInspection.version.map { "GPTK \($0.displayString)" } ?? "Not found", ok: vm.gptkInspection.isValid)
                            runtimeRow("Executable", value: vm.repoInspection.preferredBuiltBinaryPath != nil ? "Built (\(vm.config.skipBuild ? "skip rebuild" : "rebuild"))" : "Will build on launch", ok: vm.repoInspection.preferredBuiltBinaryPath != nil)
                        }
                    }
                    .frame(maxWidth: .infinity)
                }

                commandPreviewCard
            }
            .padding(.horizontal, 20)
        }
    }

    private var heroPlayButton: some View {
        Group {
            if vm.isRunning {
                Button {
                    vm.stopRunning()
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "stop.fill")
                            .font(.system(size: 13, weight: .black))
                        Text("STOP")
                            .font(.system(size: 14, weight: .black))
                            .tracking(1.2)
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 28)
                    .padding(.vertical, 13)
                    .background(VodkaTheme.statusRed, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .shadow(color: VodkaTheme.statusRed.opacity(0.45), radius: 12, y: 4)
                }
                .buttonStyle(.plain)
            } else {
                Button {
                    vm.runAction(.launch)
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "play.fill")
                            .font(.system(size: 13, weight: .black))
                        Text("PLAY")
                            .font(.system(size: 14.5, weight: .black))
                            .tracking(1.4)
                    }
                    .foregroundStyle(vm.hasBlockers ? Color.white.opacity(0.45) : Color.black)
                    .padding(.horizontal, 34)
                    .padding(.vertical, 13)
                    .background(
                        vm.hasBlockers
                            ? AnyShapeStyle(Color.white.opacity(0.10))
                            : AnyShapeStyle(VodkaTheme.goldGradient),
                        in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                    )
                    .shadow(color: vm.hasBlockers ? .clear : VodkaTheme.rockstarGold.opacity(0.42), radius: 14, y: 4)
                }
                .buttonStyle(.plain)
                .disabled(vm.hasBlockers)
            }
        }
    }

    private var compactPlayButton: some View {
        Group {
            if vm.isRunning {
                Button {
                    vm.stopRunning()
                } label: {
                    Label("STOP", systemImage: "stop.fill")
                        .font(.system(size: 12, weight: .black))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 7)
                        .background(VodkaTheme.statusRed, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                }
                .buttonStyle(.plain)
            } else {
                Button {
                    vm.runAction(.launch)
                } label: {
                    Label("PLAY", systemImage: "play.fill")
                        .font(.system(size: 12, weight: .black))
                        .foregroundStyle(vm.hasBlockers ? Color.white.opacity(0.45) : Color.black)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 7)
                        .background(
                            vm.hasBlockers
                                ? AnyShapeStyle(Color.white.opacity(0.10))
                                : AnyShapeStyle(VodkaTheme.goldGradient),
                            in: RoundedRectangle(cornerRadius: 7, style: .continuous)
                        )
                }
                .buttonStyle(.plain)
                .disabled(vm.hasBlockers)
            }
        }
    }

    private func presetRow(
        title: String,
        detail: String,
        badge: String,
        badgeColor: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(.white)
                    Text(detail)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text(badge)
                    .font(.system(size: 9.5, weight: .black))
                    .tracking(0.6)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(badgeColor.opacity(0.16), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                    .foregroundStyle(badgeColor)
            }
            .padding(10)
            .background(VodkaTheme.fieldBg, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(VodkaTheme.borderSubtle, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private func runtimeRow(_ label: String, value: String, ok: Bool) -> some View {
        HStack {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
            HStack(spacing: 6) {
                Circle()
                    .fill(ok ? VodkaTheme.statusGreen : VodkaTheme.rockstarGold)
                    .frame(width: 6, height: 6)
                Text(value)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
            }
        }
        .padding(.vertical, 3)
    }

    @ViewBuilder
    private var statusBadge: some View {
        if vm.isRunning {
            StatusChip(text: vm.activeActionTitle, color: VodkaTheme.rockstarGold, pulse: true)
        } else if vm.hasBlockers {
            StatusChip(text: "Setup Required", color: VodkaTheme.statusRed, icon: "exclamationmark.circle.fill")
        } else if vm.diagnostics.contains(where: { $0.severity == .warning }) {
            StatusChip(text: "Warnings", color: VodkaTheme.rockstarGold, icon: "exclamationmark.triangle.fill")
        } else {
            StatusChip(text: "Ready to Play", color: VodkaTheme.statusGreen, icon: "checkmark.circle.fill")
        }
    }

    private var repoSummaryLine: String {
        guard vm.repoInspection.hasStartScript else {
            return "Select a vodka-macos repository in Runtimes"
        }
        let kind = vm.repoInspection.kind == .expanded ? "Expanded" : "Standard"
        let git = [vm.repoInspection.branch, vm.repoInspection.commit].compactMap { $0 }.joined(separator: " @ ")
        let bin = vm.repoInspection.preferredBuiltBinaryPath != nil ? "vodka.exe ready" : "needs build"
        return [kind, git.isEmpty ? nil : git, bin].compactMap { $0 }.joined(separator: " · ")
    }

    private var runtimeSummarySubtitle: String {
        let wineMode = vm.wineInspection.isValid
            ? (vm.wineInspection.isMetalSharpCrossArch
                ? "MetalSharp CrossArch (ARM64)"
                : (vm.wineInspection.hasArm64CrossArchLoader ? "CrossOver CrossArch (ARM64)" : "CrossOver \(vm.wineInspection.appVersion ?? "") (Rosetta 2)"))
            : "Wine not configured"
        let d3d = vm.gptkInspection.version.map { "D3DMetal \($0.displayString)" } ?? "No GPTK"
        return "\(wineMode)  ·  \(d3d)"
    }

    private var upscalerSummary: String {
        if vm.repoInspection.supportsFSR4 && vm.config.fsr4 != .off && vm.config.upscaler == .metalfx {
            return "FSR 4 (\(vm.config.fsr4.rawValue))"
        }
        switch vm.config.upscaler {
        case .metalfx: return "MetalFX (NGX)"
        case .fsr: return "AMD FSR DLL"
        case .xess: return "Intel XeSS DLL"
        case .off: return "Title TAAU"
        }
    }

    // MARK: - Diagnostics

    private var diagnosticsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(vm.diagnostics) { item in
                let accent: Color = switch item.severity {
                case .blocker: VodkaTheme.statusRed
                case .warning: VodkaTheme.rockstarGold
                case .info: VodkaTheme.rockstarGold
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
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundStyle(.white)
                        Text(item.detail)
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)

                        if let fix = item.suggestedAction {
                            Button(fixButtonTitle(fix)) {
                                vm.applyFix(fix)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(accent)
                            .foregroundStyle(item.severity == .blocker ? Color.white : Color.black)
                            .controlSize(.small)
                            .disabled(vm.isRunning)
                            .padding(.top, 3)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .padding(12)
                .background(accent.opacity(0.09), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(accent.opacity(0.35), lineWidth: 1)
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
        case .setRayTracingAuto: "Set Ray Tracing to Auto"
        }
    }

    // MARK: - Graphics & FSR Page

    private var graphicsPage: some View {
        VStack(alignment: .leading, spacing: 16) {
            if !vm.diagnostics.isEmpty {
                diagnosticsSection
            }

            RockstarCard(
                title: "Display & Pipeline",
                icon: "display",
                trailing: AnyView(
                    Button("Smooth 60 Preset") { vm.applySmooth60Preset() }
                        .buttonStyle(.bordered)
                        .controlSize(.mini)
                )
            ) {
                VStack(alignment: .leading, spacing: 12) {
                    Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 10) {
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

            RockstarCard(title: "Upscaling & Frame Generation", icon: "wand.and.stars") {
                VStack(alignment: .leading, spacing: 12) {
                    Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 10) {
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
                            .frame(width: 76, alignment: .leading)
                        Slider(value: $vm.config.sharpening, in: 0...1, step: 0.1)
                            .disabled(vm.config.upscaler == .off)
                        Text(vm.config.sharpening < 0.05 ? "Off" : String(format: "%.1f", vm.config.sharpening))
                            .font(.system(.caption, design: .monospaced))
                            .frame(width: 34, alignment: .trailing)
                    }

                    Divider().overlay(VodkaTheme.borderSubtle)

                    Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 10) {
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
                        if vm.repoInspection.supportsRT {
                            GridRow {
                                Text("Ray Tracing").font(.caption).foregroundStyle(.secondary)
                                Picker("", selection: $vm.config.rayTracing) {
                                    ForEach(RayTracingMode.allCases) { item in
                                        Text(item.label).tag(item)
                                    }
                                }
                                .labelsHidden()
                            }
                        }
                        if vm.repoInspection.supportsMipBias {
                            GridRow {
                                Text("Mip Bias").font(.caption).foregroundStyle(.secondary)
                                Picker("", selection: $vm.config.mipBias) {
                                    ForEach(MipBiasMode.allCases) { item in
                                        Text(item.label).tag(item)
                                    }
                                }
                                .labelsHidden()
                            }
                        }
                    }

                    HStack(spacing: 18) {
                        Toggle("Inline HUD FG Blend", isOn: $vm.config.inlineFrameGen)
                            .font(.caption)
                        Toggle("VSync Pacing", isOn: $vm.config.vsyncEnabled)
                            .font(.caption)
                        if vm.repoInspection.supportsMVFGStrict && (vm.config.frameGen == .x3 || vm.config.frameGen == .x4) {
                            Toggle("MVFG Error Fallback", isOn: $vm.config.mvfgFallback)
                                .font(.caption)
                                .help("Allow falling back to interpolated MVFG on 3x/4x errors. Keep off for strict artifact-free 2x MetalFX FG.")
                        }
                    }
                }
            }

            if vm.repoInspection.supportsFSR4 {
                RockstarCard(
                    title: "FSR 4 Native MetalFX Hook",
                    icon: "cpu.fill",
                    trailing: vm.fsr4Inspection.hasCachedRuntime
                        ? AnyView(StatusChip(text: "Hook Cached", color: VodkaTheme.statusGreen))
                        : nil
                ) {
                    VStack(alignment: .leading, spacing: 10) {
                        Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 10) {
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
                            Divider().overlay(VodkaTheme.borderSubtle)

                            HStack {
                                Text("fsr4-native-macos Repo")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Spacer()
                                if !vm.fsr4Inspection.hasBuildScript {
                                    Button("Clone Repo") { vm.cloneFSR4Repo() }
                                        .buttonStyle(.bordered)
                                        .controlSize(.mini)
                                        .disabled(vm.isRunning)
                                }
                            }

                            HStack(spacing: 8) {
                                TextField("Auto (~/fsr4-native-macos) or custom path", text: $vm.config.fsr4SrcPath)
                                    .textFieldStyle(.roundedBorder)
                                    .font(.caption)
                                Button("Browse…") { vm.browseFSR4Source() }
                            }

                            validationRow(ok: vm.fsr4Inspection.hasBuildScript, text: vm.fsr4Inspection.message)

                            HStack(spacing: 16) {
                                Toggle("FSR4 RCAS Sharpen", isOn: $vm.config.fsr4RCAS)
                                    .font(.caption)
                                HStack(spacing: 6) {
                                    Text("Model").font(.caption).foregroundStyle(.secondary)
                                    TextField("auto", text: $vm.config.fsr4Model)
                                        .textFieldStyle(.roundedBorder)
                                        .font(.system(.caption, design: .monospaced))
                                        .frame(width: 80)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - Runtimes & GPTK Page

    private var runtimesPage: some View {
        VStack(alignment: .leading, spacing: 16) {
            if !vm.diagnostics.isEmpty {
                diagnosticsSection
            }

            RockstarCard(title: "VODKA Checkout & Game Files", icon: "folder.badge.gearshape") {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("VODKA Repository")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                            Spacer()
                            ForEach(vm.discoveredRepos, id: \.path) { repo in
                                Button(URL(fileURLWithPath: repo.path).lastPathComponent) {
                                    vm.config.repoPath = repo.path
                                    vm.config.skipBuild = repo.preferredBuiltBinaryPath != nil
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.mini)
                                .tint(vm.config.repoPath == repo.path ? VodkaTheme.rockstarGold : .secondary)
                            }
                        }
                        HStack(spacing: 8) {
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

                    Divider().overlay(VodkaTheme.borderSubtle)

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Game Folder or Executable (1.0.2.1)")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        HStack(spacing: 8) {
                            TextField("Drag game folder or game_scarlett_master.exe", text: $vm.config.gamePath)
                                .textFieldStyle(.roundedBorder)
                                .onDrop(of: [.fileURL], isTargeted: nil) { providers in
                                    handleDrop(providers) { vm.config.gamePath = $0 }
                                }
                            Button("Browse…") { vm.browseGame() }
                        }
                        validationRow(ok: vm.gameInspection.isValid, text: vm.gameInspection.message)
                    }
                }
            }

            RockstarCard(title: "Wine & Game Porting Toolkit", icon: "shippingbox.fill") {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Wine / CrossOver")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                            Spacer()
                            ForEach(vm.discoveredWineApps, id: \.self) { app in
                                Button(URL(fileURLWithPath: app).deletingPathExtension().lastPathComponent) {
                                    vm.config.winePath = app
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.mini)
                                .tint(vm.config.winePath == app ? VodkaTheme.rockstarGold : .secondary)
                            }
                        }
                        HStack(spacing: 8) {
                            TextField("/Applications/CrossOver.app", text: $vm.config.winePath)
                                .textFieldStyle(.roundedBorder)
                            Button("Browse…") { vm.browseWine() }
                        }
                        let wineDetail: String = {
                            guard vm.wineInspection.isValid else { return vm.wineInspection.message }
                            let mode = vm.wineInspection.isMetalSharpCrossArch
                                ? "ARM64 CrossArch (MetalSharp)"
                                : (vm.wineInspection.hasArm64CrossArchLoader ? "ARM64 CrossArch" : "x86_64 Rosetta")
                            let d3d = vm.wineInspection.bundledGPTK?.version?.displayString ?? "no bundled GPTK4"
                            return "\(vm.wineInspection.message) · \(mode) · bundled D3DMetal \(d3d)"
                        }()
                        validationRow(
                            ok: vm.wineInspection.isValid && !(vm.wineInspection.hasArm64CrossArchLoader && !vm.wineInspection.hasArm64AppleGPTKSupport),
                            text: wineDetail
                        )
                    }

                    Divider().overlay(VodkaTheme.borderSubtle)

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("GPTK (redist/lib)")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                            Spacer()
                            Button {
                                vm.importGPTKFromDMG()
                            } label: {
                                Label("Extract from DMG…", systemImage: "opticaldiscdrive")
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.mini)
                        }
                        HStack(spacing: 8) {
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

            RockstarCard(
                title: "Wine Prefixes",
                subtitle: vm.systemChecks.cacheHome,
                icon: "externaldrive.connected.to.line.below",
                trailing: AnyView(
                    Button("Open Folder") {
                        vm.openInFinder(vm.systemChecks.cacheHome)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                )
            ) {
                VStack(spacing: 8) {
                    ForEach(vm.prefixes) { prefix in
                        HStack(spacing: 10) {
                            Text(prefix.name)
                                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                .foregroundStyle(.white)
                            if prefix.exists {
                                StatusChip(
                                    text: prefix.arch,
                                    color: prefix.arch == "arm64" ? VodkaTheme.vicePink : VodkaTheme.rockstarGold
                                )
                                Text(ByteCountFormatter.string(fromByteCount: Int64(prefix.sizeBytes), countStyle: .file))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            } else {
                                Text("not created")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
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
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(VodkaTheme.fieldBg, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                }
            }
        }
    }

    // MARK: - Settings & CLI Page

    private var settingsPage: some View {
        VStack(alignment: .leading, spacing: 16) {
            if vm.repoInspection.kind == .expanded {
                RockstarCard(title: "Expanded HDR & Apple Silicon Workers", icon: "sparkles") {
                    VStack(alignment: .leading, spacing: 10) {
                        Toggle("Enable HDR10 (D3DM_ENABLE_HDR=1 LARP_HDR=1)", isOn: $vm.config.enableHDR)
                            .font(.caption)

                        Toggle("Apple Silicon Worker & Priority Tuning", isOn: $vm.config.enableWorkerTuning)
                            .font(.caption)

                        if vm.config.enableWorkerTuning {
                            HStack(spacing: 18) {
                                Stepper("Subrender: \(vm.config.subrenderWorkers)", value: $vm.config.subrenderWorkers, in: 1...12)
                                    .font(.caption)
                                Stepper("DirectStorage: \(vm.config.dstorageWorkers)", value: $vm.config.dstorageWorkers, in: 1...16)
                                    .font(.caption)
                            }
                        }
                    }
                }
            }

            RockstarCard(title: "Startup & Environment", icon: "gearshape.2.fill") {
                VStack(alignment: .leading, spacing: 12) {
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

                    VStack(alignment: .leading, spacing: 5) {
                        Text("Custom Environment Overrides (SPACE or NEWLINE separated KEY=VALUE)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        TextField("e.g. MTL_HUD_ENABLED=1 WINEDEBUG=-all", text: $vm.config.customEnv)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(.caption, design: .monospaced))
                    }
                }
            }

            commandPreviewCard
        }
    }

    private var commandPreviewCard: some View {
        RockstarCard(
            title: "Launch Command",
            icon: "terminal",
            trailing: AnyView(
                Button("Copy Command") {
                    vm.copyCommandToClipboard()
                }
                .buttonStyle(.bordered)
                .controlSize(.mini)
            )
        ) {
            Text(vm.commandPreview)
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(.white.opacity(0.9))
                .textSelection(.enabled)
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(VodkaTheme.terminalBg, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(VodkaTheme.borderSubtle, lineWidth: 1)
                )
        }
    }

    // MARK: - Console Drawer

    private var consoleDrawer: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Picker("", selection: $selectedConsoleTab) {
                    ForEach(ConsoleTab.allCases) { tab in
                        Text(tab.rawValue).tag(tab)
                    }
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 260)

                Spacer()

                if let exitCode = vm.lastExitCode, !vm.isRunning {
                    StatusChip(
                        text: exitCode == 0 ? "Exit 0" : "Exit \(exitCode)",
                        color: exitCode == 0 ? VodkaTheme.statusGreen : VodkaTheme.statusRed
                    )
                }

                Button { vm.refreshLogs() } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .help("Reload FSR 4, crash, and stall logs")

                Button { vm.copyLogToClipboard() } label: {
                    Image(systemName: "doc.on.doc")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .help("Copy console log")

                Button { vm.clearLog() } label: {
                    Image(systemName: "trash")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .help("Clear live output")
            }
            .padding(.horizontal, 12)
            .padding(.top, 16)
            .padding(.bottom, 10)
            .background(VodkaTheme.railBg.opacity(0.9))

            Divider().overlay(VodkaTheme.borderSubtle)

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
                Divider().overlay(VodkaTheme.borderSubtle)
                HStack(spacing: 8) {
                    TextField("Send input to running process (e.g. y)...", text: $vm.inputLine)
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
                .padding(.vertical, 9)
                .background(VodkaTheme.railBg.opacity(0.9))
            }
        }
        .background(VodkaTheme.terminalBg)
    }

    // MARK: - DMG SLA Sheet

    private var slaImportSheet: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: "doc.badge.gearshape")
                    .font(.title2)
                    .foregroundStyle(VodkaTheme.rockstarGold)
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

    private func validationRow(ok: Bool, text: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: ok ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                .foregroundStyle(ok ? VodkaTheme.statusGreen : VodkaTheme.rockstarGold)
                .font(.caption)
            Text(text)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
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
