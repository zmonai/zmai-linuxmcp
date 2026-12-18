#!/bin/sh
# Download and install the latest linuxmcp release.
# Usage: curl -fsSL https://raw.githubusercontent.com/zmonai/zmai-linuxmcp/master/install.sh | sh
# Optional: LINUXMCP_VERSION=0.1.0 to pin a version (default: latest).
#
# Debian/Ubuntu/Raspberry Pi OS   -> .deb via apt-get
# Fedora/RHEL/Rocky/Alma/openSUSE -> .rpm via dnf/yum/zypper
# Any other systemd Linux         -> static binary + unit file
# Architectures: x86_64 (amd64) and aarch64 (arm64). 32-bit is not supported.
set -eu

REPO="zmonai/zmai-linuxmcp"

die() { echo "error: $*" >&2; exit 1; }

[ "$(uname -s)" = "Linux" ] || die "Linux only"
command -v curl >/dev/null 2>&1 || die "curl is required"

case "$(uname -m)" in
    x86_64|amd64)  ARCH=amd64; RPMARCH=x86_64 ;;
    aarch64|arm64) ARCH=arm64; RPMARCH=aarch64 ;;
    *) die "unsupported architecture: $(uname -m) (supported: x86_64, aarch64)" ;;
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

BASE="https://github.com/$REPO/releases/download/v${VERSION}"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

fetch() { # fetch <url> <dest>
    curl -fsSL -o "$2" "$1" || die "download failed: $1"
}

install_deb() {
    FILE="linuxmcp_${VERSION}_${ARCH}.deb"
    echo "Downloading $FILE ..."
    fetch "$BASE/$FILE" "$TMP/$FILE"
    chmod 0644 "$TMP/$FILE"
    $SUDO apt-get install -y "$TMP/$FILE"
}

install_rpm() {
    FILE="linuxmcp-${VERSION}-1.${RPMARCH}.rpm"
    echo "Downloading $FILE ..."
    fetch "$BASE/$FILE" "$TMP/$FILE"
    chmod 0644 "$TMP/$FILE"
    if command -v dnf >/dev/null 2>&1; then
        $SUDO dnf install -y "$TMP/$FILE" procps-ng
    elif command -v zypper >/dev/null 2>&1; then
        $SUDO zypper --non-interactive --no-gpg-checks install procps "$TMP/$FILE"
    else
        $SUDO yum install -y "$TMP/$FILE" procps-ng
    fi
}

# Generic install for distros without dpkg or rpm. Needs systemd.
install_binary() {
    [ -d /run/systemd/system ] || die "no apt, rpm tooling or systemd found; download the binary and run 'linuxmcp --stdio' manually: $BASE/linuxmcp_${VERSION}_linux_${ARCH}"
    RAW="https://raw.githubusercontent.com/$REPO/v${VERSION}/packaging"
    echo "Downloading linuxmcp_${VERSION}_linux_${ARCH} ..."
    fetch "$BASE/linuxmcp_${VERSION}_linux_${ARCH}" "$TMP/linuxmcp"
    fetch "$RAW/linuxmcp.service" "$TMP/linuxmcp.service"
    fetch "$RAW/linuxmcp.env" "$TMP/linuxmcp.env"
    fetch "$RAW/linuxmcp.sudoers" "$TMP/linuxmcp.sudoers"
    $SUDO sh -s "$TMP" <<'EOF'
set -e
T="$1"
getent group linuxmcp >/dev/null || groupadd -r linuxmcp
getent passwd linuxmcp >/dev/null || useradd -r -g linuxmcp -d /var/lib/linuxmcp -M -s /sbin/nologin linuxmcp
install -m 0755 "$T/linuxmcp" /usr/bin/linuxmcp
install -m 0644 "$T/linuxmcp.service" /etc/systemd/system/linuxmcp.service
mkdir -p /etc/linuxmcp
[ -f /etc/linuxmcp/linuxmcp.env ] || install -m 0644 "$T/linuxmcp.env" /etc/linuxmcp/linuxmcp.env
if [ ! -s /etc/linuxmcp/token ]; then
    umask 077
    head -c 32 /dev/urandom | od -An -tx1 | tr -d ' \n' > /etc/linuxmcp/token
fi
chown root:linuxmcp /etc/linuxmcp/token
chmod 0640 /etc/linuxmcp/token
if command -v visudo >/dev/null && [ -d /etc/sudoers.d ] && [ ! -e /etc/sudoers.d/linuxmcp ]; then
    install -m 0440 "$T/linuxmcp.sudoers" /etc/sudoers.d/linuxmcp
    visudo -cf /etc/sudoers.d/linuxmcp >/dev/null 2>&1 || { echo "invalid sudoers, removing" >&2; rm -f /etc/sudoers.d/linuxmcp; }
fi
systemctl daemon-reload
systemctl enable linuxmcp.service
systemctl restart linuxmcp.service
EOF
}

if command -v apt-get >/dev/null 2>&1 && command -v dpkg >/dev/null 2>&1; then
    install_deb
elif command -v dnf >/dev/null 2>&1 || command -v zypper >/dev/null 2>&1 || command -v yum >/dev/null 2>&1; then
    install_rpm
else
    install_binary
fi

echo
echo "linuxmcp $VERSION installed and running (systemctl status linuxmcp)."
echo "Listening on 127.0.0.1:8765 by default; edit /etc/linuxmcp/linuxmcp.env to change."
echo "Bearer token: sudo cat /etc/linuxmcp/token"
