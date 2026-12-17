# Native macOS 14 acceptance (maintainer-only)

The public v0.3.18 ZIP is the production artifact for Gallery and entitlement
acceptance checks. The
separately signed fixture-driven artifact is acceptance-only and is not a
release or notarization substitute. It uses no provider account, credential,
network, Rust/C ABI, Keychain, or export data: sanitized fixtures are supplied
externally to the acceptance host. The trusted host signs the artifact before a
read-only guest transfer; credentials and keychains are never created on the
guest.

The bounded harness is run only on a disposable macOS 14 arm64 guest, with
public and acceptance artifacts kept separate:

```bash
make native-acceptance-harness-test
./scripts/native-acceptance-run.sh \
  --public-zip /path/to/public-artifacts/Needlbar-macos-arm64.zip \
  --acceptance-app /path/to/native-acceptance-app/Needlbar.app \
  --fixtures-root /path/to/native-acceptance-input \
  --evidence-root /path/to/native-acceptance-evidence \
  --case widget-baseline-update
```

Native acceptance remains an external maintainer gate and is not claimed by
the automated local or CI test matrix.
