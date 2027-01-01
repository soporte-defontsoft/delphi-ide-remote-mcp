# `src/` — seven projects, one per folder

The server and everything it ships or runs lives here, **one project per folder** (the two
form renderers share theirs), and all seven are in
[`MCP-delphi.groupproj`](../MCP-delphi.groupproj), so a
*Build All* in the IDE or `BuildGroup.bat` at the root compiles every one of
them. The group has an eighth, the regression batteries in Delphi, in
[`tests/delphi/`](../tests/delphi). What each of the seven is for, whether it ships, and when it runs:

| Folder | Project | What it is for | Ships in the release zip? | When it runs |
|---|---|---|---|---|
| [`Server/`](Server) | **`DelphiLspMcp`** | **The product**: the Delphi IDE Remote MCP Server, 44 tools over stdio, HTTP or tray. Its `Lsp.*` units are the engine (encoding detector, safe editing, designer, build runner, remote run, jail) and its `Mcp.Tools*` units register the tools by family (several per unit). The other projects link the engine from this folder. | **Yes**, as `DelphiLspMcp.exe` | Always: it is the server. |
| [`StyleConvert/`](StyleConvert) | `DelphiStyleConvert` | Companion CLI that converts FMX style files between text and binary, inside a container of its own. `delphi_styles` `build`, `set` and `lint`, and an edit of a `.style`, run it; the server looks for it next to its own exe. | **Yes**, next to the server | Whenever an agent builds, sets or lints a style, or edits a `.style`. |
| [`Render/`](Render) | `DelphiFormRenderVcl`, `DelphiFormRenderFmx` | The two **form renderers**: a `.dfm` / `.fmx` to a PNG of what the IDE designer shows, with the IDE's design packages loaded into THEM, never into the server. Win32. `delphi_designer preview` runs them; the server looks for them next to its own exe. `Render/Pruebas/` holds their manual DUnitX battery (it launches the exes, so it runs from the user's session, not in `delphi_test`'s container). | **Yes**, next to the server | Every `delphi_designer preview` and `layout`, every reading or conversion of a binary `.dfm` (VCL helper), the writer judge of `insert` and `set`, and the reader `lint` and a form edit ask about a form with an inline frame or a property its class stores by code. |
| [`DesktopNode/`](DesktopNode) | `McpDesktopNode` | The **desktop node**: the server's eyes and hands on a target machine (screenshot, tap, double-tap, drag, scroll, hover, type, key, window list). One source, two binaries: Linux64 (GNOME: the compositor's own capture over PipeWire; KDE Plasma: the portal; libei for the hands) and Win64 (GDI + SendInput). | **Yes**, both binaries under `node/` | The server pushes it to each target on first use and runs it for every `delphi_desktop` gesture. |
| [`RunJob/`](RunJob) | `McpRunJob` | The **run-job launcher**: what PAServer starts on a target for every remote execution and every desktop gesture. It reads a job file, starts the native binary unattended with its arguments and leaves a watcher that writes the exit code. No shell anywhere. | **Yes**, both binaries under `node/` | Every `remote-run` and every desktop gesture on a PAServer target. |
| [`UnitTests/`](UnitTests) | `LspUnitTests` | The engine's **DUnitX suite**: unit tests of the encoding detector and its inverses, the designer binary shape and the RTL round trip, the `.dproj` hazard scan, the git argument splitter and its inverse, the captures, the message catalog (tags and outcomes), the Pascal lexer and the form renderers' protocol. The step below the black-box Python batteries in `tests/python/`. | No | `tests/python/test_engine_dunitx.py` runs its logic part through `delphi_test` and the whole suite directly in every regression; by hand, `delphi_test command=run` with the battery's filter, or the IDE. |

Three things ship that are **not** projects: `settings.example.ini` (the
configuration template), `connections/` (examples of the database and API
connections files) and `docs/`. The batteries, in `tests/python/` and in `tests/delphi/`, are the
harness, not a client, and the vendored MCP plumbing in `vendor/` is frozen against its
upstream: its local changes are listed in `vendor/VENDOR.md`.

## Building

- The whole group: **`BuildGroup.bat quiet build Release`** at the root. It also
  builds the node and the launcher for Linux64 against the project's SDK and
  copies the four binaries to `node/`, which is what the release packs. Those
  four are build output and are not versioned; `tests/python/release_check.py` refuses
  to package one that is missing or older than its sources.
- What to deploy: a Release build ends by assembling `DistribuirEjecutables/` at
  the root in the shape of the server's folder (the four `.exe` and `node/`), so
  updating an installation is copying its content over that folder with the
  service stopped. `BuildGroup.bat distribuir` rebuilds it alone, without
  compiling. No `settings.ini`, tokens or connection files: those belong to each
  machine. Not versioned.
- One project: `delphi_build` from an agent, or the IDE, or `Server/BuildMcp.bat`
  for the server alone. Binaries land under each folder's
  `Compiled\<Platform>\<Config>` (or `<Platform>\<Config>`: `Win32\Release` for the
  renderers) and never enter git.

Each folder carries its own README with the detail.
