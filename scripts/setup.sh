#!/usr/bin/env bash
# ═══════════════════════════════════════════════════════════════════
#  Revenue Workspace Template — Starter Setup
# ═══════════════════════════════════════════════════════════════════
#
#  Recommended usage from your local template checkout:
#
#    ./scripts/setup.sh --local
#
#  Validate an existing setup:
#
#    ./scripts/setup.sh --local --check
#
#  Run a specific phase:
#
#    ./scripts/setup.sh --local --phase prereqs
#    ./scripts/setup.sh --local --phase plugins
#    ./scripts/setup.sh --local --phase revenue
#
#  Safe to run multiple times — it skips what is already installed.
# ═══════════════════════════════════════════════════════════════════

{

set -eo pipefail

SOURCE_REPO="github/revenue-workspace-template"
LOCAL_TEMPLATE_NAME="revenue-workspace-template"

COPILOT_DIR="${HOME}/.copilot"
REVENUE_DIR="${HOME}/revenue-mcp-server"
LEGACY_REVENUE_DIR="${COPILOT_DIR}/revenue-mcp-server"

WORKIQ_MARKETPLACE_REPO="microsoft/work-iq"
WORKIQ_MARKETPLACE_ALIAS="work-iq"
REVENUE_MARKETPLACE_REPO="github/revenue-agent-skills"
REVENUE_MARKETPLACE_ALIAS="github-revenue"
REVENUE_MARKETPLACE_SOURCE="$REVENUE_MARKETPLACE_REPO"
QUBOT_PLUGIN_SOURCE="github/qubot"

USE_LOCAL_REPO=false
CHECK_ONLY=false
PHASE="all"
SHOW_HELP=false

# ── Colors & formatting ──────────────────────────────────────────
BOLD='\033[1m'
DIM='\033[2m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
CYAN='\033[0;36m'
NC='\033[0m'

step_num=0
step()    { ((step_num++)); echo ""; echo -e "${BOLD}${BLUE}[$step_num]${NC} ${BOLD}$*${NC}"; }
ok()      { echo -e "    ${GREEN}✓${NC}  $*"; }
skip()    { echo -e "    ${DIM}⊘  $* (already installed)${NC}"; }
info()    { echo -e "    ${CYAN}ℹ${NC}  $*"; }
warn()    { echo -e "    ${YELLOW}⚠${NC}  $*"; }
fail()    { echo -e "    ${RED}✗${NC}  $*" >&2; }

usage() {
  cat <<EOF
Usage: ./scripts/setup.sh [options]

Options:
  --local          Use the current directory as the template checkout.
  --check          Run validation only.
  --phase NAME     Run a specific phase: prereqs, auth, app, repo, plugins, revenue, all.
  -h, --help       Show this help text.

What this script does in a full run:
  1. [prereqs] Checking Homebrew
  2. [prereqs] Installing required tools
  3. [prereqs] Checking GitHub Copilot CLI
  4. [auth] Checking GitHub CLI authentication
  5. [app] Installing GitHub App (macOS only)
  6. [repo] Preparing local template repo
  7. [plugins] Setting up WorkIQ plugins
  8. [plugins] Setting up Revenue Agent Skills plugins
  9. [plugins] Setting up additional Copilot plugins
  10. [revenue] Setting up global Revenue MCP Server
EOF
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --local)
      USE_LOCAL_REPO=true
      ;;
    --check)
      CHECK_ONLY=true
      PHASE="check"
      ;;
    --phase)
      shift
      if [ "$#" -eq 0 ]; then
        fail "--phase requires a value"
        usage
        exit 1
      fi
      PHASE="$1"
      ;;
    -h|--help)
      SHOW_HELP=true
      ;;
    *)
      fail "Unknown option: $1"
      usage
      exit 1
      ;;
  esac
  shift
done

if [ "$SHOW_HELP" = true ]; then
  usage
  exit 0
fi

case "$PHASE" in
  all|prereqs|auth|app|repo|plugins|revenue|check)
    ;;
  *)
    fail "Unsupported phase: $PHASE"
    usage
    exit 1
    ;;
esac

should_run_phase() {
  [ "$PHASE" = "all" ] || [ "$PHASE" = "$1" ]
}

ensure_dir() {
  mkdir -p "$1"
}

marketplace_exists() {
  local alias_name="$1"
  local repo_name="$2"
  [ -f "${COPILOT_DIR}/config.json" ] && python3 - "$alias_name" "$repo_name" "${COPILOT_DIR}/config.json" <<'PY'
import json
import os
import sys

alias_name, repo_name, path = sys.argv[1:]
if not os.path.exists(path):
    raise SystemExit(1)
try:
    config = json.load(open(path))
except Exception:
    raise SystemExit(1)
marketplaces = config.get("marketplaces", {})
payload = json.dumps(marketplaces)
if alias_name in marketplaces or alias_name in payload or repo_name in payload:
    raise SystemExit(0)
raise SystemExit(1)
PY
}

marketplace_source() {
  local alias_name="$1"
  [ -f "${COPILOT_DIR}/config.json" ] && python3 - "$alias_name" "${COPILOT_DIR}/config.json" <<'PY'
import json
import os
import sys

alias_name, path = sys.argv[1:]
if not os.path.exists(path):
    raise SystemExit(1)
try:
    config = json.load(open(path))
except Exception:
    raise SystemExit(1)

entry = (
    (config.get("extraKnownMarketplaces") or {}).get(alias_name)
    or (config.get("marketplaces") or {}).get(alias_name)
)
if not entry:
    raise SystemExit(1)

if isinstance(entry, str):
    print(entry)
    raise SystemExit(0)
if not isinstance(entry, dict):
    print(json.dumps(entry, sort_keys=True))
    raise SystemExit(0)

source = entry.get("source", entry)
if isinstance(source, str):
    print(source)
    raise SystemExit(0)
if not isinstance(source, dict):
    print(json.dumps(source, sort_keys=True))
    raise SystemExit(0)

kind = source.get("source")
if kind == "github":
    print(source.get("repo", ""))
elif kind == "local":
    print(source.get("path", ""))
elif kind == "url":
    print(source.get("url", ""))
else:
    print(json.dumps(source, sort_keys=True))
PY
}

resolve_revenue_marketplace_source() {
  local configured="${REVENUE_AGENT_SKILLS_DIR:-}"
  local sibling=""

  if [ -n "$configured" ] && [ -d "$configured/.github/plugin" ]; then
    REVENUE_MARKETPLACE_SOURCE="$configured"
    return
  fi

  if [ -n "${TEMPLATE_DIR:-}" ]; then
    sibling="$(cd "$(dirname "$TEMPLATE_DIR")" && pwd)/revenue-agent-skills"
    if [ -d "$sibling/.github/plugin" ]; then
      REVENUE_MARKETPLACE_SOURCE="$sibling"
      return
    fi
  fi

  REVENUE_MARKETPLACE_SOURCE="$REVENUE_MARKETPLACE_REPO"
}

plugin_installed() {
  local name="$1"
  shift
  local alias_name=""
  for alias_name in "$@"; do
    if [ -d "${COPILOT_DIR}/installed-plugins/${alias_name}/${name}" ]; then
      return 0
    fi
  done
  return 1
}

plugin_source_installed() {
  local source="$1"
  local plugin_name="${source##*/}"
  command -v copilot >/dev/null 2>&1 || return 1
  copilot plugin list 2>/dev/null | grep -Eq "(^|[[:space:]])(${plugin_name}|${source})(@|[[:space:]]|$)"
}

ensure_marketplace() {
  local alias_name="$1"
  local source_name="$2"
  local label="$3"
  local current_source=""

  current_source="$(marketplace_source "$alias_name" 2>/dev/null || true)"
  if [ -n "$current_source" ] && [ "$current_source" = "$source_name" ]; then
    skip "$label marketplace"
    return
  fi

  info "Adding ${label} marketplace..."
  if ! command -v copilot >/dev/null 2>&1; then
    warn "Copilot CLI not available — add marketplace manually later:"
    warn "  copilot plugin marketplace add ${source_name}"
    return
  fi

  if [ -n "$current_source" ] && [ "$current_source" != "$source_name" ]; then
    info "Refreshing ${label} marketplace source (${current_source} -> ${source_name})..."
    copilot plugin marketplace remove --force "${alias_name}" 2>/dev/null || true
  elif marketplace_exists "$alias_name" "$source_name"; then
    skip "$label marketplace"
    return
  fi

  if copilot plugin marketplace add "${source_name}" 2>/dev/null; then
    ok "${label} marketplace registered"
  else
    warn "Failed to register ${label} marketplace — try manually:"
    warn "  copilot plugin marketplace add ${source_name}"
  fi
}

ensure_marketplace_plugin() {
  local name="$1"
  local label="$2"
  local alias_name="$3"
  shift 3
  local aliases=("$alias_name" "$@")

  if plugin_installed "$name" "${aliases[@]}"; then
    skip "$label"
    return
  fi

  info "Installing $label..."
  if ! command -v copilot >/dev/null 2>&1; then
    warn "Copilot CLI not available — install manually:"
    warn "  copilot plugin install ${name}@${alias_name}"
    return
  fi

  if copilot plugin install "${name}@${alias_name}" 2>/dev/null; then
    ok "$label installed"
  else
    warn "$label installation failed — try manually:"
    warn "  copilot plugin install ${name}@${alias_name}"
  fi
}

ensure_plugin_source() {
  local source="$1"
  local label="$2"

  if plugin_source_installed "$source"; then
    skip "$label"
    return
  fi

  info "Installing $label..."
  if ! command -v copilot >/dev/null 2>&1; then
    warn "Copilot CLI not available — install manually:"
    warn "  copilot plugin install ${source}"
    return
  fi

  if copilot plugin install "${source}" 2>/dev/null; then
    ok "$label installed"
  else
    warn "$label installation failed — try manually:"
    warn "  copilot plugin install ${source}"
  fi
}

resolve_template_context() {
  ensure_dir "$COPILOT_DIR"
  if [ "$USE_LOCAL_REPO" = true ] || [ "$PHASE" = "check" ]; then
    TEMPLATE_DIR="$(pwd)"
    if [ ! -d "${TEMPLATE_DIR}/.git" ] && [ ! -f "${TEMPLATE_DIR}/.git" ]; then
      fail "--local and --check require the current directory to be a git repository or worktree."
      exit 1
    fi
  else
    TEMPLATE_DIR="${HOME}/Documents/GitHub/${LOCAL_TEMPLATE_NAME}"
  fi

  TEMPLATE_BRANCH="main"
  if [ -d "${TEMPLATE_DIR}/.git" ] || [ -f "${TEMPLATE_DIR}/.git" ]; then
    TEMPLATE_BRANCH=$(git -C "$TEMPLATE_DIR" symbolic-ref --short HEAD 2>/dev/null || echo "main")
  fi
}

install_brew_package() {
  local cmd="$1"
  local pkg="${2:-$1}"
  local label="${3:-$pkg}"

  if command -v "$cmd" >/dev/null 2>&1; then
    skip "$label"
  else
    info "Installing $label..."
    brew install "$pkg" --quiet
    ok "$label installed"
  fi
}

ensure_homebrew() {
  step "Checking Homebrew"
  if command -v brew >/dev/null 2>&1; then
    skip "Homebrew"
  else
    info "Installing Homebrew (the macOS/Linux package manager)..."
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
    if [ -f /opt/homebrew/bin/brew ]; then
      eval "$(/opt/homebrew/bin/brew shellenv)"
    elif [ -f /home/linuxbrew/.linuxbrew/bin/brew ]; then
      eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv)"
    fi
    ok "Homebrew installed"
  fi
}

ensure_required_tools() {
  step "Installing required tools"

  if command -v node >/dev/null 2>&1; then
    skip "Node.js ($(node --version 2>/dev/null))"
  else
    info "Installing Node.js (needed for WorkIQ)..."
    brew install node --quiet
    ok "Node.js installed ($(node --version))"
  fi

  install_brew_package "go" "go" "Go"
  install_brew_package "sf" "sf" "Salesforce CLI"
  install_brew_package "gh" "gh" "GitHub CLI"
  install_brew_package "git" "git" "Git"
  install_brew_package "python3" "python@3" "Python 3"
  install_brew_package "jq" "jq" "jq"
  install_brew_package "uv" "uv" "uv/uvx"
}

ensure_github_auth() {
  step "Checking GitHub CLI authentication"
  if gh auth token >/dev/null 2>&1; then
    skip "GitHub CLI (logged in as $(gh api user --jq '.login' 2>/dev/null || echo "authenticated"))"
  else
    info "You need to log in to GitHub CLI."
    info "A browser window will open — log in with your GitHub account."
    echo ""
    gh auth login --hostname github.com --web
    ok "GitHub CLI authenticated"
  fi
}

ensure_copilot_cli() {
  step "Checking GitHub Copilot CLI"
  if command -v copilot >/dev/null 2>&1; then
    skip "Copilot CLI"
  else
    info "Installing GitHub Copilot CLI..."
    curl -fsSL https://gh.io/copilot-install | bash
    ok "Copilot CLI installed"
  fi
}

ensure_github_app() {
  step "Installing GitHub App"
  if [ "$OS" != "Darwin" ]; then
    info "GitHub App DMG install is macOS-only — skipping on $OS"
    return
  fi

  local arch dmg_pattern installed_ver latest_tag latest_ver tmp_dmg mount_dir app_path
  arch="$(uname -m)"
  if [ "$arch" = "arm64" ]; then
    dmg_pattern="GitHub-darwin-arm64.dmg"
  else
    dmg_pattern="GitHub-darwin-x64.dmg"
  fi

  latest_tag="$(gh api repos/github/github-app/releases/latest --jq '.tag_name' 2>/dev/null || echo "")"
  latest_ver="${latest_tag#v}"

  if [ -d "/Applications/GitHub.app" ]; then
    installed_ver=$(defaults read /Applications/GitHub.app/Contents/Info CFBundleShortVersionString 2>/dev/null || echo "unknown")
    if [ -n "$latest_ver" ] && [ "$installed_ver" = "$latest_ver" ]; then
      skip "GitHub App ($installed_ver)"
      return
    fi
    info "Updating GitHub App from ${installed_ver} to ${latest_ver:-latest}..."
  else
    info "Downloading latest GitHub App ($dmg_pattern)..."
  fi

  tmp_dmg="$(mktemp -d)/github-app.dmg"
  if ! gh release download --repo github/github-app --pattern "$dmg_pattern" --output "$tmp_dmg" 2>/dev/null; then
    fail "Could not download GitHub App. Check access to github/github-app."
    return
  fi

  mount_dir=$(hdiutil attach "$tmp_dmg" -nobrowse 2>/dev/null | grep '/Volumes/' | awk -F'\t' '{print $NF}') || true
  if [ -z "$mount_dir" ]; then
    fail "Could not mount GitHub App DMG"
    rm -f "$tmp_dmg"
    return
  fi

  app_path=$(find "$mount_dir" -maxdepth 1 -name "*.app" -print -quit 2>/dev/null)
  if [ -z "$app_path" ]; then
    fail "No .app found in GitHub App DMG"
    hdiutil detach "$mount_dir" -quiet 2>/dev/null || true
    rm -f "$tmp_dmg"
    return
  fi

  rm -rf "/Applications/GitHub.app"
  cp -R "$app_path" /Applications/
  installed_ver=$(defaults read /Applications/GitHub.app/Contents/Info CFBundleShortVersionString 2>/dev/null || echo "${latest_ver:-latest}")
  ok "GitHub App installed ($installed_ver)"
  hdiutil detach "$mount_dir" -quiet 2>/dev/null || true
  rm -f "$tmp_dmg"
}

prepare_local_template_repo() {
  step "Preparing local template repo"
  resolve_template_context

  if [ "$USE_LOCAL_REPO" = true ]; then
    ok "Using current directory as ${LOCAL_TEMPLATE_NAME}: $TEMPLATE_DIR"
    return
  fi

  if [ -d "${TEMPLATE_DIR}/.git" ] || [ -f "${TEMPLATE_DIR}/.git" ]; then
    if [ "$TEMPLATE_BRANCH" = "main" ]; then
      info "Updating local ${LOCAL_TEMPLATE_NAME} checkout (main)..."
      git -C "$TEMPLATE_DIR" pull --ff-only origin main 2>/dev/null || warn "git pull failed — continuing with current version"
    else
      info "${LOCAL_TEMPLATE_NAME} is on branch '${TEMPLATE_BRANCH}' — pulling latest..."
      git -C "$TEMPLATE_DIR" pull --ff-only 2>/dev/null || warn "git pull failed — continuing with current version"
    fi
    ok "${LOCAL_TEMPLATE_NAME} ready (branch: ${TEMPLATE_BRANCH})"
    return
  fi

  info "Cloning ${SOURCE_REPO} into ${LOCAL_TEMPLATE_NAME}..."
  ensure_dir "$(dirname "$TEMPLATE_DIR")"
  if gh repo clone "$SOURCE_REPO" "$TEMPLATE_DIR" -- --depth 1 2>/dev/null; then
    TEMPLATE_BRANCH="main"
    ok "${LOCAL_TEMPLATE_NAME} cloned to $TEMPLATE_DIR"
  else
    fail "Could not clone ${SOURCE_REPO}. You may not have access."
    fail "Ask your team for access to ${SOURCE_REPO}"
    TEMPLATE_DIR=""
  fi
}

setup_workiq_plugins() {
  step "Setting up WorkIQ plugins"
  ensure_marketplace "$WORKIQ_MARKETPLACE_ALIAS" "$WORKIQ_MARKETPLACE_REPO" "WorkIQ"
  ensure_marketplace_plugin "workiq" "WorkIQ (core M365 queries)" "$WORKIQ_MARKETPLACE_ALIAS"
  ensure_marketplace_plugin "workiq-productivity" "WorkIQ Productivity" "$WORKIQ_MARKETPLACE_ALIAS"
  ensure_marketplace_plugin "microsoft-365-agents-toolkit" "M365 Agents Toolkit" "$WORKIQ_MARKETPLACE_ALIAS"

  info "Accepting WorkIQ EULA..."
  if npx -y @microsoft/workiq accept-eula 2>/dev/null; then
    ok "WorkIQ EULA accepted"
  else
    warn "Could not accept WorkIQ EULA automatically — accept it manually:"
    warn "  npx -y @microsoft/workiq accept-eula"
  fi
}

remove_legacy_global_skills() {
  local skills_dir="${COPILOT_DIR}/skills"
  local legacy=""
  for legacy in customer-dashboards customer-issues customer-summary customer-intelligence; do
    if [ -d "${skills_dir}/${legacy}" ]; then
      rm -rf "${skills_dir:?}/${legacy}"
      info "Removed legacy global skill: ${legacy}"
    fi
  done
}

setup_revenue_plugins() {
  step "Setting up Revenue Agent Skills plugins"
  resolve_template_context
  resolve_revenue_marketplace_source
  remove_legacy_global_skills
  ensure_marketplace "$REVENUE_MARKETPLACE_ALIAS" "$REVENUE_MARKETPLACE_SOURCE" "Revenue Agent Skills"
  ensure_marketplace_plugin "customer-prep" "Revenue Agent Skills: customer-prep" "$REVENUE_MARKETPLACE_ALIAS" "revenue-agent-skills"
  ensure_marketplace_plugin "kusto-table-query" "Revenue Agent Skills: kusto-table-query" "$REVENUE_MARKETPLACE_ALIAS" "revenue-agent-skills"
  ensure_marketplace_plugin "revenue-data" "Revenue Agent Skills: revenue-data" "$REVENUE_MARKETPLACE_ALIAS" "revenue-agent-skills"
  if [ "$REVENUE_MARKETPLACE_SOURCE" = "$REVENUE_MARKETPLACE_REPO" ]; then
    info "Using the published Revenue Agent Skills marketplace."
  else
    info "Using local Revenue Agent Skills marketplace: $REVENUE_MARKETPLACE_SOURCE"
  fi
  info "Project skills in .github/skills/ stay available directly from this repository."
}

setup_additional_copilot_plugins() {
  step "Setting up additional Copilot plugins"
  ensure_plugin_source "$QUBOT_PLUGIN_SOURCE" "Qubot"
}

configure_revenue_env() {
  ok "Revenue MCP wrapper path fixed at ${REVENUE_DIR}/script/revenue-mcp-wrapper"
}

copy_revenue_wrapper() {
  local wrapper_src=""
  local wrapper_tmp=""

  if [ -n "${TEMPLATE_DIR:-}" ] && [ -f "${TEMPLATE_DIR}/scripts/revenue-mcp-wrapper" ]; then
    wrapper_src="${TEMPLATE_DIR}/scripts/revenue-mcp-wrapper"
  fi

  if [ -z "$wrapper_src" ]; then
    wrapper_tmp="$(mktemp)"
    if gh api -H 'Accept: application/vnd.github.raw' \
      "repos/${SOURCE_REPO}/contents/scripts/revenue-mcp-wrapper?ref=${TEMPLATE_BRANCH:-main}" > "$wrapper_tmp" 2>/dev/null; then
      wrapper_src="$wrapper_tmp"
    else
      warn "Could not download revenue-mcp-wrapper — skipping auto-refresh setup"
      rm -f "$wrapper_tmp"
    fi
  fi

  if [ -n "$wrapper_src" ]; then
    cp "$wrapper_src" "${REVENUE_DIR}/script/revenue-mcp-wrapper"
    chmod +x "${REVENUE_DIR}/script/revenue-mcp-wrapper"
    ok "Credential auto-refresh wrapper installed"
  fi

  if [ -n "$wrapper_tmp" ]; then
    rm -f "$wrapper_tmp"
  fi
}

validate_revenue_env_file() {
  local env_file="${REVENUE_DIR}/.env"
  local missing_vars=""
  local var_name=""

  if [ ! -f "$env_file" ]; then
    warn "Global Revenue MCP .env not found — re-run: cd ${REVENUE_DIR} && ./script/stdiomcp-setup"
    return
  fi

  for var_name in SALESFORCE_USERNAME GITHUB_TOKEN ODOMETER_ACCESS_TOKEN SALESFORCE_ACCESS_TOKEN \
                  SALESFORCE_INSTANCE SALESFORCE_LOGIN_URL ODOMETER_URL; do
    if ! grep -q "^${var_name}=" "$env_file" 2>/dev/null; then
      missing_vars="${missing_vars} ${var_name}"
    fi
  done

  if [ -n "$missing_vars" ]; then
    warn "Global Revenue MCP .env is incomplete — missing:${missing_vars}"
    warn "Re-run: cd ${REVENUE_DIR} && ./script/stdiomcp-setup"
  else
    ok "Global Revenue MCP server configured"
  fi
}

revenue_auth_is_configured() {
  local env_file="${REVENUE_DIR}/.env"
  local required_var=""
  [ -f "$env_file" ] || return 1

  for required_var in SALESFORCE_USERNAME GITHUB_TOKEN ODOMETER_ACCESS_TOKEN SALESFORCE_ACCESS_TOKEN; do
    if ! grep -q "^${required_var}=" "$env_file" 2>/dev/null; then
      return 1
    fi
  done
  return 0
}

setup_revenue_mcp() {
  step "Setting up global Revenue MCP Server"
  resolve_template_context

  if [ ! -e "$REVENUE_DIR" ] && [ ! -L "$REVENUE_DIR" ] && [ -d "$LEGACY_REVENUE_DIR" ] && [ -f "${LEGACY_REVENUE_DIR}/script/stdiomcp-run" ]; then
    info "Migrating revenue-mcp-server from ${LEGACY_REVENUE_DIR} to ${REVENUE_DIR}..."
    mv "$LEGACY_REVENUE_DIR" "$REVENUE_DIR"
    ok "Global Revenue MCP server moved to ${REVENUE_DIR}"
  fi

  if [ -d "$REVENUE_DIR" ] && [ -f "${REVENUE_DIR}/script/stdiomcp-run" ]; then
    info "Updating revenue-mcp-server..."
    git -C "$REVENUE_DIR" pull --ff-only origin main 2>/dev/null || warn "git pull failed — continuing with current version"
    ok "Global Revenue MCP server updated"
  else
    info "Cloning revenue-mcp-server..."
    rm -rf "$REVENUE_DIR"
    if gh repo clone github/revenue-mcp-server "$REVENUE_DIR" -- --depth 1 2>/dev/null; then
      ok "Global Revenue MCP server cloned"
    else
      fail "Could not clone revenue-mcp-server. You may not have access."
      fail "Ask your team for access to github/revenue-mcp-server"
      return
    fi
  fi

  if [ -f "${REVENUE_DIR}/script/stdiomcp-setup" ] && ! revenue_auth_is_configured; then
    info "Running Salesforce authentication setup..."
    info "(This may open a browser window for Salesforce login)"
    echo ""
    (
      cd "$REVENUE_DIR"
      ./script/stdiomcp-setup
    ) || {
      warn "Setup had issues — you can re-run later:"
      warn "  cd ${REVENUE_DIR} && ./script/stdiomcp-setup"
    }
  elif revenue_auth_is_configured; then
    skip "Revenue MCP authentication"
  fi

  if [ -f "${REVENUE_DIR}/.env" ]; then
    local kv key
    for kv in \
      "SALESFORCE_INSTANCE=https://github.my.salesforce.com" \
      "SALESFORCE_LOGIN_URL=https://login.salesforce.com" \
      "ODOMETER_URL=https://odometer-production.githubapp.com"; do
      key="${kv%%=*}"
      if ! grep -q "^${key}=" "${REVENUE_DIR}/.env"; then
        echo "$kv" >> "${REVENUE_DIR}/.env"
      fi
    done
  fi

  copy_revenue_wrapper
  configure_revenue_env
  validate_revenue_env_file
}

run_healthcheck() {
  resolve_template_context
  local healthcheck_script="${TEMPLATE_DIR}/scripts/healthcheck.sh"
  if [ ! -f "$healthcheck_script" ]; then
    fail "Healthcheck script not found at ${healthcheck_script}"
    fail "Run --check from your local ${LOCAL_TEMPLATE_NAME} checkout."
    exit 1
  fi
  bash "$healthcheck_script"
}

print_summary() {
  echo ""
  echo -e "${BOLD}═══════════════════════════════════════════════════${NC}"
  echo -e "${BOLD}  ${GREEN}✓${NC}${BOLD}  Setup complete!${NC}"
  echo -e "${BOLD}═══════════════════════════════════════════════════${NC}"
  echo ""
  echo -e "  ${BOLD}What's ready:${NC}"
  echo -e "  • ${GREEN}✓${NC} GitHub Copilot CLI"
  if [ "$OS" = "Darwin" ] && [ -d "/Applications/GitHub.app" ]; then
    echo -e "  • ${GREEN}✓${NC} GitHub App"
  fi
  echo -e "  • ${GREEN}✓${NC} WorkIQ plugins"
  echo -e "  • ${GREEN}✓${NC} Revenue Agent Skills plugins"
  echo -e "  • ${GREEN}✓${NC} Qubot plugin"
  echo -e "  • ${GREEN}✓${NC} Project skills from this repository"
  if [ -d "$REVENUE_DIR" ]; then
    echo -e "  • ${GREEN}✓${NC} Global Revenue MCP server at $REVENUE_DIR"
  fi
  if [ -n "${TEMPLATE_DIR:-}" ] && [ -d "$TEMPLATE_DIR" ]; then
    echo -e "  • ${GREEN}✓${NC} ${LOCAL_TEMPLATE_NAME} ready at $TEMPLATE_DIR"
  fi
  echo ""
  echo -e "  ${BOLD}Useful commands:${NC}"
  if [ -n "${TEMPLATE_DIR:-}" ] && [ -d "$TEMPLATE_DIR" ]; then
    echo -e "  ${CYAN}cd \"$TEMPLATE_DIR\" && ./scripts/setup.sh --local${NC}"
    echo -e "  ${CYAN}cd \"$TEMPLATE_DIR\" && ./scripts/setup.sh --local --check${NC}"
  else
    echo -e "  ${CYAN}./scripts/setup.sh --local${NC}"
    echo -e "  ${CYAN}./scripts/setup.sh --local --check${NC}"
  fi
  echo ""
  echo -e "  ${BOLD}Try these prompts:${NC}"
  echo -e "  ${DIM}\"Use the bootstrap skill to validate my setup\"${NC}"
  echo -e "  ${DIM}\"What's on my calendar tomorrow?\"${NC}"
  echo -e "  ${DIM}\"Show dashboards for Acme Corp\"${NC}"
  echo -e "  ${DIM}\"Find the account context for ACME in Kusto\"${NC}"
  echo ""
}

# ── Detect OS ────────────────────────────────────────────────────
OS="$(uname -s)"
if [ "$OS" != "Darwin" ] && [ "$OS" != "Linux" ]; then
  fail "This script supports macOS and Linux. You're on: $OS"
  exit 1
fi

echo ""
echo -e "${BOLD}═══════════════════════════════════════════════════${NC}"
echo -e "${BOLD}  🚀 Revenue Workspace Template — Starter Setup${NC}"
echo -e "${BOLD}═══════════════════════════════════════════════════${NC}"
echo ""

resolve_template_context

if [ "$CHECK_ONLY" = true ] || [ "$PHASE" = "check" ]; then
  run_healthcheck
  exit $?
fi

if should_run_phase "prereqs"; then
  ensure_homebrew
  ensure_required_tools
  ensure_copilot_cli
fi

if should_run_phase "auth"; then
  ensure_github_auth
fi

if should_run_phase "app"; then
  ensure_github_app
fi

if should_run_phase "repo"; then
  prepare_local_template_repo
fi

if should_run_phase "plugins"; then
  setup_workiq_plugins
  setup_revenue_plugins
  setup_additional_copilot_plugins
fi

if should_run_phase "revenue"; then
  setup_revenue_mcp
fi

print_summary

} # end of piped-stdin guard
