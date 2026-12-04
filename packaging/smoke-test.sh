#!/bin/sh
# Smoke test: install the deb, then exercise the MCP endpoint. Run as root.
set -eu
DEB="${1:?usage: smoke-test.sh path/to/linuxmcp.deb}"
apt-get install -y "$DEB" curl >/dev/null
sleep 2
systemctl is-active linuxmcp
TOKEN=$(cat /etc/linuxmcp/token)
URL=http://127.0.0.1:8765
call() { curl -fsS -H "Authorization: Bearer $TOKEN" -H 'Content-Type: application/json' -d "$1" "$URL/mcp"; echo; }
echo "unauthenticated status: $(curl -s -o /dev/null -w '%{http_code}' -d '{}' $URL/mcp)"
call '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}'
call '{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"execute_command","arguments":{"executable":"id"}}}'
call '{"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"system_info","arguments":{}}}' | head -c 400; echo
call '{"jsonrpc":"2.0","id":4,"method":"tools/call","params":{"name":"service_control","arguments":{"unit":"linuxmcp.service","action":"status"}}}' | head -c 300; echo
echo '{"jsonrpc":"2.0","id":5,"method":"tools/list"}' | linuxmcp --stdio | head -c 200; echo
echo "--- sudo allowed (expect uid=0):"
call '{"jsonrpc":"2.0","id":6,"method":"tools/call","params":{"name":"execute_command","arguments":{"executable":"/usr/bin/journalctl","arguments":["-n","1","--no-pager"],"sudo":true}}}' | head -c 250; echo
call '{"jsonrpc":"2.0","id":7,"method":"tools/call","params":{"name":"execute_command","arguments":{"executable":"id","sudo":true}}}' | head -c 400; echo
