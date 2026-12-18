#!/bin/sh
# Build linuxmcp-<version>-1.<rpmarch>.rpm into ./dist using nfpm (https://nfpm.goreleaser.com).
# Usage: packaging/build-rpm.sh [version] [arch]   (arch: amd64|arm64)
# Needs Go (to build the binary and to install nfpm if it is missing).
# Set BINARY=/path/to/prebuilt to skip the Go build.
set -eu
cd "$(dirname "$0")/.."
VERSION="${1:-0.1.0}"
ARCH="${2:-amd64}"
case "$ARCH" in
    amd64|arm64) ;;
    *) echo "unsupported arch: $ARCH (amd64|arm64)" >&2; exit 1 ;;
esac

if ! command -v nfpm >/dev/null 2>&1; then
    GOBIN="$(go env GOPATH)/bin" go install github.com/goreleaser/nfpm/v2/cmd/nfpm@latest
    PATH="$(go env GOPATH)/bin:$PATH"
fi

STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
mkdir -p dist
if [ -n "${BINARY:-}" ]; then
    install -m 0755 "$BINARY" "$STAGE/linuxmcp"
else
    CGO_ENABLED=0 GOOS=linux GOARCH="$ARCH" go build -trimpath -ldflags "-s -w -X main.version=$VERSION" -o "$STAGE/linuxmcp" .
fi

# nfpm reads these from the environment; scripts are copied with LF endings.
for f in rpm-postinstall.sh rpm-preremove.sh rpm-postremove.sh; do
    tr -d '\r' < "packaging/$f" > "$STAGE/$f"
done
for f in linuxmcp.service linuxmcp.env linuxmcp.sudoers; do
    tr -d '\r' < "packaging/$f" > "$STAGE/$f"
done
sed "s#@STAGE@#$STAGE#g" packaging/nfpm-rpm.yaml > "$STAGE/nfpm.yaml"

VERSION="$VERSION" ARCH="$ARCH" nfpm package --config "$STAGE/nfpm.yaml" --packager rpm --target dist/
ls dist/*.rpm
