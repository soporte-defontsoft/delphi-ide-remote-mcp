# Delphi IDE Remote MCP Server

[![Latest release](https://img.shields.io/badge/download-v1.41.0-blue)](https://github.com/soporte-defontsoft/delphi-ide-remote-mcp/releases/latest)
[![License: MIT](https://img.shields.io/badge/license-MIT-green.svg)](LICENSE)

![Delphi IDE Remote MCP — RAD Studio as a remote backend for AI programming agents: any MCP client on one side, Windows/Linux/Android test targets on the other, one workspace-jailed server in the middle](docs/media/hero.webp)

![An AI agent, asked for one thing, adds a button to a Delphi form, writes its code, builds it for Linux, opens the application on the Linux machine, presses the button and checks what changed](docs/media/demo.gif)

*One request, and what an agent did with it: a real run, shortened. The application, its orders and its customers are made up; the title card, the pointer and the red frames are drawn on top.* **[The whole run, step by step →](docs/DEMO.md)**: what the agent was told and what it said, every call with its time, and the code it wrote.

**An MCP server that remote-controls a full RAD Studio (Delphi IDE) installation — language server, build system, deploy chain — so you can develop in Delphi from any platform. And the agent gets eyes and hands on a real screen too — an Android device, a Linux desktop (GNOME or KDE Plasma) or a Windows desktop behind a PAServer (the server's own included): it sees what is there and drives it.**

📦 **[Download the ready-made Windows binary →](https://github.com/soporte-defontsoft/delphi-ide-remote-mcp/releases/latest)** (no Delphi needed to *run* the server binary; the machine it runs on needs its own licensed RAD Studio). 🚀 **[Quickstart: five steps from zero to the first call →](QUICKSTART.md)** — unzip on the Delphi PC, a five-line `settings.ini`, `-gui`, connect a client, `delphi_workspace`.

The Windows machine holds RAD Studio and the projects. You work from wherever you actually want to be: a Linux laptop, a Mac, a cloud agent, a CI runner. Understand the code, edit it safely, scaffold, build, run, package, fetch the binaries, commit — and then deploy to a real target and **watch your app run there, pressing its buttons yourself** — the whole cycle over MCP, with Delphi installed on **neither** the client nor the agent.

It is not a language-server bridge. Semantic understanding is one capability of many, and it is the one that is genuinely hard, so it runs on Embarcadero's official `DelphiLSP.exe` — the same engine behind Code Insight in the RAD Studio IDE. But the language server backs **8 of the 44 tools**; the other 36 are the working day: the safe editing engine, MSBuild, git, the file tools, the project scaffolder, the deploy chain (PAServer, adb), the RAD Studio help, the knowledge vault. See [What each tool actually runs on](#what-each-tool-actually-runs-on) for the exact split.

Runs as a **Windows Service**, a terminal process or a tray app — one executable, three modes — keeping language-server processes warm across agent sessions and serving multiple AI clients (Claude Code, Claude Desktop, or any MCP client) over Streamable HTTP, with a classic stdio mode as well. It speaks MCP 2026-07-28, which has no handshake and no sessions, next to the sessions of the earlier revisions, on the same endpoint. A call that takes long goes on as a task of that revision for the clients that offer them, so the agent keeps working while it builds; every other client gets its answer in the call, as always.

> **Status: latest 1.41.0 (published 2027-01-01, validated by its batteries and, before the release, through Hermes on a second machine by Mistral 5 Nano Preview).** Covered by 603 regression batteries (end-to-end ones that talk MCP to the built server, and static checks of the docs, the sources and the harness) — 13,258 checks, and the same ones again in Delphi — against DelphiLSP 37.0 (RAD Studio 13), and by a full day of real-world field testing by an independent agent using it as a client. A minor version adds tools or capabilities, a patch fixes, and a documented contract that changes is announced in the CHANGELOG first. See [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) and [docs/DELPHILSP-NOTES.md](docs/DELPHILSP-NOTES.md) for the measured research this project is built on, [CHANGELOG.md](CHANGELOG.md) for versions, and [docs/ROADMAP.md](docs/ROADMAP.md) for what is delivered, open, parked or declined.

## Why

AI agents working on Delphi codebases are usually limited to text search (grep). This server gives them the **full remote development workflow over Delphi and its projects** — understand, edit safely, verify, build, deploy, run and drive the result — through the real compiler front-end and inside an operator-declared jail. In short: **RAD Studio turned into a remote backend for programming agents.**

**The core idea: centralize Delphi, work from anywhere.** One Windows PC or VM holds the RAD Studio installation and the projects; this server runs there. Everything else — your laptop, a Linux box, a CI runner, an agent in the cloud — connects over MCP HTTP and gets the full development cycle (locate a project, read, edit, scaffold, build, run, download the binaries, commit) **without installing Delphi, or anything at all, on the client side**.

**The showpiece: your app on a real Linux desktop, seen and driven from the agent.** Deploy to a Linux machine (GNOME or KDE Plasma) through PAServer, launch it with `remote-run` (the program is not killed when the call returns — a window is meant to stay up), and then `delphi_desktop` brings the **whole desktop back as a PNG**, presses the exact pixel you measured, types into your app, walks its windows. Beyond PAServer itself there are no prerequisites and nothing to install by hand on the target: it executes what this server sends, and the tiny helper node — **shipped inside this release** — deploys and updates itself on first use. It is the same eyes-and-hands idea `delphi_adb` gives you on Android — pointed at a Linux desktop. It speaks GNOME and KDE Plasma (Zorin and Fedora, measured live). And the node itself is the proof of the whole premise: **it was developed entirely through this server** — an AI agent on the other end of the MCP wrote it, compiled it, deployed it and debugged it against the live targets, without ever sitting at the Windows machine. This repo dogfoods its own tools.

**And the same eyes and hands on a Windows desktop - including the server's own.** Since 1.0.16 there is ONE desktop tool, `delphi_desktop`, and the machine is a parameter: the PAServer profile. Point it at a Linux, at a Windows with PAServer, or at this very server when a PAServer runs in its user session (`windows-local`, 127.0.0.1): same node, same gestures, same permissions (`AllowRemoteRun`, `RemoteHosts` and, per host, `DesktopAllowedHosts` to see and act or `DesktopViewHosts` only to see). Every remote execution - Linux or Windows - goes through ONE mechanism: a job file (the binary, the output file, then one argument per line) and a native launcher (`node\McpRunJob`, `node\McpRunJob.exe`) that PAServer starts; there is no shell in the path, so an agent's arguments reach the program as argv, untouched on Linux and, on Windows, as Delphi's `ParamStr` reads them (one it cannot receive - with a double quote, or empty - is refused first: `RUN-025`; one with a line break or a NUL, on any target: `RUN-026`). The old name, `delphi_adb_linux`, no longer exists.

## Use cases

Two credential levels — a full read-write token, and a read-only one — let very different agents share the same live codebase safely. The read-only level can read, search, navigate symbols, get diagnostics, follow definitions into RTL/VCL and installed components, download files and run query-only git; it changes **nothing** in your projects: its only effects are filing a report (`delphi_report`) and consuming its own mail (`delphi_messages read`). That opens up a range of setups:

- **Move your daily work to another OS.** The Windows box with RAD Studio becomes a remote build server; you drive it from a Linux laptop, a Mac, or a cloud agent. Full read-write token, VPN/LAN only. Edit, scaffold, build, run, fetch the binaries, commit — Delphi never leaves the server.
- **Deploy-and-verify on a real Linux desktop, hands on the app.** Build on Windows, deploy over PAServer, launch with `remote-run`, then SEE the Linux desktop (GNOME or KDE Plasma) and drive the app — tap its buttons, type into its fields, close its windows — all from the agent, with nothing installed on the Linux box. The closing mile of the cycle: not "it compiled", but "I watched it run and used it". Since 1.0.16 the launch also works when PAServer runs as a **service** on the target: the launcher completes the graphical session's `DISPLAY` / `WAYLAND_DISPLAY` / `XAUTHORITY` when PAServer did not inherit them, and the answer says so (`graphicalEnv`).
- **A documentation / wiki / RAG agent that cross-checks the real source.** Give it the read-only token. It maintains the wiki or answers questions from a RAG index, and whenever it needs to be sure, it confirms the claim against the actual code — "does `TOrderService.Post` really validate the tax id?" — instead of trusting a possibly-stale document. Grounded answers, no write risk to the code.
- **A code-review / audit agent on every branch.** Read-only. It reads diffs, walks symbols with compiler-grade accuracy, follows calls cross-unit and into VCL, runs on-demand diagnostics (real E/W/H codes, no build) — and cannot alter the tree it is reviewing.
- **An onboarding / Q&A assistant for the team.** Read-only, pointed at the whole `Roots`. New developers ask "where is X handled, what calls Y, what's the type of Z" and get answers from the live sources, not a wiki that drifts.
- **The programming agent + the reviewing agent, side by side.** One holds the read-write token and does the work; another holds the read-only token and independently checks it — two agents, one codebase, only one able to write.
- **A CI / release runner.** Read-write on a locked-down VM: pull, build Release, package the deploy, upload/fetch artifacts, tag — all over MCP, no interactive IDE.

An agent can also be pointed at the **library read zone** (RTL/VCL sources and installed third-party components) to reason about framework or component internals, still without any write capability.

**Several agents at once is a supported case, and it is measured.** The HTTP host serves every request on its own thread, and each one carries its own workspace and access level, so two agents with different tokens never see each other's jail. Where they DO meet is the machine underneath: the writes of one file, a project's `.dpr`, msbuild, the desktop, a target machine. Those are serialized — one build at a time (the answer says how long it queued), one edit at a time per server, one gesture at a time per desktop or per PAServer profile — and the artifacts that used to collide (screenshots, reports, packages, backups) now carry a name of their own. `tests/python/test_concurrencia.py` fires bursts of simultaneous agents at all of it and checks the disk afterwards. Two caveats stay honest: **the locks are per process**, so running a second server against the same tree (a tray plus a stdio client, for instance) puts them outside each other's reach; and serialized is not coordinated — two agents editing the same file take turns, they do not agree. While a long write runs (a move, a delete, a build, a test, git...), the same call by the same named agent is refused (`SYS-042`), a write where it is writing is refused (`SYS-043`) and a read there says it may be half done (`SYS-044`); builds and tests of other agents still queue.

## What each tool actually runs on

The language server is the hardest part to get right, but it is not most of the server. Of the 39 core tools, **exactly 8 are backed by DelphiLSP**; the other 31 never touch it (plus 5 optional `vault_*` tools, registered only when you configure a vault). This matters in practice: the LSP-backed tools are the only ones that need a resolvable project configuration — the rest work on any folder inside the roots.

**Backed by DelphiLSP (8):** `delphi_symbols`, `delphi_definition`, `delphi_hover`, `delphi_completion`, `delphi_signature`, `delphi_diagnostics`, `delphi_references` (hybrid — LSP-validated, see the table) and `delphi_rename_symbol` (semantic rename built on definition + references; `mode=apply` writes it through the changeset engine).

**NOT DelphiLSP (the other 31):** `delphi_read`, `delphi_edit`, `delphi_textedit`, `delphi_create`, `delphi_build`, `delphi_list`, `delphi_search`, `delphi_projects`, `delphi_workspace`, `delphi_move`, `delphi_delete`, `delphi_fetch`, `delphi_upload`, `delphi_package`, `delphi_git`, `delphi_installs`, `delphi_config`, `delphi_paserver`, `delphi_adb`, `delphi_desktop`, `delphi_components`, `delphi_styles`, `delphi_messages`, `delphi_changeset`, `delphi_designer`, `delphi_test`, `delphi_report`, `delphi_help`, `delphi_docs`, `delphi_db`, `delphi_api` — plus the 5 `vault_*` tools. These run on MSBuild, git, the filesystem, the registry, adb, the safe-editing engine, the installed RAD Studio help, FireDAC, WinHTTP and your vault.

The table below says which engine each one uses and why it matters:

| Engine | Tools | What that means for you |
|---|---|---|
| **DelphiLSP** (official, compiler-grade) | `delphi_symbols`, `delphi_definition`, `delphi_hover`, `delphi_completion`, `delphi_signature`, `delphi_diagnostics` | Real semantic answers, not grep: resolves inheritance, `with`, overloads, and follows into RTL/VCL. Runs with settings the server makes from the `.dproj` on every request, for the configuration and platform the project selects (Win32 when that platform is not Windows: Code Insight is a Windows front end; the IDE's `.delphilsp.json` is never read). |
| **DelphiLSP + disk scan** (hybrid) | `delphi_references`, and `delphi_rename_symbol` (built on definition + references, writing through the changeset engine) | The LSP has no `references`, so candidates are scanned from disk and then each one is *validated* by asking the LSP where it resolves to. Verified against the live compiler, never an index. A name written in a comment, or in a string where it is prose (a message, a log), is **not** a reference: it goes to `mentions`, listed but harmless, instead of counting as `unverified` and blocking a rename; a string that IS the name (`'Edit1'`, `'Unit.TX'`) is listed in `nameStrings`, and a rename leaves it and puts it before you (`RENAME-051`). |
| **Own safe-editing engine** | `delphi_read`, `delphi_edit`, `delphi_textedit`, `delphi_create`, `delphi_changeset` | Anchored edits with encoding preserved (ANSI vs UTF-8), atomic writes, automatic backups, designer-file awareness. No LSP involved. `delphi_changeset` runs several files through it as one transaction: on a failure the server puts back its own changes, and names a file it cannot put back or that another process changed meanwhile (`SYS-018`) |
| **MSBuild** (`msbuild.exe` by its full path, in the environment the server reads from `rsvars.bat`, located via the registry) | `delphi_build` | The real compiler and linker. The LSP cannot build — it has no such operation. A failed build with F2613 (or F1027, what the Linux and Android compilers of 13.2 say) names each missing unit and where its `.pas` lives in the library zone (`missingUnits`), with the `add-searchpath` to run; one with `E2003` names the `delphi_docs` search that gives the unit of the name it does not know (`undeclaredNote`) |
| **MSBuild, then a sandboxed runner** | `delphi_test` | **Does it WORK, not just compile**: `discover` finds the test projects (DUnitX, or console runners that use DUnit or whose name says test or spec), `run` builds and runs one in a Windows container of its own, on a copy of its output folder (nothing else, no network; memory and CPU capped), and answers structured (from DUnitX's or DUnit's own summary, or one PASS/FAIL line per check) — total/passed/failed, the failing lines, exitCode, duration. Own opt-in (`AllowTests`) |
| **The filesystem, jailed** | `delphi_list`, `delphi_search`, `delphi_projects`, `delphi_workspace`, `delphi_move`, `delphi_delete`, `delphi_fetch`, `delphi_upload`, `delphi_package` | Navigation, transfer and housekeeping inside the workspace roots. |
| **`git.exe`**, arguments composed by the server | `delphi_git` | Query commands at every level; writes only read-write. Never a shell, and never on a repository that lives outside the roots: its root folder and its `.git` go through the gate too, and git runs pinned to them. A remote that is a folder goes through the same gate, and so does every path in `paths`: a share or a device path is refused before git runs (until 1.18.1 git opened the network with the service's account), a virtual unit becomes the real path. Since 1.19.0 there are no free arguments: each command takes its own fields and the server composes the line, choosing from what git reports (a revision it finds, a name it accepts, a remote of the repository). |
| **Registry / IDE configuration** | `delphi_installs`, `delphi_config`, `delphi_paserver` | Which RAD Studio versions exist, project platforms and output paths, remote-target profiles and SDKs. |
| **The IDE's own `adb`** (found via the SDK Manager's `.sdk` files) | `delphi_adb` | The Android devices hanging off the server — discover, attach, install, run, stop, screenshot, tap, key, logcat — with the exact adb the IDE itself uses. |
| **The desktop of a PAServer target** - Linux, Windows, or this server itself (a small Delphi node this server deploys there) | `delphi_desktop` | Bring the desktop, or one window of it, here as a PNG, measure the pixel, press it, type into it, and see what it did to the part you were looking at. Nothing installed on the target beyond the node itself; the machine is the `profile` parameter. |
| **Its own `.style` parser and `DelphiStyleConvert.exe`** | `delphi_styles` | **FMX styles by StyleName**: `view`/`get` a text `.style`, `set` one property of a style or of a part, `clone` a variant, `delete` one, `insert` a new style or a part inside one, `delete` a part, `lint` (duplicated StyleNames, `StyleLookup` values of the project's `.fmx`/`.pas` that no style defines (a form or frame whose StyleBook cannot be read goes apart: `formsWithAStyleBook`), colors with fewer than 8 hex digits, design tokens missing in a theme, `.rc` entries without file, what FMX ignores when it loads them and what it cannot load at all) and `build` (text `.style` → `.bin.style` the app embeds, `.rc` → `.res`). Ships `DelphiStyleConvert.exe` next to the server, run inside a Windows container of its own on a copy of the style |
| **The IDE's registry** (Known Packages — what the palette loads) | `delphi_components` | The design packages installed in the server's RAD Studio, whatever the install channel — what the agent has available to program with. List only; installing stays a human decision. |
| **Its form reader, and the IDE's own form code** (tables generated from the active Delphi's sources; two 32-bit helpers, `DelphiFormRenderVcl.exe` and `DelphiFormRenderFmx.exe`, that load the IDE's packages) | `delphi_designer` | What a class publishes, the form tree, `lint` and `check-binding` come from the tables; `preview`, `layout`, a binary `.dfm` and the check of what the IDE would save run the IDE's form code, in a Windows container of their own (RAD Studio 13 only: see [Requirements](#requirements)). `insert`, `set` and `delete` write the form and its unit as the IDE does |
| **The RAD Studio help** (the `.chm` files the IDE registers - the ones F1 opens - read in place with Windows' own help storage) | `delphi_docs` | The documentation of the Delphi installed here, as a wiki the agent pages through: `search` gives a short list (id + title, the best first; `framework=vcl\|fmx` for a class both have), `read` gives one page as text in chunks. It asks for no switch, in any workspace: it opens only the help files the IDE itself registers. For an exact signature the installed sources win (`delphi_hover`, `delphi_definition`). |
| **FireDAC** (the drivers the server links: SQL Server, PostgreSQL) | `delphi_db` | The databases of the connections file the operator writes, opened per workspace (`DbAllowedProjects`): the server composes the SQL and FireDAC turns it into each dialect, every value travels as a parameter, a read is always rolled back and a write commits only when the database accepts it. The agent never writes SQL and never sees a server or a credential. |
| **WinHTTP** (Windows' HTTP client) | `delphi_api` | The APIs of the operator's connections file (`ApiAllowedProjects`): a request by method and a path relative to the API; redirects returned, never followed; the service's Windows account never offered; with a certificate pin, only the server holding that key is spoken to. |
| **Your Markdown vault** | `vault_read`, `vault_search`, `vault_append`, `vault_create`, `vault_patch` | Persistent memory, isolated from the code tools (see below). |
| **A folder the server owns** | `delphi_messages` | The operator's **mailbox** (the way back of `delphi_report`, and where the answer of a call goes when its client gave up on it, `SYS-041`): `.md` files left in `messages\<workspace>\<agent>\` are delivered by `read`, which deletes them (one whose delete fails comes again, and the answer says so: `MSGS-008`); while one waits every tool answer ends with a `PENDING MESSAGES` line (in a JSON answer, its `mailbox` field). The workspace folder is `Workspace.` and its name in lower case (`messages\Workspace.claude\hermes\`), plus `-` and eight characters of its MD5 when the name has spaces, accents or signs (`[Workspace.Hermes VM]` is `Workspace.hermes-vm-xxxxxxxx`), taken from the token: one workspace never sees another's mail |
| **The same folder** (`reports\`) | `delphi_report` | The feedback channel back to us, at every access level: with the mail `delphi_messages read` consumes, the only effects a read-only client has. Reports land in `reports\<workspace>\<agent>\`, and `command=list` / `read` show them to that workspace only, moving nothing |
| **The server's own tool registry** | `delphi_help` | The map: a task → tool table, the house rules, and `command=tool`, the live schema of one tool as this session sees it (`HELP-010` for one it cannot use) |

## Persistent memory for your agents (optional)

Every session, your agent starts from zero. It can read your code, but it does
not know *why* that unit is built the way it is, which conventions your team
follows, what was already tried and rejected, or where a project stands today.
So you explain it again. And the next session, again.

Give a workspace a `VaultPath=` pointing at a folder of Markdown notes — an Obsidian vault, or just
a folder — and that stops. The agent gets **`vault_read` and `vault_search`**:
a memory it consults before touching the code. Optionally (`VaultReadOnly=0`) it also
gets **`vault_append`, `vault_create` and `vault_patch`**, so it records what it
learned for the next session — and for the next agent.

This matters most in the remote setup this server exists for: an agent on Linux
has no filesystem access to the Windows machine at all, so without this its
memory is whatever fits in one conversation.

It works by itself. On connect the agent is told there is a vault and to start
with `vault_read` (no path); that one call returns the vault's **rules** and its
**index**, and from the index descriptions it loads only the notes that apply —
lazy loading, so a memory that grows for years still fits in a context window.

Two design choices worth knowing before you enable it:

- **The doctrine lives in the vault, not in this server.** Your rules are a file
  *inside* your vault (`AGENTS-VAULT.md`), so two people can point this at two
  different vaults and each gets their own conventions, in their own language.
  Nothing about your way of working is hardcoded here.
- **What can be enforced by code is enforced by the server**, not left to the
  model to remember: the original of any note is backed up before it changes,
  the rules, the index, the write guide and the instructions the server sends
  to every client are never writable, and there is no rewrite, delete
  or move — only append, create and anchored replace. A confused model cannot
  destroy accumulated knowledge.

Off unless you configure it. Point `DELPHI_MCP_VAULT_PATH` (the local launch mode) at an empty folder and the server creates
a working starter vault for you; for a `[Workspace.<name>] VaultPath=` copy the ready-made one in
[`examples/vault/`](examples/vault/). **Full explanation: [docs/VAULT.md](docs/VAULT.md).**

## The four questions every Delphi developer asks first

Not "what tools are there" — that is the table below. These are the objections a Delphi person
raises before letting any agent near their tree, and the honest state of each. Every claim here
was re-checked against the running server by an agent whose job was to disprove it; where
something is *not* solved, or only half solved, it says so.

**"An AI will corrupt my `.dfm`."** The likeliest failure. Three defences, in order: a **binary**
`.dfm`/`.fmx` is never written as text — every tool that writes refuses it, in both shapes, the raw
`TPF0` stream and the resource-wrapped form it actually takes on disk; `delphi_read` and the
`delphi_designer` readers show it as text on the fly, with the IDE's own conversion, and say so;
and `delphi_designer to-text` / `to-binary` convert it on disk, backup first. A **text** one is validated by
`delphi_designer lint` against the framework tables of the active Delphi (what the class actually
publishes, not a guessed list): properties that do not exist, properties that exist but are not
published, values their type does not take (bad enum values and set members, a `Color = 'hola'`: the checks of `set`), each with its line, *before* MSBuild ever sees
the file. And `delphi_designer check-binding` answers the question the compiler never asks — does
the `.dfm` agree with the class? A component with no published field whose class neither another
published field declares nor its unit registers,
an `OnClick` naming a method that is not there **or one declared outside `published`** (the form
loader only sees published methods), a duplicate component name, an event left without a value:
every one of those **builds perfectly and throws when the form is created**, on a machine where
nobody is watching. A component that loads without its field (another published field has its
class, or its unit registers it) is listed apart (`componentsLoadedWithoutField`; `clean` stays
true, because the form loads): the code cannot name it. It follows
inheritance as far as the unit goes and says so when the ancestor lives elsewhere, rather than
reporting inherited members as missing. And the commonest edits do not go through hand-written text
at all: `delphi_designer insert`, `set` and `delete` compose the lines the IDE would write, check
them against the same tables first, and write the form (and its unit, when the edit touches it;
every file that names it, when the form itself is renamed) all
or nothing (before it replaces a file the server checks, by its Windows stamp, that the file is still what the call read or last wrote, and does not write over another process's save: `SYS-047`; on a failure it puts back what it wrote, names a file of its own it cannot put back or that another process changed after it wrote it, `SYS-018`, and names apart the files it never wrote that another process changed, left as they are: `SYS-048`; the limits are in [ROADMAP.md](docs/ROADMAP.md#declared-limits)). `insert` places controls and non-visual components alike - a dataset, a menu, a timer, on
the form itself, or inside the component that holds it: a menu item in its menu, a field in its dataset, an
animation in its control - and does what dropping one does in the IDE: the component is created by its own
class on the loaded form (a FireDAC query takes the form's connection, a main menu becomes the form's
menu), and the units its selection editors add go into the `uses` with the class's own. `delete`
does what removing one does in the IDE: what that makes the IDE write in the other components - a
button keeps the Caption its deleted action gave it, the control below a deleted `alTop` panel moves
up - is written too, and the answer lists it. `set prop=ClassName` gives a component another class of its own class line (a
descendant or an ancestor) and writes, as the IDE would, its field, its uses - the units the new class's
selection editors ask for included - and its block; a class of another line is refused with the way there. `set` writes several components in one call (`items`), a
whole list or collection as the form writes it (a query's `SQL`, a grid's columns) or only the items to
add at the end of one (`append`: the icons of an image list without resending its others), and a place among
controls aligned the same way that the IDE's load confirms before writing (`alignedOrder`); `flatten`
makes an inherited form stop inheriting, as the IDE's writer would save it with its whole chain loaded.
Those tables are **read from each installed Delphi's own source** — the IDE's Library Search Path
and Browsing Path, Win32 and Win64, so the components you installed from source are in too —
never compiled into the server for one version. Every class, enumeration and set is known by its
**unit** (the VCL's `TFont` and TeeChart's are two classes; FireDAC's and IBX's `TIBProtocol` two
enumerations), and what a class streams **by code** without publishing it is read as well — its
`DefineProperties`: `Left`/`Top` of a non-visual component, `TField.Lookup`, the old FMX names a
`TLabel` still loads (`Font.Size`). When two units declare a component with the same name, the one
a source registers on the palette names it in a form; when nothing decides, the form line is not
judged and the lint says so. At startup the server generates, in the background, the table of every
Delphi that has none (≈14 s for the 3,938 units of a RAD Studio 13 with JVCL, QuickReport and ICS)
and keeps it in `%LOCALAPPDATA%\DelphiLspMcp\designer` with a fingerprint of that source: install or
touch a component and the first designer call after it regenerates the table in the background
while the previous one answers. No call ever generates inside an edit: an edit of a form made
before the first table exists says it did not check (`DSGN-052`), and a `delphi_designer` insert,
set or delete that needs it waits up to 30 s for the one being generated and otherwise writes nothing
and says to try again in a minute (`DSGN-051`). A Delphi with no source gets no
table and the designer says so (`DSGN-050`) instead of checking a form against another version. The
class a property *really* holds is chosen by code (`TLabel.TextSettings` holds a
`TLabelTextSettings`), so going down such a property the lint accepts what a descendant of the
declared type publishes. Measured on the 669 text forms of the RAD Studio Samples: no warning,
except six lines whose class a package registers without source (`tests/python/test_designer_corpus.py`).
The tables name the classes, published properties and enum members of every component in those
paths, for every workspace whatever its `LibraryZone` - names, not source.
*Not solved:* `preview` draws the form as the designer shows it and `layout` resolves the geometry
and catches overlaps, zero-size controls and anything falling outside its container, but neither
can tell you the result is *pretty*. Members inside an inactive `{$IFDEF}` are counted as if they
compiled. Neither `lint` nor `check-binding` checks that `Action = X` names a component that exists -
it may live in another module -; `lint` judges the class of one written in the form (1.35), and a
component whose published field is of another class (1.35) and a handler whose signature does not fit
its event (`eventsWithOtherSignature`, 1.29) are listed.

**"MSBuild output will flood the context."** `delphi_build` never returns raw log. It returns one
already-extracted line per problem in `errors[]`, `warnings[]` and `hints[]` (the last two with `verbosity=normal` or `verbose`), as MSBuild classifies them — file, line, code and message (a line dcc cut short, which MSBuild cannot classify, comes as dcc printed it, and `cutMessagesNote` says so),
though **not** a separate column field — plus an `outputTail` capped at ~25 lines and `firstError`,
because one `E2009` can spawn seven `E2250` that look like unrelated failures, and an agent that
chases the last error chases noise. `errors[]` itself is **not** capped: a build with forty errors
returns forty, deliberately, since truncating the list is how "it only had one problem" gets
believed. Same shape for `delphi_test`: total/passed/failed and the failing lines, not a console
dump — and when the runner prints a format this server cannot count, a non-zero exit code is
reported as a failure, never as "it ended fine".

**"Files get locked — by the IDE, by a hung exe — and everything dies with Access Denied."**
Real, and it surfaces cleanly: a locked output is one `F2039 Could not create output file`,
already parsed into `errors[]`, with a hint naming the likely cause (the app still running, the
IDE holding the target, an antivirus). **This server will not kill processes on the host** — that
is deliberate, not missing: a human may be sitting at that IDE. Test runs are the exception and
kill only their own child, on their own timeout. **What the server itself holds, the server lets
go of:** the DelphiLSP engine makes the folder of the project's main source its current
directory when it loads the project's settings, and Windows will not rename or delete the
current directory of a live process, so before a folder is deleted, moved, purged or removed as
a git worktree - or a `delphi_git` switch, merge, stash or pull rewrites the tree - the engines
of the projects inside it are stopped (what rewrites nothing stops nobody: `stash list`, `switch`
with `create`; and `stash` with `paths` stops the ones of those folders only). They start
again on the next request; a request of
another agent that was in flight on one of them is told at once (`LSP-033`: repeat it), and no
engine is started under a folder while it is being taken away (`LSP-032`). Until then a single
`delphi_hover` was enough for `delphi_delete` of the project's folder to answer `FILE-036`.
`pull` does its network half first, as a `fetch`, with nobody stopped; the pull that follows
finds its commits there and is the one that stops the engines.
*Not solved:* an agent cannot confirm **which**
of those causes it is — there is no process or handle listing here, by the same decision.

**"What about my third-party packages — Boss, GetIt, submodules?"** Search paths are first-class:
`delphi_config command=add-searchpath` edits them **per platform** (or for all), several folders in one call (`paths`; a search path
of one Debug/Release configuration goes with `set-property`), `delphi_config command=view` reports what a
project resolves against, `delphi_components` lists what is installed in the IDE, and the library
read zone lets an agent read RTL/VCL and component sources without any write rights. A failed
build reports `missingUnits` with the folders that do hold each unit — *though it looks through
the installed component sources, not through your own workspace.* A Linux link that fails with `cannot find -lX` because the pulled sysroot lacks the `-dev` name (`libX.so`) is completed in the SDK from the versioned library it does have, retried once and reported in `sdkLinkNote` - nothing to install on the target.
*Deliberately absent:* running `boss install` / package managers. That is arbitrary code
downloaded from the internet and executed on the build host — exactly what the git
remote allowlist and the host allowlist exist to gate. If you want it, it needs its own opt-in
switch and its own allowlist; it will not arrive by accident.

> **Start here, whoever you are** - right after `delphi_workspace`. `delphi_help` is the map: `command=tasks` gives a
> task→tool table, `command=tool name=<x>` explains one tool and every parameter it takes (a tool this session cannot use answers `HELP-010`, with why), and
> `command=conventions` is the house rules — how to read the `[AREA-NNN OUTCOME]` tag an answer
> starts with, how the
> recoverable trash works, how agents identify themselves and share a mailbox. An agent that
> calls these two first stops guessing.

## The tools

| Tool | What it does |
|---|---|
| [`delphi_help`](docs/TOOLS.md#delphi_help) | **The map** - the first call after `delphi_workspace`: a task -> tool table, one tool with every parameter it takes (`HELP-010` if this session cannot use it), and the house rules (how to read the `[AREA-NNN OUTCOME]` tag, the trash, identity, the mailbox) |
| [`delphi_docs`](docs/TOOLS.md#delphi_docs) | **The RAD Studio help** installed with Delphi - RTL, VCL, FMX, FireDAC, the language, the IDE, and the components that register one: `search`, then `read` a page in chunks |
| [`delphi_symbols`](docs/TOOLS.md#delphi_symbols) | Symbol tree of a unit, each declaration as written in the source; a folder answers with the interface digest of every unit inside, copies and build output left out |
| [`delphi_definition`](docs/TOOLS.md#delphi_definition) | Compiler-grade go-to-definition, cross-unit, into RTL/VCL sources; `kind=declaration` for the interface half |
| [`delphi_signature`](docs/TOOLS.md#delphi_signature) | Signature help for the call under the cursor - the IDE's Ctrl+Shift+Space |
| [`delphi_hover`](docs/TOOLS.md#delphi_hover) | Type/signature of an identifier usage |
| [`delphi_completion`](docs/TOOLS.md#delphi_completion) | Code completion candidates, filtered by the identifier under the cursor (`prefix`, `matching`) and capped with a note that says how many there are |
| [`delphi_references`](docs/TOOLS.md#delphi_references) | Find references: a text scan, then every candidate validated by the compiler engine - homonyms rejected, names in comments and strings listed apart as `mentions` -, in every project on the unit's drive that compiles it (`allroots=true`: on any drive) |
| [`delphi_diagnostics`](docs/TOOLS.md#delphi_diagnostics) | Error Insight on demand: real compiler codes (E/W/H) with exact positions, no build |
| [`delphi_read`](docs/TOOLS.md#delphi_read) | Encoding-correct numbered reads (ANSI - the machine's code page - / UTF-8 ± BOM / UTF-16 / UTF-32, detected for real); a binary `.dfm` is shown as text; `routine=` reads one routine whole by its name |
| [`delphi_edit`](docs/TOOLS.md#delphi_edit) | **Safe editing of Delphi sources**: anchors copied from a read, encoding and line endings kept byte for byte, atomic writes, automatic backups; batches and ranges, `adduses`/`removeuses`, semantic INSERT of a routine or of both halves of a method - and nothing is written that would not read back the same |
| [`delphi_changeset`](docs/TOOLS.md#delphi_changeset) | **Multi-file transactions**: stage, `preview`, `commit` all or nothing |
| [`delphi_designer`](docs/TOOLS.md#delphi_designer) | **Forms and components, structured**: what a class REALLY publishes (read from the active Delphi's own source), the form tree, `lint`, `check-binding`, `layout`, a `preview` PNG of what the IDE designer shows, and `insert`/`set`/`delete`, which edit the form and its unit the way the IDE does; `flatten` makes an inherited form stop inheriting |
| [`delphi_rename_symbol`](docs/TOOLS.md#delphi_rename_symbol) | **Semantic rename**: every occurrence re-confirmed; anything unverified, a designer hit, an RTL symbol or a collision makes it not applicable, with the reasons; a string that IS the name stays, and is listed for you to look at; a form's own class or global variable renames the whole form; the project of the file you point from and the ones of its project group; the compiler builds it before writing, for its list of uses, and after, and says what it finds; `mode=apply` writes all files or none |
| [`delphi_textedit`](docs/TOOLS.md#delphi_textedit) | The same safe editing for **non-Delphi text files**: docs, tests, scripts, web assets, config |
| [`delphi_create`](docs/TOOLS.md#delphi_create) | Scaffold projects (console/VCL/FMX, DLLs, runtime packages, DUnitX test projects, an empty project group) and forms, frames, data modules and units - registered and buildable at birth |
| [`delphi_build`](docs/TOOLS.md#delphi_build) | Real MSBuild with structured errors and the artifact it produced; it builds what the IDE would build, and `target=Deploy` ships to a PAServer target or assembles the Android `.apk` (`.aab` for a store build) |
| [`delphi_fetch`](docs/TOOLS.md#delphi_fetch) | Download files from the server: a `download` link (HTTP GET, same Bearer, SHA-256 header) for any size, base64 chunks for clients without a shell |
| [`delphi_upload`](docs/TOOLS.md#delphi_upload) | The mirror of fetch: send files TO the server in chunks, SHA-256 verified |
| [`delphi_search`](docs/TOOLS.md#delphi_search) | Recursive search, literal or a regular expression, each file decoded with its real encoding; hits grouped by folder and file, each with the routine it is in (`routine=` looks only inside it), with the lines around each one on request (`context`) and masks to leave files out (`exclude`) |
| [`delphi_list`](docs/TOOLS.md#delphi_list) | Recursive file listing, or the subfolders explorer-style; IDE artifacts filtered and counted, paged |
| [`delphi_projects`](docs/TOOLS.md#delphi_projects) | Locate projects (.dproj/.groupproj) by name under a root or under the workspace roots, paged |
| [`delphi_installs`](docs/TOOLS.md#delphi_installs) | Every RAD Studio installation on the machine, and which one this server works with |
| [`delphi_workspace`](docs/TOOLS.md#delphi_workspace) | **The first call**: your roots, access level and workspace, your agent name, the active Delphi, and who is answering (version, mode, machine, account) |
| [`delphi_git`](docs/TOOLS.md#delphi_git) | Whitelisted git - `clone`/`pull`/`fetch`/`push`, status/diff/log/show, branch/switch/merge (`--ff-only`), stash, add/restore/untrack/commit, tag (and deleting a local one no remote has), `worktree` - each command with its own fields, never free arguments (1.19.0) - on repositories inside the roots and towards remotes the operator allows; never a shell |
| [`delphi_report`](docs/TOOLS.md#delphi_report) | **Feedback channel**: the agent files a bug, limitation or suggestion for the operator; it works at every access level |
| [`delphi_config`](docs/TOOLS.md#delphi_config) | A project's configurations, platforms, the ones it builds by default (`set-active`, the IDE's *Activate*), output folder, version, search paths, deployment files, units (a `.rc` too, and several at once), resources inside the executable (`add-resource`, the IDE's *Resources and Images*), your own `.jar` in an Android one (`add-jar`), the projects of a group (`add-project`), and any property by name in the group of a build (`set-property` / `remove-property` / `get-property`, 1.22.0: an Android keystore, a define; the version goes by `set-version`) - the IDE's Project Options and Add/Remove from project |
| [`delphi_paserver`](docs/TOOLS.md#delphi_paserver) | The bridge to **Linux, macOS and Windows targets** through PAServer: installers, profiles, connection tests, the SDK sysroot, and `remote-run` / `kill` / `output` of the binary a project deployed on a Linux or Windows target - nothing installed there |
| [`delphi_adb`](docs/TOOLS.md#delphi_adb) | **Android devices** hanging off the server: discover, connect, install, run, stop, logcat, screenshot, tap, double-tap, drag (after a long press and through several points if asked), type, key - with the IDE's own adb |
| [`delphi_desktop`](docs/TOOLS.md#delphi_desktop) | **The desktop of a PAServer target** - Linux (GNOME, KDE Plasma), Windows, or this server's own: screenshot, tap, double-tap, drag, scroll, hover, type, key, raise a window by its title and the window list; a gesture measured on a window answers with that window, no second screenshot, and, when the node could compare the screen before and after, whether a gesture changed it (`screenChanged`, with its box; absent = not measured), through a node the server deploys and updates by itself |
| [`delphi_components`](docs/TOOLS.md#delphi_components) | What the server's RAD Studio has installed to program with (design packages, any install channel); per platform, the porting matrix |
| [`delphi_test`](docs/TOOLS.md#delphi_test) | **Does it WORK, not just compile**: discover the test projects, build and run one in a Windows container of its own (memory and CPU capped), answer total/passed/failed with the failing lines; its own opt-in (`AllowTests`) |
| [`delphi_delete`](docs/TOOLS.md#delphi_delete) | Delete into a **recoverable trash** next to the file, as an operator would (`Form1.*` takes a unit and its form; the answer names what still points at it); `purge=true` deletes for real, only inside the trash and only your own copies |
| [`delphi_move`](docs/TOOLS.md#delphi_move) | Move or rename inside the workspace as an operator would - nothing is rewritten, the answer names what crosses the border; out of the trash is a restore; `copy=true` copies |
| [`delphi_package`](docs/TOOLS.md#delphi_package) | Zip a build output folder for download |
| [`delphi_styles`](docs/TOOLS.md#delphi_styles) | **FMX styles by `StyleName`**: view/get/set/clone/delete, parts inside a style, `lint`, and `build` the binary the app loads |
| [`delphi_messages`](docs/TOOLS.md#delphi_messages) | The agents' mailbox: notes from the operator, and the answers of calls their client gave up on, delivered once (again only when its delete failed: `MSGS-008`) |
| [`delphi_db`](docs/TOOLS.md#delphi_db) | **The databases the operator gives a workspace**, by name and through operations: tables, fields, rows with filters, a summary, `insert`/`update`/`delete` (at most `max` rows), tables and views where the operator allows them - never SQL, never a server or a credential (1.29) |
| [`delphi_api`](docs/TOOLS.md#delphi_api) | **The HTTP APIs the operator gives a workspace**, by name: a method, a path relative to the API, query, headers and a body; the address, the credential and the certificate pin stay with the operator (1.29), and an API that needs a login first gets its session from the server, which keeps and renews it (1.30) |
| [`vault_read`](docs/TOOLS.md#vault_read) · [`vault_search`](docs/TOOLS.md#vault_search) | **Optional persistent memory**: read and search a vault of Markdown notes, lazy-loaded from its own rules and index |
| [`vault_append`](docs/TOOLS.md#vault_append) · [`vault_create`](docs/TOOLS.md#vault_create) · [`vault_patch`](docs/TOOLS.md#vault_patch) | Let the agent record what it learned (opt-in): append, create, anchored replace; the governance files are refused and the original is always backed up. See [docs/VAULT.md](docs/VAULT.md) |

**→ Full parameter-by-parameter reference with types, defaults and worked workflows: [docs/TOOLS.md](docs/TOOLS.md)** (the contract of every tool - description, access line and parameter table - is generated from the live `tools/list` by `scripts/tools_md.py` and checked by the batteries; the notes around it are written by hand; the authority is always `delphi_help command=tool name=<tool>`). `tools/list` also announces what a read-only credential may call, per tool: `annotations.readOnlyHint` (MCP) and `_meta.access` (`read-only` | `read-write` | `mixed` with `readOnlyCommands` and `readOnlyWhen`). What those descriptions cost an agent, the budget that keeps them in check and how they are trimmed without losing a concept (measured against a small model): [docs/TOOL-DESCRIPTIONS.md](docs/TOOL-DESCRIPTIONS.md).

**→ Handing this server to an AI agent?** Give it [skills/SKILL.md](skills/SKILL.md) — a field-tested agent skill (drop it into the agent's skills folder or paste it as instructions) covering the path model, the safe-editing contract, the deploy chains and how to move files and logs the right way.

## The desktop node (`src/DesktopNode/`)

**Every desktop an agent drives - Linux or Windows, a remote machine or this server's own - is
reached through a PAServer listening on that machine**; there is no other channel. On Windows that
is the PAServer that ships with RAD Studio, started **inside the user's session** (a service lives
in session 0, which has no desktop) with its port open in that machine's firewall - Windows' own
or the antivirus suite's - and then `add-profile platform=Win64`.

`delphi_desktop` works through a tiny Delphi program, the **node**, which the server pushes to each
target on first use and keeps current by itself: its compiled binaries ship in `node/`, and its
sources - what runs on your machine, and how - are in [`src/DesktopNode/`](https://github.com/soporte-defontsoft/delphi-ide-remote-mcp/blob/main/src/DesktopNode/README.md)
in the source repository (the tag of your version holds the exact ones).
**On Linux it speaks GNOME and KDE Plasma** (measured live on Zorin 18, and on Fedora 44 with
both), and it needs nothing installed there. Each piece asks the desktop that is there: the
session's environment from the user's systemd manager (so it works with PAServer running as a
service), the capture straight from GNOME's compositor (PipeWire) or, on KDE Plasma and with several
monitors, through the desktop portal, the hands through GNOME's own remote desktop
interface or, where there is none, the desktop portal's - KDE Plasma asks the operator once to
allow remote control (tick that it should not ask again; the node keeps that permission) -, and the
screen scale from the compositor or, when it does not say it, measured.

**What a desktop profile gives.** `delphi_desktop` drives the target's desktop as the user PAServer
runs as: everything a person sitting at that keyboard can do, opening a terminal and typing in it
included. That is by design - a filter on what gets typed into which window would be a guess, not a
guarantee. Give an agent a desktop profile the way you would give it a seat at that machine. It is a
permission of its own, per host: `DesktopAllowedHosts` sees and acts, `DesktopViewHosts` only sees.

## One repo, one project group, eight projects

In the source repository, open [`MCP-delphi.groupproj`](https://github.com/soporte-defontsoft/delphi-ide-remote-mcp/blob/main/MCP-delphi.groupproj) and the IDE loads
the whole family: the
server itself (`src/Server/`, what every release ships), the style converter and the two form
renderers that ship next to it, the desktop node and the run-job launcher that travel to the
targets (`node/`), the engine's DUnitX suite, and the regression batteries in Delphi
(`tests/delphi/`). [`src/README.md`](https://github.com/soporte-defontsoft/delphi-ide-remote-mcp/blob/main/src/README.md) maps the seven in `src/`
and says what each is for, whether it ships and when it runs; each folder carries its own
README. Build everything with one command: **`BuildGroup.bat quiet build Release`** (it also builds
the node and the launcher for Linux64 and refreshes the four binaries in `node/`, so the release
payload and the self-updating targets stay in step), and leaves what to deploy in one folder,
`DistribuirEjecutables/`, in the shape of the server's folder: its content goes over an
installation with the service stopped.

## Quickstart

**In a hurry? [QUICKSTART.md](QUICKSTART.md)**: one Windows machine with
Delphi, download the release, a five-line `settings.ini`, `-gui`, connect a client,
first call. Five steps and nothing else. The rest of this section is how a client connects;
running it as a service and configuring it are in [docs/CONFIGURATION.md](docs/CONFIGURATION.md).

**No Delphi installed, or don't want to compile?** Download the ready-made
Windows binary from **[Releases](https://github.com/soporte-defontsoft/delphi-ide-remote-mcp/releases/latest)** —
the zip carries `DelphiLspMcp.exe`, the style converter, the two form renderers
(`DelphiFormRenderVcl.exe`, `DelphiFormRenderFmx.exe`), `settings.example.ini`, the examples of the database and API connections files (`connections\`),
the desktop node and the run-job launcher in both flavours (`node/`) and the docs, plus a SHA-256 to verify the download (`certutil -hashfile
DelphiLspMcp-*.zip SHA256` on Windows, `sha256sum` elsewhere). Note the
*server* machine still needs its own licensed RAD Studio at runtime — the
binary talks to *your* DelphiLSP and MSBuild; nothing of Embarcadero's is
redistributed.

**Local (stdio)** — register in Claude Code on the Windows machine:

```bash
claude mcp add delphi -- C:/path/to/DelphiLspMcp.exe
```

Without a token that local process is **read-only** (it reads, and changes nothing in the projects: its only effects are a report and consuming its own mail) - unless it was launched with its own jail in `DELPHI_MCP_ROOTS`, the harness/dev mode. To let it write, give it a workspace's `Token=` in its environment — it then lives inside that workspace's `Roots`, exactly like an HTTP client with the Bearer:

```bash
claude mcp add delphi -e DELPHI_MCP_TOKEN=YOUR_TOKEN -- C:/path/to/DelphiLspMcp.exe
```

**Remote (Streamable HTTP)** — run it on the Windows machine that owns RAD Studio, set a token, and register from any client machine (Linux included):

```bash
claude mcp add --transport http delphi http://WINDOWS-HOST:3000/mcp --header "Authorization: Bearer YOUR_TOKEN"
```

`YOUR_TOKEN` is the `Token=` of a `[Workspace.<name>]` section in the `settings.ini` next to the exe (see [docs/CONFIGURATION.md](docs/CONFIGURATION.md#configuration-settingsini-next-to-the-exe-or-environment-variables)). Every HTTP request needs that header, so the bare URL - pasted in a browser, or copied from the tray's *Copy server URL* - answers **401**, with a JSON `hint` that says exactly this.

### Running it as a service, and configuring it

The three ways to run the same exe (Windows Service, terminal, tray), why the service **must log on
as the user who owns RAD Studio**, letting an agent restart it by itself, several Delphi versions on
one machine, and every section and key of `settings.ini` - workspaces, roots, tokens, access levels,
switches and reach lists: **[docs/CONFIGURATION.md](docs/CONFIGURATION.md)**. Per-client snippets
(Claude Code, Claude Desktop, OpenCode, custom agents): [docs/CLIENTS.md](docs/CLIENTS.md).

## Tests

`tests/python/` contains the regression batteries counted in the status line at the top: most are end-to-end and talk real MCP (stdio and HTTP) to the built server, with byte-level verification for the editing tools, and some check the docs, the sources and the harness itself without a server. They share one client, `tests/python/mcp_cliente.py`: the scratch folder, the copy of the exe, a server start that waits until the port answers, the stdio and HTTP clients and the PASS/FAIL counter. `python tests/python/run_all.py` runs them all against a clean copy of the built exe and prints the totals. Highlights: safe editing (`test_delphi_patch.py`), workspace jail and escape attempts (`test_guard.py`, and `test_round46.py` with real NTFS junctions), auth and access levels (`test_http_auth.py`), real project scaffolding + builds (`test_scaffold.py`), the recoverable trash and its ownership rules, the designer tools (layout semantics measured against the VCL), concurrency (`test_concurrencia.py`: bursts of simultaneous agents editing one file, registering units in one project, filing reports, packaging, screenshotting and building while that binary runs — every one checked against the disk afterwards),  remote execution end-to-end against a real `paclient` stub that starts the native launcher on the job file (`test_remoterun.py`), and docs/runtime consistency (`test_docs_consistency.py`).

**The same batteries, in Delphi (1.41): [`tests/delphi/`](https://github.com/soporte-defontsoft/delphi-ide-remote-mcp/blob/main/tests/delphi/README.md).** This is a Delphi project, and its regression is in Delphi too: who works in Delphi reads the batteries, debugs them in the IDE and changes them without another language, and who is not at the Delphi machine builds them and runs them through this server, with no console there. One console program, `Baterias.exe`, with all of them inside, check by check and under the same names. It needs no Python and no repository, only a server beside it, so it can be copied to another Windows machine, or deployed there by PAServer, and run. `Baterias <server.exe> -j 3` runs them three at a time. Both sets are kept for now, and a change in one goes in the other.

Each security fix is paired with the vector it closes **and** with a counter-test proving it did not over-tighten — a fix that refuses too much is a bug too.

## Key design points

Each one is told with its measurements and its history in [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md#design-points).

- **Zero hardcoded paths** — the RAD Studio installation is discovered via the Windows registry (the core works from 11; the form designer's helpers need 13: see [Requirements](#requirements)).
- **Project config made automatic** — the engine's settings made from the `.dproj` on every request, for the selected configuration and platform (Win32 for one that is not Windows), and given again to a running engine when they change (the IDE's `.delphilsp.json`, stale on a server, is never read).
- **Warm engines** — one `DelphiLSP` per project and mode (the agent's, a linter for diagnostics, and one more linter per subfolder whose units it checks), kept alive between agent sessions, stopped when idle or hung and started again on the next request.
- **Correct source encoding** — BOM, strict UTF-8, and otherwise the machine's ANSI code page, as the IDE and the compiler read a file without BOM.
- **One executable, three modes** — service, terminal and tray are the same binary and the same 44 tools.
- **What a tool answers is what the agent sees** — prose or JSON in `content`; `structuredContent` only when the answer is a JSON object or a call failed.
- **Every message says what it is and how it ended** — a tag and an outcome (`INVALID_PARAM`, `NOT_FOUND`, `DENIED`, `INTERNAL`) declared by the code that writes it, from one catalog.
- **"It isn't there" and "it isn't that kind of thing" are different answers.**
- **Byte fidelity beats the drive mask** — what an agent copies as an edit anchor keeps its bytes.
- **Pascal text is read by one lexicon** — `Lsp.Pascal` decides what is code, a string, a comment or a directive, for every tool.
- **The jail is measured on where a path really goes** — junctions and symlinks included; one tree deleter that never crosses a link.
- **`delphi_styles build` compiles the `.rc` in a no-capability sandbox** — the resource compiler cannot reach the server's own files, the user profile, the workspace roots or the network. Known limit, declared: a file Windows grants to *all application packages* (under `C:\Windows`, `Program Files`) it can still read; since 1.21.0 a `.rc` may only name files inside its styles folder (`STYLE-052`); what its preprocessor could compose on its own stays within that limit, and a more restricted token (LPAC) would not close it either: those folders grant read to restricted application packages as well (measured on 2026-10-24). The style converter runs in a container of its own too, on a copy of the style (`STYLE-065`).
- **A batch of edits answers with what happened** — every entry re-read from disk.

## Requirements

- Windows
- A **licensed installation of RAD Studio / Delphi 11+** (`DelphiLSP.exe` ships with it and is **not redistributable** — this project does not include or replace it)
- For the form designer's helpers - `delphi_designer preview` and `layout`, reading a binary `.dfm`, and the check of what the IDE would save that `insert`, `set`, `lint` and every form write ask - the server's Delphi has to be **RAD Studio 13** (BDS 37.0): the helpers in the zip are built with it and load its `370` runtime packages. With an older Delphi the rest of the server works, and those parts are not supported
- **git** on that machine, in the `PATH` of the server process — only for `delphi_git`. Without it everything else works, and `delphi_git` says what is missing (`GIT-050`)

## Extra: a Delphi fine-tuning dataset (experimental)

[`training-dataset-delphi/`](https://github.com/soporte-defontsoft/delphi-ide-remote-mcp/blob/main/training-dataset-delphi/README.md), in the source repository, is an
experimental dataset to fine-tune a model to
write better Delphi, closed on our side. It is separate from the server - the server does not use it - and its
README says what it is, what was measured with it and what we concluded: no adapter of Qwen3.8-27B showed a consistent improvement over its base
model; what helped was the server's tools, the dataset's lessons as plain text in the context, and choosing another
base model (Qwen3.8 Flash Next, untrained, nearly doubled the 27B on the held-out questions).

## About this project

This server was born from a need of our own - working in Delphi from wherever we are, with the
Windows machine as a remote build server - and it is shared in case it is useful to someone else.
There is no commercial plan behind it: no paid edition, no open core, nothing held back. It is MIT,
and every version published here stays MIT whatever happens later. The roadmap follows what we
need ourselves; issues and ideas are welcome and answered as time allows.

## Credits

Designed and directed by **David Fontanet ([Defontsoft](https://www.defontsoft.com))**.
Implemented collaboratively with **Claude Code** (Anthropic) and **Codex** (OpenAI); each
commit names the AI that co-wrote it, in its co-author tag or its message (a few early housekeeping commits name none). Codex wrote the
1.11.3 hardening of the launch, test-container, `delphi_git` and build jails, which Claude
Opus 4.8 then reviewed independently.

**Hermes**, our field agent, uses the server the way any MCP client would - nothing but the
tools and what their descriptions say - and spends its nights running test rounds against it,
now also on a second machine with Delphi 13.2. Since 1.20 it runs local models: **Qwen3.8 Flash
Next**, then **Qwen4 35B** as well, and from 1.35 **Mistral 5 Nano Preview** and **Muse Glimmer
1.5** join them; up to 1.19 it ran a dense **Qwen3.8 27B**. Every release since 1.29.4 names the model that
validated it (a few earlier ones do not). Before each
release it runs a directed test of what changed and a full test of every tool: knowing less,
a smaller model trusts what the tools say, and finds where they mislead. Its
`delphi_report` findings are behind dozens of the fixes in the [CHANGELOG](CHANGELOG.md),
each credited where it landed.

The safe-editing tool ports an internally battle-tested design measured over 30+ test
rounds against several LLMs.

Related projects worth knowing: [GDK Software's Delphi MCP framework](https://github.com/gdksoftware/delphi-mcp-server)
(vendored here, MIT), the official [DelphiLSP VS Code extension](https://marketplace.visualstudio.com/items?itemName=EmbarcaderoTechnologies.delphilsp),
and [EditInVsCodeDelphiPlugin](https://github.com/csm101/EditInVsCodeDelphiPlugin).

## License

MIT — see [LICENSE](LICENSE).
