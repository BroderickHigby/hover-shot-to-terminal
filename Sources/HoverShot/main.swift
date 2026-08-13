import AppKit
import ApplicationServices
import Carbon
import Darwin
import HoverShotCore
import OSLog

private let hotKeySignature: OSType = 0x48534854 // H S H T
private let hotKeyIdentifier: UInt32 = 1
private let logger = Logger(
    subsystem: "com.github.BroderickHigby.HoverShot",
    category: "Capture"
)

private struct WindowCandidate {
    let id: CGWindowID
    let ownerPID: pid_t
    let bounds: CGRect
}

private struct ClipboardPayload {
    let image: NSImage
    let path: String
}

private final class AppDelegate: NSObject, NSApplicationDelegate {
    private let accessibilityPromptedKey = "hasRequestedAccessibilityPermission"
    private let screenCapturePromptedKey = "hasRequestedScreenCapturePermission"
    private let onboardingShownKey = "hasShownOnboardingV1"
    private var statusItem: NSStatusItem?
    private var lastResultItem: NSMenuItem?
    private var onboardingController: OnboardingWindowController?
    private var hotKeyRef: EventHotKeyRef?
    private var hotKeyHandlerRef: EventHandlerRef?
    private var lastTerminalPID: pid_t?
    private var isCaptureInProgress = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        lastTerminalPID = visibleWindows().first(where: { isTerminal(pid: $0.ownerPID) })?.ownerPID
        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(applicationActivated(_:)),
            name: NSWorkspace.didActivateApplicationNotification,
            object: nil
        )
        installStatusItem()
        installHotKey()
        logger.info("HoverShot launched")
        if !UserDefaults.standard.bool(forKey: onboardingShownKey) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
                self?.showOnboarding()
            }
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        statusItem?.button?.performClick(nil)
        return true
    }

    func applicationWillTerminate(_ notification: Notification) {
        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
        }
        if let hotKeyHandlerRef {
            RemoveEventHandler(hotKeyHandlerRef)
        }
    }

    @objc private func captureFromMenu() {
        captureAndPaste()
    }

    @objc private func openScreenshotFolder() {
        do {
            NSWorkspace.shared.open(try secureScreenshotDirectory())
        } catch {
            showAlert(title: "Screenshot folder unavailable", message: error.localizedDescription)
        }
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }

    @objc private func requestPermissionsFromMenu() {
        UserDefaults.standard.set(false, forKey: accessibilityPromptedKey)
        UserDefaults.standard.set(false, forKey: screenCapturePromptedKey)
        if !ensureAccessibilityPermission() {
            flashStatus(success: false)
            return
        }
        if !ensureScreenCapturePermission() {
            flashStatus(success: false)
        }
    }

    @objc private func showOnboarding() {
        if onboardingController == nil {
            onboardingController = OnboardingWindowController(
                accessibilityGranted: { AXIsProcessTrusted() },
                screenCaptureGranted: { CGPreflightScreenCaptureAccess() },
                requestAccessibility: { [weak self] in self?.requestAccessibilityForOnboarding() },
                requestScreenCapture: { [weak self] in self?.requestScreenCaptureForOnboarding() },
                runTest: { [weak self] in self?.captureAndPaste() },
                dismiss: { [weak self] in
                    guard let self else { return }
                    UserDefaults.standard.set(true, forKey: self.onboardingShownKey)
                }
            )
        }
        onboardingController?.present()
    }

    private func requestAccessibilityForOnboarding() {
        AXIsProcessTrustedWithOptions([
            kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true
        ] as CFDictionary)
    }

    private func requestScreenCaptureForOnboarding() {
        CGRequestScreenCaptureAccess()
    }

    @objc private func applicationActivated(_ notification: Notification) {
        onboardingController?.refresh()
        guard
            let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
            TerminalRecognition.matches(bundleIdentifier: app.bundleIdentifier)
        else {
            return
        }
        lastTerminalPID = app.processIdentifier
    }

    fileprivate func captureAndPaste() {
        guard !isCaptureInProgress else {
            updateLastResult("Capture already in progress")
            logger.info("Capture ignored because one is already in progress")
            return
        }
        isCaptureInProgress = true
        updateLastResult("Capture started…")
        logger.info("Capture requested")

        guard ensureAccessibilityPermission() else {
            updateLastResult("Blocked: Accessibility permission")
            logger.error("Capture blocked by Accessibility permission")
            flashStatus(success: false)
            isCaptureInProgress = false
            return
        }

        guard ensureScreenCapturePermission() else {
            updateLastResult("Blocked: Screen Recording permission")
            logger.error("Capture blocked by Screen Recording permission")
            flashStatus(success: false)
            isCaptureInProgress = false
            return
        }

        performCaptureAndPaste()
    }

    private func performCaptureAndPaste() {
        let windows = visibleWindows()
        guard let source = windowUnderPointer(in: windows) else {
            updateLastResult("Failed: no window under pointer")
            logger.error("No window found under pointer")
            showAlert(title: "No window found", message: "Move the pointer over the page or window you want to capture.")
            isCaptureInProgress = false
            return
        }

        guard let terminalPID = lastTerminalPID
            ?? windows.first(where: { isTerminal(pid: $0.ownerPID) })?.ownerPID
        else {
            updateLastResult("Failed: no supported terminal found")
            logger.error("No supported terminal found")
            showAlert(title: "No terminal found", message: "Open Warp or iTerm, then try again.")
            isCaptureInProgress = false
            return
        }

        do {
            let destination = nextScreenshotURL(in: try secureScreenshotDirectory())
            try capture(windowID: source.id, to: destination)
            updateLastResult("Screenshot saved; opening terminal…")
            logger.info("Screenshot captured; terminal PID: \(terminalPID, privacy: .public)")
            let payload = try prepareClipboardPayload(with: destination)
            try activateAndPaste(intoPID: terminalPID, payload: payload)
        } catch {
            updateLastResult("Failed: \(error.localizedDescription)")
            logger.error("Capture failed: \(error.localizedDescription, privacy: .public)")
            isCaptureInProgress = false
            flashStatus(success: false)
            showAlert(
                title: "HoverShot failed",
                message: error.localizedDescription
            )
        }
    }

    private func installStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "camera.viewfinder", accessibilityDescription: "HoverShot")

        let menu = NSMenu()
        let capture = NSMenuItem(title: "Capture Window Under Pointer", action: #selector(captureFromMenu), keyEquivalent: "")
        capture.target = self
        menu.addItem(capture)
        menu.addItem(NSMenuItem(title: "Hotkey: Control-Shift-A", action: nil, keyEquivalent: ""))
        let result = NSMenuItem(title: "Last result: Ready", action: nil, keyEquivalent: "")
        result.isEnabled = false
        menu.addItem(result)
        lastResultItem = result
        menu.addItem(.separator())

        let permissions = NSMenuItem(title: "Request Permissions…", action: #selector(requestPermissionsFromMenu), keyEquivalent: "")
        permissions.target = self
        menu.addItem(permissions)

        let setup = NSMenuItem(title: "Setup & Permissions…", action: #selector(showOnboarding), keyEquivalent: "")
        setup.target = self
        menu.addItem(setup)

        let folder = NSMenuItem(title: "Open Screenshot Folder", action: #selector(openScreenshotFolder), keyEquivalent: "")
        folder.target = self
        menu.addItem(folder)
        menu.addItem(.separator())

        let quit = NSMenuItem(title: "Quit HoverShot", action: #selector(quit), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)

        item.menu = menu
        statusItem = item
    }

    private func installHotKey() {
        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        let pointer = Unmanaged.passUnretained(self).toOpaque()
        InstallEventHandler(
            GetApplicationEventTarget(),
            { _, _, userData in
                guard let userData else { return OSStatus(eventNotHandledErr) }
                let delegate = Unmanaged<AppDelegate>.fromOpaque(userData).takeUnretainedValue()
                delegate.captureAndPaste()
                return noErr
            },
            1,
            &eventType,
            pointer,
            &hotKeyHandlerRef
        )

        let identifier = EventHotKeyID(signature: hotKeySignature, id: hotKeyIdentifier)
        let modifiers = UInt32(controlKey | shiftKey)
        let result = RegisterEventHotKey(
            UInt32(kVK_ANSI_A),
            modifiers,
            identifier,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )
        if result != noErr {
            updateLastResult("Hotkey unavailable (error \(result))")
            logger.error("Global hotkey registration failed: \(result, privacy: .public)")
            showAlert(title: "Hotkey unavailable", message: "Control-Shift-A is already in use by another app.")
        } else {
            logger.info("Global hotkey registered")
        }
    }

    private func ensureScreenCapturePermission() -> Bool {
        if CGPreflightScreenCaptureAccess() {
            UserDefaults.standard.set(false, forKey: screenCapturePromptedKey)
            return true
        }

        guard !UserDefaults.standard.bool(forKey: screenCapturePromptedKey) else {
            showScreenCapturePermissionHelp()
            return false
        }

        UserDefaults.standard.set(true, forKey: screenCapturePromptedKey)
        let granted = CGRequestScreenCaptureAccess()
        if granted {
            UserDefaults.standard.set(false, forKey: screenCapturePromptedKey)
        } else {
            showScreenCapturePermissionHelp()
        }
        return granted
    }

    private func showScreenCapturePermissionHelp() {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = "Screen Recording is off for HoverShot"
        alert.informativeText = "Safari is supported, but macOS blocked the screenshot before HoverShot could capture it. Turn on HoverShot under Screen & System Audio Recording, then quit and reopen HoverShot."
        alert.alertStyle = .warning
        alert.addButton(withTitle: "Open Settings")
        alert.addButton(withTitle: "Show HoverShot")
        alert.addButton(withTitle: "Cancel")

        switch alert.runModal() {
        case .alertFirstButtonReturn:
            if let settingsURL = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
                NSWorkspace.shared.open(settingsURL)
            }
        case .alertSecondButtonReturn:
            NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
        default:
            break
        }
    }

    private func ensureAccessibilityPermission() -> Bool {
        if AXIsProcessTrusted() {
            UserDefaults.standard.set(false, forKey: accessibilityPromptedKey)
            return true
        }

        guard !UserDefaults.standard.bool(forKey: accessibilityPromptedKey) else {
            return false
        }

        UserDefaults.standard.set(true, forKey: accessibilityPromptedKey)
        AXIsProcessTrustedWithOptions([
            kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true
        ] as CFDictionary)
        return false
    }

    private func isTerminal(pid: pid_t) -> Bool {
        let app = NSRunningApplication(processIdentifier: pid)
        return TerminalRecognition.matches(bundleIdentifier: app?.bundleIdentifier)
    }

    private func visibleWindows() -> [WindowCandidate] {
        guard let raw = CGWindowListCopyWindowInfo(
            [.optionOnScreenOnly, .excludeDesktopElements],
            kCGNullWindowID
        ) as? [[String: Any]] else {
            return []
        }

        return raw.compactMap { info in
            guard
                let layer = info[kCGWindowLayer as String] as? Int,
                layer == 0,
                let number = info[kCGWindowNumber as String] as? UInt32,
                let pid = info[kCGWindowOwnerPID as String] as? Int,
                let boundsDictionary = info[kCGWindowBounds as String] as? NSDictionary,
                let bounds = CGRect(dictionaryRepresentation: boundsDictionary as CFDictionary),
                bounds.width > 50,
                bounds.height > 50,
                pid != ProcessInfo.processInfo.processIdentifier
            else {
                return nil
            }
            return WindowCandidate(id: number, ownerPID: pid_t(pid), bounds: bounds)
        }
    }

    private func windowUnderPointer(in windows: [WindowCandidate]) -> WindowCandidate? {
        guard let point = CGEvent(source: nil)?.location else { return nil }
        return windows.first(where: { $0.bounds.contains(point) })
    }

    private func screenshotDirectory() -> URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Pictures", isDirectory: true)
            .appendingPathComponent("HoverShot", isDirectory: true)
    }

    private func secureScreenshotDirectory() throws -> URL {
        let directory = screenshotDirectory()
        try FileManager.default.createDirectory(
            at: directory,
            withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700]
        )

        var info = stat()
        guard lstat(directory.path, &info) == 0 else {
            throw NSError(
                domain: "HoverShot",
                code: 5,
                userInfo: [NSLocalizedDescriptionKey: "The screenshot folder could not be inspected."]
            )
        }
        guard (info.st_mode & S_IFMT) == S_IFDIR, info.st_uid == getuid() else {
            throw NSError(
                domain: "HoverShot",
                code: 6,
                userInfo: [NSLocalizedDescriptionKey: "~/Pictures/HoverShot must be a real folder owned by your user account, not a symbolic link."]
            )
        }
        guard chmod(directory.path, 0o700) == 0 else {
            throw NSError(
                domain: "HoverShot",
                code: 7,
                userInfo: [NSLocalizedDescriptionKey: "HoverShot could not make its screenshot folder private."]
            )
        }
        return directory
    }

    private func nextScreenshotURL(in directory: URL) -> URL {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd_HH-mm-ss"
        formatter.dateFormat = "yyyy-MM-dd_HH-mm-ss-SSS"
        let suffix = UUID().uuidString.prefix(6).lowercased()
        let name = "hover-shot_\(formatter.string(from: Date()))_\(suffix).png"
        return directory.appendingPathComponent(name)
    }

    private func capture(windowID: CGWindowID, to destination: URL) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        process.arguments = ["-x", "-o", "-l", String(windowID), destination.path]
        try process.run()
        process.waitUntilExit()
        guard process.terminationStatus == 0, FileManager.default.fileExists(atPath: destination.path) else {
            throw NSError(
                domain: "HoverShot",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "macOS could not capture the selected window."]
            )
        }
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: destination.path)
    }

    private func prepareClipboardPayload(with imageURL: URL) throws -> ClipboardPayload {
        guard let image = NSImage(contentsOf: imageURL) else {
            throw NSError(
                domain: "HoverShot",
                code: 2,
                userInfo: [NSLocalizedDescriptionKey: "The captured PNG could not be loaded."]
            )
        }
        return ClipboardPayload(image: image, path: ShellQuoting.singleQuote(imageURL.path))
    }

    private func writeClipboard(_ payload: ClipboardPayload) throws -> Int {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        guard pasteboard.writeObjects([payload.image]) else {
            throw NSError(
                domain: "HoverShot",
                code: 4,
                userInfo: [NSLocalizedDescriptionKey: "The captured image could not be placed on the clipboard."]
            )
        }
        guard pasteboard.setString(payload.path, forType: .string) else {
            throw NSError(
                domain: "HoverShot",
                code: 8,
                userInfo: [NSLocalizedDescriptionKey: "The screenshot path could not be placed on the clipboard."]
            )
        }
        return pasteboard.changeCount
    }

    private func activateAndPaste(intoPID terminalPID: pid_t, payload: ClipboardPayload) throws {
        guard let app = NSRunningApplication(processIdentifier: terminalPID) else {
            throw NSError(
                domain: "HoverShot",
                code: 3,
                userInfo: [NSLocalizedDescriptionKey: "The terminal closed before the screenshot could be pasted."]
            )
        }
        requestTerminalActivation(app, pid: terminalPID)
        updateLastResult("Waiting for terminal…")
        logger.info("Requested terminal activation for PID \(terminalPID, privacy: .public)")

        waitForTerminalAndPaste(
            intoPID: terminalPID,
            payload: payload,
            deadline: .now() + 5
        )
    }

    private func waitForTerminalAndPaste(
        intoPID terminalPID: pid_t,
        payload: ClipboardPayload,
        deadline: DispatchTime
    ) {
        guard
            let current = NSRunningApplication(processIdentifier: terminalPID),
            TerminalRecognition.matches(bundleIdentifier: current.bundleIdentifier)
        else {
            updateLastResult("Failed: terminal closed")
            logger.error("Terminal closed before paste")
            isCaptureInProgress = false
            flashStatus(success: false)
            showAlert(title: "Terminal unavailable", message: "The last-used terminal closed before HoverShot could paste the screenshot.")
            return
        }

        guard NSWorkspace.shared.frontmostApplication?.processIdentifier == terminalPID else {
            if DispatchTime.now() < deadline {
                requestTerminalActivation(current, pid: terminalPID)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
                    self?.waitForTerminalAndPaste(intoPID: terminalPID, payload: payload, deadline: deadline)
                }
            } else {
                self.updateLastResult("Failed: terminal did not activate")
                logger.error("Terminal activation timed out for PID \(terminalPID, privacy: .public)")
                self.isCaptureInProgress = false
                self.flashStatus(success: false)
                self.showAlert(
                    title: "Could not activate Terminal",
                    message: "The screenshot was saved in ~/Pictures/HoverShot, but macOS did not bring the last-used terminal to the front, so HoverShot could not paste it."
                )
            }
            return
        }

        do {
            let changeCount = try writeClipboard(payload)
            updateLastResult("Terminal ready; pasting…")
            logger.info("Terminal frontmost; clipboard prepared")

            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                self?.deliverPaste(intoPID: terminalPID, changeCount: changeCount)
            }
        } catch {
            updateLastResult("Failed: \(error.localizedDescription)")
            logger.error("Clipboard preparation failed: \(error.localizedDescription, privacy: .public)")
            isCaptureInProgress = false
            flashStatus(success: false)
            showAlert(title: "HoverShot failed", message: error.localizedDescription)
        }
    }

    private func requestTerminalActivation(_ app: NSRunningApplication, pid: pid_t) {
        app.activate(options: [.activateAllWindows, .activateIgnoringOtherApps])

        let accessibilityApp = AXUIElementCreateApplication(pid)
        let frontmostResult = AXUIElementSetAttributeValue(
            accessibilityApp,
            kAXFrontmostAttribute as CFString,
            kCFBooleanTrue
        )

        var focusedWindow: CFTypeRef?
        let windowResult = AXUIElementCopyAttributeValue(
            accessibilityApp,
            kAXFocusedWindowAttribute as CFString,
            &focusedWindow
        )
        if windowResult == .success, let focusedWindow {
            let window = unsafeBitCast(focusedWindow, to: AXUIElement.self)
            AXUIElementSetAttributeValue(window, kAXMainAttribute as CFString, kCFBooleanTrue)
            AXUIElementSetAttributeValue(window, kAXFocusedAttribute as CFString, kCFBooleanTrue)
            AXUIElementPerformAction(window, kAXRaiseAction as CFString)
        }

        logger.debug(
            "Accessibility activation requested; frontmost result: \(frontmostResult.rawValue, privacy: .public), window result: \(windowResult.rawValue, privacy: .public)"
        )
    }

    private func deliverPaste(intoPID terminalPID: pid_t, changeCount: Int) {
        guard NSWorkspace.shared.frontmostApplication?.processIdentifier == terminalPID else {
            isCaptureInProgress = false
            updateLastResult("Failed: terminal lost focus; screenshot remains copied")
            logger.error("Terminal lost focus before paste delivery")
            flashStatus(success: false)
            return
        }
        guard NSPasteboard.general.changeCount == changeCount else {
            isCaptureInProgress = false
            updateLastResult("Failed: clipboard changed before paste")
            logger.error("Clipboard changed before paste delivery")
            flashStatus(success: false)
            return
        }

        let source = CGEventSource(stateID: .hidSystemState)
        let keyDown = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: true)
        let keyUp = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: false)
        keyDown?.flags = .maskCommand
        keyUp?.flags = .maskCommand
        keyDown?.post(tap: .cghidEventTap)
        keyUp?.post(tap: .cghidEventTap)

        isCaptureInProgress = false
        updateLastResult("Pasted; screenshot remains on clipboard")
        logger.info("Paste shortcut delivered to terminal PID \(terminalPID, privacy: .public)")
        flashStatus(success: true)
    }

    private func updateLastResult(_ message: String) {
        lastResultItem?.title = "Last result: \(message)"
    }

    private func flashStatus(success: Bool) {
        let original = "camera.viewfinder"
        let temporary = success ? "checkmark.circle.fill" : "exclamationmark.triangle.fill"
        statusItem?.button?.image = NSImage(systemSymbolName: temporary, accessibilityDescription: nil)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
            self?.statusItem?.button?.image = NSImage(systemSymbolName: original, accessibilityDescription: "HoverShot")
        }
    }

    private func showAlert(title: String, message: String) {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.alertStyle = .warning
        alert.runModal()
    }
}

private let application = NSApplication.shared
private let delegate = AppDelegate()
application.delegate = delegate
application.run()
