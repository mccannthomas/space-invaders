# Getting started

This guide walks through the one-time setup flow for a repository you create from the `revenue-workspace-template` template.

## 1. Create your repository from the template

Open this repository in GitHub and click **Use this template**.

<img src="assets/readme/use-this-template.png" alt="Use this template button in GitHub" width="840">

Create a new private repository from the template and pick the name you want to use.

<img src="assets/readme/create-template-repo.png" alt="Create a new repository from the template in GitHub" width="620">

## 2. Install GitHub App

Download the latest GitHub App from:

- https://ricksmit3000.github.io/latest-github-app/

If GitHub App is already installed, you can skip this step.

## 3. Open your new repository locally

Add your new repository to GitHub App, GitHub Desktop, or your preferred local workflow. In GitHub App, click the **+** menu and choose **GitHub repository...**.

<img src="assets/readme/github-app-add-repo.png" alt="Adding a GitHub repository in GitHub App" width="840">

Then search for the repository you just created, select it, and open it locally in GitHub App.

<img src="assets/readme/github-app-select-repo.png" alt="Selecting the new repository in GitHub App" width="520">

## 4. Run the guided setup

Once the repository is open locally, use the `bootstrap` skill in Copilot as the preferred guided path.

For example:

```text
Use the bootstrap skill to set up this workspace
```

The bootstrap skill orchestrates the setup phases, runs validation, and helps explain any failures.

## 5. Run the setup script directly (optional)

If you prefer to run the script yourself, open a terminal in your local repository folder and run:

```bash
./scripts/setup.sh --local
```

Re-running `./scripts/setup.sh --local` later is safe and updates what is already installed.

To validate the setup without changing anything:

```bash
./scripts/setup.sh --local --check
```

## Prefer to inspect first?

Once you have your own local copy of the repository:

```bash
cd /path/to/your/repository
less scripts/setup.sh
./scripts/setup.sh --local
```

Use `--local` so the script uses your current template checkout instead of cloning the source repository again.

## What the setup script installs

The setup script checks for and installs, if needed:

1. **Homebrew** - package manager ([brew.sh](https://brew.sh))
2. **Node.js** - needed for WorkIQ MCP server
3. **Go** - needed for the global Revenue MCP server
4. **Salesforce CLI** (`sf`) - needed for Revenue auth
5. **GitHub CLI** (`gh`) - needed for customer issue search
6. **Git** - needed for repo and MCP updates
7. **Python 3** - used by parts of the Copilot and MCP tooling
8. **jq** - used by the Revenue MCP wrapper
9. **uv/uvx** - needed for the `kusto-table-query` plugin's MCP server
10. **Copilot CLI** - via `curl -fsSL https://gh.io/copilot-install | bash`
11. **GitHub App** - checked and installed if missing on macOS, though the preferred onboarding path is to install it first from [latest-github-app](https://ricksmit3000.github.io/latest-github-app/)
12. **WorkIQ plugins** - from the [microsoft/work-iq](https://github.com/microsoft/work-iq) marketplace
13. **Revenue Agent Skills plugins** - `customer-prep`, `kusto-table-query`, and `revenue-data` from [github/revenue-agent-skills](https://github.com/github/revenue-agent-skills), or from a local sibling checkout when available
14. **Qubot plugin** - installed directly from [github/qubot](https://github.com/github/qubot)
15. **Project skills** - directly from `.github/skills/` in this repository, including `bootstrap`
16. **Global Revenue MCP server** - cloned to `~/revenue-mcp-server/`
17. **Revenue MCP wrapper** - installed at `~/revenue-mcp-server/script/revenue-mcp-wrapper` for plugin-managed Revenue MCP wiring

## Updating

Use the local repo copy as the main update path:

```bash
cd /path/to/your/repository
./scripts/setup.sh --local
```

This updates the installed plugins, refreshes the global Revenue MCP checkout, and keeps the local setup aligned with the latest repository changes. If a sibling `../revenue-agent-skills` checkout exists, the setup script registers that local marketplace instead of the published GitHub source.

For a quick validation pass after an update:

```bash
cd /path/to/your/repository
./scripts/setup.sh --local --check
```

If you are working through Copilot, ask the `bootstrap` skill to run the repair or validation flow for you. It should execute the setup and follow-up commands on your behalf when possible.

## Troubleshooting

| Problem | Fix |
|---------|-----|
| **GitHub App not installed yet** | Download it from `https://ricksmit3000.github.io/latest-github-app/` |
| **Salesforce token expired** | `cd ~/revenue-mcp-server && ./script/stdiomcp-setup` |
| **WorkIQ auth error** | Run `npx -y @microsoft/workiq accept-eula` (or `workiq accept-eula` if `workiq` is already on your `PATH`) and contact your M365 admin for consent if needed |
| **Customer issues search fails** | Run `gh auth login` and make sure you have access to internal repos |
| **Revenue MCP won't clone** | Ask your team for access to `github/revenue-mcp-server` |
| **Revenue plugins cannot find Revenue MCP** | Run `./scripts/setup.sh --local --phase revenue` to reinstall the wrapper at `~/revenue-mcp-server/script/revenue-mcp-wrapper` |
| **Validation fails after an update** | Run `./scripts/setup.sh --local --check` to see the failing component |

## Where things live

| What | Location |
|------|----------|
| Local template repo | Your own repository folder |
| Plugins | `~/.copilot/installed-plugins/` |
| Project skills | `.github/skills/` in your repository |
| Global Revenue MCP | `~/revenue-mcp-server/` |
| Revenue MCP wrapper | `~/revenue-mcp-server/script/revenue-mcp-wrapper` |
| Copilot config | `~/.copilot/config.json` |
