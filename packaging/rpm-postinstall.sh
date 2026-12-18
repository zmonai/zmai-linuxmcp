#!/bin/sh
# RPM %post: $1 is the number of installed instances after this operation (1 = install, 2+ = upgrade).
set -e
getent group linuxmcp >/dev/null || groupadd -r linuxmcp
getent passwd linuxmcp >/dev/null || useradd -r -g linuxmcp \
    -d /var/lib/linuxmcp -M -s /sbin/nologin linuxmcp
if [ ! -s /etc/linuxmcp/token ]; then
    umask 077
    head -c 32 /dev/urandom | od -An -tx1 | tr -d ' \n' > /etc/linuxmcp/token
fi
chown root:linuxmcp /etc/linuxmcp/token
chmod 0640 /etc/linuxmcp/token
# Never leave an invalid sudoers file behind: it would break sudo system-wide.
if command -v visudo >/dev/null && ! visudo -cf /etc/sudoers.d/linuxmcp >/dev/null 2>&1; then
    echo "linuxmcp: invalid /etc/sudoers.d/linuxmcp, disabling it" >&2
    mv /etc/sudoers.d/linuxmcp /etc/linuxmcp/sudoers.invalid
fi
if [ -d /run/systemd/system ]; then
    systemctl daemon-reload || true
    systemctl enable linuxmcp.service || true
    systemctl restart linuxmcp.service || true
fi
exit 0
