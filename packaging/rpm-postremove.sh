#!/bin/sh
# RPM %postun: $1 = 0 on full removal.
set -e
if [ "$1" = "0" ]; then
    rm -f /etc/linuxmcp/token
    rmdir /etc/linuxmcp 2>/dev/null || true
    userdel linuxmcp 2>/dev/null || true
    [ -d /run/systemd/system ] && systemctl daemon-reload || true
fi
exit 0
