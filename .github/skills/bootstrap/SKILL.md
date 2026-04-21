---
name: bootstrap
description: >-
  Guided workspace setup, repair, and validation for revenue-workspace-template.
  Use when: "setup", "bootstrap", "onboarding", "new rep setup", "first time setup",
  "get me started", "install everything", "workspace setup", "validate setup",
  "repair setup", "healthcheck", "auth check".
---

# Bootstrap

Guided setup for this workspace template. The shell script is the source of truth for installation and configuration. This skill should orchestrate that script, not re-implement it.

## Goals

Use this skill to:

- handle a fresh one-time setup
- repair or refresh an existing setup
- validate an existing setup with a healthcheck
- orient the user after setup completes

## Source of truth

Always prefer the repository's built-in scripts over manual command lists:

- `./scripts/setup.sh --local` - full setup/update
- `./scripts/setup.sh --local --phase prereqs` - prerequisites only
- `./scripts/setup.sh --local --phase auth` - GitHub auth only
- `./scripts/setup.sh --local --phase app` - GitHub App only
- `./scripts/setup.sh --local --phase repo` - local repo preparation only
- `./scripts/setup.sh --local --phase plugins` - WorkIQ and revenue plugin installs
- `./scripts/setup.sh --local --phase revenue` - Revenue MCP setup and auth
- `./scripts/setup.sh --local --check` - validation only

Never duplicate the setup logic from `scripts/setup.sh` unless the script is missing or broken.

## Step 1 - Determine setup mode

Ask the user which of these they want:

1. **Fresh setup** - first-time install on this machine
2. **Repair/update** - refresh tooling, plugins, or Revenue MCP setup
3. **Validation only** - run health checks without changing setup

If the user already asked for one of these explicitly, do not ask again.

## Step 2 - Confirm local workspace

Before running anything, verify the user is inside their local `revenue-workspace-template` checkout.

If they are not in the repo yet:

1. point them to `docs/getting-started.md`
2. explain that the preferred path is GitHub template -> open locally -> run `./scripts/setup.sh --local`
3. stop there instead of guessing a clone path

## Step 3 - Orchestrate the script

### Fresh setup

Walk through these phases in order:

1. `./scripts/setup.sh --local --phase prereqs`
2. `./scripts/setup.sh --local --phase auth`
3. `./scripts/setup.sh --local --phase app`
4. `./scripts/setup.sh --local --phase plugins`
5. `./scripts/setup.sh --local --phase revenue`
6. `./scripts/setup.sh --local --check`

Pause briefly after each phase, summarize what it did, and surface any warnings clearly.

### Repair/update

Start with:

```bash
./scripts/setup.sh --local
```

If the user only wants a targeted repair, prefer the matching phase:

- plugin problems -> `--phase plugins`
- Revenue MCP/auth problems -> `--phase revenue`
- prerequisites missing -> `--phase prereqs`

Finish with:

```bash
./scripts/setup.sh --local --check
```

### Validation only

Run:

```bash
./scripts/setup.sh --local --check
```

Return a compact summary of passes and failures.

## Step 3b - Handle common blockers directly

If `./scripts/setup.sh --local --check` or the user reports a known setup problem, prefer running the matching repair step yourself instead of only pasting a command back to the user. Re-run `./scripts/setup.sh --local --check` after any repair attempt.

- GitHub auth or customer issue search failures -> run `gh auth login --hostname github.com --web`
- WorkIQ auth or EULA failures -> run `npx -y @microsoft/workiq accept-eula`
- GitHub App missing -> run `./scripts/setup.sh --local --phase app`
- Revenue MCP or Salesforce auth failures -> prefer `./scripts/setup.sh --local --phase revenue`; if Revenue MCP already exists and only auth is stale, run `cd ~/revenue-mcp-server && ./script/stdiomcp-setup`
- Validation failures after an update -> use the failing check to choose the narrowest repair phase (`auth`, `app`, `plugins`, or `revenue`)

If the fix requires access or a manual restart, explain that clearly instead of implying Copilot completed it:

- WorkIQ still failing after EULA acceptance -> ask the user to contact their M365 admin for consent
- Customer issue search still failing after `gh auth login` -> ask the user to confirm access to the required internal repos
- Revenue MCP won't clone -> ask the team for access to `github/revenue-mcp-server`
- Revenue plugins cannot find Revenue MCP -> run `./scripts/setup.sh --local --phase revenue` to reinstall the wrapper at `~/revenue-mcp-server/script/revenue-mcp-wrapper`

## Step 4 - Explain what changed

After setup or repair, explain the resulting model clearly:

- project skills live in `.github/skills/`
- marketplace plugins are installed from `microsoft/work-iq` and from `github/revenue-agent-skills` (or a local `revenue-agent-skills` checkout when available)
- Revenue MCP is installed by the script in `~/revenue-mcp-server`
- revenue plugins call the fixed wrapper path at `~/revenue-mcp-server/script/revenue-mcp-wrapper`

## Step 5 - Orient the user

Point the user to:

1. `docs/getting-started.md` for the one-time setup flow
2. `./scripts/setup.sh --local --check` for future validation
3. a few example prompts after setup, such as:
   - "What's on my calendar tomorrow?"
   - "Show dashboards for Acme Corp"
   - "Find the account context for ACME in Kusto"

## Behavior rules

1. Do not silently batch unrelated changes without explaining the phase.
2. Do not manually write MCP config for revenue plugins - let the installed plugins own that.
3. Keep Revenue MCP setup in the shell script - it needs cloning, auth, and wrapper installation.
4. Prefer `./scripts/setup.sh --local --check` over ad hoc validation commands.
5. If a phase fails, stop, explain the blocker, and suggest the next best phase or fix.
