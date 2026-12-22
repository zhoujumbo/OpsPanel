#!/bin/bash
# OpsPanel local source package builder.
# Builds frontend + core + agent for linux and assembles an offline install
# package compatible with the official 1Panel v2 release layout:
#   1panel-<version>-linux-<arch>/
#     1panel-core 1panel-agent 1pctl install.sh upgrade.sh
#     GeoIP.mmdb initscript/ lang/ 1panel-core.service 1panel-agent.service
#     [appstore.tar.gz] [docker/] [iptables-deb/]
set -Eeuo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
BLUE='\033[0;34m'
NC='\033[0m'

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
ROOT_DIR=$(cd "${SCRIPT_DIR}/.." && pwd)
PACKAGE_SRC_DIR="${SCRIPT_DIR}/package"

VERSION="${PANEL_VERSION:-${VERSION:-}}"
ARCH="${PANEL_ARCH:-${ARCH:-}}"
BUILD_MODE="${PANEL_BUILD_MODE:-${BUILD_MODE:-stable}}"
BUILD_OFFLINE="${PANEL_BUILD_OFFLINE:-${BUILD_OFFLINE:-false}}"
SKIP_FRONTEND="${SKIP_FRONTEND:-false}"
OUTPUT_DIR="${OUTPUT_DIR:-${ROOT_DIR}/build/deploy}"
GEOIP_PATH="${GEOIP_PATH:-}"
GEOIP_URL="${PANEL_GEOIP_URL:-https://resource.fit2cloud.com/1panel/resource/geo/GeoIP.mmdb}"
ALLOW_MISSING_GEOIP="${ALLOW_MISSING_GEOIP:-false}"
APPSTORE_TAR="${APPSTORE_TAR:-}"
DOCKER_BUNDLE_DIR="${DOCKER_BUNDLE_DIR:-}"
IPTABLES_DEB_DIR="${IPTABLES_DEB_DIR:-}"
PUBLISH_REPO="${PUBLISH_REPO:-false}"
REPO_CHANNEL="${REPO_CHANNEL:-stable}"
KEEP_WORK="${KEEP_WORK:-false}"

function is_true() {
    case "${1:-}" in
        true|TRUE|True|1|y|Y|yes|YES|Yes)
            return 0
            ;;
        *)
            return 1
            ;;
    esac
}

function die() {
    echo -e "${RED}[deploy/build] $*${NC}" >&2
    exit 1
}

function info() {
    echo -e "${BLUE}[deploy/build] $*${NC}"
}

function warn() {
    echo -e "${YELLOW}[deploy/build] $*${NC}" >&2
}

function ok() {
    echo -e "${GREEN}[deploy/build] $*${NC}"
}

function has_cmd() {
    command -v "$1" >/dev/null 2>&1
}

function usage() {
    cat << 'EOF'
Usage: bash deploy/build.sh [options]

Options:
  --version <v>             Release version, for example v2.6.1 (default: deploy/VERSION).
  --arch <arch>             Target arch: amd64, arm64, armv7, ppc64le, s390x, riscv64.
                            Default: detected from host uname -m.
  --mode <stable|dev>       Value written into embedded base.mode of core/agent config
                            (default: stable; use dev for development builds).
  --offline                 Set embedded base.is_offline=true so the panel skips online update checks.
  --skip-frontend           Reuse existing frontend/core/cmd/server/web assets.
  --geoip <path>            Use a local GeoIP.mmdb instead of downloading/caching it.
  --appstore <tar.gz>       Bundle an offline App Store archive as appstore.tar.gz.
  --docker-bundle <dir>     Bundle an offline Docker directory (bin/, service/, conf/).
  --iptables-deb <dir>      Bundle iptables-deb/ for offline installation (see install.sh).
  --output-dir <dir>        Output directory (default: build/deploy).
  --repo                    Also write an online-install repository layout:
                            <output>/repo/<channel>/<version>/release/ + latest.
  --repo-channel <name>     Channel for --repo: stable (default) or dev.
  --keep-work               Keep the temporary staging directory for inspection.
  --allow-missing-geoip     Do not fail when GeoIP.mmdb is neither provided nor downloadable.
  -h, --help                Show this help.

Environment variables:
  PANEL_VERSION / VERSION, PANEL_ARCH / ARCH, PANEL_BUILD_MODE, PANEL_BUILD_OFFLINE,
  SKIP_FRONTEND, GEOIP_PATH, PANEL_GEOIP_URL, ALLOW_MISSING_GEOIP, APPSTORE_TAR,
  DOCKER_BUNDLE_DIR, IPTABLES_DEB_DIR, OUTPUT_DIR, PUBLISH_REPO, REPO_CHANNEL, KEEP_WORK.
EOF
}

function parse_args() {
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --version)
                [[ $# -ge 2 ]] || die "Option $1 requires a value"
                VERSION="$2"
                shift
                ;;
            --arch)
                [[ $# -ge 2 ]] || die "Option $1 requires a value"
                ARCH="$2"
                shift
                ;;
            --mode)
                [[ $# -ge 2 ]] || die "Option $1 requires a value"
                BUILD_MODE="$2"
                shift
                ;;
            --offline)
                BUILD_OFFLINE=true
                ;;
            --skip-frontend)
                SKIP_FRONTEND=true
                ;;
            --geoip)
                [[ $# -ge 2 ]] || die "Option $1 requires a value"
                GEOIP_PATH="$2"
                shift
                ;;
            --appstore)
                [[ $# -ge 2 ]] || die "Option $1 requires a value"
                APPSTORE_TAR="$2"
                shift
                ;;
            --docker-bundle)
                [[ $# -ge 2 ]] || die "Option $1 requires a value"
                DOCKER_BUNDLE_DIR="$2"
                shift
                ;;
            --iptables-deb)
                [[ $# -ge 2 ]] || die "Option $1 requires a value"
                IPTABLES_DEB_DIR="$2"
                shift
                ;;
            --output-dir)
                [[ $# -ge 2 ]] || die "Option $1 requires a value"
                OUTPUT_DIR="$2"
                shift
                ;;
            --repo)
                PUBLISH_REPO=true
                ;;
            --repo-channel)
                [[ $# -ge 2 ]] || die "Option $1 requires a value"
                REPO_CHANNEL="$2"
                shift
                ;;
            --keep-work)
                KEEP_WORK=true
                ;;
            --allow-missing-geoip)
                ALLOW_MISSING_GEOIP=true
                ;;
            -h|--help)
                usage
                exit 0
                ;;
            *)
                echo "Unsupported option: $1" >&2
                usage >&2
                exit 1
                ;;
        esac
        shift
    done
}

parse_args "$@"

if [[ -z "$VERSION" && -f "${SCRIPT_DIR}/VERSION" ]]; then
    VERSION=$(tr -d '\r\n[:space:]' < "${SCRIPT_DIR}/VERSION")
fi
[[ -n "$VERSION" ]] || die "VERSION is empty. Set PANEL_VERSION or write deploy/VERSION"
[[ "$VERSION" == v* ]] || VERSION="v${VERSION}"
[[ "$VERSION" =~ ^v[0-9][0-9A-Za-z._-]*$ ]] || die "Invalid version: ${VERSION}"

case "$BUILD_MODE" in
    stable|dev)
        ;;
    *)
        die "Invalid mode: ${BUILD_MODE}. Supported values: stable, dev"
        ;;
esac

if is_true "$BUILD_OFFLINE"; then
    BUILD_OFFLINE=true
else
    BUILD_OFFLINE=false
fi
case "$REPO_CHANNEL" in
    stable|dev)
        ;;
    *)
        die "Invalid repo channel: ${REPO_CHANNEL}. Supported values: stable, dev"
        ;;
esac

if [[ -z "$ARCH" ]]; then
    has_cmd uname || die "uname is required when --arch is not provided"
    ARCH=$(uname -m)
fi
case "$ARCH" in
    amd64|x86_64)
        ARCH="amd64"
        GOARCH="amd64"
        GOARM=""
        ;;
    arm64|aarch64)
        ARCH="arm64"
        GOARCH="arm64"
        GOARM=""
        ;;
    armv7|armv7l)
        ARCH="armv7"
        GOARCH="arm"
        GOARM="7"
        ;;
    ppc64le)
        ARCH="ppc64le"
        GOARCH="ppc64le"
        GOARM=""
        ;;
    s390x)
        ARCH="s390x"
        GOARCH="s390x"
        GOARM=""
        ;;
    riscv64)
        ARCH="riscv64"
        GOARCH="riscv64"
        GOARM=""
        ;;
    *)
        die "Unsupported arch: ${ARCH}. Supported: amd64, arm64, armv7, ppc64le, s390x, riscv64"
        ;;
esac

[[ -d "$PACKAGE_SRC_DIR" ]] || die "Package source directory not found: ${PACKAGE_SRC_DIR}"
has_cmd go || die "go is required to build core and agent"
has_cmd tar || die "tar is required"
if ! is_true "$SKIP_FRONTEND"; then
    has_cmd npm || die "npm is required unless --skip-frontend / SKIP_FRONTEND=true is set"
fi

mkdir -p "$OUTPUT_DIR"
OUTPUT_DIR=$(cd "$OUTPUT_DIR" && pwd)
WORK_DIR=$(mktemp -d "${TMPDIR:-/tmp}/opspanel-build.XXXXXX")
STAGE_DIR="${WORK_DIR}/stage"
PKG_DIR_NAME="1panel-${VERSION}-linux-${ARCH}"
PKG_DIR="${STAGE_DIR}/${PKG_DIR_NAME}"
TAR_NAME="1panel-${VERSION}-linux-${ARCH}.tar.gz"
TAR_PATH="${OUTPUT_DIR}/${TAR_NAME}"

CONF_INDEX=0
CONF_FILES=()
CONF_BACKUPS=()

function patch_embedded_conf() {
    local file=$1
    local backup="${WORK_DIR}/conf-${CONF_INDEX}.bak"
    local tmp
    tmp=$(mktemp)
    awk -v mode="$BUILD_MODE" -v offline="$BUILD_OFFLINE" '
        /^  mode:/ {
            print "  mode: " mode
            next
        }
        /^  is_offline:/ {
            if (offline == "true") {
                print "  is_offline: true"
            } else {
                print
            }
            next
        }
        { print }
    ' "$file" > "$tmp"
    cp "$file" "$backup"
    CONF_FILES+=("$file")
    CONF_BACKUPS+=("$backup")
    CONF_INDEX=$((CONF_INDEX + 1))
    mv "$tmp" "$file"
}

function restore_embedded_conf() {
    local i
    if [[ ${#CONF_FILES[@]} -eq 0 ]]; then
        return 0
    fi
    for i in "${!CONF_FILES[@]}"; do
        cp "${CONF_BACKUPS[$i]}" "${CONF_FILES[$i]}"
    done
    CONF_FILES=()
    CONF_BACKUPS=()
}

function cleanup() {
    local rc=$?
    trap - EXIT
    restore_embedded_conf
    if ! is_true "$KEEP_WORK"; then
        rm -rf "$WORK_DIR"
    else
        echo "Build work directory kept: ${WORK_DIR}" >&2
    fi
    exit "$rc"
}

trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

function file_sha256() {
    local file=$1
    if has_cmd sha256sum; then
        sha256sum "$file" | awk '{print $1}'
    elif has_cmd shasum; then
        shasum -a 256 "$file" | awk '{print $1}'
    else
        die "sha256sum or shasum is required"
    fi
}

goarm_info=""
if [[ -n "$GOARM" ]]; then
    goarm_info=", GOARM=${GOARM}"
fi
info "OpsPanel package build"
info "  root:    ${ROOT_DIR}"
info "  version: ${VERSION}"
info "  arch:    ${ARCH} (GOARCH=${GOARCH}${goarm_info})"
info "  mode:    ${BUILD_MODE} (is_offline=${BUILD_OFFLINE})"
info "  output:  ${OUTPUT_DIR}"

info "Step 1/5: build frontend"
if is_true "$SKIP_FRONTEND"; then
    info "Skipping frontend build (--skip-frontend)"
else
    (
        cd "${ROOT_DIR}/frontend"
        if [[ ! -d node_modules ]]; then
            npm install
        fi
        npm run build:pro
    ) || die "Frontend build failed"
fi
[[ -f "${ROOT_DIR}/core/cmd/server/web/index.html" ]] || die "Frontend build output missing: core/cmd/server/web/index.html"
[[ -d "${ROOT_DIR}/core/cmd/server/web/assets" ]] || die "Frontend build output missing: core/cmd/server/web/assets (run without --skip-frontend first)"

info "Step 2/5: prepare embedded VM helper binaries"
bash "${ROOT_DIR}/agent/utils/vm/helper/prepare.sh" || die "Failed to prepare agent VM helper binaries"

info "Step 3/5: compile core and agent"
if [[ "$BUILD_MODE" != "dev" || "$BUILD_OFFLINE" == "true" ]]; then
    patch_embedded_conf "${ROOT_DIR}/core/cmd/server/conf/app.yaml"
    patch_embedded_conf "${ROOT_DIR}/agent/cmd/server/conf/app.yaml"
fi
mkdir -p "${PKG_DIR}"
build_env=(CGO_ENABLED=0 GOOS=linux GOARCH="${GOARCH}")
if [[ -n "$GOARM" ]]; then
    build_env+=(GOARM="${GOARM}")
fi
(
    cd "${ROOT_DIR}/core"
    env "${build_env[@]}" go build -buildvcs=false -trimpath -ldflags '-s -w' -o "${PKG_DIR}/1panel-core" ./cmd/server
) || die "1panel-core build failed"
(
    cd "${ROOT_DIR}/agent"
    env "${build_env[@]}" go build -buildvcs=false -trimpath -ldflags '-s -w' -o "${PKG_DIR}/1panel-agent" ./cmd/server
) || die "1panel-agent build failed"
restore_embedded_conf

info "Step 4/5: assemble package"
mkdir -p "${PKG_DIR}/initscript" "${PKG_DIR}/lang"
cp "${PACKAGE_SRC_DIR}/install.sh" "${PKG_DIR}/install.sh"
cp "${PACKAGE_SRC_DIR}/upgrade.sh" "${PKG_DIR}/upgrade.sh"
cp "${PACKAGE_SRC_DIR}/1panel-core.service" "${PKG_DIR}/1panel-core.service"
cp "${PACKAGE_SRC_DIR}/1panel-agent.service" "${PKG_DIR}/1panel-agent.service"
cp -R "${PACKAGE_SRC_DIR}/initscript/." "${PKG_DIR}/initscript/"
cp -R "${PACKAGE_SRC_DIR}/lang/." "${PKG_DIR}/lang/"

tmp_ctl=$(mktemp)
sed "s/^ORIGINAL_VERSION=.*/ORIGINAL_VERSION=${VERSION}/" "${PACKAGE_SRC_DIR}/1pctl" > "$tmp_ctl"
mv "$tmp_ctl" "${PKG_DIR}/1pctl"
chmod 0755 "${PKG_DIR}/1panel-core" "${PKG_DIR}/1panel-agent" "${PKG_DIR}/1pctl" "${PKG_DIR}/install.sh" "${PKG_DIR}/upgrade.sh"
chmod 0644 "${PKG_DIR}/initscript"/* "${PKG_DIR}/lang"/*.sh "${PKG_DIR}/1panel-core.service" "${PKG_DIR}/1panel-agent.service"

if [[ -n "$GEOIP_PATH" ]]; then
    [[ -f "$GEOIP_PATH" ]] || die "GEOIP_PATH not found: ${GEOIP_PATH}"
    install -m 0644 "$GEOIP_PATH" "${PKG_DIR}/GeoIP.mmdb"
else
    CACHE_DIR="${ROOT_DIR}/build/cache"
    CACHED_GEOIP="${CACHE_DIR}/GeoIP.mmdb"
    if [[ ! -s "$CACHED_GEOIP" ]]; then
        if is_true "$ALLOW_MISSING_GEOIP"; then
            warn "GeoIP.mmdb not bundled (ALLOW_MISSING_GEOIP=true)"
        else
            has_cmd curl || die "curl is required to download GeoIP.mmdb; pass --geoip or set ALLOW_MISSING_GEOIP=true"
            mkdir -p "$CACHE_DIR"
            info "Downloading GeoIP.mmdb from ${GEOIP_URL}"
            rm -f "${CACHED_GEOIP}.download"
            curl -fL --retry 3 --retry-delay 2 --connect-timeout 15 --max-time 600 \
                -o "${CACHED_GEOIP}.download" "$GEOIP_URL" \
                || die "Failed to download GeoIP.mmdb; pass --geoip, set PANEL_GEOIP_URL, or set ALLOW_MISSING_GEOIP=true"
            mv "${CACHED_GEOIP}.download" "$CACHED_GEOIP"
            [[ -s "$CACHED_GEOIP" ]] || die "Downloaded GeoIP.mmdb is empty"
        fi
    fi
    if [[ -s "$CACHED_GEOIP" ]]; then
        install -m 0644 "$CACHED_GEOIP" "${PKG_DIR}/GeoIP.mmdb"
    fi
fi

if [[ -n "$APPSTORE_TAR" ]]; then
    [[ -f "$APPSTORE_TAR" ]] || die "APPSTORE_TAR not found: ${APPSTORE_TAR}"
    install -m 0644 "$APPSTORE_TAR" "${PKG_DIR}/appstore.tar.gz"
fi
if [[ -n "$DOCKER_BUNDLE_DIR" ]]; then
    [[ -d "$DOCKER_BUNDLE_DIR" ]] || die "DOCKER_BUNDLE_DIR not found: ${DOCKER_BUNDLE_DIR}"
    cp -R "$DOCKER_BUNDLE_DIR" "${PKG_DIR}/docker"
fi
if [[ -n "$IPTABLES_DEB_DIR" ]]; then
    [[ -d "$IPTABLES_DEB_DIR" ]] || die "IPTABLES_DEB_DIR not found: ${IPTABLES_DEB_DIR}"
    cp -R "$IPTABLES_DEB_DIR" "${PKG_DIR}/iptables-deb"
fi

info "Step 5/5: create tarball and checksums"
rm -f "$TAR_PATH"
tar -C "$STAGE_DIR" -czf "$TAR_PATH" "$PKG_DIR_NAME"
PACKAGE_HASH=$(file_sha256 "$TAR_PATH")

checksum_tmp=$(mktemp)
if [[ -f "${OUTPUT_DIR}/checksums.txt" ]]; then
    awk -v name="$TAR_NAME" '$2 != name' "${OUTPUT_DIR}/checksums.txt" > "$checksum_tmp" || true
fi
printf '%s  %s\n' "$PACKAGE_HASH" "$TAR_NAME" >> "$checksum_tmp"
mv "$checksum_tmp" "${OUTPUT_DIR}/checksums.txt"

if is_true "$PUBLISH_REPO"; then
    REPO_ROOT="${OUTPUT_DIR}/repo"
    REPO_RELEASE_DIR="${REPO_ROOT}/${REPO_CHANNEL}/${VERSION}/release"
    mkdir -p "$REPO_RELEASE_DIR"
    cp "$TAR_PATH" "${REPO_RELEASE_DIR}/${TAR_NAME}"
    printf '%s  %s\n' "$PACKAGE_HASH" "$TAR_NAME" > "${REPO_RELEASE_DIR}/checksums.txt"
    printf '%s\n' "$VERSION" > "${REPO_ROOT}/${REPO_CHANNEL}/latest"
    info "Published online-install repo layout: ${REPO_ROOT}"
    info "  Serve it with e.g.: cd ${REPO_ROOT} && python3 -m http.server 8000"
    info "  Then install with:  PANEL_PACKAGE_BASE_URL=http://<host>:8000 bash deploy/quick_start.sh"
fi

ok "Package built successfully"
echo "  tarball:  ${TAR_PATH}"
echo "  checksums: ${OUTPUT_DIR}/checksums.txt"
echo "  sha256:   ${PACKAGE_HASH}"
if has_cmd du; then
    echo "  size:     $(du -h "$TAR_PATH" | awk '{print $1}')"
fi
echo
echo "Offline install on the target Linux host (as root):"
echo "  cp ${TAR_PATH} /tmp/ && cd /tmp"
echo "  tar zxvf ${TAR_NAME} && cd ${PKG_DIR_NAME}"
echo "  /bin/bash install.sh"
echo
echo "Offline upgrade on an existing installation:"
echo "  cd ${PKG_DIR_NAME} && /bin/bash upgrade.sh"
echo
echo "Online install from this package:"
echo "  PANEL_PACKAGE_FILE=${TAR_PATH} /bin/bash deploy/quick_start.sh --non-interactive ..."
echo "  or build with --repo, serve <output>/repo, then set PANEL_PACKAGE_BASE_URL=http://<host>:<port>"
