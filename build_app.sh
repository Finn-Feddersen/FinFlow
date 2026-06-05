#!/usr/bin/env bash
# Build FinFlow and assemble a proper macOS .app bundle.
#
# A bare SwiftPM executable is not a real app: with no bundle/Info.plist the
# window server won't let it become the active app (no focus, no Cmd+Tab, no
# keyboard). Wrapping it in FinFlow.app and launching via `open` fixes that.
#
# Usage:  ./build_app.sh [debug|release]   (default: debug)
set -euo pipefail
cd "$(dirname "$0")"

CONFIG="${1:-debug}"
APP="FinFlow.app"
BIN=".build/${CONFIG}/FinFlow"

echo "› swift build -c ${CONFIG}"
swift build -c "${CONFIG}"

echo "› assembling ${APP}"
rm -rf "${APP}"
mkdir -p "${APP}/Contents/MacOS" "${APP}/Contents/Resources"
cp "${BIN}" "${APP}/Contents/MacOS/FinFlow"
cp Info.plist "${APP}/Contents/Info.plist"
printf 'APPL????' > "${APP}/Contents/PkgInfo"

# Ad-hoc codesign so macOS is happy launching it locally.
codesign --force --sign - "${APP}" >/dev/null 2>&1 || true

echo "✓ Built ${APP}"
echo "  Launch with:  open ${APP}"
