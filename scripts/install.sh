#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ARCHIVE="$(mktemp --suffix=.plasmoid)"
trap 'rm -f "$ARCHIVE"' EXIT

"${ROOT_DIR}/scripts/package.sh" "$ARCHIVE" >/dev/null

PLUGIN_ID="org.whatcable.plasmoid"
if kpackagetool6 --type Plasma/Applet --show "$PLUGIN_ID" >/dev/null 2>&1; then
    kpackagetool6 --type Plasma/Applet --upgrade "$ARCHIVE"
else
    kpackagetool6 --type Plasma/Applet --install "$ARCHIVE"
fi

echo "Installed ${PLUGIN_ID} successfully."
echo "Preview standalone with: plasmawindowed ${PLUGIN_ID}"
