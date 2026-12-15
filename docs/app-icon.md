# App icon

Meaning, colours and usage rules: `docs/brand.md`.

**Source of truth:** `Resources/AppIcon/AppIcon.icon`, a hand-written Icon Composer document
(`icon.json` plus the `needle`, `used` and `remaining` SVG layers). Edit only these.

**Committed outputs:** `Assets.car` and `AppIcon.icns`, with `manifest.sha256` and
`actool-version.txt`. `package-app.sh` only copies the two outputs into `Contents/Resources`. CI
runs Xcode 16.2, which cannot compile the `.icon` format, so the compile happens on a developer Mac.
The car is not byte-stable between compiles, so drift is caught by the manifest hash.

**Regenerate** (Xcode 26 or later): run `scripts/generate-app-icon.sh`, then commit the sources and
all four outputs together. `app-icon-tests.sh` (in `make test`) recompiles on Xcode 26 or later and,
when actool matches `actool-version.txt`, requires a byte-identical icns.

**Known limits**
- Both Info.plist keys and the car are needed. An icns alone gives a grey legacy plate at small
  sizes on macOS 27.
- The used segment stays faint at a true 16 px (list views on 1x displays). The approved colours
  were kept; actool does not accept hinted small variants.
- macOS 14 and 15 draw the car's pre-rendered bitmaps; macOS 26 and later render the vectors. The
  widget extension has no icon keys and should show the app's icon.
- `smoke-app.sh` runs `scripts/verify-app-icon.sh` and needs `Resources/AppIcon/{Assets.car,AppIcon.icns}`
  beside it (see the scratch-root layout in `docs/RELEASING.md`). `verify-bundle.sh` compares against
  the current checkout, so verify a release with the tools from that release's commit.
- The rendered-colour check in `smoke-app.sh` reads the icon as the system draws it. A Mac set to the
  Dark, Tinted or Clear icon style can fail it; switch the Icon & widget style to Default and rerun.
