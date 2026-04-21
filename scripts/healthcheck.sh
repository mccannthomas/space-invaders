#!/usr/bin/env bash

set -eo pipefail

BOLD='\033[1m'
GREEN='\033[0;32m'
RED='\033[0;31m'
NC='\033[0m'

COPILOT_DIR="${HOME}/.copilot"
REVENUE_DIR="${HOME}/revenue-mcp-server"
REVENUE_MCP_COMMAND="${REVENUE_DIR}/script/revenue-mcp-wrapper"
QUBOT_PLUGIN_SOURCE="github/qubot"

FAILURES=0

print_status() {
  local label="$1"
  local status="$2"
  local detail="$3"
  printf "  %-34s %-7s %s\n" "$label" "$status" "$detail"
}

pass() {
  print_status "$1" "OK" "$2"
}

warn_status() {
  print_status "$1" "WARN" "$2"
}

fail_status() {
  FAILURES=$((FAILURES + 1))
  print_status "$1" "FAIL" "$2"
}

check_command() {
  local label="$1"
  local command_name="$2"
  if command -v "$command_name" >/dev/null 2>&1; then
    pass "$label" "$(command -v "$command_name")"
  else
    fail_status "$label" "Missing command: $command_name"
  fi
}

check_directory() {
  local label="$1"
  local path="$2"
  if [ -d "$path" ]; then
    pass "$label" "$path"
  else
    fail_status "$label" "Missing directory: $path"
  fi
}

check_file() {
  local label="$1"
  local path="$2"
  if [ -f "$path" ]; then
    pass "$label" "$path"
  else
    fail_status "$label" "Missing file: $path"
  fi
}

check_plugin() {
  local label="$1"
  local alias_name="$2"
  local plugin_name="$3"
  local alt_alias="${4:-}"

  if [ -d "${COPILOT_DIR}/installed-plugins/${alias_name}/${plugin_name}" ]; then
    pass "$label" "${alias_name}/${plugin_name}"
  elif [ -n "$alt_alias" ] && [ -d "${COPILOT_DIR}/installed-plugins/${alt_alias}/${plugin_name}" ]; then
    pass "$label" "${alt_alias}/${plugin_name}"
  else
    fail_status "$label" "Plugin not installed"
  fi
}

check_plugin_source() {
  local label="$1"
  local source="$2"
  local plugin_name="${source##*/}"

  if ! command -v copilot >/dev/null 2>&1; then
    fail_status "$label" "Missing command: copilot"
    return
  fi

  if copilot plugin list 2>/dev/null | grep -Eq "(^|[[:space:]])(${plugin_name}|${source})(@|[[:space:]]|$)"; then
    pass "$label" "$plugin_name"
  else
    fail_status "$label" "Plugin not installed"
  fi
}

echo ""
echo -e "${BOLD}Revenue Workspace Template healthcheck${NC}"
echo ""

check_command "Homebrew" "brew"
check_command "Node.js" "node"
check_command "Go" "go"
check_command "Salesforce CLI" "sf"
check_command "GitHub CLI" "gh"
check_command "Git" "git"
check_command "Python 3" "python3"
check_command "jq" "jq"
check_command "uv/uvx" "uv"
check_command "Copilot CLI" "copilot"

if [ "$(uname -s)" = "Darwin" ]; then
  if [ -d "/Applications/GitHub.app" ]; then
    pass "GitHub App" "/Applications/GitHub.app"
  else
    warn_status "GitHub App" "Not installed in /Applications"
  fi
fi

if gh auth token >/dev/null 2>&1; then
  pass "GitHub auth" "$(gh api user --jq '.login' 2>/dev/null || echo "authenticated")"
else
  fail_status "GitHub auth" "Run: gh auth login"
fi

check_plugin "WorkIQ plugin" "work-iq" "workiq"
check_plugin "WorkIQ Productivity plugin" "work-iq" "workiq-productivity"
check_plugin "Agents Toolkit plugin" "work-iq" "microsoft-365-agents-toolkit"
check_plugin "Revenue customer-prep plugin" "github-revenue" "customer-prep" "revenue-agent-skills"
check_plugin "Revenue kusto-table-query plugin" "github-revenue" "kusto-table-query" "revenue-agent-skills"
check_plugin "Revenue revenue-data plugin" "github-revenue" "revenue-data" "revenue-agent-skills"
check_plugin_source "Qubot plugin" "$QUBOT_PLUGIN_SOURCE"

check_directory "Project skills directory" ".github/skills"
check_directory "Bootstrap skill" ".github/skills/bootstrap"

check_directory "Global Revenue MCP repo" "$REVENUE_DIR"
check_file "Global Revenue MCP wrapper" "$REVENUE_MCP_COMMAND"
check_file "Global Revenue MCP runner" "${REVENUE_DIR}/script/stdiomcp-run"
if [ -x "$REVENUE_MCP_COMMAND" ]; then
  pass "Revenue MCP command" "$REVENUE_MCP_COMMAND"
else
  fail_status "Revenue MCP command" "Not executable: $REVENUE_MCP_COMMAND"
fi

if [ -f "${REVENUE_DIR}/.env" ]; then
  missing=""
  for var_name in SALESFORCE_USERNAME GITHUB_TOKEN ODOMETER_ACCESS_TOKEN SALESFORCE_ACCESS_TOKEN SALESFORCE_INSTANCE SALESFORCE_LOGIN_URL ODOMETER_URL; do
    if ! grep -q "^${var_name}=" "${REVENUE_DIR}/.env"; then
      missing="${missing} ${var_name}"
    fi
  done

  if [ -z "$missing" ]; then
    pass "Global Revenue MCP .env" "Required variables present"
  else
    fail_status "Global Revenue MCP .env" "Missing:${missing}"
  fi
else
  fail_status "Global Revenue MCP .env" "Missing ${REVENUE_DIR}/.env"
fi

if [ -f "${REVENUE_DIR}/.env" ]; then
  salesforce_username="$(grep '^SALESFORCE_USERNAME=' "${REVENUE_DIR}/.env" | head -n1 | cut -d= -f2- | tr -d '"')" || true
  if [ -n "${salesforce_username:-}" ]; then
    if sf org display --json --target-org "$salesforce_username" >/dev/null 2>&1; then
      pass "Salesforce auth" "$salesforce_username"
    else
      fail_status "Salesforce auth" "Re-run: cd ${REVENUE_DIR} && ./script/stdiomcp-setup"
    fi
  else
    warn_status "Salesforce auth" "Could not determine SALESFORCE_USERNAME"
  fi
fi

echo ""
if [ "$FAILURES" -eq 0 ]; then
  echo -e "${GREEN}Healthcheck passed.${NC}"
else
  echo -e "${RED}Healthcheck found ${FAILURES} issue(s).${NC}"
fi
echo ""

exit "$FAILURES"
