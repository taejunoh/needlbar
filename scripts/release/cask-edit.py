# Updates the version and sha256 lines of a Homebrew Cask, and nothing else.
#
# Usage: python3 -I cask-edit.py CASK_PATH NEW_VERSION ZIP_SHA [OLD_VERSION OLD_SHA]
#   NEW_VERSION  X.Y.Z
#   ZIP_SHA      64 hex characters, the measured SHA-256 of the public ZIP
#   OLD_VERSION  optional guard, given together with OLD_SHA: refuse unless the Cask currently has
#   OLD_SHA      this version AND this sha256 (the pair being replaced)
# The Cask must have exactly one `  version "..."` line and one `  sha256 "..."` line.
import pathlib
import re
import sys

USAGE = "usage: cask-edit.py CASK_PATH NEW_VERSION ZIP_SHA [OLD_VERSION OLD_SHA]"


def die(message):
    print(USAGE, file=sys.stderr)
    sys.exit(f"cask: {message}")


if len(sys.argv) not in (4, 6):
    die("expected 3 arguments, or 5 with the OLD_VERSION and OLD_SHA guard")
path = pathlib.Path(sys.argv[1])
version = sys.argv[2]
sha = sys.argv[3]
old_version = sys.argv[4] if len(sys.argv) == 6 else None
old_sha = sys.argv[5] if len(sys.argv) == 6 else None
if not path.is_file():
    die(f"Cask file not found: {path}")
if not re.fullmatch(r"\d+\.\d+\.\d+", version):
    die(f"NEW_VERSION {version!r} is not a version like 1.2.3")
if not re.fullmatch(r"[0-9a-f]{64}", sha):
    die("ZIP_SHA is not 64 lowercase hex characters")
if old_version is not None and not re.fullmatch(r"\d+\.\d+\.\d+", old_version):
    die(f"OLD_VERSION {old_version!r} is not a version like 1.2.2")
if old_sha is not None and not re.fullmatch(r"[0-9a-f]{64}", old_sha):
    die("OLD_SHA is not 64 lowercase hex characters")

text = path.read_text()
version_re = re.compile(r'^  version "([^"]*)"\n', re.M)
sha_re = re.compile(r'^  sha256 "([0-9a-f]{64})"\n', re.M)
versions = version_re.findall(text)
shas = sha_re.findall(text)
if len(versions) != 1:
    sys.exit(f"cask: expected exactly one '  version \"...\"' line, found {len(versions)}")
if len(shas) != 1:
    sys.exit(f"cask: expected exactly one '  sha256 \"<64 hex>\"' line, found {len(shas)}")
if old_version is not None and versions[0] != old_version:
    sys.exit(f"cask: the Cask is on version {versions[0]}, not {old_version}")
if old_sha is not None and shas[0] != old_sha:
    sys.exit(f"cask: the Cask has sha256 {shas[0]}, not {old_sha}")
if versions[0] == version and shas[0] == sha:
    sys.exit(f"cask: the Cask already has version {version} and this sha256")
text = version_re.sub(lambda _m: f'  version "{version}"\n', text, count=1)
text = sha_re.sub(lambda _m: f'  sha256 "{sha}"\n', text, count=1)
path.write_text(text)
print(f"cask: version {versions[0]} -> {version} and sha256 updated")
