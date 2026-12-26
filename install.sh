#!/usr/bin/env bash
# ==============================================================================
# ModdyLauncher Universal Installer & Updater (Linux, macOS & Windows)
# Official URL: https://moddycraft.github.io/ModdyLauncher-Web/install.sh
# Repository:   https://github.com/ModdyCraft/ModdyLauncher
#
# Usage:
#   curl -fsSL https://moddycraft.github.io/ModdyLauncher-Web/install.sh | bash
#
# What this script does:
#   1. Detects your OS (Linux, macOS, or Windows via Git Bash/MSYS/Cygwin)
#      and CPU architecture (x64 / arm64).
#   2. Fetches the latest release metadata from the GitHub Releases API.
#   3. Checks if ModdyLauncher is already installed and compares versions.
#   4. Detects if ModdyLauncher is currently running and asks before closing it.
#   5. Prefers user-local writable paths to avoid unnecessary elevation. Only
#      requests elevated permissions when needed, explaining why and showing
#      the exact path before prompting.
#   6. Downloads the matching portable archive (.tar.gz or .zip), extracts it
#      in a temporary directory, and replaces only the application files safely
#      without touching user data (e.g., ~/.ModdyLauncher, worlds, instances).
#   7. Cleans up temporary files and prints how to launch ModdyLauncher.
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
ModdyLauncher Universal Installer & Updater (Linux, macOS & Windows)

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

# Read user input safely even when the script is piped via `curl ... | bash`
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

to_win_path() {
  if command -v cygpath >/dev/null 2>&1; then
    cygpath -w "$1"
  else
    printf "%s" "$1"
  fi
}

# ------------------------------------------------------------------------------
# 1. OS & Architecture Detection
# ------------------------------------------------------------------------------
detect_platform() {
  local raw_os raw_arch
  raw_os="$(uname -s)"
  raw_arch="$(uname -m)"

  case "${raw_os}" in
    Linux)
      OS="linux"
      ARCHIVE_EXT=".tar.gz"
      ;;
    Darwin)
      OS="macos"
      ARCHIVE_EXT=".tar.gz"
      ;;
    MINGW*|MSYS*|CYGWIN*)
      OS="windows"
      ARCHIVE_EXT=".zip"
      ;;
    *)
      die "Unsupported operating system: ${raw_os}. Download manually from ${RELEASES_URL}"
      ;;
  esac

  case "${raw_arch}" in
    x86_64|amd64)  ARCH="x64" ;;
    arm64|aarch64) ARCH="arm64" ;;
    *)             die "Unsupported CPU architecture: ${raw_arch}." ;;
  esac

  info "Detected platform: ${OS} (${ARCH})"
}

# ------------------------------------------------------------------------------
# GitHub Releases API query (jq -> python3 -> POSIX fallback)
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

  local pattern_os="${OS}"
  local pattern_arch="${ARCH}"
  local pattern_ext="${ARCHIVE_EXT}"

  if command -v jq >/dev/null 2>&1; then
    LATEST_TAG="$(jq -r '.tag_name // empty' "${json_file}")"
    ASSET_URL="$(jq -r --arg os "${pattern_os}" --arg arch "${pattern_arch}" --arg ext "${pattern_ext}" '
      .assets[]
      | select((.name | ascii_downcase | contains($os)) and (.name | ascii_downcase | contains($arch)) and (.name | ascii_downcase | endswith($ext)))
      | .browser_download_url
    ' "${json_file}" | head -n 1)"
    ASSET_NAME="$(jq -r --arg os "${pattern_os}" --arg arch "${pattern_arch}" --arg ext "${pattern_ext}" '
      .assets[]
      | select((.name | ascii_downcase | contains($os)) and (.name | ascii_downcase | contains($arch)) and (.name | ascii_downcase | endswith($ext)))
      | .name
    ' "${json_file}" | head -n 1)"
  elif command -v python3 >/dev/null 2>&1; then
    local py_out
    py_out="$(python3 - "${json_file}" "${pattern_os}" "${pattern_arch}" "${pattern_ext}" <<'PYEOF'
import json, sys
with open(sys.argv[1], "r", encoding="utf-8") as f:
    data = json.load(f)
tag = data.get("tag_name", "")
os_key, arch_key, ext_key = sys.argv[2].lower(), sys.argv[3].lower(), sys.argv[4].lower()
url, name = "", ""
for a in data.get("assets", []):
    n = a.get("name", "")
    nl = n.lower()
    if os_key in nl and arch_key in nl and nl.endswith(ext_key):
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
    # Minimal POSIX grep/sed fallback when neither jq nor python3 is installed
    local escaped_ext
    escaped_ext="$(printf "%s" "${pattern_ext}" | sed 's/\./\\./g')"
    LATEST_TAG="$(grep -m1 '"tag_name"' "${json_file}" | sed -E 's/.*"tag_name"[[:space:]]*:[[:space:]]*"([^"]+)".*/\1/')"
    ASSET_URL="$(grep -oE '"browser_download_url"[[:space:]]*:[[:space:]]*"[^"]+"' "${json_file}" \
      | sed -E 's/.*"([^"]+)"$/\1/' \
      | grep -i "${pattern_os}" | grep -i "${pattern_arch}" | grep -i "${escaped_ext}$" | head -n 1 || true)"
    ASSET_NAME="$(basename "${ASSET_URL}")"
  fi

  [ -n "${LATEST_TAG}" ] || die "Could not parse latest release version from GitHub API."
  if [ -z "${ASSET_URL}" ]; then
    die "No portable ${ARCHIVE_EXT} release asset found for ${OS}-${ARCH} in ${LATEST_TAG}. Visit ${RELEASES_URL} for available builds."
  fi

  LATEST_VERSION="$(normalize_version "${LATEST_TAG}")"
  info "Latest release: ${LATEST_TAG} (${ASSET_NAME})"
}

# ------------------------------------------------------------------------------
# 2. Existing Installation & Version Detection
# ------------------------------------------------------------------------------
resolve_install_dir() {
  if [ -n "${CUSTOM_DIR}" ]; then
    INSTALL_DIR="${CUSTOM_DIR}"
    return
  fi

  if [ "${OS}" = "macos" ]; then
    if [ -d "/Applications/ModdyLauncher.app" ]; then
      INSTALL_DIR="/Applications/ModdyLauncher.app"
    elif [ -d "${HOME}/Applications/ModdyLauncher.app" ]; then
      INSTALL_DIR="${HOME}/Applications/ModdyLauncher.app"
    elif [ -w "/Applications" ]; then
      INSTALL_DIR="/Applications/ModdyLauncher.app"
    else
      INSTALL_DIR="${HOME}/Applications/ModdyLauncher.app"
    fi
  elif [ "${OS}" = "windows" ]; then
    local local_app_data="${LOCALAPPDATA:-}"
    if [ -n "${local_app_data}" ] && command -v cygpath >/dev/null 2>&1; then
      local_app_data="$(cygpath -u "${local_app_data}")"
    fi
    local user_dir="${local_app_data:-${HOME}/AppData/Local}/Programs/ModdyLauncher"
    local prog_files="${PROGRAMFILES:-}"
    if [ -n "${prog_files}" ] && command -v cygpath >/dev/null 2>&1; then
      prog_files="$(cygpath -u "${prog_files}")"
    fi
    local sys_dir="${prog_files:+${prog_files}/ModdyLauncher}"

    if [ -d "${user_dir}" ]; then
      INSTALL_DIR="${user_dir}"
    elif [ -n "${sys_dir}" ] && [ -d "${sys_dir}" ]; then
      INSTALL_DIR="${sys_dir}"
    else
      INSTALL_DIR="${user_dir}"
    fi
  else
    # Linux: prefer updating an existing installation if found; otherwise user-local path (no sudo)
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
  if [ ! -d "${INSTALL_DIR}" ]; then
    return
  fi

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
    if [ -n "${INSTALLED_VERSION}" ]; then
      info "Existing installation found at ${INSTALL_DIR} (v${INSTALLED_VERSION})"
      if [ "${INSTALLED_VERSION}" = "${LATEST_VERSION}" ] && [ "${FORCE_INSTALL}" -eq 0 ]; then
        success "ModdyLauncher is already up to date (v${INSTALLED_VERSION}). No changes needed."
        exit 0
      fi
      info "Update available: v${INSTALLED_VERSION} -> v${LATEST_VERSION}"
    else
      info "Existing installation found at ${INSTALL_DIR} (version unknown). Will update to v${LATEST_VERSION}."
    fi
  else
    info "ModdyLauncher will be installed to: ${INSTALL_DIR}"
  fi
}

# ------------------------------------------------------------------------------
# 3. Running Process Detection
# ------------------------------------------------------------------------------
check_running_process() {
  if [ "${OS}" = "windows" ]; then
    if command -v tasklist.exe >/dev/null 2>&1; then
      if tasklist.exe //FI "IMAGENAME eq ModdyLauncher.exe" 2>/dev/null | grep -qi "ModdyLauncher.exe"; then
        warn "ModdyLauncher.exe appears to be currently running."
        if confirm_yes_no "Close ModdyLauncher gracefully before updating? [y/N]" "n"; then
          info "Requesting graceful close..."
          taskkill.exe //IM ModdyLauncher.exe >/dev/null 2>&1 || true
          sleep 2
          if tasklist.exe //FI "IMAGENAME eq ModdyLauncher.exe" 2>/dev/null | grep -qi "ModdyLauncher.exe"; then
            warn "ModdyLauncher.exe is still running."
            if confirm_yes_no "Force close ModdyLauncher.exe? [y/N]" "n"; then
              taskkill.exe //F //IM ModdyLauncher.exe >/dev/null 2>&1 || true
              sleep 1
            else
              die "Aborted. Please close ModdyLauncher manually and run the installer again."
            fi
          fi
          success "ModdyLauncher closed."
        else
          die "Aborted. Please close ModdyLauncher manually and run the installer again."
        fi
      fi
    fi
    return
  fi

  if ! command -v pgrep >/dev/null 2>&1; then
    return
  fi

  local pids
  pids="$(pgrep -fi "ModdyLauncher" 2>/dev/null | grep -vw "$$" | grep -vw "${PPID}" || true)"
  if [ -z "${pids}" ]; then
    return
  fi

  warn "ModdyLauncher appears to be currently running (PID(s): $(printf "%s" "${pids}" | tr '\n' ' '))."
  if confirm_yes_no "Close ModdyLauncher gracefully before updating? [y/N]" "n"; then
    info "Sending graceful termination signal (SIGTERM)..."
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
# 4. Transparent Privilege / Permission Handling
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
    if [ "${OS}" = "windows" ]; then
      warn "Administrator permissions are required."
      printf "  %bReason:%b The target directory is not writable by your current user.\n" "${C_BOLD}" "${C_RESET}"
      printf "  %bTarget:%b %s\n" "${C_BOLD}" "${C_RESET}" "$(to_win_path "${INSTALL_DIR}")"
      echo ""
      die "Please re-run Git Bash as Administrator, or pass --dir \"\$LOCALAPPDATA/Programs/ModdyLauncher\" to install without elevation."
    fi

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
# 5. Download, Extract & Safe Atomic-Style Replacement
# ------------------------------------------------------------------------------
extract_archive() {
  local archive_path="$1"
  local extract_dir="$2"

  if [ "${ARCHIVE_EXT}" = ".zip" ]; then
    if command -v unzip >/dev/null 2>&1; then
      unzip -q "${archive_path}" -d "${extract_dir}"
    elif command -v powershell.exe >/dev/null 2>&1; then
      local win_archive win_extract
      win_archive="$(to_win_path "${archive_path}")"
      win_extract="$(to_win_path "${extract_dir}")"
      powershell.exe -NoProfile -Command "Expand-Archive -Path '${win_archive}' -DestinationPath '${win_extract}' -Force"
    else
      die "Neither 'unzip' nor 'powershell.exe' is available to extract ${ASSET_NAME}."
    fi
  else
    require_cmd tar
    tar -xzf "${archive_path}" -C "${extract_dir}"
  fi
}

download_and_install() {
  local archive_path="${TMP_DIR}/${ASSET_NAME}"
  local extract_dir="${TMP_DIR}/extract"
  mkdir -p "${extract_dir}"

  info "Downloading ${ASSET_NAME}..."
  curl -fL --progress-bar -o "${archive_path}" "${ASSET_URL}" \
    || die "Download failed for ${ASSET_URL}"

  info "Extracting archive..."
  extract_archive "${archive_path}" "${extract_dir}" \
    || die "Failed to extract ${ASSET_NAME}"

  # Determine payload root inside the extracted archive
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

  info "Installing to ${INSTALL_DIR} (user data & instances are never touched)..."
  run_priv mkdir -p "${parent_dir}"
  run_priv rm -rf "${stage_dir}" "${backup_dir}"
  run_priv cp -a "${payload_src}" "${stage_dir}"

  # Record installed version metadata
  if [ "${OS}" = "macos" ] && [ -d "${stage_dir}/Contents/Resources" ]; then
    printf "%s\n" "${LATEST_VERSION}" | run_priv tee "${stage_dir}/Contents/Resources/${VERSION_FILE_NAME}" >/dev/null
  else
    printf "%s\n" "${LATEST_VERSION}" | run_priv tee "${stage_dir}/${VERSION_FILE_NAME}" >/dev/null
  fi

  # Atomic-style directory swap with rollback on failure
  if [ -e "${INSTALL_DIR}" ]; then
    run_priv mv "${INSTALL_DIR}" "${backup_dir}"
  fi

  if ! run_priv mv "${stage_dir}" "${INSTALL_DIR}"; then
    error "Failed to move new version into place. Rolling back..."
    [ -e "${backup_dir}" ] && run_priv mv "${backup_dir}" "${INSTALL_DIR}" || true
    die "Installation failed and previous version was restored."
  fi

  [ -e "${backup_dir}" ] && run_priv rm -rf "${backup_dir}" || true

  # Platform-specific post-install permissions & convenience links
  if [ "${OS}" = "macos" ]; then
    if [ -d "${INSTALL_DIR}/Contents/MacOS" ]; then
      run_priv chmod +x "${INSTALL_DIR}/Contents/MacOS/"* 2>/dev/null || true
    fi
    if command -v xattr >/dev/null 2>&1; then
      if xattr -p com.apple.quarantine "${INSTALL_DIR}" >/dev/null 2>&1; then
        info "Removing macOS quarantine attribute (xattr -cr) from ${INSTALL_DIR}..."
        run_priv xattr -cr "${INSTALL_DIR}" 2>/dev/null || true
      fi
    fi
  elif [ "${OS}" = "windows" ]; then
    if [ -f "${INSTALL_DIR}/ModdyLauncher.exe" ] && command -v powershell.exe >/dev/null 2>&1; then
      local win_exe win_dir
      win_exe="$(to_win_path "${INSTALL_DIR}/ModdyLauncher.exe")"
      win_dir="$(to_win_path "${INSTALL_DIR}")"
      powershell.exe -NoProfile -Command "
        \$ws = New-Object -ComObject WScript.Shell;
        \$sc = \$ws.CreateShortcut(\"\$env:APPDATA\\Microsoft\\Windows\\Start Menu\\Programs\\ModdyLauncher.lnk\");
        \$sc.TargetPath = '${win_exe}';
        \$sc.WorkingDirectory = '${win_dir}';
        \$sc.Save()
      " >/dev/null 2>&1 && info "Start Menu shortcut updated." || true
    fi
  else
    local bin_path=""
    for candidate in \
      "${INSTALL_DIR}/bin/ModdyLauncher" \
      "${INSTALL_DIR}/ModdyLauncher" \
      "${INSTALL_DIR}/bin/moddylauncher" \
      "${INSTALL_DIR}/moddylauncher"; do
      if [ -f "${candidate}" ]; then
        bin_path="${candidate}"
        break
      fi
    done

    if [ -n "${bin_path}" ]; then
      run_priv chmod +x "${bin_path}"
      mkdir -p "${HOME}/.local/bin"
      ln -sf "${bin_path}" "${HOME}/.local/bin/moddylauncher"
      info "Symlink created: ${HOME}/.local/bin/moddylauncher -> ${bin_path}"
    fi
  fi
}

print_summary() {
  echo ""
  success "ModdyLauncher v${LATEST_VERSION} installed successfully!"
  if [ "${OS}" = "windows" ]; then
    printf "  %bLocation:%b %s\n" "${C_BOLD}" "${C_RESET}" "$(to_win_path "${INSTALL_DIR}")"
    printf "  %bLaunch:%b   %s\\ModdyLauncher.exe\n" "${C_BOLD}" "${C_RESET}" "$(to_win_path "${INSTALL_DIR}")"
  elif [ "${OS}" = "macos" ]; then
    printf "  %bLocation:%b %s\n" "${C_BOLD}" "${C_RESET}" "${INSTALL_DIR}"
    printf "  %bLaunch:%b   open \"%s\"\n" "${C_BOLD}" "${C_RESET}" "${INSTALL_DIR}"
  else
    printf "  %bLocation:%b %s\n" "${C_BOLD}" "${C_RESET}" "${INSTALL_DIR}"
    printf "  %bLaunch:%b   %s/.local/bin/moddylauncher\n" "${C_BOLD}" "${C_RESET}" "${HOME}"
  fi
  echo ""
}

main() {
  parse_args "$@"
  require_cmd curl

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
