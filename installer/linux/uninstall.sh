#!/usr/bin/env bash
set -euo pipefail

APP_NAME="Relic of the Fallen Star"
APP_ID="relic-of-the-fallen-star"

rm -rf "${HOME}/.local/opt/RelicOfTheFallenStar"
rm -f "${HOME}/.local/bin/${APP_ID}"
rm -f "${HOME}/.local/share/applications/${APP_ID}.desktop"
rm -f "${HOME}/.local/share/icons/hicolor/512x512/apps/${APP_ID}.png"
rm -f "${HOME}/Desktop/${APP_ID}.desktop" "${HOME}/Bureau/${APP_ID}.desktop"

if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database "${HOME}/.local/share/applications" >/dev/null 2>&1 || true
fi

echo "${APP_NAME} a été désinstallé."
echo "Note : tes sauvegardes ont été conservées dans ~/.local/share/RelicOfTheFallenStar"
