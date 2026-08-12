import XCTest
@testable import HoverShotCore

final class HoverShotCoreTests: XCTestCase {
    func testShellQuoteHandlesSpacesAndApostrophes() {
        XCTAssertEqual(
            ShellQuoting.singleQuote("/tmp/A user's image.png"),
            "'/tmp/A user'\\''s image.png'"
        )
    }

    func testKnownTerminalBundleIdentifiers() {
        XCTAssertTrue(TerminalRecognition.matches(bundleIdentifier: "dev.warp.Warp-Stable"))
        XCTAssertTrue(TerminalRecognition.matches(bundleIdentifier: "com.googlecode.iterm2"))
        XCTAssertFalse(TerminalRecognition.matches(bundleIdentifier: "com.google.Chrome"))
        XCTAssertFalse(TerminalRecognition.matches(bundleIdentifier: nil))
    }
}
