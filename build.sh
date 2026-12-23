#!/usr/bin/env bash
# Cyber9 cross-platform release builder.
#
# The default mode builds one target and embeds the already-exported frontend.
# `./build.sh --release` builds and packages all supported desktop/server targets.
#
# Environment variables:
#   CYBER9_TARGET_OS=linux             One target OS in single-target mode.
#   CYBER9_TARGET_ARCH=amd64           One target arch in single-target mode.
#   CYBER9_TARGETS=linux/amd64,...     Comma-separated targets for multi-target mode.
#   CYBER9_BUILD_VERSION=vX.Y.Z        Version embedded in the binary and archive name.
#   CYBER9_OUTPUT=/path/to/cyber9       Explicit binary path in single-target mode.
#   CYBER9_OUTPUT_DIR=dist             Directory for default binary paths.
#   CYBER9_PACKAGE=1                   Create a zip archive for each target.
#   CYBER9_PACKAGE_DIR=dist            Directory for release archives.
#   CYBER9_COMPRESS=off                UPX mode: off, auto, or required.
#   CYBER9_UPX_ARGS="--best --lzma"    Arguments passed to UPX.
#   CYBER9_SKIP_FRONTEND=1             Reuse server/webui/dist (for CI artifact builds).
#   CYBER9_SKIP_NPM_CI=1               Skip npm ci while rebuilding the frontend.
#   CYBER9_GOSUMDB=sum.golang.org      Go checksum database.
set -euo pipefail

cd "$(cd "$(dirname "$0")" && pwd)"

info() { printf '\033[36m[*]\033[0m %s\n' "$*"; }
ok() { printf '\033[32m[+]\033[0m %s\n' "$*"; }
warn() { printf '\033[33m[!]\033[0m %s\n' "$*" >&2; }
die() { printf '\033[31m[x]\033[0m %s\n' "$*" >&2; exit 1; }

usage() {
  cat <<'EOF'
Usage:
  ./build.sh                         Build for the current OS and architecture
  ./build.sh --target linux/amd64   Build one specific target
  ./build.sh --release               Build and package all supported targets

Options:
  --release              Build the amd64/arm64 targets for Linux, macOS, and Windows, and generate zips
  --target OS/ARCH       Set a single target, e.g. windows/amd64
  --upx                  Force UPX compression of the binary (may affect compatibility on some Linux environments)
  --no-compress          No UPX; use only Go linker trimming and zip compression
  --help                 Show this help

The multi-target list can be overridden via CYBER9_TARGETS, e.g.:
  CYBER9_TARGETS=linux/amd64,windows/amd64 ./build.sh --release
EOF
}

RELEASE_TARGETS_DEFAULT="linux/amd64,linux/arm64,darwin/amd64,darwin/arm64,windows/amd64"
CYBER9_RELEASE="${CYBER9_RELEASE:-0}"
CYBER9_COMPRESS="${CYBER9_COMPRESS:-off}"
CYBER9_PACKAGE="${CYBER9_PACKAGE:-0}"

while [ "$#" -gt 0 ]; do
  case "$1" in
    --release)
      CYBER9_RELEASE=1
      CYBER9_PACKAGE=1
      shift
      ;;
    --target)
      [ "$#" -ge 2 ] || die "--target requires an OS/ARCH argument"
      target_arg="$2"
      case "$target_arg" in
        */*)
          CYBER9_TARGET_OS="${target_arg%%/*}"
          CYBER9_TARGET_ARCH="${target_arg##*/}"
          CYBER9_TARGETS="$target_arg"
          ;;
        *) die "target must be OS/ARCH, e.g. linux/amd64" ;;
      esac
      shift 2
      ;;
    --no-compress)
      CYBER9_COMPRESS=0
      shift
      ;;
    --upx)
      CYBER9_COMPRESS=required
      shift
      ;;
    --help|-h)
      usage
      exit 0
      ;;
    *) die "unknown argument: $1 (use --help for usage)" ;;
  esac
done

command -v go >/dev/null 2>&1 || die "Go not detected (the project requires Go 1.26 or newer)"

CYBER9_GOSUMDB="${CYBER9_GOSUMDB:-sum.golang.org}"
if [ -z "${CYBER9_BUILD_VERSION:-}" ]; then
  if command -v git >/dev/null 2>&1 && git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    CYBER9_BUILD_VERSION="$(git describe --tags --always --dirty)"
  else
    CYBER9_BUILD_VERSION="dev"
  fi
fi
# Release tags are commonly passed with a v prefix; keep the binary version consistent.
CYBER9_BUILD_VERSION="${CYBER9_BUILD_VERSION#v}"
# Source revision, shown by /health and the UI next to the version. Docker builds
# pass it explicitly because the build context has no .git; a local build derives
# it from the checkout.
CYBER9_REVISION="${CYBER9_REVISION:-}"
if [ -z "$CYBER9_REVISION" ] && command -v git >/dev/null 2>&1 \
   && git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  CYBER9_REVISION="$(git rev-parse HEAD 2>/dev/null || true)"
fi
CYBER9_OUTPUT_DIR="${CYBER9_OUTPUT_DIR:-dist}"
CYBER9_PACKAGE_DIR="${CYBER9_PACKAGE_DIR:-$CYBER9_OUTPUT_DIR}"
CYBER9_UPX_ARGS="${CYBER9_UPX_ARGS:---best --lzma}"

if [ "${CYBER9_RELEASE}" = "1" ]; then
  CYBER9_TARGETS="${CYBER9_TARGETS:-$RELEASE_TARGETS_DEFAULT}"
else
  CYBER9_TARGET_OS="${CYBER9_TARGET_OS:-$(GOSUMDB="$CYBER9_GOSUMDB" go env GOOS)}"
  CYBER9_TARGET_ARCH="${CYBER9_TARGET_ARCH:-$(GOSUMDB="$CYBER9_GOSUMDB" go env GOARCH)}"
  CYBER9_TARGETS="${CYBER9_TARGETS:-${CYBER9_TARGET_OS}/${CYBER9_TARGET_ARCH}}"
fi

if [ "${CYBER9_SKIP_FRONTEND:-0}" = "1" ]; then
  [ -d server/webui/dist ] || die "CYBER9_SKIP_FRONTEND=1 but server/webui/dist does not exist"
else
  command -v npm >/dev/null 2>&1 || die "npm not detected (building the frontend static assets requires Node.js/npm)"
  # Next.js 16 requires Node >= 20.9; CI and the Dockerfile use Node 22.
  node_ver="$(node --version 2>/dev/null | sed 's/^v//')"
  node_major="${node_ver%%.*}"; node_rest="${node_ver#*.}"; node_minor="${node_rest%%.*}"
  if [ -z "$node_major" ] || [ "$node_major" -lt 20 ] || { [ "$node_major" -eq 20 ] && [ "${node_minor:-0}" -lt 9 ]; }; then
    die "Node.js >= 20.9 is required to build the frontend (found ${node_ver:-none}); Node 22 LTS recommended. Install via nvm/fnm/NodeSource, or set CYBER9_SKIP_FRONTEND=1 to reuse server/webui/dist."
  fi
  command -v rsync >/dev/null 2>&1 || die "rsync not detected"
  info "Building frontend static assets"
  if [ "${CYBER9_SKIP_NPM_CI:-0}" != "1" ]; then
    (cd web && npm ci --ignore-scripts)
  fi
  (cd web && npm run build:static)
  info "Syncing frontend assets to server/webui/dist"
  mkdir -p server/webui/dist
  rsync -a --delete web/out/ server/webui/dist/
fi

compress_binary() {
  binary="$1"
  goos="$2"
  case "$CYBER9_COMPRESS" in
    0|off|false|none)
      info "Skipping UPX: $binary"
      return 0
      ;;
    auto|required|true|1) ;;
    *) die "CYBER9_COMPRESS must be off, auto, or required" ;;
  esac

  if ! command -v upx >/dev/null 2>&1; then
    if [ "$CYBER9_COMPRESS" = "required" ]; then
      die "CYBER9_COMPRESS=required but upx was not detected"
    fi
    warn "upx not detected; keeping the linker-compressed result: $binary"
    return 0
  fi

  before=$(wc -c < "$binary" | tr -d ' ')
  upx_args="$CYBER9_UPX_ARGS"
  [ "$goos" = "darwin" ] && upx_args="$upx_args --force-macos"
  # shellcheck disable=SC2086
  if ! upx $upx_args -- "$binary"; then
    if [ "$CYBER9_COMPRESS" = "required" ]; then
      die "UPX compression failed: $binary"
    fi
    warn "UPX does not support this target format; keeping the uncompressed binary: $binary"
    return 0
  fi
  after=$(wc -c < "$binary" | tr -d ' ')
  ok "UPX compression done: $binary (${before} -> ${after} bytes)"
}

package_binary() {
  binary="$1"
  goos="$2"
  goarch="$3"
  package_name="cyber9-${CYBER9_BUILD_VERSION}-${goos}-${goarch}"
  package_root="${CYBER9_PACKAGE_DIR}/${package_name}"
  archive="${CYBER9_PACKAGE_DIR}/${package_name}.zip"

  command -v zip >/dev/null 2>&1 || die "packaging requires zip"
  rm -rf "$package_root" "$archive"
  mkdir -p "$package_root"
  # CYBER9_OUTPUT controls the build path, but the launchers use a fixed name.
  local packaged_binary=cyber9
  if [ "$goos" = windows ]; then packaged_binary=cyber9.exe; fi
  cp "$binary" "$package_root/$packaged_binary"
  # The guardian start script is the official entry point: the page's one-click
  # update relies on it to relaunch the process after it exits; running the cyber9
  # binary directly means it never comes back up after an update. Ship only the one
  # matching the target OS.
  if [ "$goos" = "windows" ]; then
    cp start.bat "$package_root/"
  else
    cp start.sh "$package_root/"
    chmod +x "$package_root/start.sh"
  fi
  cp -R skills "$package_root/"
  cp -R wordlists "$package_root/"
  rm -rf "$package_root/wordlists/seclists" "$package_root/wordlists/upstream" "$package_root/wordlists/.cache"
  cp config.example.json "$package_root/"
  if [ -f README.md ]; then cp README.md "$package_root/"; fi
  (cd "$CYBER9_PACKAGE_DIR" && zip -q -r -9 "$(basename "$archive")" "$(basename "$package_root")")
  rm -rf "$package_root"
  ok "Release archive: $archive"
}

build_target() {
  target="$1"
  case "$target" in
    */*) ;;
    *) die "invalid target: $target (must be OS/ARCH)" ;;
  esac
  goos="${target%%/*}"
  goarch="${target##*/}"
  case "$goos" in
    linux|darwin|windows) ;;
    *) die "unsupported OS: $goos (supported: linux, darwin, windows)" ;;
  esac

  binary_name="cyber9"
  [ "$goos" = "windows" ] && binary_name="cyber9.exe"
  if [ -n "${CYBER9_OUTPUT:-}" ] && [ "$CYBER9_RELEASE" != "1" ]; then
    output="$CYBER9_OUTPUT"
  else
    output="${CYBER9_OUTPUT_DIR}/cyber9-${goos}-${goarch}/${binary_name}"
  fi
  mkdir -p "$(dirname "$output")"

  info "Compiling ${goos}/${goarch}, version ${CYBER9_BUILD_VERSION}${CYBER9_REVISION:+ (${CYBER9_REVISION:0:12})}"
  LDFLAGS="-s -w -buildid= -X main.version=${CYBER9_BUILD_VERSION}"
  [ -n "${CYBER9_REVISION:-}" ] && LDFLAGS="${LDFLAGS} -X main.revision=${CYBER9_REVISION}"
  GOSUMDB="$CYBER9_GOSUMDB" \
  CGO_ENABLED=0 \
  GOOS="$goos" \
  GOARCH="$goarch" \
  go build \
    -tags embedui \
    -trimpath \
    -ldflags "${LDFLAGS}" \
    -o "$output" \
    ./cmd/cyber9

  compress_binary "$output" "$goos"
  if command -v file >/dev/null 2>&1; then file "$output"; fi
  if [ "$CYBER9_PACKAGE" = "1" ]; then package_binary "$output" "$goos" "$goarch"; fi
  ok "Build complete: $output"
}

write_checksums() {
  [ "$CYBER9_PACKAGE" = "1" ] || return 0
  checksum_file="$CYBER9_PACKAGE_DIR/SHA256SUMS"
  if command -v sha256sum >/dev/null 2>&1; then
    (cd "$CYBER9_PACKAGE_DIR" && for archive in *.zip; do sha256sum "$archive"; done > "$(basename "$checksum_file")")
  elif command -v shasum >/dev/null 2>&1; then
    (cd "$CYBER9_PACKAGE_DIR" && for archive in *.zip; do shasum -a 256 "$archive"; done > "$(basename "$checksum_file")")
  else
    warn "Neither sha256sum nor shasum detected; skipping SHA256SUMS"
    return 0
  fi
  ok "Checksum file: $checksum_file"
}

mkdir -p "$CYBER9_OUTPUT_DIR"
if [ "$CYBER9_PACKAGE" = "1" ]; then mkdir -p "$CYBER9_PACKAGE_DIR"; fi

old_ifs="$IFS"
IFS=','
read -r -a targets <<< "$CYBER9_TARGETS"
IFS="$old_ifs"
[ "${#targets[@]}" -gt 0 ] || die "CYBER9_TARGETS must not be empty"
for target in "${targets[@]}"; do
  target="${target//[[:space:]]/}"
  [ -n "$target" ] || continue
  build_target "$target"
done

if [ "$CYBER9_PACKAGE" = "1" ]; then
  write_checksums
  info "Release packages generated in: $CYBER9_PACKAGE_DIR"
fi
