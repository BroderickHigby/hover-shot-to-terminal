# Troubleshooting HoverShot

## Check the last result

Click the HoverShot camera in the menu bar. The **Last result** line identifies
the last completed stage: hotkey receipt, permission check, capture, terminal
activation, clipboard preparation, or paste delivery.

## The hotkey does nothing

Open the HoverShot menu and choose **Capture Window Under Pointer**. If the menu
command works, another app has claimed **Control-Shift-A**. Quit and reopen
HoverShot to see its hotkey-registration warning again.

## Capture is blocked

Use **Request Permissions…** and enable the installed app at
`~/Applications/HoverShot.app` under both Accessibility and Screen & System
Audio Recording. Quit and reopen HoverShot after changing Screen Recording.

## The screenshot is saved but not pasted

HoverShot requests activation through both the normal application API and the
Accessibility API, marks the remembered terminal window as main and focused,
waits up to five seconds for it to come forward, then allows its input field to
settle before sending Command-V. The screenshot and its shell-quoted path remain
on the clipboard, so you can press Command-V manually if another app steals
focus.

Supported terminals are Apple Terminal, Warp, iTerm2, Ghostty, and WezTerm.

## Read diagnostic logs

HoverShot records privacy-safe stage names, errors, and process identifiers in
Apple unified logging. It never logs screenshot contents or terminal text.

```sh
log show --last 10m --style compact \
  --predicate 'subsystem == "com.github.BroderickHigby.HoverShot"'
```
