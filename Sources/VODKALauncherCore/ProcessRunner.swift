import Darwin
import Foundation

public final class ProcessRunner: @unchecked Sendable {
    private var childPID: pid_t = 0
    private var masterFD: Int32 = -1
    private var readSource: DispatchSourceRead?
    private let lock = NSLock()

    public init() {}

    public var isRunning: Bool {
        lock.lock()
        defer { lock.unlock() }
        return childPID > 0
    }

    public func start(
        spec: LaunchCommandSpec,
        onOutput: @escaping @Sendable (String) -> Void,
        onExit: @escaping @Sendable (Int32) -> Void
    ) throws {
        lock.lock()
        guard childPID == 0 else {
            lock.unlock()
            throw NSError(domain: "VODKALauncher", code: 1, userInfo: [NSLocalizedDescriptionKey: "A task is already running."])
        }

        var master: Int32 = -1
        var slave: Int32 = -1
        var win = winsize(ws_row: 40, ws_col: 120, ws_xpixel: 0, ws_ypixel: 0)
        guard openpty(&master, &slave, nil, nil, &win) == 0 else {
            lock.unlock()
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }

        var envMap = ProcessInfo.processInfo.environment
        for (k, v) in spec.environment {
            envMap[k] = v
        }
        let envStrings = envMap.map { "\($0.key)=\($0.value)" }
        let argvStrings = [spec.executable] + spec.arguments

        let cArgv = argvStrings.map { strdup($0) } + [nil]
        let cEnv = envStrings.map { strdup($0) } + [nil]
        defer {
            cArgv.forEach { if let p = $0 { free(p) } }
            cEnv.forEach { if let p = $0 { free(p) } }
        }

        var fileActions: posix_spawn_file_actions_t?
        posix_spawn_file_actions_init(&fileActions)
        posix_spawn_file_actions_adddup2(&fileActions, slave, STDIN_FILENO)
        posix_spawn_file_actions_adddup2(&fileActions, slave, STDOUT_FILENO)
        posix_spawn_file_actions_adddup2(&fileActions, slave, STDERR_FILENO)
        posix_spawn_file_actions_addclose(&fileActions, master)
        posix_spawn_file_actions_addclose(&fileActions, slave)
        if !spec.workingDirectory.isEmpty {
            posix_spawn_file_actions_addchdir_np(&fileActions, spec.workingDirectory)
        }
        defer { posix_spawn_file_actions_destroy(&fileActions) }

        var spawnAttrs: posix_spawnattr_t?
        posix_spawnattr_init(&spawnAttrs)
        posix_spawnattr_setflags(&spawnAttrs, Int16(POSIX_SPAWN_SETPGROUP))
        posix_spawnattr_setpgroup(&spawnAttrs, 0)
        defer { posix_spawnattr_destroy(&spawnAttrs) }

        var pid: pid_t = 0
        let rc = posix_spawn(&pid, spec.executable, &fileActions, &spawnAttrs, cArgv, cEnv)
        close(slave)

        guard rc == 0 else {
            close(master)
            lock.unlock()
            throw POSIXError(POSIXErrorCode(rawValue: rc) ?? .ENOEXEC)
        }

        // Set non-blocking read on master PTY
        let flags = fcntl(master, F_GETFL)
        if flags >= 0 {
            _ = fcntl(master, F_SETFL, flags | O_NONBLOCK)
        }

        self.childPID = pid
        self.masterFD = master

        let queue = DispatchQueue(label: "local.vodka.launcher.pty", qos: .userInitiated)
        let source = DispatchSource.makeReadSource(fileDescriptor: master, queue: queue)
        self.readSource = source
        lock.unlock()

        source.setEventHandler { [weak self] in
            guard self != nil else { return }
            var buffer = [UInt8](repeating: 0, count: 8192)
            while true {
                let n = read(master, &buffer, buffer.count)
                if n > 0 {
                    let chunk = String(decoding: buffer[..<n], as: UTF8.self)
                        .replacingOccurrences(of: "\r\n", with: "\n")
                    onOutput(chunk)
                } else {
                    break
                }
            }
        }

        source.setCancelHandler { [weak self] in
            guard let self else { return }
            self.lock.lock()
            if self.masterFD >= 0 {
                close(self.masterFD)
                self.masterFD = -1
            }
            self.lock.unlock()
        }

        source.resume()

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            var status: Int32 = 0
            while waitpid(pid, &status, 0) < 0 && errno == EINTR {}
            // Drain any trailing bytes before cancelling source
            usleep(30_000)
            var tail = [UInt8](repeating: 0, count: 8192)
            while true {
                let n = read(master, &tail, tail.count)
                if n > 0 {
                    let chunk = String(decoding: tail[..<n], as: UTF8.self)
                        .replacingOccurrences(of: "\r\n", with: "\n")
                    onOutput(chunk)
                } else {
                    break
                }
            }

            self?.lock.lock()
            self?.readSource?.cancel()
            self?.readSource = nil
            self?.childPID = 0
            self?.lock.unlock()

            let exitCode: Int32
            if (status & 0x7f) == 0 {
                exitCode = (status >> 8) & 0xff
            } else {
                exitCode = 128 + (status & 0x7f)
            }
            onExit(exitCode)
        }
    }

    public func sendInput(_ text: String) {
        lock.lock()
        let fd = masterFD
        lock.unlock()
        guard fd >= 0 else { return }
        let data = Array(text.utf8)
        data.withUnsafeBytes { ptr in
            if let base = ptr.baseAddress {
                _ = write(fd, base, ptr.count)
            }
        }
    }

    public func stop() {
        lock.lock()
        let pid = childPID
        lock.unlock()
        guard pid > 0 else { return }
        killpg(pid, SIGTERM)
        DispatchQueue.global().asyncAfter(deadline: .now() + 1.5) { [weak self] in
            guard let self else { return }
            self.lock.lock()
            let current = self.childPID
            self.lock.unlock()
            if current == pid && current > 0 {
                killpg(pid, SIGKILL)
            }
        }
    }
}
