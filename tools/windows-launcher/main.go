package main

import (
	"archive/zip"
	"bytes"
	_ "embed"
	"errors"
	"fmt"
	"io"
	"net/http"
	"os"
	"os/exec"
	"path/filepath"
	"runtime"
	"strings"
	"time"
)

// The current Cyber9 source package is embedded in the Windows launcher.
// Build scripts place Cyber9-local.zip in this directory before compiling.
//
//go:embed Cyber9-local.zip
var embeddedBundle []byte

const launcherVersion = "1.0.0"
const localURL = "http://127.0.0.1:8787"
const healthURL = localURL + "/api/health"

func main() {
	if runtime.GOOS != "windows" {
		fmt.Fprintln(os.Stderr, "Cyber9.exe is a Windows launcher.")
		os.Exit(2)
	}

	action := "start"
	interactive := len(os.Args) == 1
	if len(os.Args) > 1 {
		action = strings.ToLower(strings.TrimSpace(os.Args[1]))
	}

	if action == "version" || action == "--version" || action == "-v" {
		fmt.Printf("Cyber9 Windows launcher %s\n", launcherVersion)
		return
	}
	if action == "help" || action == "--help" || action == "-h" {
		showHelp()
		return
	}

	appData := os.Getenv("LOCALAPPDATA")
	if appData == "" {
		if home, err := os.UserHomeDir(); err == nil {
			appData = filepath.Join(home, "AppData", "Local")
		} else {
			fatal(errors.New("could not locate the Windows local application-data directory"), interactive)
		}
	}
	appRoot := filepath.Join(appData, "Cyber9")
	runtimeRoot := filepath.Join(appRoot, "runtime")
	sourceRoot := filepath.Join(runtimeRoot, "Cyber9")
	if err := installOrUpdateSource(runtimeRoot, sourceRoot); err != nil {
		fatal(fmt.Errorf("install Cyber9 runtime files: %w", err), interactive)
	}

	if action == "open" {
		if err := openAppWindow(localURL); err != nil {
			fatal(err, interactive)
		}
		return
	}
	allowed := map[string]bool{"start": true, "stop": true, "restart": true, "status": true, "logs": true, "down": true}
	if !allowed[action] {
		showHelp()
		fatal(fmt.Errorf("unknown command %q", action), interactive)
	}

	ps, err := locatePowerShell()
	if err != nil {
		fatal(err, interactive)
	}
	script := filepath.Join(sourceRoot, "cyber9.ps1")
	cmd := exec.Command(ps, "-NoLogo", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", script, "-Action", action)
	cmd.Dir = sourceRoot
	cmd.Stdout = os.Stdout
	cmd.Stderr = os.Stderr
	cmd.Stdin = os.Stdin

	fmt.Printf("Cyber9 local launcher %s\n", launcherVersion)
	fmt.Printf("Runtime directory: %s\n", sourceRoot)
	fmt.Printf("Local web interface: %s\n\n", localURL)
	if err := cmd.Run(); err != nil {
		fatal(fmt.Errorf("Cyber9 %s command failed: %w", action, err), interactive)
	}

	if action == "start" || action == "restart" {
		fmt.Println("\nWaiting for the Cyber9 web service to respond...")
		if err := waitForHealth(5 * time.Minute); err != nil {
			fmt.Printf("The containers were started, but the health endpoint did not become ready: %v\n", err)
			fmt.Println("Inspect the service output with: Cyber9.exe logs")
			fatal(err, interactive)
		}
		fmt.Printf("Cyber9 is ready at %s\n", localURL)
		if err := openAppWindow(localURL); err != nil {
			fmt.Printf("Could not open a browser window automatically: %v\nOpen %s manually.\n", err, localURL)
		}
	}

	if interactive {
		fmt.Println("\nCyber9 is running in Docker. Closing this window does not stop the services.")
		fmt.Print("Press Enter to close this launcher window...")
		_, _ = fmt.Scanln()
	}
}

func installOrUpdateSource(runtimeRoot, sourceRoot string) error {
	if err := os.MkdirAll(runtimeRoot, 0o755); err != nil {
		return err
	}
	marker := filepath.Join(sourceRoot, ".cyber9-launcher-version")
	installed, _ := os.ReadFile(marker)
	if strings.TrimSpace(string(installed)) == launcherVersion {
		if _, err := os.Stat(filepath.Join(sourceRoot, "cyber9.ps1")); err == nil {
			return nil
		}
	}

	zr, err := zip.NewReader(bytes.NewReader(embeddedBundle), int64(len(embeddedBundle)))
	if err != nil {
		return fmt.Errorf("read embedded source archive: %w", err)
	}
	base := filepath.Clean(runtimeRoot) + string(os.PathSeparator)
	for _, f := range zr.File {
		name := filepath.FromSlash(f.Name)
		dest := filepath.Clean(filepath.Join(runtimeRoot, name))
		if dest != filepath.Clean(runtimeRoot) && !strings.HasPrefix(dest, base) {
			return fmt.Errorf("unsafe archive path %q", f.Name)
		}
		if f.FileInfo().IsDir() {
			if err := os.MkdirAll(dest, 0o755); err != nil {
				return err
			}
			continue
		}
		if err := os.MkdirAll(filepath.Dir(dest), 0o755); err != nil {
			return err
		}
		r, err := f.Open()
		if err != nil {
			return err
		}
		mode := os.FileMode(0o644)
		if f.Mode()&0o111 != 0 {
			mode = 0o755
		}
		w, err := os.OpenFile(dest, os.O_CREATE|os.O_TRUNC|os.O_WRONLY, mode)
		if err == nil {
			_, err = io.Copy(w, r)
			closeErr := w.Close()
			if err == nil {
				err = closeErr
			}
		}
		_ = r.Close()
		if err != nil {
			return fmt.Errorf("extract %s: %w", f.Name, err)
		}
	}
	if err := os.MkdirAll(sourceRoot, 0o755); err != nil {
		return err
	}
	return os.WriteFile(marker, []byte(launcherVersion+"\n"), 0o644)
}

func locatePowerShell() (string, error) {
	for _, name := range []string{"powershell.exe", "pwsh.exe"} {
		if p, err := exec.LookPath(name); err == nil {
			return p, nil
		}
	}
	return "", errors.New("PowerShell was not found. Windows PowerShell 5.1 or PowerShell 7 is required.")
}

func waitForHealth(timeout time.Duration) error {
	client := &http.Client{Timeout: 3 * time.Second}
	deadline := time.Now().Add(timeout)
	var lastErr error
	for time.Now().Before(deadline) {
		resp, err := client.Get(healthURL)
		if err == nil {
			_, _ = io.Copy(io.Discard, io.LimitReader(resp.Body, 64*1024))
			_ = resp.Body.Close()
			if resp.StatusCode >= 200 && resp.StatusCode < 300 {
				return nil
			}
			lastErr = fmt.Errorf("health endpoint returned HTTP %s", resp.Status)
		} else {
			lastErr = err
		}
		time.Sleep(2 * time.Second)
	}
	if lastErr == nil {
		lastErr = errors.New("no health response received")
	}
	return fmt.Errorf("timed out after %s: %w", timeout, lastErr)
}

func openAppWindow(url string) error {
	for _, edge := range edgeCandidates() {
		if _, err := os.Stat(edge); err == nil {
			return exec.Command(edge, "--app="+url).Start()
		}
	}
	return exec.Command("rundll32.exe", "url.dll,FileProtocolHandler", url).Start()
}

func edgeCandidates() []string {
	var out []string
	for _, root := range []string{os.Getenv("ProgramFiles(x86)"), os.Getenv("ProgramFiles"), os.Getenv("LOCALAPPDATA")} {
		if root == "" {
			continue
		}
		out = append(out, filepath.Join(root, "Microsoft", "Edge", "Application", "msedge.exe"))
	}
	return out
}

func showHelp() {
	fmt.Println("Cyber9 Windows launcher")
	fmt.Println("Usage: Cyber9.exe [start|status|logs|restart|stop|down|open|version|help]")
	fmt.Println("No command starts Cyber9 and opens its local web interface.")
	fmt.Println("Docker Desktop with WSL 2 is required for the local services and isolated workers.")
}

func fatal(err error, pause bool) {
	fmt.Fprintf(os.Stderr, "\n[Cyber9] ERROR: %v\n", err)
	if pause {
		fmt.Print("Press Enter to close this window...")
		_, _ = fmt.Scanln()
	}
	os.Exit(1)
}
