#!/bin/bash
# OpsPanel / 1Panel offline package upgrade script.
# Run as root from the extracted package directory:
#   /bin/bash upgrade.sh [-y]
set -Eeuo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
BLUE='\033[0;34m'
NC='\033[0m'

CURRENT_DIR=$(cd "$(dirname "$0")" && pwd)
CTL_FILE="/usr/local/bin/1pctl"
NON_INTERACTIVE=false

function is_true() {
    case "$1" in
        true|TRUE|True|1|y|Y|yes|YES|Yes)
            return 0
            ;;
        *)
            return 1
            ;;
    esac
}

function usage() {
    cat << 'EOF'
Usage: bash upgrade.sh [options]

Options:
  -y, --non-interactive, --yes   Do not prompt for confirmation.
  -h, --help                     Show this help.

The script reads BASE_DIR and runtime parameters from /usr/local/bin/1pctl,
backs up the current binaries, 1pctl, language files, GeoIP database, service
files and databases under ${BASE_DIR}/1panel/tmp/upgrade/<new-version>/original,
then replaces the program files and restarts the services. On failure it
restores the backup and starts the previous version again.
EOF
}

function parse_args() {
    if is_true "${PANEL_NON_INTERACTIVE:-}"; then
        NON_INTERACTIVE=true
    fi
    while [[ $# -gt 0 ]]; do
        case "$1" in
            -y|--yes|--non-interactive)
                NON_INTERACTIVE=true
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

function require_root() {
    if [[ $EUID -ne 0 ]]; then
        echo "Please run this script as root." >&2
        exit 1
    fi
}

function ctl_value() {
    local file=$1
    local key=$2
    awk -F= -v key="$key" '$1 == key { sub(/^[^=]*=/, ""); print; exit }' "$file"
}

function copy_file() {
    local mode=$1
    local src=$2
    local dst=$3
    cp -f "$src" "$dst" || return 1
    chmod "$mode" "$dst" || return 1
}

function replace_key() {
    local file=$1
    local key=$2
    local value=$3
    local tmp
    tmp=$(mktemp)
    KEY="$key" VALUE="$value" awk '
        BEGIN { key = ENVIRON["KEY"]; value = ENVIRON["VALUE"]; found = 0 }
        index($0, key "=") == 1 { print key "=" value; found = 1; next }
        { print }
        END { if (!found) print key "=" value }
    ' "$file" > "$tmp"
    mv "$tmp" "$file"
}

function init_language() {
    local lang
    lang=$(ctl_value "$CTL_FILE" "LANGUAGE" || true)
    if [[ -z "$lang" ]]; then
        lang="en"
    fi
    if [[ -f "${CURRENT_DIR}/lang/${lang}.sh" ]]; then
        # shellcheck disable=SC1090
        source "${CURRENT_DIR}/lang/${lang}.sh"
    elif [[ -f "/usr/local/bin/lang/${lang}.sh" ]]; then
        # shellcheck disable=SC1090
        source "/usr/local/bin/lang/${lang}.sh"
    else
        # shellcheck disable=SC1090
        source "${CURRENT_DIR}/lang/en.sh"
    fi
}

function log() {
    local timestamp
    timestamp=$(date +"%Y-%m-%d %H:%M:%S")
    echo -e "${BLUE}[1Panel ${timestamp} upgrade]: $*${NC}"
}

function log_ok() {
    local timestamp
    timestamp=$(date +"%Y-%m-%d %H:%M:%S")
    echo -e "${GREEN}[1Panel ${timestamp} upgrade]: $*${NC}"
}

function log_warn() {
    local timestamp
    timestamp=$(date +"%Y-%m-%d %H:%M:%S")
    echo -e "${YELLOW}[1Panel ${timestamp} upgrade]: $*${NC}"
}

function log_err() {
    local timestamp
    timestamp=$(date +"%Y-%m-%d %H:%M:%S")
    echo -e "${RED}[1Panel ${timestamp} upgrade]: $*${NC}" >&2
}

function service_action() {
    local action=$1
    local name="1panel-$2"
    case "$INIT_STYLE" in
        systemd)
            systemctl "$action" "${name}.service"
            ;;
        openrc)
            if command -v rc-service >/dev/null 2>&1; then
                rc-service "$name" "$action"
            else
                service "$name" "$action"
            fi
            ;;
        *)
            if [[ -x "/etc/init.d/$name" ]]; then
                "/etc/init.d/$name" "$action"
            else
                service "$name" "$action"
            fi
            ;;
    esac
}

function service_is_active() {
    local name="1panel-$1"
    case "$INIT_STYLE" in
        systemd)
            systemctl is-active --quiet "${name}.service"
            ;;
        *)
            if [[ -x "/etc/init.d/$name" ]]; then
                "/etc/init.d/$name" status >/dev/null 2>&1
            else
                service "$name" status >/dev/null 2>&1
            fi
            ;;
    esac
}

BACKUP_DONE=false
SERVICES_STOPPED=false
ROLLBACK_DONE=false
ORIGINAL_DIR=""

function rollback() {
    if [[ "$ROLLBACK_DONE" == true ]]; then
        return 0
    fi
    ROLLBACK_DONE=true
    if [[ "$BACKUP_DONE" == true ]]; then
        log_err "$TXT_UPGRADE_FAILED"
        service_action stop core >/dev/null 2>&1 || true
        service_action stop agent >/dev/null 2>&1 || true

        if [[ -f "$ORIGINAL_DIR/1panel-core" ]]; then
            copy_file 0755 "$ORIGINAL_DIR/1panel-core" /usr/local/bin/1panel-core || true
        fi
        if [[ -f "$ORIGINAL_DIR/1panel-agent" ]]; then
            copy_file 0755 "$ORIGINAL_DIR/1panel-agent" /usr/local/bin/1panel-agent || true
        fi
        if [[ -f "$ORIGINAL_DIR/1pctl" ]]; then
            copy_file 0755 "$ORIGINAL_DIR/1pctl" /usr/local/bin/1pctl || true
        fi
        if [[ -d "$ORIGINAL_DIR/lang" ]]; then
            rm -rf /usr/local/bin/lang
            cp -a "$ORIGINAL_DIR/lang" /usr/local/bin/lang || true
        fi
        if [[ -d "$ORIGINAL_DIR/db" ]]; then
            rm -rf "$DB_DIR"
            cp -a "$ORIGINAL_DIR/db" "$DB_DIR" || true
        fi
        if [[ -f "$ORIGINAL_DIR/GeoIP.mmdb" ]]; then
            mkdir -p "$RUN_BASE_DIR/geo"
            cp -a "$ORIGINAL_DIR/GeoIP.mmdb" "$RUN_BASE_DIR/geo/GeoIP.mmdb" || true
        fi
        if [[ -d "$ORIGINAL_DIR/resource-initscript" ]]; then
            rm -rf "$RUN_BASE_DIR/resource/initscript"
            mkdir -p "$RUN_BASE_DIR/resource"
            cp -a "$ORIGINAL_DIR/resource-initscript" "$RUN_BASE_DIR/resource/initscript" || true
        fi
        case "$INIT_STYLE" in
            systemd)
                if [[ -f "$ORIGINAL_DIR/1panel-core.service" ]]; then
                    cp -a "$ORIGINAL_DIR/1panel-core.service" /etc/systemd/system/1panel-core.service || true
                fi
                if [[ -f "$ORIGINAL_DIR/1panel-agent.service" ]]; then
                    cp -a "$ORIGINAL_DIR/1panel-agent.service" /etc/systemd/system/1panel-agent.service || true
                fi
                systemctl daemon-reload >/dev/null 2>&1 || true
                ;;
            *)
                if [[ -f "$ORIGINAL_DIR/services/1panel-core" ]]; then
                    cp -a "$ORIGINAL_DIR/services/1panel-core" /etc/init.d/1panel-core || true
                    chmod +x /etc/init.d/1panel-core || true
                fi
                if [[ -f "$ORIGINAL_DIR/services/1panel-agent" ]]; then
                    cp -a "$ORIGINAL_DIR/services/1panel-agent" /etc/init.d/1panel-agent || true
                    chmod +x /etc/init.d/1panel-agent || true
                fi
                ;;
        esac
        log "$TXT_UPGRADE_START_SERVICE"
        service_action start agent >/dev/null 2>&1 || true
        service_action start core >/dev/null 2>&1 || true
        log_warn "$TXT_UPGRADE_ROLLBACK_OK"
        return 0
    fi
    if [[ "$SERVICES_STOPPED" == true ]]; then
        service_action start agent >/dev/null 2>&1 || true
        service_action start core >/dev/null 2>&1 || true
    fi
}

function on_err() {
    local rc=$?
    trap - ERR
    rollback
    exit "$rc"
}

function die() {
    log_err "$*"
    trap - ERR
    rollback
    exit 1
}

function main() {
    parse_args "$@"
    require_root

    if [[ ! -f "$CTL_FILE" ]]; then
        echo -e "${RED}$TXT_UPGRADE_NO_INSTALL${NC}" >&2
        exit 1
    fi

    init_language

    local required_file
    for required_file in 1panel-core 1panel-agent 1pctl; do
        if [[ ! -f "${CURRENT_DIR}/${required_file}" ]]; then
            echo -e "${RED}$TXT_UPGRADE_PACKAGE_MISSING ${required_file}${NC}" >&2
            exit 1
        fi
    done
    local required_dir
    for required_dir in initscript lang; do
        if [[ ! -d "${CURRENT_DIR}/${required_dir}" ]]; then
            echo -e "${RED}$TXT_UPGRADE_PACKAGE_MISSING ./${required_dir}${NC}" >&2
            exit 1
        fi
    done

    local BASE_DIR
    BASE_DIR=$(ctl_value "$CTL_FILE" "BASE_DIR" || true)
    if [[ -z "$BASE_DIR" ]]; then
        echo -e "${RED}$TXT_UPGRADE_NO_INSTALL${NC}" >&2
        exit 1
    fi
    RUN_BASE_DIR="${BASE_DIR}/1panel"
    DB_DIR="${RUN_BASE_DIR}/db"

    local NEW_VERSION
    NEW_VERSION=$(ctl_value "${CURRENT_DIR}/1pctl" "ORIGINAL_VERSION" || true)
    if [[ -z "$NEW_VERSION" ]]; then
        NEW_VERSION="$TXT_UPGRADE_UNKNOWN_VERSION"
    fi

    if command -v systemctl >/dev/null 2>&1; then
        INIT_STYLE="systemd"
    elif [[ -f /etc/rc.common ]]; then
        INIT_STYLE="procd"
    elif [[ -f /sbin/openrc-run ]]; then
        INIT_STYLE="openrc"
    else
        INIT_STYLE="sysvinit"
    fi

    log "$TXT_UPGRADE_START"
    if [[ "$NON_INTERACTIVE" != true ]]; then
        local reply=""
        if ! read -r -p "$TXT_UPGRADE_CONFIRM ${NEW_VERSION}${TXT_UPGRADE_CONFIRM_SUFFIX}" reply; then
            reply=""
        fi
        case "$reply" in
            [Yy]|[Yy][Ee][Ss])
                ;;
            *)
                log "$TXT_UPGRADE_CANCEL"
                exit 0
                ;;
        esac
    fi

    log "$TXT_UPGRADE_STOP_SERVICE"
    SERVICES_STOPPED=true
    service_action stop core >/dev/null 2>&1 || true
    service_action stop agent >/dev/null 2>&1 || true

    ORIGINAL_DIR="${RUN_BASE_DIR}/tmp/upgrade/${NEW_VERSION}/original"
    log "$TXT_UPGRADE_BACKUP ${ORIGINAL_DIR}"
    rm -rf "${RUN_BASE_DIR}/tmp/upgrade/${NEW_VERSION}"
    mkdir -p "$ORIGINAL_DIR"
    cp -a /usr/local/bin/1panel-core "$ORIGINAL_DIR/1panel-core" || die "$TXT_UPGRADE_FAILED"
    cp -a /usr/local/bin/1panel-agent "$ORIGINAL_DIR/1panel-agent" || die "$TXT_UPGRADE_FAILED"
    cp -a "$CTL_FILE" "$ORIGINAL_DIR/1pctl" || die "$TXT_UPGRADE_FAILED"
    if [[ -d /usr/local/bin/lang ]]; then
        cp -a /usr/local/bin/lang "$ORIGINAL_DIR/lang" || die "$TXT_UPGRADE_FAILED"
    fi
    if [[ -d "$DB_DIR" ]]; then
        cp -a "$DB_DIR" "$ORIGINAL_DIR/db" || die "$TXT_UPGRADE_FAILED"
    fi
    if [[ -f "$RUN_BASE_DIR/geo/GeoIP.mmdb" ]]; then
        cp -a "$RUN_BASE_DIR/geo/GeoIP.mmdb" "$ORIGINAL_DIR/GeoIP.mmdb" || die "$TXT_UPGRADE_FAILED"
    fi
    if [[ -d "$RUN_BASE_DIR/resource/initscript" ]]; then
        cp -a "$RUN_BASE_DIR/resource/initscript" "$ORIGINAL_DIR/resource-initscript" || die "$TXT_UPGRADE_FAILED"
    fi
    case "$INIT_STYLE" in
        systemd)
            for svc in 1panel-core 1panel-agent; do
                if [[ -f "/etc/systemd/system/${svc}.service" ]]; then
                    cp -a "/etc/systemd/system/${svc}.service" "$ORIGINAL_DIR/${svc}.service" || die "$TXT_UPGRADE_FAILED"
                fi
            done
            ;;
        *)
            mkdir -p "$ORIGINAL_DIR/services"
            for svc in 1panel-core 1panel-agent; do
                if [[ -f "/etc/init.d/${svc}" ]]; then
                    cp -a "/etc/init.d/${svc}" "$ORIGINAL_DIR/services/${svc}" || die "$TXT_UPGRADE_FAILED"
                fi
            done
            ;;
    esac
    BACKUP_DONE=true

    log "$TXT_UPGRADE_COPY_FILES"
    copy_file 0755 "${CURRENT_DIR}/1panel-core" /usr/local/bin/1panel-core || die "$TXT_UPGRADE_FAILED"
    copy_file 0755 "${CURRENT_DIR}/1panel-agent" /usr/local/bin/1panel-agent || die "$TXT_UPGRADE_FAILED"
    ln -sf /usr/local/bin/1panel-core /usr/bin/1panel || die "$TXT_UPGRADE_FAILED"
    ln -sf /usr/local/bin/1panel-core /usr/bin/1panel-core || die "$TXT_UPGRADE_FAILED"
    ln -sf /usr/local/bin/1panel-agent /usr/bin/1panel-agent || die "$TXT_UPGRADE_FAILED"

    local tmp_ctl
    tmp_ctl=$(mktemp)
    cp "${CURRENT_DIR}/1pctl" "$tmp_ctl" || die "$TXT_UPGRADE_FAILED"
    local key old_value
    for key in BASE_DIR ORIGINAL_PORT ORIGINAL_USERNAME ORIGINAL_PASSWORD ORIGINAL_ENTRANCE LANGUAGE PANEL_EDITION; do
        old_value=$(ctl_value "$CTL_FILE" "$key" || true)
        if [[ -n "$old_value" ]]; then
            replace_key "$tmp_ctl" "$key" "$old_value" || die "$TXT_UPGRADE_FAILED"
        fi
    done
    replace_key "$tmp_ctl" "ORIGINAL_VERSION" "$NEW_VERSION" || die "$TXT_UPGRADE_FAILED"
    grep -v '^CHANGE_USER_INFO=' "$tmp_ctl" > "${tmp_ctl}.tmp" || true
    mv "${tmp_ctl}.tmp" "$tmp_ctl"
    copy_file 0755 "$tmp_ctl" "$CTL_FILE" || die "$TXT_UPGRADE_FAILED"
    rm -f "$tmp_ctl" "${tmp_ctl}.tmp"
    ln -sf /usr/local/bin/1pctl /usr/bin/1pctl || die "$TXT_UPGRADE_FAILED"

    mkdir -p /usr/local/bin/lang
    cp -f "${CURRENT_DIR}"/lang/*.sh /usr/local/bin/lang/ || die "$TXT_UPGRADE_FAILED"
    chmod 0644 /usr/local/bin/lang/*.sh || die "$TXT_UPGRADE_FAILED"

    if [[ -f "${CURRENT_DIR}/GeoIP.mmdb" ]]; then
        mkdir -p "$RUN_BASE_DIR/geo"
        copy_file 0644 "${CURRENT_DIR}/GeoIP.mmdb" "$RUN_BASE_DIR/geo/GeoIP.mmdb" || die "$TXT_UPGRADE_FAILED"
    else
        log_warn "$TXT_GEOIP_MISSING"
    fi

    case "$INIT_STYLE" in
        systemd)
            copy_file 0644 "${CURRENT_DIR}/initscript/1panel-core.service" /etc/systemd/system/1panel-core.service || die "$TXT_UPGRADE_FAILED"
            copy_file 0644 "${CURRENT_DIR}/initscript/1panel-agent.service" /etc/systemd/system/1panel-agent.service || die "$TXT_UPGRADE_FAILED"
            systemctl daemon-reload || die "$TXT_UPGRADE_FAILED"
            systemctl enable 1panel-agent.service 1panel-core.service >/dev/null 2>&1 || true
            ;;
        procd)
            copy_file 0755 "${CURRENT_DIR}/initscript/1panel-core.procd" /etc/init.d/1panel-core || die "$TXT_UPGRADE_FAILED"
            copy_file 0755 "${CURRENT_DIR}/initscript/1panel-agent.procd" /etc/init.d/1panel-agent || die "$TXT_UPGRADE_FAILED"
            /etc/init.d/1panel-core enable >/dev/null 2>&1 || true
            /etc/init.d/1panel-agent enable >/dev/null 2>&1 || true
            ;;
        openrc)
            copy_file 0755 "${CURRENT_DIR}/initscript/1panel-core.openrc" /etc/init.d/1panel-core || die "$TXT_UPGRADE_FAILED"
            copy_file 0755 "${CURRENT_DIR}/initscript/1panel-agent.openrc" /etc/init.d/1panel-agent || die "$TXT_UPGRADE_FAILED"
            rc-update add 1panel-core default >/dev/null 2>&1 || true
            rc-update add 1panel-agent default >/dev/null 2>&1 || true
            ;;
        sysvinit)
            copy_file 0755 "${CURRENT_DIR}/initscript/1panel-core.init" /etc/init.d/1panel-core || die "$TXT_UPGRADE_FAILED"
            copy_file 0755 "${CURRENT_DIR}/initscript/1panel-agent.init" /etc/init.d/1panel-agent || die "$TXT_UPGRADE_FAILED"
            /etc/init.d/1panel-core enable >/dev/null 2>&1 || true
            /etc/init.d/1panel-agent enable >/dev/null 2>&1 || true
            ;;
    esac

    mkdir -p "$RUN_BASE_DIR/resource"
    rm -rf "$RUN_BASE_DIR/resource/initscript"
    cp -r "${CURRENT_DIR}/initscript" "$RUN_BASE_DIR/resource/" || die "$TXT_UPGRADE_FAILED"

    if [[ -f "${CURRENT_DIR}/appstore.tar.gz" ]]; then
        mkdir -p "$RUN_BASE_DIR/resource/offline"
        cp -f "${CURRENT_DIR}/appstore.tar.gz" "$RUN_BASE_DIR/resource/offline/" || die "$TXT_UPGRADE_FAILED"
    fi

    log "$TXT_UPGRADE_START_SERVICE"
    service_action start agent || die "$TXT_UPGRADE_FAILED"
    service_action start core || die "$TXT_UPGRADE_FAILED"

    local ready=false
    local i
    for i in $(seq 1 30); do
        if service_is_active agent && service_is_active core && [[ -e /etc/1panel/agent.sock ]]; then
            ready=true
            break
        fi
        sleep 1
    done
    if [[ "$ready" != true ]]; then
        log_warn "$TXT_UPGRADE_SERVICE_NOT_READY"
    fi

    log_ok "$TXT_UPGRADE_SUCCESS ${NEW_VERSION}"
}

trap on_err ERR
main "$@"
