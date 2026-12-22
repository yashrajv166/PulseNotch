#!/usr/bin/env bash
set -euo pipefail

APP_NAME="PulseNotch"
APP_BUNDLE="${APP_NAME}.app"
DMG_NAME="${APP_NAME}.dmg"
STAGING_DIR="$(mktemp -d)"

cleanup() {
    rm -rf "${STAGING_DIR}"
}
trap cleanup EXIT

if ! command -v hdiutil >/dev/null 2>&1; then
    echo "Error: hdiutil is required to build a .dmg (run this script on macOS)." >&2
    exit 1
fi

echo "==> Building ${APP_BUNDLE}..."
./scripts/bundle.sh

echo "==> Staging DMG contents..."
cp -R "${APP_BUNDLE}" "${STAGING_DIR}/${APP_BUNDLE}"
ln -s /Applications "${STAGING_DIR}/Applications"

echo "==> Creating ${DMG_NAME}..."
rm -f "${DMG_NAME}"
hdiutil create \
    -volname "${APP_NAME}" \
    -srcfolder "${STAGING_DIR}" \
    -ov \
    -format UDZO \
    "${DMG_NAME}"

echo "==> Created ${DMG_NAME} ($(du -h "${DMG_NAME}" | cut -f1))"
echo "    Double-click ${DMG_NAME} and drag ${APP_BUNDLE} into Applications!"
