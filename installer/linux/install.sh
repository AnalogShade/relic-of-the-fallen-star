#!/usr/bin/env bash
set -euo pipefail

APP_NAME="Relic of the Fallen Star"
APP_ID="relic-of-the-fallen-star"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

INSTALL_DIR="${HOME}/.local/opt/RelicOfTheFallenStar"
BIN_DIR="${HOME}/.local/bin"
APPS_DIR="${HOME}/.local/share/applications"
ICON_DIR="${HOME}/.local/share/icons/hicolor/512x512/apps"

echo "Installation de ${APP_NAME} dans ${INSTALL_DIR}..."
mkdir -p "${INSTALL_DIR}" "${BIN_DIR}" "${APPS_DIR}" "${ICON_DIR}"

cp -f "${SCRIPT_DIR}/RelicOfTheFallenStar.x86_64" "${INSTALL_DIR}/"
cp -f "${SCRIPT_DIR}/RelicOfTheFallenStar.pck" "${INSTALL_DIR}/"
[ -f "${SCRIPT_DIR}/LICENSE" ] && cp -f "${SCRIPT_DIR}/LICENSE" "${INSTALL_DIR}/"
[ -f "${SCRIPT_DIR}/README.md" ] && cp -f "${SCRIPT_DIR}/README.md" "${INSTALL_DIR}/"
[ -f "${SCRIPT_DIR}/uninstall.sh" ] && cp -f "${SCRIPT_DIR}/uninstall.sh" "${INSTALL_DIR}/"
chmod +x "${INSTALL_DIR}/RelicOfTheFallenStar.x86_64"
[ -f "${INSTALL_DIR}/uninstall.sh" ] && chmod +x "${INSTALL_DIR}/uninstall.sh"

if [ -f "${SCRIPT_DIR}/icon.png" ]; then
    cp -f "${SCRIPT_DIR}/icon.png" "${ICON_DIR}/${APP_ID}.png"
fi

cat > "${BIN_DIR}/${APP_ID}" <<EOF
#!/usr/bin/env bash
cd "${INSTALL_DIR}"
exec "${INSTALL_DIR}/RelicOfTheFallenStar.x86_64" "\$@"
EOF
chmod +x "${BIN_DIR}/${APP_ID}"

cat > "${APPS_DIR}/${APP_ID}.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=${APP_NAME}
GenericName=3D Fantasy Adventure Game
Comment=Jeu d'aventure fantastique 3D — Explore la Forêt des lueurs avec Nael
Exec=${INSTALL_DIR}/RelicOfTheFallenStar.x86_64
Path=${INSTALL_DIR}
Icon=${APP_ID}
Terminal=false
Categories=Game;AdventureGame;ActionGame;
StartupNotify=true
EOF
chmod +x "${APPS_DIR}/${APP_ID}.desktop"

if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database "${APPS_DIR}" >/dev/null 2>&1 || true
fi

if [ -d "${HOME}/Desktop" ]; then
    cp -f "${APPS_DIR}/${APP_ID}.desktop" "${HOME}/Desktop/${APP_ID}.desktop"
    chmod +x "${HOME}/Desktop/${APP_ID}.desktop"
elif [ -d "${HOME}/Bureau" ]; then
    cp -f "${APPS_DIR}/${APP_ID}.desktop" "${HOME}/Bureau/${APP_ID}.desktop"
    chmod +x "${HOME}/Bureau/${APP_ID}.desktop"
fi

echo ""
echo "${APP_NAME} a été installé avec succès !"
echo "Tu peux le lancer depuis le menu d'applications ou avec : ${BIN_DIR}/${APP_ID}"
echo "Pour désinstaller : ${INSTALL_DIR}/uninstall.sh"
