# Agent guide — how to use this server well

The agent's manual is [skills/SKILL.md](../skills/SKILL.md).
Give it to the agent as a skill, or paste it into its instructions (`CLAUDE.md`,
`AGENTS.md`, system prompt). It is written FOR the model, not for humans. Full
parameter reference: [TOOLS.md](TOOLS.md).

The short version:

1. **First call `delphi_workspace`** — roots, access level, virtual drives, which
   Delphi. **Then `delphi_help`** for the map of the tools. And **identify
   yourself**: `clientInfo.name` = your agent id, or `agent=<id>` on every
   `delphi_report` / `delphi_messages` call (a generic client name leaves
   your mail unread).
2. **Nothing of yours executes on the server** except a test project through `delphi_test` (`AllowTests`), what a project's build declares in a workspace with `AllowBuildScripts=1`, and a `delphi_paserver remote-run` whose profile's host is this machine: a program runs on the target of its profile, and when that host is this machine it runs here, as PAServer's user, outside any container.
3. **Nothing is hard-deleted**: `delphi_delete` moves to the trash and `delphi_move`
   restores from it. The exceptions: `delphi_delete purge=true`, allowed only
   inside the trash, and the trash itself, which keeps 15 days: older days are
   purged.
