#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
QMLLINT_BIN="/usr/lib/qt6/bin/qmllint"
if [[ ! -x "$QMLLINT_BIN" ]]; then
    QMLLINT_BIN="$(command -v qmllint6 || command -v qmllint)"
fi

echo "==> [1/4] Running Qt6 qmllint..."
"$QMLLINT_BIN" -I /usr/lib/qt6/qml \
    "$ROOT_DIR"/contents/config/config.qml \
    "$ROOT_DIR"/contents/ui/*.qml \
    "$ROOT_DIR"/contents/ui/config/*.qml \
    "$ROOT_DIR"/tests/tst_plasmoid.qml

echo "==> [2/4] Testing udev-watch.py parser & battery-tick filter..."
PYTHONDONTWRITEBYTECODE=1 python3 - "$ROOT_DIR/contents/code/udev-watch.py" <<'PY'
import importlib.util
import sys

spec = importlib.util.spec_from_file_location("udev_watch", sys.argv[1])
mod = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mod)

# Header lines printed by udevadm monitor on startup MUST be ignored
assert mod.parse_udev_line("monitor will print the received events for:") is None
assert mod.parse_udev_line("UDEV - the event which udev sends out after rule processing") is None

evt_typec = mod.parse_udev_line("UDEV  [101.250000] add      /devices/platform/USBC000:00/typec/port0/port0-partner (typec)")
assert evt_typec == {
    "action": "add",
    "devpath": "/devices/platform/USBC000:00/typec/port0/port0-partner",
    "subsystem": "typec",
}, evt_typec
assert not mod.is_noisy_battery_tick(evt_typec)

evt_psy = mod.parse_udev_line("UDEV  [101.350000] change   /devices/platform/USBC000:00/power_supply/ucsi-source-psy-USBC000:001 (power_supply)")
assert not mod.is_noisy_battery_tick(evt_psy)

evt_bat = mod.parse_udev_line("UDEV  [120.000000] change   /devices/LNXSYSTM:00/PNP0C0A:00/power_supply/BAT0 (power_supply)")
assert mod.is_noisy_battery_tick(evt_bat)
print("udev-watch.py unit checks passed.")
PY

echo "==> [3/4] Running headless QML integration tests..."
CACHE_DIR="$(mktemp -d)"
CONFIG_DIR="$(mktemp -d)"
ARCHIVE_PATH="$(mktemp --suffix=.plasmoid)"
WATCH_MARKER="$(mktemp -u)"
trap 'rm -rf "$CACHE_DIR" "$CONFIG_DIR" "$ARCHIVE_PATH" "$WATCH_MARKER"' EXIT

QT_QPA_PLATFORM=offscreen \
QT_QUICK_BACKEND=software \
XDG_CACHE_HOME="$CACHE_DIR" \
XDG_CONFIG_HOME="$CONFIG_DIR" \
WC_TEST_WATCH_MARKER="$WATCH_MARKER" \
qml6 -a widget "$ROOT_DIR/tests/tst_plasmoid.qml"

echo "==> [4/4] Verifying .plasmoid packaging..."
"$ROOT_DIR/scripts/package.sh" "$ARCHIVE_PATH"

echo "All checks passed."
