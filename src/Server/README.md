# `src/Server/` — the server itself

`DelphiLspMcp.dproj` is the Delphi IDE Remote MCP Server: 44 tools over stdio, HTTP
(`--http`) or tray (`-gui`), LSP core included. What ships in every release. Its
`Lsp.*` units (the engine: encoding detector, safe editing, designer, build runner,
remote run...) and its 25 `Mcp.Tools*` units, which register the 44 tools by family
(`Mcp.Tools.Workspace` registers eight), live here, and the other
projects of the group link them from this folder.

Since 2026-09-24 every project of the repo has its own folder under `src/`:

| Folder | Project |
|---|---|
| `Server/` | the server (this folder) |
| `StyleConvert/` | `DelphiStyleConvert`, the FMX style converter `delphi_styles` drives |
| `Render/` | `DelphiFormRenderVcl` / `DelphiFormRenderFmx`, the form helpers `delphi_designer` drives (preview, layout, the writer judge, binary `.dfm` conversion) (`Lsp.FormRender` here launches them and reads their answer) |
| `UnitTests/` | `LspUnitTests`, the DUnitX suite of the engine, run by `delphi_test` |
| `DesktopNode/` | `McpDesktopNode`, the desktop node for Linux and Windows targets |
| `RunJob/` | `McpRunJob`, the native launcher PAServer starts for every remote job |

Build the server alone with **`BuildMcp.bat`** here (defaults: `quiet Win64 make Debug`;
the shipping exe is `BuildMcp.bat quiet Win64 build Release`), or the whole group
with [`BuildGroup.bat`](../../BuildGroup.bat) at the root. Binaries land under
`Compiled\<Platform>\<Config>` and never enter git.

The full picture — tools, security model, configuration — lives in the
[root README](../../README.md) and [`docs/`](../../docs).
