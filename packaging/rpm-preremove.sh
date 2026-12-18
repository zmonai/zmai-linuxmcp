#!/bin/sh
# RPM %preun: $1 is the number of instances remaining (0 = full removal, 1+ = upgrade).
set -e
if [ "$1" = "0" ] && [ -d /run/systemd/system ]; then
    systemctl stop linuxmcp.service || true
    systemctl disable linuxmcp.service || true
fi
exit 0
