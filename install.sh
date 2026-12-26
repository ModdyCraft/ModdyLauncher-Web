#!/usr/bin/env bash
# ==============================================================================
# ModdyLauncher Installer & Updater (Linux & macOS)
# Official URL: https://moddycraft.github.io/ModdyLauncher-Web/install.sh
# Repository:   https://github.com/ModdyCraft/ModdyLauncher
#
# Usage:
#   curl -fsSL https://moddycraft.github.io/ModdyLauncher-Web/install.sh | bash
# ==============================================================================

set -euo pipefail

REPO="ModdyCraft/ModdyLauncher"
API_URL="https://api.github.com/repos/${REPO}/releases/latest"
RELEASES_URL="https://github.com/${REPO}/releases"
VERSION_FILE_NAME=".moddylauncher-version"

CUSTOM_DIR=""
AUTO_YES=0
FORCE_INSTALL=0
TMP_DIR=""
SUDO_PREFIX=""
IS_FRESH_INSTALL=1
DETECTED_BIN=""
SYMLINK_PATH=""
DESKTOP_FILE=""

# ------------------------------------------------------------------------------
# Output helpers
# ------------------------------------------------------------------------------
if [ -t 1 ]; then
  C_RESET="\033[0m"
  C_BOLD="\033[1m"
  C_BLUE="\033[38;5;33m"
  C_GREEN="\033[38;5;40m"
  C_YELLOW="\033[38;5;214m"
  C_RED="\033[38;5;196m"
else
  C_RESET="" C_BOLD="" C_BLUE="" C_GREEN="" C_YELLOW="" C_RED=""
fi

info()    { printf "%b[info]%b %s\n" "${C_BLUE}${C_BOLD}" "${C_RESET}" "$*"; }
success() { printf "%b[ok]%b   %s\n" "${C_GREEN}${C_BOLD}" "${C_RESET}" "$*"; }
warn()    { printf "%b[warn]%b %s\n" "${C_YELLOW}${C_BOLD}" "${C_RESET}" "$*"; }
error()   { printf "%b[err]%b  %s\n" "${C_RED}${C_BOLD}" "${C_RESET}" "$*" >&2; }
die()     { error "$*"; exit 1; }

cleanup() {
  if [ -n "${TMP_DIR}" ] && [ -d "${TMP_DIR}" ]; then
    rm -rf "${TMP_DIR}"
  fi
}
trap cleanup EXIT

usage() {
  cat <<EOF
ModdyLauncher Installer & Updater (Linux & macOS)

Usage:
  curl -fsSL https://moddycraft.github.io/ModdyLauncher-Web/install.sh | bash
  curl -fsSL https://moddycraft.github.io/ModdyLauncher-Web/install.sh | bash -s -- [OPTIONS]

Options:
  --dir <path>   Custom installation directory
  --force        Reinstall even if already on the latest version
  -y, --yes      Accept prompts automatically (non-interactive)
  -h, --help     Show this help message
EOF
}

parse_args() {
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --dir)
        [ "$#" -ge 2 ] || die "Missing value for --dir"
        CUSTOM_DIR="$2"
        shift 2
        ;;
      --force)
        FORCE_INSTALL=1
        shift
        ;;
      -y|--yes)
        AUTO_YES=1
        shift
        ;;
      -h|--help)
        usage
        exit 0
        ;;
      *)
        die "Unknown option: $1 (use --help for usage)"
        ;;
    esac
  done
}

prompt_read() {
  local prompt_msg="$1"
  local reply=""
  if [ "${AUTO_YES}" -eq 1 ]; then
    printf "%s [auto: y]\n" "${prompt_msg}" >&2
    printf "y"
    return 0
  fi
  if [ -r /dev/tty ]; then
    printf "%s " "${prompt_msg}" >/dev/tty
    IFS= read -r reply </dev/tty || reply=""
  else
    printf "%s " "${prompt_msg}" >&2
    IFS= read -r reply || reply=""
  fi
  printf "%s" "${reply}"
}

confirm_yes_no() {
  local prompt_msg="$1"
  local default_ans="${2:-n}"
  local reply
  reply="$(prompt_read "${prompt_msg}")"
  [ -z "${reply}" ] && reply="${default_ans}"
  case "${reply}" in
    y|Y|yes|YES|s|S|si|SI) return 0 ;;
    *) return 1 ;;
  esac
}

require_cmd() {
  command -v "$1" >/dev/null 2>&1 || die "Required tool '$1' is not installed. Please install '$1' and try again."
}

normalize_version() {
  printf "%s" "$1" | sed 's/^[vV]//' | tr -d '[:space:]\r'
}

# ------------------------------------------------------------------------------
# 1. OS & Architecture Detection
# ------------------------------------------------------------------------------
detect_platform() {
  local raw_os raw_arch
  raw_os="$(uname -s)"
  raw_arch="$(uname -m)"

  case "${raw_os}" in
    Linux)  OS="linux" ;;
    Darwin) OS="macos" ;;
    *)      die "Unsupported OS '${raw_os}'. On Windows, run: irm https://moddycraft.github.io/ModdyLauncher-Web/install.ps1 | iex" ;;
  esac

  case "${raw_arch}" in
    x86_64|amd64)  ARCH="x64" ;;
    arm64|aarch64) ARCH="arm64" ;;
    *)             die "Unsupported CPU architecture: ${raw_arch}." ;;
  esac

  info "Detected platform: ${OS} (${ARCH})"
}

# ------------------------------------------------------------------------------
# 2. Latest Release & Version Check
# ------------------------------------------------------------------------------
fetch_latest_release() {
  info "Checking latest ModdyLauncher release from GitHub..."

  local http_code
  TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/moddylauncher-install.XXXXXX")"
  local json_file="${TMP_DIR}/release.json"

  http_code="$(curl -sSL -w "%{http_code}" \
    -H "Accept: application/vnd.github+json" \
    -H "User-Agent: ModdyLauncher-Installer" \
    -o "${json_file}" \
    "${API_URL}" || printf "000")"

  if [ "${http_code}" = "403" ] || [ "${http_code}" = "429" ]; then
    die "GitHub API rate limit reached (HTTP ${http_code}). Please try again later or download manually from ${RELEASES_URL}"
  elif [ "${http_code}" != "200" ]; then
    die "Failed to fetch release metadata from GitHub (HTTP ${http_code}). Check your internet connection or visit ${RELEASES_URL}"
  fi

  if command -v jq >/dev/null 2>&1; then
    LATEST_TAG="$(jq -r '.tag_name // empty' "${json_file}")"
    ASSET_URL="$(jq -r --arg os "${OS}" --arg arch "${ARCH}" '
      .assets[]
      | select((.name | ascii_downcase | contains($os)) and (.name | ascii_downcase | contains($arch)) and (.name | ascii_downcase | endswith(".tar.gz")))
      | .browser_download_url
    ' "${json_file}" | head -n 1)"
    ASSET_NAME="$(jq -r --arg os "${OS}" --arg arch "${ARCH}" '
      .assets[]
      | select((.name | ascii_downcase | contains($os)) and (.name | ascii_downcase | contains($arch)) and (.name | ascii_downcase | endswith(".tar.gz")))
      | .name
    ' "${json_file}" | head -n 1)"
  elif command -v python3 >/dev/null 2>&1; then
    local py_out
    py_out="$(python3 - "${json_file}" "${OS}" "${ARCH}" <<'PYEOF'
import json, sys
with open(sys.argv[1], "r", encoding="utf-8") as f:
    data = json.load(f)
tag = data.get("tag_name", "")
os_key, arch_key = sys.argv[2].lower(), sys.argv[3].lower()
url, name = "", ""
for a in data.get("assets", []):
    n = a.get("name", "")
    nl = n.lower()
    if os_key in nl and arch_key in nl and nl.endswith(".tar.gz"):
        url = a.get("browser_download_url", "")
        name = n
        break
print(tag)
print(name)
print(url)
PYEOF
)"
    LATEST_TAG="$(printf "%s\n" "${py_out}" | sed -n '1p')"
    ASSET_NAME="$(printf "%s\n" "${py_out}" | sed -n '2p')"
    ASSET_URL="$(printf "%s\n" "${py_out}" | sed -n '3p')"
  else
    LATEST_TAG="$(grep -m1 '"tag_name"' "${json_file}" | sed -E 's/.*"tag_name"[[:space:]]*:[[:space:]]*"([^"]+)".*/\1/')"
    ASSET_URL="$(grep -oE '"browser_download_url"[[:space:]]*:[[:space:]]*"[^"]+"' "${json_file}" \
      | sed -E 's/.*"([^"]+)"$/\1/' \
      | grep -i "${OS}" | grep -i "${ARCH}" | grep -i '\.tar\.gz$' | head -n 1 || true)"
    ASSET_NAME="$(basename "${ASSET_URL}")"
  fi

  [ -n "${LATEST_TAG}" ] || die "Could not parse latest release version from GitHub API."
  if [ -z "${ASSET_URL}" ]; then
    die "No portable .tar.gz release asset found for ${OS}-${ARCH} in ${LATEST_TAG}. Visit ${RELEASES_URL} for available builds."
  fi

  LATEST_VERSION="$(normalize_version "${LATEST_TAG}")"
  info "Latest release: ${LATEST_TAG} (${ASSET_NAME})"
}

resolve_install_dir() {
  if [ -n "${CUSTOM_DIR}" ]; then
    INSTALL_DIR="${CUSTOM_DIR}"
    return 0
  fi

  if [ "${OS}" = "macos" ]; then
    if [ -d "/Applications/ModdyLauncher.app" ]; then
      INSTALL_DIR="/Applications/ModdyLauncher.app"
    elif [ -d "${HOME}/Applications/ModdyLauncher.app" ]; then
      INSTALL_DIR="/Applications/ModdyLauncher.app"
    elif [ -w "/Applications" ]; then
      INSTALL_DIR="/Applications/ModdyLauncher.app"
    else
      INSTALL_DIR="${HOME}/Applications/ModdyLauncher.app"
    fi
  else
    if [ -d "/opt/ModdyLauncher" ]; then
      INSTALL_DIR="/opt/ModdyLauncher"
    elif [ -d "${HOME}/.local/share/ModdyLauncher" ]; then
      INSTALL_DIR="${HOME}/.local/share/ModdyLauncher"
    else
      INSTALL_DIR="${HOME}/.local/share/ModdyLauncher"
    fi
  fi
}

detect_installed_version() {
  INSTALLED_VERSION=""
  [ -d "${INSTALL_DIR}" ] || return 0

  if [ "${OS}" = "macos" ] && [ -f "${INSTALL_DIR}/Contents/Info.plist" ]; then
    if command -v defaults >/dev/null 2>&1; then
      INSTALLED_VERSION="$(defaults read "${INSTALL_DIR}/Contents/Info.plist" CFBundleShortVersionString 2>/dev/null || true)"
    fi
  fi

  if [ -z "${INSTALLED_VERSION}" ] && [ -f "${INSTALL_DIR}/${VERSION_FILE_NAME}" ]; then
    INSTALLED_VERSION="$(cat "${INSTALL_DIR}/${VERSION_FILE_NAME}" 2>/dev/null || true)"
  elif [ -z "${INSTALLED_VERSION}" ] && [ -f "${INSTALL_DIR}/Contents/Resources/${VERSION_FILE_NAME}" ]; then
    INSTALLED_VERSION="$(cat "${INSTALL_DIR}/Contents/Resources/${VERSION_FILE_NAME}" 2>/dev/null || true)"
  fi

  INSTALLED_VERSION="$(normalize_version "${INSTALLED_VERSION}")"
}

check_version_status() {
  if [ -d "${INSTALL_DIR}" ]; then
    IS_FRESH_INSTALL=0
    if [ -n "${INSTALLED_VERSION}" ]; then
      info "Existing installation found at ${INSTALL_DIR} (v${INSTALLED_VERSION})"
      if [ "${INSTALLED_VERSION}" = "${LATEST_VERSION}" ] && [ "${FORCE_INSTALL}" -eq 0 ]; then
        success "ModdyLauncher is already up to date (v${INSTALLED_VERSION})."
        printf "  %bLocation:%b %s\n" "${C_BOLD}" "${C_RESET}" "${INSTALL_DIR}"
        exit 0
      fi
      info "Update available: v${INSTALLED_VERSION} -> v${LATEST_VERSION}"
    else
      info "Existing installation found at ${INSTALL_DIR} (version unknown). Will update to v${LATEST_VERSION}."
    fi
  else
    IS_FRESH_INSTALL=1
    info "No existing installation found. Installing fresh copy to: ${INSTALL_DIR}"
  fi
}

# ------------------------------------------------------------------------------
# 3. Running Process Handling
# ------------------------------------------------------------------------------
check_running_process() {
  command -v pgrep >/dev/null 2>&1 || return 0

  local pids
  pids="$(pgrep -fi "ModdyLauncher" 2>/dev/null | grep -vw "$$" | grep -vw "${PPID}" || true)"
  [ -n "${pids}" ] || return 0

  warn "ModdyLauncher is currently running (PID(s): $(printf "%s" "${pids}" | tr '\n' ' '))."
  if confirm_yes_no "Close ModdyLauncher gracefully before updating? [y/N]" "n"; then
    info "Sending SIGTERM..."
    # shellcheck disable=SC2086
    kill -TERM ${pids} 2>/dev/null || true

    local i=0
    while [ "${i}" -lt 10 ]; do
      sleep 0.5
      pids="$(pgrep -fi "ModdyLauncher" 2>/dev/null | grep -vw "$$" | grep -vw "${PPID}" || true)"
      [ -z "${pids}" ] && break
      i=$((i + 1))
    done

    if [ -n "${pids}" ]; then
      warn "ModdyLauncher did not exit after 5 seconds."
      if confirm_yes_no "Force close ModdyLauncher (SIGKILL)? [y/N]" "n"; then
        # shellcheck disable=SC2086
        kill -KILL ${pids} 2>/dev/null || true
        sleep 0.5
      else
        die "Aborted. Please close ModdyLauncher manually and run the installer again."
      fi
    fi
    success "ModdyLauncher closed."
  else
    die "Aborted. Please close ModdyLauncher manually and run the installer again."
  fi
}

# ------------------------------------------------------------------------------
# 4. Transparent Elevation
# ------------------------------------------------------------------------------
check_permissions() {
  local parent_dir
  parent_dir="$(dirname "${INSTALL_DIR}")"

  local needs_elev=0
  if [ -e "${INSTALL_DIR}" ]; then
    [ -w "${INSTALL_DIR}" ] && [ -w "${parent_dir}" ] || needs_elev=1
  else
    local check_dir="${parent_dir}"
    while [ ! -d "${check_dir}" ] && [ "${check_dir}" != "/" ]; do
      check_dir="$(dirname "${check_dir}")"
    done
    [ -w "${check_dir}" ] || needs_elev=1
  fi

  if [ "${needs_elev}" -eq 1 ]; then
    echo ""
    warn "Elevated permissions (sudo) are required."
    printf "  %bReason:%b The target directory is not writable by your current user (%s).\n" "${C_BOLD}" "${C_RESET}" "$(id -un)"
    printf "  %bTarget:%b %s\n" "${C_BOLD}" "${C_RESET}" "${INSTALL_DIR}"
    echo ""
    if ! confirm_yes_no "Proceed with sudo to modify ${INSTALL_DIR}? [y/N]" "n"; then
      die "Installation cancelled. Tip: pass --dir \"\$HOME/.local/share/ModdyLauncher\" to install without sudo."
    fi
    require_cmd sudo
    sudo -v || die "Failed to obtain sudo privileges."
    SUDO_PREFIX="sudo"
  fi
}

run_priv() {
  if [ -n "${SUDO_PREFIX}" ]; then
    sudo "$@"
  else
    "$@"
  fi
}

# ------------------------------------------------------------------------------
# 5. Desktop Entry (Linux)
# ------------------------------------------------------------------------------
update_desktop_entry() {
  [ "${OS}" = "linux" ] || return 0
  [ -n "${DETECTED_BIN}" ] || return 0

  local apps_dir="${HOME}/.local/share/applications"
  DESKTOP_FILE="${apps_dir}/moddylauncher.desktop"
  mkdir -p "${apps_dir}"

  # Buscar ícono dentro de la instalación
  local icon_path=""
  for candidate in \
    "${INSTALL_DIR}/lib/ModdyLauncher.png" \
    "${INSTALL_DIR}/ModdyLauncher.png" \
    "${INSTALL_DIR}/moddylauncher.png" \
    "${INSTALL_DIR}/ModdyLauncher.svg" \
    "${INSTALL_DIR}/moddylauncher.svg"; do
    if [ -f "${candidate}" ]; then
      icon_path="${candidate}"
      break
    fi
  done

  if [ -z "${icon_path}" ]; then
    icon_path="$(find "${INSTALL_DIR}" -maxdepth 4 -type f \( -iname "*moddylauncher*.png" -o -iname "*moddylauncher*.svg" \) | head -n 1 || true)"
  fi

  local exec_path="${SYMLINK_PATH:-${DETECTED_BIN}}"

  cat > "${DESKTOP_FILE}" <<EOF
[Desktop Entry]
Type=Application
Name=ModdyLauncher
Comment=ModdyLauncher Minecraft Launcher
Exec="${exec_path}"
Icon=${icon_path:-moddylauncher}
Terminal=false
Categories=Game;
StartupWMClass=ModdyLauncher
EOF

  chmod +x "${DESKTOP_FILE}"
  info "Desktop entry updated: ${DESKTOP_FILE}"

  if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database "${apps_dir}" >/dev/null 2>&1 || true
  fi
}

# ------------------------------------------------------------------------------
# 6. Fast Portable Replace
# ------------------------------------------------------------------------------
download_and_install() {
  local archive_path="${TMP_DIR}/${ASSET_NAME}"
  local extract_dir="${TMP_DIR}/extract"
  mkdir -p "${extract_dir}"

  info "Downloading ${ASSET_NAME}..."
  curl -fL --progress-bar -o "${archive_path}" "${ASSET_URL}" \
    || die "Download failed for ${ASSET_URL}"

  info "Extracting archive..."
  tar -xzf "${archive_path}" -C "${extract_dir}" \
    || die "Failed to extract ${ASSET_NAME}"

  local payload_src=""
  if [ "${OS}" = "macos" ]; then
    payload_src="$(find "${extract_dir}" -maxdepth 2 -name "*.app" -type d | head -n 1 || true)"
    [ -n "${payload_src}" ] || die "Could not locate .app bundle inside ${ASSET_NAME}."
  else
    local top_entries entry_count
    top_entries="$(find "${extract_dir}" -mindepth 1 -maxdepth 1)"
    entry_count="$(printf "%s\n" "${top_entries}" | grep -c . || true)"
    if [ "${entry_count}" -eq 1 ] && [ -d "${top_entries}" ]; then
      payload_src="${top_entries}"
    else
      payload_src="${extract_dir}"
    fi
  fi

  local parent_dir stage_dir backup_dir
  parent_dir="$(dirname "${INSTALL_DIR}")"
  stage_dir="${INSTALL_DIR}.new.$$"
  backup_dir="${INSTALL_DIR}.bak.$$"

  info "Installing to ${INSTALL_DIR} (user data in ~/.ModdyLauncher is never touched)..."
  run_priv mkdir -p "${parent_dir}"
  run_priv rm -rf "${stage_dir}" "${backup_dir}"
  run_priv cp -a "${payload_src}" "${stage_dir}"

  if [ "${OS}" = "macos" ] && [ -d "${stage_dir}/Contents/Resources" ]; then
    printf "%s\n" "${LATEST_VERSION}" | run_priv tee "${stage_dir}/Contents/Resources/${VERSION_FILE_NAME}" >/dev/null
  else
    printf "%s\n" "${LATEST_VERSION}" | run_priv tee "${stage_dir}/${VERSION_FILE_NAME}" >/dev/null
  fi

  if [ -e "${INSTALL_DIR}" ]; then
    run_priv mv "${INSTALL_DIR}" "${backup_dir}"
  fi

  if ! run_priv mv "${stage_dir}" "${INSTALL_DIR}"; then
    error "Failed to move new version into place. Rolling back..."
    [ -e "${backup_dir}" ] && run_priv mv "${backup_dir}" "${INSTALL_DIR}" || true
    die "Installation failed and previous version was restored."
  fi

  [ -e "${backup_dir}" ] && run_priv rm -rf "${backup_dir}" || true

  if [ "${OS}" = "macos" ]; then
    if [ -d "${INSTALL_DIR}/Contents/MacOS" ]; then
      run_priv chmod +x "${INSTALL_DIR}/Contents/MacOS/"* 2>/dev/null || true
    fi
    if command -v xattr >/dev/null 2>&1; then
      if xattr -p com.apple.quarantine "${INSTALL_DIR}" >/dev/null 2>&1; then
        info "Removing macOS Gatekeeper quarantine attribute (xattr -cr) from ${INSTALL_DIR}..."
        run_priv xattr -cr "${INSTALL_DIR}" 2>/dev/null || true
      fi
    fi
  else
    for candidate in \
      "${INSTALL_DIR}/bin/ModdyLauncher" \
      "${INSTALL_DIR}/ModdyLauncher" \
      "${INSTALL_DIR}/bin/moddylauncher" \
      "${INSTALL_DIR}/moddylauncher"; do
      if [ -f "${candidate}" ]; then
        DETECTED_BIN="${candidate}"
        break
      fi
    done

    if [ -z "${DETECTED_BIN}" ]; then
      DETECTED_BIN="$(find "${INSTALL_DIR}" -maxdepth 4 -type f -iname "moddylauncher" | head -n 1 || true)"
    fi

    if [ -n "${DETECTED_BIN}" ]; then
      run_priv chmod +x "${DETECTED_BIN}"
      mkdir -p "${HOME}/.local/bin"
      SYMLINK_PATH="${HOME}/.local/bin/moddylauncher"
      ln -sf "${DETECTED_BIN}" "${SYMLINK_PATH}"
      info "Symlink created: ${SYMLINK_PATH} -> ${DETECTED_BIN}"
      update_desktop_entry
    else
      warn "Could not automatically locate the ModdyLauncher binary inside ${INSTALL_DIR}."
    fi
  fi
}

print_summary() {
  echo ""
  if [ "${IS_FRESH_INSTALL}" -eq 1 ]; then
    success "ModdyLauncher v${LATEST_VERSION} was NOT installed before and has now been installed!"
  else
    success "ModdyLauncher updated to v${LATEST_VERSION}!"
  fi

  printf "  %bInstalled at:%b %s\n" "${C_BOLD}" "${C_RESET}" "${INSTALL_DIR}"

  if [ "${OS}" = "macos" ]; then
    printf "  %bLaunch:%b       open \"%s\"\n" "${C_BOLD}" "${C_RESET}" "${INSTALL_DIR}"
  else
    if [ -n "${DETECTED_BIN}" ]; then
      printf "  %bBinary:%b       %s\n" "${C_BOLD}" "${C_RESET}" "${DETECTED_BIN}"
    fi
    if [ -n "${SYMLINK_PATH}" ]; then
      printf "  %bSymlink:%b      %s\n" "${C_BOLD}" "${C_RESET}" "${SYMLINK_PATH}"
      printf "  %bLaunch:%b       %s\n" "${C_BOLD}" "${C_RESET}" "${SYMLINK_PATH}"
    fi
    if [ -n "${DESKTOP_FILE}" ]; then
      printf "  %bDesktop file:%b %s\n" "${C_BOLD}" "${C_RESET}" "${DESKTOP_FILE}"
    fi
    if [ -n "${SYMLINK_PATH}" ]; then
      case ":${PATH}:" in
        *":${HOME}/.local/bin:"*)
          printf "  %bShort cmd:%b    moddylauncher\n" "${C_BOLD}" "${C_RESET}"
          ;;
        *)
          warn "${HOME}/.local/bin is not in your PATH. Run with the full path above, or add it with:"
          printf "                export PATH=\"\$HOME/.local/bin:\$PATH\"\n"
          ;;
      esac
    else
      printf "  %bTip:%b          Check the folder contents with: ls -la \"%s\"\n" "${C_BOLD}" "${C_RESET}" "${INSTALL_DIR}"
    fi
  fi
  echo ""
}

main() {
  parse_args "$@"
  require_cmd curl
  require_cmd tar

  detect_platform
  fetch_latest_release
  resolve_install_dir
  detect_installed_version
  check_version_status
  check_running_process
  check_permissions
  download_and_install
  print_summary
}

main "$@"
