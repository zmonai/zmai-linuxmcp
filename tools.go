package main

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"os"
	"os/exec"
	"runtime"
	"strings"
	"time"
)

type obj = map[string]any

func schema(props obj, required ...string) obj {
	s := obj{"type": "object", "properties": props, "additionalProperties": false}
	if len(required) > 0 {
		s["required"] = required
	}
	return s
}

func toolList() []obj {
	str := func(d string) obj { return obj{"type": "string", "description": d} }
	num := func(d string) obj { return obj{"type": "integer", "description": d} }
	return []obj{
		{"name": "execute_command", "description": "Run an executable with arguments on the Linux host and return stdout, stderr, exitCode and durationMs. Runs with the server account's permissions. Shell syntax requires invoking /bin/sh -c explicitly.",
			"inputSchema": schema(obj{
				"executable":       str("Executable name on PATH or absolute path"),
				"arguments":        obj{"type": "array", "items": obj{"type": "string"}, "description": "Arguments passed literally"},
				"workingDirectory": str("Optional absolute working directory"),
				"sudo":             obj{"type": "boolean", "description": "Run as root via 'sudo -n'. Only executables allowed in /etc/sudoers.d/linuxmcp succeed; others are denied by sudo."},
				"timeoutMs":        num("Default 30000, max 300000"),
				"maxOutputBytes":   num("Default 262144, max 1048576"),
			}, "executable")},
		{"name": "read_file", "description": "Read a file (optionally from an offset, up to maxBytes).",
			"inputSchema": schema(obj{"path": str("Absolute path"), "offset": num("Byte offset"), "maxBytes": num("Default 262144, max 4194304")}, "path")},
		{"name": "write_file", "description": "Write or append text to a file.",
			"inputSchema": schema(obj{"path": str("Absolute path"), "content": str("Text content"),
				"append": obj{"type": "boolean"}, "mode": str("Octal permissions for new files, default 0644")}, "path", "content")},
		{"name": "list_directory", "description": "List directory entries with type, size and mode.",
			"inputSchema": schema(obj{"path": str("Absolute path")}, "path")},
		{"name": "system_info", "description": "Hostname, OS release, kernel, uptime, load, memory and disk usage.",
			"inputSchema": schema(obj{})},
		{"name": "list_processes", "description": "List processes (pid, user, cpu, mem, command) via ps.",
			"inputSchema": schema(obj{})},
		{"name": "service_control", "description": "Query or control a systemd unit. Start/stop/restart need sufficient privileges.",
			"inputSchema": schema(obj{"unit": str("Unit name, e.g. ssh.service"),
				"action": obj{"type": "string", "enum": []string{"status", "start", "stop", "restart", "enable", "disable"}}}, "unit", "action")},
	}
}

func callTool(name string, args json.RawMessage) (any, error) {
	if len(args) == 0 {
		args = []byte("{}")
	}
	switch name {
	case "execute_command":
		var a struct {
			Executable       string   `json:"executable"`
			Arguments        []string `json:"arguments"`
			WorkingDirectory string   `json:"workingDirectory"`
			Sudo             bool     `json:"sudo"`
			TimeoutMs        int      `json:"timeoutMs"`
			MaxOutputBytes   int      `json:"maxOutputBytes"`
		}
		if err := json.Unmarshal(args, &a); err != nil || a.Executable == "" {
			return nil, errors.New("executable is required")
		}
		if a.Sudo {
			return runCommand("sudo", append([]string{"-n", "--", a.Executable}, a.Arguments...), a.WorkingDirectory, a.TimeoutMs, a.MaxOutputBytes), nil
		}
		return runCommand(a.Executable, a.Arguments, a.WorkingDirectory, a.TimeoutMs, a.MaxOutputBytes), nil
	case "read_file":
		var a struct {
			Path     string `json:"path"`
			Offset   int64  `json:"offset"`
			MaxBytes int    `json:"maxBytes"`
		}
		if err := json.Unmarshal(args, &a); err != nil || a.Path == "" {
			return nil, errors.New("path is required")
		}
		if a.MaxBytes <= 0 {
			a.MaxBytes = 262144
		}
		if a.MaxBytes > 4194304 {
			a.MaxBytes = 4194304
		}
		f, err := os.Open(a.Path)
		if err != nil {
			return nil, err
		}
		defer f.Close()
		buf := make([]byte, a.MaxBytes)
		n, err := f.ReadAt(buf, a.Offset)
		if err != nil && n == 0 && a.Offset > 0 {
			return nil, err
		}
		return obj{"path": a.Path, "bytesRead": n, "content": string(buf[:n])}, nil
	case "write_file":
		var a struct {
			Path    string `json:"path"`
			Content string `json:"content"`
			Append  bool   `json:"append"`
			Mode    string `json:"mode"`
		}
		if err := json.Unmarshal(args, &a); err != nil || a.Path == "" {
			return nil, errors.New("path and content are required")
		}
		var mode uint32 = 0o644
		if a.Mode != "" {
			if _, err := fmt.Sscanf(a.Mode, "%o", &mode); err != nil {
				return nil, errors.New("mode must be octal")
			}
		}
		flags := os.O_WRONLY | os.O_CREATE | os.O_TRUNC
		if a.Append {
			flags = os.O_WRONLY | os.O_CREATE | os.O_APPEND
		}
		f, err := os.OpenFile(a.Path, flags, os.FileMode(mode))
		if err != nil {
			return nil, err
		}
		defer f.Close()
		n, err := f.WriteString(a.Content)
		if err != nil {
			return nil, err
		}
		return obj{"path": a.Path, "bytesWritten": n}, nil
	case "list_directory":
		var a struct {
			Path string `json:"path"`
		}
		if err := json.Unmarshal(args, &a); err != nil || a.Path == "" {
			return nil, errors.New("path is required")
		}
		ents, err := os.ReadDir(a.Path)
		if err != nil {
			return nil, err
		}
		out := []obj{}
		for _, e := range ents {
			info, err := e.Info()
			if err != nil {
				continue
			}
			t := "file"
			switch {
			case e.IsDir():
				t = "dir"
			case info.Mode()&os.ModeSymlink != 0:
				t = "symlink"
			}
			out = append(out, obj{"name": e.Name(), "type": t, "size": info.Size(), "mode": info.Mode().String(), "modified": info.ModTime().UTC().Format(time.RFC3339)})
		}
		return obj{"path": a.Path, "entries": out}, nil
	case "system_info":
		return systemInfo(), nil
	case "list_processes":
		return runCommand("ps", []string{"-eo", "pid,user,pcpu,pmem,etime,args", "--sort=-pcpu"}, "", 10000, 1048576), nil
	case "service_control":
		var a struct {
			Unit   string `json:"unit"`
			Action string `json:"action"`
		}
		if err := json.Unmarshal(args, &a); err != nil || a.Unit == "" || strings.HasPrefix(a.Unit, "-") {
			return nil, errors.New("valid unit is required")
		}
		switch a.Action {
		case "status", "start", "stop", "restart", "enable", "disable":
		default:
			return nil, errors.New("unsupported action")
		}
		if a.Action == "status" {
			return runCommand("systemctl", []string{"status", "--no-pager", "--", a.Unit}, "", 60000, 262144), nil
		}
		return runCommand("sudo", []string{"-n", "--", "systemctl", a.Action, "--no-pager", "--", a.Unit}, "", 60000, 262144), nil
	}
	return nil, errors.New("unknown tool: " + name)
}

type limitedBuffer struct {
	buf      bytes.Buffer
	max      int
	exceeded bool
}

func (l *limitedBuffer) Write(p []byte) (int, error) {
	if room := l.max - l.buf.Len(); room < len(p) {
		l.exceeded = true
		if room > 0 {
			l.buf.Write(p[:room])
		}
		return len(p), nil
	}
	return l.buf.Write(p)
}

func runCommand(exe string, args []string, dir string, timeoutMs, maxOut int) obj {
	if timeoutMs <= 0 {
		timeoutMs = 30000
	}
	if timeoutMs > 300000 {
		timeoutMs = 300000
	}
	if maxOut <= 0 {
		maxOut = 262144
	}
	if maxOut > 1048576 {
		maxOut = 1048576
	}
	ctx, cancel := context.WithTimeout(context.Background(), time.Duration(timeoutMs)*time.Millisecond)
	defer cancel()
	cmd := exec.CommandContext(ctx, exe, args...)
	cmd.Dir = dir
	stdout, stderr := &limitedBuffer{max: maxOut}, &limitedBuffer{max: maxOut}
	cmd.Stdout, cmd.Stderr = stdout, stderr
	start := time.Now()
	err := cmd.Run()
	res := obj{
		"stdout":              stdout.buf.String(),
		"stderr":              stderr.buf.String(),
		"exitCode":            0,
		"durationMs":          time.Since(start).Milliseconds(),
		"timedOut":            ctx.Err() == context.DeadlineExceeded,
		"outputLimitExceeded": stdout.exceeded || stderr.exceeded,
	}
	if err != nil {
		var ee *exec.ExitError
		if errors.As(err, &ee) {
			res["exitCode"] = ee.ExitCode()
		} else {
			res["exitCode"] = -1
			res["error"] = err.Error()
		}
	}
	return res
}

func systemInfo() obj {
	host, _ := os.Hostname()
	read := func(p string) string {
		b, _ := os.ReadFile(p)
		return strings.TrimSpace(string(b))
	}
	osr := obj{}
	for _, l := range strings.Split(read("/etc/os-release"), "\n") {
		if k, v, ok := strings.Cut(l, "="); ok {
			osr[k] = strings.Trim(v, `"`)
		}
	}
	mem := obj{}
	for _, l := range strings.Split(read("/proc/meminfo"), "\n") {
		if k, v, ok := strings.Cut(l, ":"); ok && (k == "MemTotal" || k == "MemAvailable" || k == "SwapTotal" || k == "SwapFree") {
			mem[k] = strings.TrimSpace(v)
		}
	}
	df := runCommand("df", []string{"-hP", "-x", "tmpfs", "-x", "devtmpfs"}, "", 5000, 65536)["stdout"]
	return obj{
		"hostname": host, "arch": runtime.GOARCH, "os": osr,
		"kernel": read("/proc/sys/kernel/osrelease"), "uptime": read("/proc/uptime"),
		"loadavg": read("/proc/loadavg"), "memory": mem, "disks": df,
		"serverVersion": version,
	}
}
