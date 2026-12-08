#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

# Validate manifest.json and extract version
VERSION="$(python3 - <<'PY'
import json, pathlib, sys

manifest_path = pathlib.Path("manifest.json")
with manifest_path.open("r", encoding="utf-8") as f:
    manifest = json.load(f)

required_keys = ["manifest_version", "name", "version", "description"]
missing = [k for k in required_keys if k not in manifest]
if missing:
    sys.exit(f"manifest.json missing required keys: {', '.join(missing)}")

# Verify all files referenced by manifest.json exist
referenced_files = []
for icon in manifest.get("icons", {}).values():
    referenced_files.append(icon)

action = manifest.get("action", {})
if "default_popup" in action:
    referenced_files.append(action["default_popup"])
default_icon = action.get("default_icon")
if isinstance(default_icon, dict):
    referenced_files.extend(default_icon.values())
elif isinstance(default_icon, str):
    referenced_files.append(default_icon)

for cs in manifest.get("content_scripts", []):
    referenced_files.extend(cs.get("js", []))
    referenced_files.extend(cs.get("css", []))

missing_files = [p for p in sorted(set(referenced_files)) if not pathlib.Path(p).is_file()]
if missing_files:
    sys.exit(f"Referenced files missing: {', '.join(missing_files)}")

print(manifest["version"])
PY
)"

# Run Node syntax checks when node is available
if command -v node >/dev/null 2>&1; then
  node --check content/content.js
  node --check popup/popup.js
fi

DIST_DIR="$ROOT_DIR/dist"
ARCHIVE_NAME="1337x-navigation-assistant-v${VERSION}.zip"
ARCHIVE_PATH="${DIST_DIR}/${ARCHIVE_NAME}"
CHECKSUM_PATH="${ARCHIVE_PATH}.sha256"

mkdir -p "$DIST_DIR"
rm -f "$ARCHIVE_PATH" "$CHECKSUM_PATH"

zip -r -X "$ARCHIVE_PATH" \
  manifest.json \
  content \
  popup \
  icons \
  -x "*.DS_Store" "*/.*"

unzip -t "$ARCHIVE_PATH" >/dev/null
(cd "$DIST_DIR" && shasum -a 256 "$ARCHIVE_NAME" > "$(basename "$CHECKSUM_PATH")")

echo "Packaged: $ARCHIVE_PATH"
echo "Checksum: $CHECKSUM_PATH"
cat "$CHECKSUM_PATH"
