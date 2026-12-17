import Foundation

public enum DMGImportOutcome: Equatable, Sendable {
    case imported(gptkLibPath: String)
    case needsUserLicenseAgreement(dmgPath: String, outerMountToEject: String?)
}

public enum DMGHelper {
    public static func inspectRequiresSLA(dmgPath: String) throws -> Bool {
        let output = try runCommand("/usr/bin/hdiutil", ["imageinfo", dmgPath])
        return output.contains("Software License Agreement: true")
    }

    public static func importGPTK(fromPath rawPath: String, cacheHome: String = Inspector.defaultCacheHome) throws -> DMGImportOutcome {
        let path = Inspector.expandPath(rawPath)
        var outerMount: String?

        // Check if path is already a folder containing redist/lib
        var isDir: ObjCBool = false
        if FileManager.default.fileExists(atPath: path, isDirectory: &isDir), isDir.boolValue {
            if let redist = findRedistFolder(in: path) {
                let destLib = try copyRedist(from: redist, cacheHome: cacheHome)
                return .imported(gptkLibPath: destLib)
            }
            if let innerDMG = findEvaluationDMG(in: path) {
                return try handleEvaluationDMG(innerDMG, outerMountToEject: nil, cacheHome: cacheHome)
            }
            throw NSError(
                domain: "VODKALauncher",
                code: 2,
                userInfo: [NSLocalizedDescriptionKey: "No redist/lib or Evaluation environment DMG found in \(path)."]
            )
        }

        // Handle .dmg file
        if try inspectRequiresSLA(dmgPath: path) {
            return .needsUserLicenseAgreement(dmgPath: path, outerMountToEject: nil)
        }

        let mountPoint = try attachDMGReadOnly(path)
        outerMount = mountPoint

        if let redist = findRedistFolder(in: mountPoint) {
            defer { _ = try? detachVolume(mountPoint) }
            let destLib = try copyRedist(from: redist, cacheHome: cacheHome)
            return .imported(gptkLibPath: destLib)
        }

        if let innerDMG = findEvaluationDMG(in: mountPoint) {
            // Keep outer mount open until inner DMG is handled (or prompt SLA)
            return try handleEvaluationDMG(innerDMG, outerMountToEject: outerMount, cacheHome: cacheHome)
        }

        _ = try? detachVolume(mountPoint)
        throw NSError(
            domain: "VODKALauncher",
            code: 3,
            userInfo: [NSLocalizedDescriptionKey: "DMG mounted at \(mountPoint), but neither redist/lib nor an Evaluation environment DMG was found inside."]
        )
    }

    public static func openDMGInFinder(_ dmgPath: String) throws {
        _ = try runCommand("/usr/bin/open", [dmgPath])
    }

    public static func importFromMountedEvaluationVolume(
        outerMountToEject: String?,
        cacheHome: String = Inspector.defaultCacheHome
    ) throws -> String {
        let fm = FileManager.default
        let volumes = (try? fm.contentsOfDirectory(atPath: "/Volumes")) ?? []
        for vol in volumes where vol.localizedCaseInsensitiveContains("Evaluation environment") || vol.localizedCaseInsensitiveContains("Game Porting Toolkit") {
            let fullVol = "/Volumes/\(vol)"
            if let redist = findRedistFolder(in: fullVol) {
                let destLib = try copyRedist(from: redist, cacheHome: cacheHome)
                _ = try? detachVolume(fullVol)
                if let outer = outerMountToEject {
                    _ = try? detachVolume(outer)
                }
                return destLib
            }
        }
        throw NSError(
            domain: "VODKALauncher",
            code: 4,
            userInfo: [NSLocalizedDescriptionKey: "Could not find a mounted volume containing redist/lib. Make sure you clicked Agree on Apple's DMG license window."]
        )
    }

    private static func handleEvaluationDMG(
        _ innerDMG: String,
        outerMountToEject: String?,
        cacheHome: String
    ) throws -> DMGImportOutcome {
        if try inspectRequiresSLA(dmgPath: innerDMG) {
            try openDMGInFinder(innerDMG)
            return .needsUserLicenseAgreement(dmgPath: innerDMG, outerMountToEject: outerMountToEject)
        }
        let innerMount = try attachDMGReadOnly(innerDMG)
        defer {
            _ = try? detachVolume(innerMount)
            if let outer = outerMountToEject {
                _ = try? detachVolume(outer)
            }
        }
        guard let redist = findRedistFolder(in: innerMount) else {
            throw NSError(
                domain: "VODKALauncher",
                code: 5,
                userInfo: [NSLocalizedDescriptionKey: "Mounted \(innerMount), but redist/lib is missing."]
            )
        }
        let destLib = try copyRedist(from: redist, cacheHome: cacheHome)
        return .imported(gptkLibPath: destLib)
    }

    private static func findRedistFolder(in root: String) -> String? {
        let fm = FileManager.default
        let direct = "\(root)/redist"
        if fm.fileExists(atPath: "\(direct)/lib/external/D3DMetal.framework") {
            return direct
        }
        if URL(fileURLWithPath: root).lastPathComponent == "redist",
           fm.fileExists(atPath: "\(root)/lib/external/D3DMetal.framework") {
            return root
        }
        return nil
    }

    private static func findEvaluationDMG(in root: String) -> String? {
        let fm = FileManager.default
        let items = (try? fm.contentsOfDirectory(atPath: root)) ?? []
        if let hit = items.first(where: { $0.lowercased().hasSuffix(".dmg") && $0.localizedCaseInsensitiveContains("evaluation environment") }) {
            return "\(root)/\(hit)"
        }
        return nil
    }

    private static func copyRedist(from redistDir: String, cacheHome: String) throws -> String {
        let fm = FileManager.default
        let targetParent = "\(cacheHome)/gptk"
        let targetRedist = "\(targetParent)/redist"
        try fm.createDirectory(atPath: targetParent, withIntermediateDirectories: true)
        if fm.fileExists(atPath: targetRedist) {
            try fm.removeItem(atPath: targetRedist)
        }
        _ = try runCommand("/bin/cp", ["-a", redistDir, targetParent])
        let destLib = "\(targetRedist)/lib"
        guard Inspector.inspectGPTK(at: destLib).isValid else {
            throw NSError(
                domain: "VODKALauncher",
                code: 6,
                userInfo: [NSLocalizedDescriptionKey: "Copied \(targetRedist), but validation failed for \(destLib)."]
            )
        }
        return destLib
    }

    private static func attachDMGReadOnly(_ dmgPath: String) throws -> String {
        let output = try runCommand("/usr/bin/hdiutil", ["attach", "-readonly", "-nobrowse", dmgPath])
        for line in output.split(separator: "\n") {
            let cols = line.split(separator: "\t").map { $0.trimmingCharacters(in: .whitespaces) }
            if let vol = cols.last, vol.hasPrefix("/Volumes/") {
                return vol
            }
        }
        throw NSError(
            domain: "VODKALauncher",
            code: 7,
            userInfo: [NSLocalizedDescriptionKey: "Failed to parse mount volume from hdiutil output for \(dmgPath)."]
        )
    }

    private static func detachVolume(_ mountPoint: String) throws -> String {
        try runCommand("/usr/bin/hdiutil", ["detach", mountPoint])
    }

    @discardableResult
    private static func runCommand(_ executable: String, _ arguments: [String]) throws -> String {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: executable)
        p.arguments = arguments
        let out = Pipe()
        let err = Pipe()
        p.standardOutput = out
        p.standardError = err
        try p.run()
        p.waitUntilExit()
        let stdout = String(data: out.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        let stderr = String(data: err.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        guard p.terminationStatus == 0 else {
            throw NSError(
                domain: "VODKALauncher",
                code: Int(p.terminationStatus),
                userInfo: [NSLocalizedDescriptionKey: stderr.isEmpty ? stdout : stderr]
            )
        }
        return stdout
    }
}
