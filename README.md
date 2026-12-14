# Sharaza — Native ShareX for macOS

**Sharaza** is an evidence-driven, native macOS reconstruction of [ShareX](https://github.com/ShareX/ShareX) built with **Rust + Tokio + SQLite** for the platform-independent core and **SwiftUI + AppKit** for the native macOS desktop experience — with zero Electron, Tauri, or web UI wrappers.

Reverse-engineered and verified against ShareX `v22.4.0` (`81507974a3a14cbcd4b7135654599d28f423189e`) using **[REA — Reverse Engineer Anything](https://github.com/morluto/rea)** (`rea-agents` v6.9.0).

---

## Highlights

- **Screen & Window Capture (`ScreenCaptureKit` + `CGWindowList`):** Full-screen (multi-monitor union), active monitor, specific display, active window, interactive window picker, delayed capture, last-region repeat, and precision multi-monitor region overlay with crosshair, dimensions HUD, and `15×15` pixel-grid magnifier loupe.
- **Scrolling Capture:** Vertical scanline overlap stitcher (`ScrollingCaptureManager.CombineImages` parity) in Rust paired with `ScreenCaptureKit` frame sampling and optional synthetic scroll injection.
- **Screen Recording & Animated GIFs (`SCStream` + `AVAssetWriter` + `ImageIO`):** Hardware-accelerated H.264/AAC `.mp4` (with system audio & macOS 15+ microphone support) and looping `.gif` recording with a floating Pause / Resume / Stop / Abort HUD bar.
- **Native Image Editor (`CoreGraphics` + `CoreImage` + SwiftUI):** Arrow, Rectangle, Ellipse, Line, Freehand Pen, Highlight, Text, Callout Speech Balloon, Auto-Increment Step Numbers (`1, 2, 3…`), Gaussian Blur, Pixelate, Spotlight, Smart Eraser, 2× Magnify Loupe, Crop, Undo/Redo, and ShareX Image Beautifier (gradient canvas, rounded corners, soft drop shadow).
- **ShareX Workflow Engine (`SharazaEngine` in Rust):** Configurable `AfterCaptureTasks` & `AfterUploadTasks` pipelines, external CLI `%input`/`%output` actions, full 28-token ShareX `NameParser` (`%y`, `%mo`, `%pn`, `%t`, `%i{4}`, `%ra{6}`, `%guid`, etc.), and `UploadInfoParser` link formatters.
- **Uploaders, `.sxcu` Custom Uploaders & macOS Keychain:** Imgur, vgy.me, catbox.moe, 0x0.st, temp.sh, Pastebin, GitHub Gist, Dropbox, Nextcloud/ownCloud WebDAV, Amazon S3 PUT, URL shorteners (`is.gd`, `v.gd`, `tinyurl.com`, `bit.ly`), and full `.sxcu` Custom Uploader import/export/execution (`$json:...$`, `$xml:...$`, `$regex:...$`, `$header:...$`, `$response$`), backed by `Security.framework` macOS Keychain (`app.sharaza.credentials`).
- **Productivity Utilities (`Vision` + AppKit + Rust):** Accurate offline OCR (`VNRecognizeTextRequest`), QR code generator & screen/file scanner (`VNDetectBarcodesRequest`), Screen Color Picker (`HEX`, `RGB`, `HSB`, `HSL`, `CMYK`, `Decimal`), Screen Ruler, Always-on-Top Pin to Screen, and 6-algorithm Hash Check (`CRC-32`, `MD5`, `SHA-1`, `SHA-256`, `SHA-384`, `SHA-512`).
- **Menu Bar & Global Shortcuts:** Resident SwiftUI `MenuBarExtra`, Carbon `RegisterEventHotKey` global shortcuts with interactive shortcut recording (no Accessibility prompt required), and 100% ShareX-compatible SQLite `History` database (`~/Library/Application Support/Sharaza/History.sqlite`).

---

## Documentation

- [`docs/KNOWLEDGE_BASE.md`](docs/KNOWLEDGE_BASE.md) — Pinned upstream revisions, REA Evidence ledger (`ev_...`), CIL/native-boundary findings, extracted functional specifications, and documented macOS platform constraints.
- [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) — Rust/SwiftUI/AppKit module topology, C ABI (`sharaza_ffi.h`) memory contract, Keychain security model, and TCC permission design.
- [`docs/FEATURE_PARITY_MATRIX.md`](docs/FEATURE_PARITY_MATRIX.md) — Requirement-by-requirement traceability matrix mapping ShareX subsystems to Sharaza Rust/Swift modules and verification evidence.

---

## Building, Testing & Packaging

### Prerequisites
- macOS 14.0+ (Apple Silicon or Intel) with Xcode / Swift 6 toolchain
- Rust (`rustc` & `cargo`)

### Build Installable `Sharaza.app` Bundle
```bash
make build  # Build dist/Sharaza.app (also: make or make app)
make run    # Build and launch Sharaza
make core   # Build just the release Rust library for Swift
make clean  # Remove the app bundle and Rust/Swift build artifacts
```
To install system-wide, drag `dist/Sharaza.app` to `/Applications`.

### Publish a release

Push a `v*` tag. GitHub Actions builds that commit, signs it with a Developer ID certificate, and attaches `Sharaza.app` to a release without waiting for Apple. Notarization continues in the background and replaces that download when Apple accepts the same build. The tag is the version (`v0.2.0` stamps the app as `0.2.0`). Nothing is versioned automatically.

The release job needs these repository secrets:

| Secret | Contents |
| --- | --- |
| `APPLE_CERTIFICATE_P12_BASE64` | Base64 of the Developer ID Application `.p12` |
| `APPLE_CERTIFICATE_PASSWORD` | Password for that `.p12` |
| `APPLE_API_KEY_ID` | App Store Connect API key id |
| `APPLE_API_ISSUER_ID` | App Store Connect API issuer id |
| `APPLE_API_KEY_P8_BASE64` | Base64 of the API key `.p8` |
| `SPARKLE_ED_PRIVATE_KEY` | Sparkle EdDSA private key that signs the in-app update feed |

Create the certificate at [Certificates](https://developer.apple.com/account/resources/certificates/add) and choose **Developer ID Application**. Create the API key in App Store Connect under Users and Access → Integrations → App Store Connect API (access level Developer or higher). Then, from the directory that contains the downloaded files:

```bash
gh secret set APPLE_CERTIFICATE_P12_BASE64 < <(base64 < certificate.p12 | tr -d '\n')
gh secret set APPLE_CERTIFICATE_PASSWORD --body 'the-p12-password'
gh secret set APPLE_API_KEY_ID --body 'KEYID'
gh secret set APPLE_API_ISSUER_ID --body 'ISSUER-UUID'
gh secret set APPLE_API_KEY_P8_BASE64 < <(base64 < AuthKey_KEYID.p8 | tr -d '\n')
```

To make the `.p12` without Xcode, generate a key and certificate signing request, upload the request while creating the Developer ID Application certificate, then export:

```bash
openssl req -new -newkey rsa:2048 -nodes \
  -keyout developer_id.key \
  -out developer_id.csr \
  -subj "/emailAddress=you@example.com/CN=Your Name/C=US"
# Upload developer_id.csr in the certificate form and download the .cer
openssl x509 -in developerID_application.cer -inform DER -out developer_id.pem
openssl pkcs12 -export -inkey developer_id.key -in developer_id.pem \
  -name "Developer ID Application: Your Name (TEAMID)" -out certificate.p12
```

```bash
git tag v0.2.0
git push origin v0.2.0
```

The release asset is an Apple Silicon zip. Until notarization finishes, Gatekeeper blocks a normal double-click; right-click `Sharaza.app` and choose Open. After Apple accepts it, the asset is replaced with the notarized app. Intel Macs are not supported by this binary.

### Run Automated Verification Suites
```bash
make test   # Build the Rust library, then run the Rust and Swift test suites
```

---

## License

Licensed under the **GNU General Public License v3.0** (`GPL-3.0-or-later`), matching upstream ShareX. See [`LICENSE`](LICENSE) for full terms.
