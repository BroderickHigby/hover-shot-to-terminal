# HoverShot

<img src="support/HoverShot-logo.png" alt="HoverShot logo" width="128">

HoverShot is a tiny, local-only macOS app with a Dock icon and menu-bar control.
It captures the visible window beneath your pointer and pastes the result into
the terminal you used most recently.

Press **Control-Shift-A**. HoverShot then:

1. captures the window beneath the pointer;
2. saves a private PNG in `~/Pictures/HoverShot/`;
3. places both the image and its shell-quoted path on the clipboard; and
4. activates the last-used terminal and sends Command-V directly to that process.

Image-aware terminal interfaces receive the image. Traditional terminal inputs
receive the quoted file path instead. HoverShot supports Terminal, Warp, iTerm2,
Ghostty, and WezTerm.

## Requirements

- macOS 13 or newer
- Intel or Apple Silicon Mac
- Xcode Command Line Tools for the source installer

## Install

### Quick install

Download [`script/bootstrap.sh`](script/bootstrap.sh), inspect it, then run:

```sh
bash ~/Downloads/bootstrap.sh
```

The installer checks for Apple's free Command Line Tools, downloads the public
source into a temporary folder, builds a universal Intel + Apple Silicon app,
installs it at `~/Applications/HoverShot.app`, and opens the setup guide. It does
not require an administrator password.

### Install from a clone

Developers can build directly from the repository:

```sh
git clone https://github.com/BroderickHigby/hover-shot-to-terminal.git
cd hover-shot-to-terminal
make install
```

### First launch

HoverShot opens a one-minute setup window that:

1. checks Accessibility and takes you to the correct permission;
2. checks Screen Recording and explains when to reopen the app; and
3. runs a real test capture into your last-used terminal.

The guide appears once and is always available from **Setup & Permissions…** in
the HoverShot menu.

On first use, macOS asks for:

- **Accessibility**, solely to deliver Command-V to the selected terminal;
- **Screen & System Audio Recording**, solely to capture the selected window.

Press the hotkey again after granting each permission. HoverShot asks for each
permission only once; use **Request Permissions…** in its menu if you need to
open the prompt again. If you add HoverShot manually under **Screen & System
Audio Recording**, choose the installed app at `~/Applications/HoverShot.app`,
not this source-code folder, then quit and reopen HoverShot. If screen capture is
still blocked, HoverShot shows a permission explanation instead of failing
silently. HoverShot has no network client, analytics, updater, or cloud service.
See [PRIVACY.md](PRIVACY.md).

## Usage

- Move the pointer over the window to capture.
- Press **Control-Shift-A**.
- Use the camera icon in the menu bar to capture manually, open the screenshot
  folder, or quit.
- Open the HoverShot menu to see the last completed capture stage. The captured
  image and its quoted path remain on the clipboard after automatic paste, so
  Command-V is always available as a fallback.

If capture or paste does not complete, see
[Troubleshooting](docs/TROUBLESHOOTING.md).

The terminal must have been activated at least once since HoverShot launched.
Pasting never sends Return, so HoverShot cannot execute a shell command by itself.

## Uninstall

```sh
make uninstall
```

The uninstaller moves the app to Trash instead of permanently deleting it.
Screenshots remain in `~/Pictures/HoverShot/` until you remove them.

## Development

```sh
make test       # unit tests
make build      # universal release app
make package    # universal zip + SHA-256 checksum
make verify     # debug build, install, launch, process check
```

Local builds are ad-hoc signed by default. Developers can preserve a stable TCC
identity by supplying their own certificate:

```sh
HOVERSHOT_SIGNING_IDENTITY="Apple Development: Your Name (TEAMID)" make install
```

To reuse that identity automatically for future builds in this checkout:

```sh
git config --local hovershot.signingIdentity \
  "Apple Development: Your Name (TEAMID)"
```

Distribution signing and notarization are documented in
[docs/RELEASING.md](docs/RELEASING.md).

## Security

HoverShot intentionally has no App Sandbox entitlement because screen capture
and cross-application input require explicit macOS privacy grants. It requests no
additional entitlements, stores screenshots with mode `0600`, and keeps the
screenshot directory at mode `0700` when creating it.

Please report security issues through GitHub private vulnerability reporting as
described in [SECURITY.md](SECURITY.md).

## License

MIT. See [LICENSE](LICENSE).
