package main

import (
	"flag"
	"fmt"
	"os"
	"strings"
)

var version = "dev"

func envOr(k, def string) string {
	if v := os.Getenv(k); v != "" {
		return v
	}
	return def
}

func main() {
	stdio := flag.Bool("stdio", false, "serve MCP over stdin/stdout instead of HTTP")
	listen := flag.String("listen", envOr("LINUXMCP_LISTEN", "127.0.0.1:8765"), "HTTP listen address")
	tokenFile := flag.String("token-file", envOr("LINUXMCP_TOKEN_FILE", "/etc/linuxmcp/token"), "file containing the bearer token")
	cert := flag.String("tls-cert", os.Getenv("LINUXMCP_TLS_CERT"), "TLS certificate (optional)")
	key := flag.String("tls-key", os.Getenv("LINUXMCP_TLS_KEY"), "TLS private key (optional)")
	showVersion := flag.Bool("version", false, "print version and exit")
	flag.Parse()

	if *showVersion {
		fmt.Println(version)
		return
	}
	if *stdio {
		if err := serveStdio(os.Stdin, os.Stdout); err != nil {
			fmt.Fprintln(os.Stderr, err)
			os.Exit(1)
		}
		return
	}
	data, err := os.ReadFile(*tokenFile)
	token := strings.TrimSpace(string(data))
	if err != nil || len(token) < 16 {
		fmt.Fprintf(os.Stderr, "token file %s missing or token shorter than 16 chars\n", *tokenFile)
		os.Exit(1)
	}
	if err := serveHTTP(*listen, token, *cert, *key); err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
}
