package main

import (
	"archive/zip"
	"bytes"
	"os"
	"path/filepath"
	"testing"
)

func TestEmbeddedBundleHasCyber9Runtime(t *testing.T) {
	zr, err := zip.NewReader(bytes.NewReader(embeddedBundle), int64(len(embeddedBundle)))
	if err != nil {
		t.Fatal(err)
	}
	want := map[string]bool{
		"Cyber9/cyber9.ps1":          false,
		"Cyber9/docker-compose.yml":  false,
		"Cyber9/go.mod":              false,
		"Cyber9/README.md":           false,
		"Cyber9/UPSTREAM-NOTICES.md": false,
	}
	for _, f := range zr.File {
		if _, ok := want[f.Name]; ok {
			want[f.Name] = true
		}
	}
	for name, found := range want {
		if !found {
			t.Errorf("embedded source archive is missing %s", name)
		}
	}
}

func TestInstallOrUpdateSourcePreservesLocalEnvironment(t *testing.T) {
	root := t.TempDir()
	runtimeRoot := filepath.Join(root, "runtime")
	sourceRoot := filepath.Join(runtimeRoot, "Cyber9")
	if err := installOrUpdateSource(runtimeRoot, sourceRoot); err != nil {
		t.Fatal(err)
	}
	if _, err := os.Stat(filepath.Join(sourceRoot, "cyber9.ps1")); err != nil {
		t.Fatalf("PowerShell launcher was not extracted: %v", err)
	}
	envPath := filepath.Join(sourceRoot, ".env")
	if err := os.WriteFile(envPath, []byte("POSTGRES_PASSWORD=local-secret\n"), 0o600); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(filepath.Join(sourceRoot, ".cyber9-launcher-version"), []byte("older\n"), 0o644); err != nil {
		t.Fatal(err)
	}
	if err := installOrUpdateSource(runtimeRoot, sourceRoot); err != nil {
		t.Fatal(err)
	}
	got, err := os.ReadFile(envPath)
	if err != nil {
		t.Fatalf("local .env was not preserved: %v", err)
	}
	if string(got) != "POSTGRES_PASSWORD=local-secret\n" {
		t.Fatalf("local .env changed during runtime update: %q", got)
	}
}
