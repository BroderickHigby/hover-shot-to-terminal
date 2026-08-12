# Privacy

HoverShot runs entirely on your Mac.

- It makes no network requests.
- It contains no analytics, telemetry, advertising, or update framework.
- It captures only the visible window beneath the pointer when you invoke it.
- It writes screenshots to `~/Pictures/HoverShot/` with owner-only permissions.
- It puts the screenshot and its quoted local path on the macOS clipboard only
  for the paste operation, then clears them if you have not copied something new.
- It never presses Return or executes terminal input.

macOS requires Screen Recording permission for capture and Accessibility
permission for targeted paste events. Those permissions can be revoked at any
time in System Settings > Privacy & Security.
