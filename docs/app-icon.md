# App icon

**Source of truth:** `Resources/AppIcon/AppIcon.icon`, a hand-written Icon Composer document
(`icon.json` plus the `needle`, `used` and `remaining` SVG layers). Edit only these.

**Committed outputs:** `Assets.car` and `AppIcon.icns`, with `manifest.sha256` (hashes of sources
and outputs) and `actool-version.txt`. `package-app.sh` only copies the two outputs into
`Contents/Resources`. CI runs Xcode 16.2, which cannot compile the `.icon` format, so the compile
happens on a developer Mac and the result is committed. The car is not byte-stable between
compiles, so drift is caught by the manifest hash, not by recompiling.

**Regenerate** (Xcode 26 or later): run `scripts/generate-app-icon.sh`, then commit the sources and
all four outputs together. `make test` runs `scripts/tests/app-icon-tests.sh`; on Xcode 26 or later
it also recompiles and requires the icns to be byte-identical to the committed one.

**Known limits**
- Both Info.plist keys and the car are needed. An icns alone gives a grey legacy plate at small
  sizes on macOS 27.
- The used segment stays faint at a true 16 px (list views on 1x displays). The approved colours
  were kept; actool does not accept hinted small variants.
- macOS 14 and 15 draw the car's pre-rendered bitmaps; macOS 26 and later render the vectors.
- The widget extension has no icon keys and should show the containing app's icon.
