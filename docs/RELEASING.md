# Releasing HoverShot

Public binaries should be signed with a **Developer ID Application** certificate,
built with the hardened runtime, notarized by Apple, and stapled. Apple
Development signatures are suitable for local development but not distribution.

## Prerequisites

Store notarization credentials once:

```sh
xcrun notarytool store-credentials HoverShot-notary \
  --apple-id "you@example.com" \
  --team-id "TEAMID" \
  --password "app-specific-password"
```

## Build, sign, notarize, and package

```sh
export HOVERSHOT_VERSION="0.1.0"
export HOVERSHOT_BUILD_NUMBER="1"
export HOVERSHOT_SIGNING_IDENTITY="Developer ID Application: Your Name (TEAMID)"
export HOVERSHOT_NOTARY_PROFILE="HoverShot-notary"
export HOVERSHOT_TEAM_ID="TEAMID"
./script/package.sh --notarize
```

The script creates a universal ZIP and SHA-256 checksum in `dist/`. Verify before
uploading:

```sh
codesign --verify --deep --strict --verbose=2 dist/HoverShot.app
spctl --assess --type execute --verbose=2 dist/HoverShot.app
xcrun stapler validate dist/HoverShot.app
shasum -a 256 -c dist/HoverShot-0.1.0-universal.zip.sha256
```

Do not describe a release as notarized unless all four checks pass on the exact
artifact being uploaded.
