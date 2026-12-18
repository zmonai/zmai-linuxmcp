#!/bin/sh
# Download and install the latest linuxmcp .deb from GitHub releases.
# Usage: curl -fsSL https://raw.githubusercontent.com/zmonai/zmai-linuxmcp/master/install.sh | sh
# Optional: LINUXMCP_VERSION=0.1.0 to pin a version (default: latest).
set -eu

REPO="zmonai/zmai-linuxmcp"

die() { echo "error: $*" >&2; exit 1; }

[ "$(uname -s)" = "Linux" ] || die "Linux only"
command -v dpkg >/dev/null 2>&1 || die "dpkg not found; this installer supports Debian/Ubuntu/Raspberry Pi OS"
command -v curl >/dev/null 2>&1 || die "curl is required (sudo apt install curl)"

case "$(dpkg --print-architecture)" in
    amd64) ARCH=amd64 ;;
    arm64) ARCH=arm64 ;;
    *) die "unsupported architecture: $(dpkg --print-architecture) (released: amd64, arm64)" ;;
esac

if [ "$(id -u)" -eq 0 ]; then
    SUDO=""
else
    command -v sudo >/dev/null 2>&1 || die "run as root or install sudo"
    SUDO="sudo"
fi

if [ -n "${LINUXMCP_VERSION:-}" ]; then
    VERSION="${LINUXMCP_VERSION#v}"
else
    VERSION="$(curl -fsSL "https://api.github.com/repos/$REPO/releases/latest" \
        | sed -n 's/.*"tag_name": *"v\{0,1\}\([^"]*\)".*/\1/p' | head -n 1)"
    [ -n "$VERSION" ] || die "could not determine latest version"
fi

FILE="linuxmcp_${VERSION}_${ARCH}.deb"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

echo "Downloading $FILE ..."
curl -fsSL -o "$TMP/$FILE" "https://github.com/$REPO/releases/download/v${VERSION}/${FILE}" \
    || die "download failed for v${VERSION} ($ARCH)"

echo "Installing ..."
chmod 0644 "$TMP/$FILE"
$SUDO apt-get install -y "$TMP/$FILE"

echo
echo "linuxmcp $VERSION installed and running (systemctl status linuxmcp)."
echo "Listening on 127.0.0.1:8765 by default; edit /etc/linuxmcp/linuxmcp.env to change."
echo "Bearer token: sudo cat /etc/linuxmcp/token"
