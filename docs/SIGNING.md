# Signing and notarizing Apple apps

This is the account-level setup for distributing Mac apps from GitHub. One Developer ID certificate and one notarization key sign every Mac app on the account. Each app keeps its own bundle id.

Nothing here publishes an app to the App Store.

## What each piece is

| Piece | What it is | Keep it |
| --- | --- | --- |
| `developer_id.key` | Private key created on your Mac. Apple never has a copy. | Yes. Losing it means the certificate cannot sign anything. |
| `developer_id.csr` | One-time certificate signing request. It carries the public key to Apple. | No, after the certificate is issued. |
| `developerID_application.cer` | The public certificate Apple sent back. | Useful, but it can be downloaded again from the developer account. |
| `certificate.p12` | Certificate and private key together, protected by a password. This is the file GitHub Actions imports. | Yes, with the password. |
| `AuthKey_<KEYID>.p8` | App Store Connect API key used only to submit builds for notarization. | Yes. Apple lets you download it once. |

Apple uses the request once. The certificate is what signs every Mac app. When it expires, make a new request from the same private key and get a new certificate. Revoking the certificate makes every app already signed with it fail Gatekeeper.

Keep these files in a private directory outside any repo, for example `~/apple-signing/`. Do not commit `.p12`, `.p8`, `.key`, `.cer`, or `.pem` files.

## 1. Create the `.csr` file

A `.csr` is a certificate signing request. You make it on your Mac. It contains the public half of a new key pair. Apple uses that file to issue the certificate. The matching private key stays in `developer_id.key` and is never uploaded.

The `-out` flag is what writes the `.csr`. Replace the email, name, and country code.

```bash
mkdir -p ~/apple-signing
chmod 700 ~/apple-signing
cd ~/apple-signing

openssl req -new -newkey rsa:2048 -nodes \
  -keyout developer_id.key \
  -out developer_id.csr \
  -subj "/emailAddress=you@example.com/CN=Your Name/C=US"
chmod 600 developer_id.key developer_id.csr
```

That command creates two files:

- `developer_id.key`, the private key. Leave it there.
- `developer_id.csr`, the request you upload in the next step.

There is no download for the `.csr`. Apple’s certificate page only has **Choose File**, and this is the file you choose.

## 2. Ask Apple for a Developer ID Application certificate

1. Open [Certificates, Identifiers & Profiles](https://developer.apple.com/account/resources/certificates/add) with the Apple ID that joined the Apple Developer Program.
2. Create a certificate and choose **Developer ID Application**. This is the certificate for Mac apps downloaded from a website or GitHub. It is separate from a Mac App Store certificate and from an iOS certificate.
3. On the upload step, choose `~/apple-signing/developer_id.csr`. Do not upload `developer_id.key`.
4. Download `developerID_application.cer` and move it next to the key:

```bash
mv ~/Downloads/developerID_application.cer ~/apple-signing/
```

One Developer ID Application certificate covers every Mac app on the account. The next app gets its own bundle id and is signed with this same certificate.

## 3. Pair the certificate with the private key

Apple’s `.cer` cannot sign by itself. Combine it with `developer_id.key`. The `-name` value must be the certificate’s full common name, which looks like `Developer ID Application: Your Name (TEAMID)`. Read it from the certificate. Without that name, macOS imports the file but `codesign` does not see a usable identity.

```bash
cd ~/apple-signing
openssl x509 -in developerID_application.cer -inform DER -noout -subject
openssl x509 -in developerID_application.cer -inform DER -out developer_id.pem
openssl rand -hex 24 | tr -d '\n' > p12-password.txt
chmod 600 developer_id.pem p12-password.txt

openssl pkcs12 -export \
  -inkey developer_id.key \
  -in developer_id.pem \
  -name "Developer ID Application: Your Name (TEAMID)" \
  -out certificate.p12 \
  -passout file:p12-password.txt
chmod 600 certificate.p12
```

Confirm the pair:

```bash
openssl x509 -in developerID_application.cer -inform DER -noout -pubkey > /tmp/cert.pub
openssl rsa -in developer_id.key -pubout -out /tmp/key.pub
diff /tmp/cert.pub /tmp/key.pub && echo MATCH
rm -f /tmp/cert.pub /tmp/key.pub
```

Install it in the login keychain. Also install Apple’s Developer ID intermediate, or the identity stays invalid:

```bash
curl -fsSL -o DeveloperIDG2CA.cer https://www.apple.com/certificateauthority/DeveloperIDG2CA.cer
security import DeveloperIDG2CA.cer -k ~/Library/Keychains/login.keychain-db
security import certificate.p12 \
  -k ~/Library/Keychains/login.keychain-db \
  -T /usr/bin/codesign -T /usr/bin/security
security find-identity -v -p codesigning
```

The list should contain `Developer ID Application: Your Name (TEAMID)`. Sign release builds with that identity, the hardened runtime, a secure timestamp, and the app’s entitlements file:

```bash
codesign --force --options runtime --timestamp \
  --entitlements App.entitlements \
  --sign "Developer ID Application: Your Name (TEAMID)" \
  path/to/App.app
```

With no Developer ID identity, an ad-hoc signature (`codesign --sign -`) is only useful on your own Mac. Gatekeeper will not accept it from a download.

## 4. Copy the identity to another Mac

Copy `certificate.p12` and `p12-password.txt` with AirDrop or a USB drive. On the other Mac:

```bash
security import ~/Downloads/certificate.p12 \
  -k ~/Library/Keychains/login.keychain-db \
  -T /usr/bin/codesign -T /usr/bin/security
security find-identity -v -p codesigning
```

If the list is empty, import `DeveloperIDG2CA.cer` as above and check again. Delete both files from Downloads after the import. GitHub releases do not need the certificate on every Mac. A machine only needs it to sign local builds.

## 5. Keep a backup

Bitwarden file attachments require a paid plan. A secure note is enough:

1. Add a **Note** named `Developer ID Application`. Bitwarden’s free plan cannot attach the `.p12` or `.p8` files, so paste their text instead.
2. Paste the contents of `p12-password.txt`, `developer_id.key`, `developer_id.pem`, and `AuthKey_<KEYID>.p8`.

```bash
cd ~/apple-signing
cat p12-password.txt | pbcopy
cat developer_id.key | pbcopy
cat developer_id.pem | pbcopy
cat AuthKey_*.p8 | pbcopy
```

From the key and the certificate PEM, the `.p12` can be recreated with the `openssl pkcs12 -export` command above. The `.p8` is already text. Pasting it back into a file named `AuthKey_<KEYID>.p8` restores the notarization key.

## 6. Download the `.p8` file

A Developer ID signature names the publisher. macOS still blocks a downloaded app on first launch until Apple has notarized that exact build. Notarization does not list the app on the App Store and does not send it through App Store review.

The `.p8` is the private key for that notarization API. Apple shows a **Download** link on the new key’s row, and that link works once. The file is text, beginning with `-----BEGIN PRIVATE KEY-----`.

1. Sign in to [App Store Connect](https://appstoreconnect.apple.com) with the same Apple ID.
2. Open **Users and Access → Integrations → App Store Connect API**, or go directly to [the keys page](https://appstoreconnect.apple.com/access/integrations/api).
3. Generate a team key named **GitHub Actions** with access **Developer**. One key notarizes every app.
4. Copy the **Issuer ID** shown above the table.
5. On the new row, click **Download**. The browser saves `AuthKey_<KEYID>.p8`. The ten characters after `AuthKey_` are the key id.
6. Move it next to the certificate files and restrict it:

```bash
mv ~/Downloads/AuthKey_*.p8 ~/apple-signing/
chmod 600 ~/apple-signing/AuthKey_*.p8
```

If the download is missed, the row stays in the table but the `.p8` cannot be downloaded again. Revoke that key and generate a new one. Put the issuer id, the key id, and the full `.p8` text in the Bitwarden note from the previous section.

## 7. Store the GitHub Actions secrets

Run this from `~/apple-signing` for each repository that publishes a Mac app. `OWNER/REPO` is that repository.

```bash
base64 < certificate.p12 | tr -d '\n' | gh secret set APPLE_CERTIFICATE_P12_BASE64 --repo OWNER/REPO
gh secret set APPLE_CERTIFICATE_PASSWORD --repo OWNER/REPO < p12-password.txt
gh secret set APPLE_API_KEY_ID --repo OWNER/REPO --body 'KEYID'
gh secret set APPLE_API_ISSUER_ID --repo OWNER/REPO --body 'ISSUER-UUID'
base64 < AuthKey_KEYID.p8 | tr -d '\n' | gh secret set APPLE_API_KEY_P8_BASE64 --repo OWNER/REPO
```

The same five secret names can be set on every repository. The release workflow imports the `.p12` into a temporary keychain, signs the app, notarizes a zip of it, staples the ticket back into the app, and publishes that stapled zip. Delete the temporary keychain at the end of the job.

Pushing a version tag is what starts the workflow:

```bash
git tag v1.2.3
git push origin v1.2.3
```

The first submission from a new developer account can stay **In Progress** for longer than a 30 minute job limit. Check it from the Mac that holds the API key:

```bash
xcrun notarytool info SUBMISSION_ID \
  --key ~/apple-signing/AuthKey_KEYID.p8 \
  --key-id KEYID \
  --issuer ISSUER-UUID
```

`Accepted` means the build passed. Rerun the GitHub job so a new build can be stapled and published. `Invalid` means Apple rejected the upload. Fetch the reason with `xcrun notarytool log SUBMISSION_ID` using the same flags.

## Other distribution paths

### Mac App Store

Use an **Apple Distribution** certificate and a Mac App Store provisioning profile for that app’s bundle id. The app must be sandboxed, the bundle id must be registered under Identifiers, and the build is uploaded to App Store Connect for review. A Mac App Store build is not the GitHub zip.

### iOS or iPadOS on the App Store

1. Register an explicit bundle id under [Identifiers](https://developer.apple.com/account/resources/identifiers/list).
2. Create an **Apple Distribution** certificate. Upload a new CSR. The Developer ID key can stay where it is. This is a different certificate.
3. Let Xcode manage signing, or create an App Store provisioning profile for that bundle id and distribution certificate.
4. Create the app record in App Store Connect and upload an archive. Distribution is TestFlight, then App Store review.

A GitHub Actions job can import that `.p12`, install the profile, archive with `xcodebuild`, and upload with the same App Store Connect API key. There is no notarization step and no `codesign` of a loose `.app`.

### iOS TestFlight, internal installs, and registered devices

TestFlight uses the same Apple Distribution certificate and App Store profile as the public iOS app. Testers install through TestFlight. No device UUIDs are required.

Direct installs onto phones you plug in use an **Apple Development** certificate and a development provisioning profile that lists those device UUIDs. Ad hoc distribution uses an **Apple Distribution** certificate and an ad hoc profile, also limited to registered devices. Neither replaces TestFlight, and neither is a Developer ID certificate.

### Android

Apple certificates do not sign Android apps. Create a Java or PKCS12 upload keystore, back it up the same way as `certificate.p12`, and give Play App Signing the upload key. Play Console then holds the app signing key that users’ phones verify. A lost upload key is recovered through Play Console, which is a different recovery path from the Apple private key above.
