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

## Quick install (Debian, Ubuntu, Raspberry Pi OS; amd64 and arm64)

Copy and paste into a shell. It downloads the latest release `.deb` for your architecture
and installs it with `apt`:

```sh
curl -fsSL https://raw.githubusercontent.com/zmonai/zmai-linuxmcp/master/install.sh | sh
```

Pin a version with `LINUXMCP_VERSION=0.1.0 sh`, e.g.
`curl -fsSL https://raw.githubusercontent.com/zmonai/zmai-linuxmcp/master/install.sh | LINUXMCP_VERSION=0.1.0 sh`.
Prefer to read the script first? Download `install.sh`, review it, then run `sh install.sh`.

## Install from source (.deb)

```sh
packaging/build-deb.sh 0.1.0 amd64   # needs Go + dpkg-deb; or BINARY=<prebuilt>
sudo apt install ./dist/linuxmcp_0.1.0_amd64.deb
sudo cat /etc/linuxmcp/token         # generated at install
```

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
