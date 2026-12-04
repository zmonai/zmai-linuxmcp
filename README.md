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

## Install (.deb)

```sh
packaging/build-deb.sh 0.1.0 amd64   # needs Go + dpkg-deb; or BINARY=<prebuilt>
sudo apt install ./dist/linuxmcp_0.1.0_amd64.deb
sudo cat /etc/linuxmcp/token         # generated at install
```

The service runs as the unprivileged `linuxmcp` user. Edit `/etc/linuxmcp/linuxmcp.env`
(or a systemd drop-in setting `User=root`) to change listen address or privileges.
Commands run with the service account's permissions, so protect the token.

Test an installed package (as root): `packaging/smoke-test.sh path/to/linuxmcp.deb`.
