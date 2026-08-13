import AppKit

final class OnboardingWindowController: NSWindowController {
    private let accessibilityGranted: () -> Bool
    private let screenCaptureGranted: () -> Bool
    private let requestAccessibility: () -> Void
    private let requestScreenCapture: () -> Void
    private let runTest: () -> Void
    private let dismiss: () -> Void

    private let accessibilityStatus = NSTextField(labelWithString: "")
    private let screenCaptureStatus = NSTextField(labelWithString: "")
    private let accessibilityButton = NSButton()
    private let screenCaptureButton = NSButton()
    private let finishButton = NSButton()

    init(
        accessibilityGranted: @escaping () -> Bool,
        screenCaptureGranted: @escaping () -> Bool,
        requestAccessibility: @escaping () -> Void,
        requestScreenCapture: @escaping () -> Void,
        runTest: @escaping () -> Void,
        dismiss: @escaping () -> Void
    ) {
        self.accessibilityGranted = accessibilityGranted
        self.screenCaptureGranted = screenCaptureGranted
        self.requestAccessibility = requestAccessibility
        self.requestScreenCapture = requestScreenCapture
        self.runTest = runTest
        self.dismiss = dismiss

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 620, height: 570),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "Set Up HoverShot"
        window.isReleasedWhenClosed = false
        window.center()
        super.init(window: window)
        buildInterface()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func present() {
        refresh()
        showWindow(nil)
        window?.center()
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    func refresh() {
        let accessibilityReady = accessibilityGranted()
        let screenCaptureReady = screenCaptureGranted()

        configureStatus(accessibilityStatus, ready: accessibilityReady)
        configureStatus(screenCaptureStatus, ready: screenCaptureReady)
        accessibilityButton.title = accessibilityReady ? "Enabled" : "Enable Accessibility"
        screenCaptureButton.title = screenCaptureReady ? "Enabled" : "Enable Screen Recording"
        accessibilityButton.isEnabled = !accessibilityReady
        screenCaptureButton.isEnabled = !screenCaptureReady
        finishButton.isEnabled = accessibilityReady && screenCaptureReady
    }

    private func buildInterface() {
        guard let contentView = window?.contentView else { return }

        let icon = NSImageView(image: NSApp.applicationIconImage)
        icon.translatesAutoresizingMaskIntoConstraints = false
        icon.imageScaling = .scaleProportionallyUpOrDown
        NSLayoutConstraint.activate([
            icon.widthAnchor.constraint(equalToConstant: 76),
            icon.heightAnchor.constraint(equalToConstant: 76)
        ])

        let title = label("Capture it. Send it to your terminal.", size: 26, weight: .semibold)
        title.alignment = .center
        let subtitle = label(
            "HoverShot needs two macOS permissions. Setup takes about a minute, and your screenshots never leave this Mac.",
            size: 14,
            color: .secondaryLabelColor
        )
        subtitle.alignment = .center
        subtitle.maximumNumberOfLines = 3
        subtitle.preferredMaxLayoutWidth = 470

        let header = NSStackView(views: [icon, title, subtitle])
        header.orientation = .vertical
        header.alignment = .centerX
        header.spacing = 10

        accessibilityButton.target = self
        accessibilityButton.action = #selector(enableAccessibility)
        accessibilityButton.bezelStyle = .rounded
        screenCaptureButton.target = self
        screenCaptureButton.action = #selector(enableScreenCapture)
        screenCaptureButton.bezelStyle = .rounded

        let permissions = NSStackView(views: [
            step(
                symbol: "cursorarrow.click.2",
                title: "Allow terminal paste",
                detail: "Accessibility lets HoverShot focus your last-used terminal and paste the capture.",
                status: accessibilityStatus,
                button: accessibilityButton
            ),
            separator(),
            step(
                symbol: "rectangle.dashed.badge.record",
                title: "Allow window capture",
                detail: "Screen Recording lets HoverShot capture only the window under your pointer when requested.",
                status: screenCaptureStatus,
                button: screenCaptureButton
            )
        ])
        permissions.orientation = .vertical
        permissions.spacing = 14
        permissions.edgeInsets = NSEdgeInsets(top: 18, left: 20, bottom: 18, right: 20)
        permissions.wantsLayer = true
        permissions.layer?.cornerRadius = 14
        permissions.layer?.backgroundColor = NSColor.controlBackgroundColor.cgColor

        let testTitle = label("Try the real workflow", size: 16, weight: .semibold)
        let testDetail = label(
            "Open a terminal once, move your pointer over any window, then press Control-Shift-A.",
            size: 13,
            color: .secondaryLabelColor
        )
        testDetail.maximumNumberOfLines = 2
        let testCopy = NSStackView(views: [testTitle, testDetail])
        testCopy.orientation = .vertical
        testCopy.alignment = .leading
        testCopy.spacing = 4
        let testButton = NSButton(title: "Run Test Capture", target: self, action: #selector(testCapture))
        testButton.bezelStyle = .rounded
        let testRow = NSStackView(views: [testCopy, flexibleSpace(), testButton])
        testRow.orientation = .horizontal
        testRow.alignment = .centerY

        let skipButton = NSButton(title: "Skip for now", target: self, action: #selector(skip))
        skipButton.bezelStyle = .inline
        finishButton.title = "Finish Setup"
        finishButton.target = self
        finishButton.action = #selector(finish)
        finishButton.bezelStyle = .rounded
        finishButton.keyEquivalent = "\r"
        let footer = NSStackView(views: [skipButton, flexibleSpace(), finishButton])
        footer.orientation = .horizontal
        footer.alignment = .centerY

        let stack = NSStackView(views: [header, permissions, testRow, footer])
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 22
        contentView.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 36),
            stack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -36),
            stack.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 28),
            stack.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -26),
            header.widthAnchor.constraint(equalTo: stack.widthAnchor),
            permissions.widthAnchor.constraint(equalTo: stack.widthAnchor),
            testRow.widthAnchor.constraint(equalTo: stack.widthAnchor),
            footer.widthAnchor.constraint(equalTo: stack.widthAnchor)
        ])
    }

    private func step(
        symbol: String,
        title: String,
        detail: String,
        status: NSTextField,
        button: NSButton
    ) -> NSView {
        let image = NSImageView(image: NSImage(systemSymbolName: symbol, accessibilityDescription: nil) ?? NSImage())
        image.contentTintColor = .controlAccentColor
        image.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            image.widthAnchor.constraint(equalToConstant: 28),
            image.heightAnchor.constraint(equalToConstant: 28)
        ])

        let heading = label(title, size: 15, weight: .semibold)
        let body = label(detail, size: 12.5, color: .secondaryLabelColor)
        body.maximumNumberOfLines = 2
        status.font = .systemFont(ofSize: 12, weight: .medium)
        let copy = NSStackView(views: [heading, body, status])
        copy.orientation = .vertical
        copy.alignment = .leading
        copy.spacing = 3

        let row = NSStackView(views: [image, copy, flexibleSpace(), button])
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 14
        return row
    }

    private func configureStatus(_ status: NSTextField, ready: Bool) {
        status.stringValue = ready ? "Ready" : "Not enabled"
        status.textColor = ready ? .systemGreen : .systemOrange
    }

    private func label(
        _ text: String,
        size: CGFloat,
        weight: NSFont.Weight = .regular,
        color: NSColor = .labelColor
    ) -> NSTextField {
        let field = NSTextField(wrappingLabelWithString: text)
        field.font = .systemFont(ofSize: size, weight: weight)
        field.textColor = color
        return field
    }

    private func separator() -> NSView {
        let view = NSBox()
        view.boxType = .separator
        return view
    }

    private func flexibleSpace() -> NSView {
        let view = NSView()
        view.setContentHuggingPriority(.defaultLow, for: .horizontal)
        return view
    }

    @objc private func enableAccessibility() {
        requestAccessibility()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in self?.refresh() }
    }

    @objc private func enableScreenCapture() {
        requestScreenCapture()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in self?.refresh() }
    }

    @objc private func testCapture() {
        window?.orderOut(nil)
        runTest()
    }

    @objc private func skip() {
        dismiss()
        close()
    }

    @objc private func finish() {
        dismiss()
        close()
    }
}
