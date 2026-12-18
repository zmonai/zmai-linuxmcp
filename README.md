# linuxmcp

An MCP (Model Context Protocol) server for remotely managing Linux hosts, the Linux
counterpart of wdbgmcp. Single static Go binary, no dependencies.

## Tools

`execute_command`, `read_file`, `write_file`, `list_directory`, `system_info`,
`list_processes`, `service_control` (systemd).

## Transports

- HTTP: `POST /mcp` (JSON-RPC) with `Authorization: Bearer <token>`; `GET /healthz`.
  Default `127.0.0.1:8765`. For remote access use an SSH tunnel, or set
  `LINUXMCP_LISTEN=0.0.0.0:8765` plus `LINUXMCP_TLS_CERT`/`LINUXMCP_TLS_KEY`.
- stdio: `linuxmcp --stdio` (e.g. `ssh host linuxmcp --stdio` as an MCP command).

## Quick install (Debian/Ubuntu/Raspberry Pi OS, Fedora/RHEL/openSUSE, other systemd Linux)

Supports x86_64 and aarch64 (64-bit ARM, e.g. Raspberry Pi 3/4/5 on a 64-bit OS). 32-bit is not
supported. Copy and paste into a shell. It picks the right package for your system: a `.deb`
via `apt-get`, an `.rpm` via `dnf`/`yum`/`zypper`, or (on other systemd distros) the static binary
plus unit file:

```sh
curl -fsSL https://raw.githubusercontent.com/zmonai/zmai-linuxmcp/master/install.sh | sh
```

Pin a version with `LINUXMCP_VERSION`, e.g.
`curl -fsSL https://raw.githubusercontent.com/zmonai/zmai-linuxmcp/master/install.sh | LINUXMCP_VERSION=0.1.0 sh`.
Prefer to read the script first? Download `install.sh`, review it, then run `sh install.sh`.

## Install from source

```sh
packaging/build-deb.sh 0.1.0 amd64   # .deb; needs Go + dpkg-deb; or BINARY=<prebuilt>
packaging/build-rpm.sh 0.1.0 arm64   # .rpm; needs Go (installs nfpm); or BINARY=<prebuilt>
sudo apt install ./dist/linuxmcp_0.1.0_amd64.deb   # or: sudo dnf install ./dist/linuxmcp-0.1.0-1.x86_64.rpm
sudo cat /etc/linuxmcp/token                       # generated at install
```

Release assets per version: `linuxmcp_<v>_<amd64|arm64>.deb`,
`linuxmcp-<v>-1.<x86_64|aarch64>.rpm` and `linuxmcp_<v>_linux_<amd64|arm64>` (static binary).

## Service and sudo

The service runs as the unprivileged `linuxmcp` user and is enabled and started at install
(`systemctl status linuxmcp`). `execute_command` accepts `"sudo": true` to run via `sudo -n`;
only the commands allowlisted in `/etc/sudoers.d/linuxmcp` are permitted (systemctl, journalctl,
apt-get, apt, dpkg, ufw by default; edit with `visudo -f`). Everything else is denied by sudo.
Edit `/etc/linuxmcp/linuxmcp.env` to change the listen address.
Commands run with the service account's permissions, so protect the token.

Test an installed package (as root): `packaging/smoke-test.sh path/to/linuxmcp.deb`.

## Security

This server runs commands on the host. Keep it on loopback or behind an SSH tunnel, use TLS if
you bind it to a network interface, and protect the token. The default sudoers allowlist includes
`apt`, `apt-get` and `dpkg`, which is effectively root; trim `/etc/sudoers.d/linuxmcp` if you want
a tighter policy.

## License

[MIT](LICENSE)
