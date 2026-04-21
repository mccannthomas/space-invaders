# revenue-workspace-template

> A starter template for setting up GitHub Copilot CLI with customer intelligence, M365 workplace data, and revenue analytics.

Use this repository as a template for your own workspace repository, then follow the one-time setup guide from your local checkout.

Make it your own by updating `.github/copilot-instructions.md` with your context and adding or editing skills in `.github/skills/`.

## Getting started

The setup flow only needs to happen once, so the detailed instructions live here:

- [Getting started guide](docs/getting-started.md)

Recommended onboarding:

1. Install GitHub App from https://ricksmit3000.github.io/latest-github-app/
2. Open your template-based repository locally
3. In Copilot, paste: `Use the bootstrap skill to set up this workspace`

Later, if you want to refresh or validate the setup again, ask Copilot to use the `bootstrap` skill for that too:

- `Use the bootstrap skill to refresh this workspace setup`
- `Use the bootstrap skill to validate this workspace setup`

## What you get

| Capability | What it does | Example prompt |
|------------|--------------|----------------|
| **WorkIQ** | Query emails, meetings, Teams, and calendar | *"What did Sarah say about the budget?"* |
| **Customer Dashboards** | Power BI, Staff Tools, and Proxima links | *"Show dashboards for Acme Corp"* |
| **Customer Issues** | Search across internal GitHub repos | *"Search customer issues for Contoso"* |
| **Revenue Analytics** | Salesforce, Kusto, and Odometer data | *"Find Salesforce account for ACME"* |
| **Bootstrap** | Guided setup, repair, and validation | *"Use the bootstrap skill to validate my setup"* |
| **Email Analytics** | Volume trends and top senders | *"Analyze my email patterns this month"* |
| **Meeting Calculator** | Meeting time and cost analysis | *"How much time do I spend in meetings?"* |
| **Org Chart** | Visual org chart for anyone | *"Show my org chart"* |
| **Daily Triage** | Morning inbox and calendar summary | *"What does my day look like?"* |
| **Channel Digest** | Teams channel activity summary | *"Summarize my channels today"* |
| ...and more | Planner search, SharePoint, and channel audit | |
