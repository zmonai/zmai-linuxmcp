#!/bin/sh
# Build linuxmcp_<version>_<arch>.deb into ./dist
# Usage: packaging/build-deb.sh [version] [arch]   (arch: amd64|arm64)
# Set BINARY=/path/to/prebuilt to skip the Go build (e.g. cross-compiled on another OS).
set -eu
cd "$(dirname "$0")/.."
VERSION="${1:-0.1.0}"
ARCH="${2:-$(dpkg --print-architecture)}"
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT

chmod 0755 "$STAGE"
mkdir -p dist "$STAGE/usr/bin" "$STAGE/lib/systemd/system" "$STAGE/etc/linuxmcp" "$STAGE/DEBIAN"
if [ -n "${BINARY:-}" ]; then
    install -m 0755 "$BINARY" "$STAGE/usr/bin/linuxmcp"
else
    CGO_ENABLED=0 GOOS=linux GOARCH="$ARCH" go build -trimpath -ldflags "-s -w -X main.version=$VERSION" -o "$STAGE/usr/bin/linuxmcp" .
fi
install -m 0644 packaging/linuxmcp.service "$STAGE/lib/systemd/system/linuxmcp.service"
install -m 0644 packaging/linuxmcp.env "$STAGE/etc/linuxmcp/linuxmcp.env"
mkdir -p "$STAGE/etc/sudoers.d"
install -m 0440 packaging/linuxmcp.sudoers "$STAGE/etc/sudoers.d/linuxmcp"
printf '%s\n' /etc/linuxmcp/linuxmcp.env /etc/sudoers.d/linuxmcp > "$STAGE/DEBIAN/conffiles"
install -m 0755 packaging/postinst packaging/prerm packaging/postrm "$STAGE/DEBIAN/"
sed -i 's/\r$//' "$STAGE"/DEBIAN/* "$STAGE/lib/systemd/system/linuxmcp.service" "$STAGE/etc/linuxmcp/linuxmcp.env" "$STAGE/etc/sudoers.d/linuxmcp"
SIZE=$(du -sk "$STAGE/usr" "$STAGE/lib" "$STAGE/etc" | awk '{s+=$1} END {print s}')
cat > "$STAGE/DEBIAN/control" <<EOF
Package: linuxmcp
Version: $VERSION
Section: admin
Priority: optional
Architecture: $ARCH
Installed-Size: $SIZE
Depends: systemd, adduser, procps, sudo
Maintainer: zmonai <noreply@zmonai.com>
Homepage: https://github.com/zmonai/zmai-linuxmcp
Description: MCP server for remote Linux management
 Exposes command execution, file access, process, service and system
 information tools over the Model Context Protocol (HTTP with bearer-token
 auth, or stdio), as the Linux counterpart of wdbgmcp for Windows.
EOF
dpkg-deb --root-owner-group --build "$STAGE" "dist/linuxmcp_${VERSION}_${ARCH}.deb"
echo "built dist/linuxmcp_${VERSION}_${ARCH}.deb"
