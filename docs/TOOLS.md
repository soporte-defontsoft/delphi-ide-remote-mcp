# Tool reference

Every tool this MCP server exposes, with its parameters, types and access level.

> **The contract of every tool below - its description and its parameter table - is GENERATED from the live `tools/list`** by `scripts/tools_md.py`, between two `<!-- contract -->` markers inside each section, and `tests/test_docs_consistency.py` fails when a block differs from the server; the *Access* line inside the block comes from the server's own access table (what `tools/list` announces as `annotations.readOnlyHint` and `_meta.access`, the same table its gate consults); the notes around each block (history, worked examples) are written by hand. Until 2026-09-28 the whole page was written by hand: an audit on 2026-09-20 found it missing the headline features of three releases, and a measurement on 2026-09-28 found 35 of 41 descriptions and 127 parameter texts saying something other than the server, with 4 parameters missing. The authority is still the server itself: **`delphi_help command=tool name=<tool>`** returns the live schema of one tool, and `docs/CAPABILITIES.json` is generated from the same `tools/list`. To refresh this page after changing a tool: `python scripts/tools_md.py`.

- **Paths** use virtual drive units (`srvd:\...`, `srvc:\...`) — call `delphi_workspace` first to learn the roots.
- **Positions** for the semantic tools are 0-based (line and character), like the LSP. Point *inside* the identifier. Every answer that names a location uses one convention (1.15.0): `line` is the 1-based line `delphi_read` shows and `delphi_edit` takes; `line0` and `character0` are the 0-based position the semantic tools take, so a hit is chained by passing its `line0`/`character0` (search, references, rename, symbols, definition). Definition and diagnostics keep the engine's raw `range` (0-based) next to them; hover answers its `range` only.
- **Access**: with a read-only credential only the read-only tools run; mutating ones are refused at the gate. Without a workspace token there is no access at all (HTTP 401; a tokenless local stdio process is read-only unless `DELPHI_MCP_ROOTS` gives it roots).
- **Required column**: every schema carries its real `required` list (the same one `delphi_help command=tool` returns); the table below says the same — the rest are optional and have sensible defaults, as their descriptions note.


> **Parameter aliases.** Some spellings are accepted as aliases and mapped to the declared name when it is absent - all of them (the table is `ApplyArgAliases` in `Lsp.Guard`): `delphi_list path|dir|filter|mask` → `root|root|pattern|pattern`, `delphi_projects path` → `root`, `delphi_search path|text` → `root|query`, `delphi_read from|to|startline|endline` → `fromline|toline|fromline|toline`, `delphi_edit` and `delphi_textedit to|endline` → `toline`, `delphi_config unit|file` → `path`, `delphi_designer class` → `classname`, `delphi_components pattern|query` → `filter`, `delphi_paserver name` → `profile`, `delphi_build configuration|command` → `config|target`, `delphi_report body|text` → `message`, `vault_search query|filter` → `pattern`, `vault_read linecount` → `limit`. An alias sent WITH its declared name: the same value is dropped, a different one is refused naming both.

## Index

- **Understand the code (semantic, DelphiLSP-backed)** — [`delphi_symbols`](#delphi_symbols), [`delphi_definition`](#delphi_definition), [`delphi_signature`](#delphi_signature), [`delphi_hover`](#delphi_hover), [`delphi_completion`](#delphi_completion), [`delphi_references`](#delphi_references), [`delphi_diagnostics`](#delphi_diagnostics)
- **Read files & explore** — [`delphi_read`](#delphi_read), [`delphi_docs`](#delphi_docs), [`delphi_search`](#delphi_search), [`delphi_list`](#delphi_list), [`delphi_projects`](#delphi_projects), [`delphi_installs`](#delphi_installs), [`delphi_workspace`](#delphi_workspace)
- **Edit code safely  (read-write only)** — [`delphi_edit`](#delphi_edit), [`delphi_textedit`](#delphi_textedit), [`delphi_create`](#delphi_create)
- **Manage files  (read-write only)** — [`delphi_delete`](#delphi_delete), [`delphi_move`](#delphi_move)
- **Build, package  (read-write only)** — [`delphi_build`](#delphi_build), [`delphi_package`](#delphi_package)
- **Cross-platform: build configs, remote platforms & devices** — [`delphi_config`](#delphi_config), [`delphi_paserver`](#delphi_paserver), [`delphi_adb`](#delphi_adb), [`delphi_desktop`](#delphi_desktop), [`delphi_components`](#delphi_components)
- **FMX styles** — [`delphi_styles`](#delphi_styles)
- **Transfer files** — [`delphi_fetch`](#delphi_fetch), [`delphi_upload`](#delphi_upload)
- **Several files in one transaction** — [`delphi_changeset`](#delphi_changeset)
- **Rename a symbol (preview, then apply)** — [`delphi_rename_symbol`](#delphi_rename_symbol)
- **Forms & designers** — [`delphi_designer`](#delphi_designer)
- **Run the tests of a project** — [`delphi_test`](#delphi_test)
- **The map, and the house rules** — [`delphi_help`](#delphi_help)
- **Version control** — [`delphi_git`](#delphi_git)
- **Databases by name (no SQL)** — [`delphi_db`](#delphi_db)
- **HTTP APIs by name (a mini Postman)** — [`delphi_api`](#delphi_api)
- **Feedback** — [`delphi_report`](#delphi_report), [`delphi_messages`](#delphi_messages)
- **Knowledge vault (optional)** — [`vault_read`](#vault_read), [`vault_search`](#vault_search), [`vault_append`](#vault_append), [`vault_create`](#vault_create), [`vault_patch`](#vault_patch)


## Understand the code (semantic, DelphiLSP-backed)

### `delphi_symbols`

<!-- contract: generated from tools/list by scripts/tools_md.py - change the server, not this block -->

Symbol tree of a Delphi unit (classes, methods, properties, sections), 0-based ranges, from DelphiLSP; no project settings needed. A FOLDER returns the interface digest of each unit (copies, build artifacts left out). Parsed as the COMPILER does for Windows: code in an inactive {$IFDEF} (LINUX, ANDROID, MACOS...) is silently missing - for those blocks use delphi_search or delphi_read.

*Access: read-only OK.*

| Parameter | Type | Required | Description |
|---|---|---|---|
| `path` | string | **yes** | A Delphi file (.pas/.dpr/.dpk/.inc): its symbols. A FOLDER: what each unit OFFERS (interface: types, classes, routines, properties, uses), no bodies - ONE call to map code you did not write. |
| `mode` | string | optional | Only for a FILE. summary = skeleton (sections, members, lines; containers say how many they hold) \| full = LSP tree with ranges, no repeats. Omitted: full if small, summary if large. |
| `filter` | string | optional | For a file: only symbols whose name contains this (case-insensitive), with line and declaration. Ignores mode. Cheap way to find a method. |
<!-- /contract -->

**Limits of a folder's digest (hand-written).** At most 300 declarations per unit and about 24,000 characters in all (`truncated` says so) - there is no next page: narrow it with a smaller folder, or ask one file with `filter`. A declaration is joined up to its end, but a `const` whose value starts on the line after its `=` is cut at the `=`; each entry says its container (`of`), not its section (interface or implementation).

**Since v1.0.7 each symbol also carries `decl`: the declaration as it is WRITTEN IN THE SOURCE.** DelphiLSP's `name` is not a name, it is a rendered signature, and it is lossy — `function Alta(const A: string; B: Integer = 0): Boolean` comes back as `Alta(const A: string; B: Integer)` and `FBuffer: array [0..7] of Byte` as `FBuffer: Byte`. The tree, the kinds and the lines are still the language server's; only the way a declaration is written is read from the file.

### `delphi_definition`

<!-- contract: generated from tools/list by scripts/tools_md.py - change the server, not this block -->

Resolves the identifier at a 0-based line:character position (DelphiLSP: compiler-grade, cross-unit, RTL/VCL too). Point INSIDE the identifier. kind picks the unit half (Delphi methods exist in BOTH): definition (default) = BODY in implementation; declaration = interface declaration OF THE TARGET SYMBOL (on a call site chains definition->declaration: the callee; definition unresolved: answer = direct declaration, with a note). Full answers need the unit's project.

*Access: read-only OK.*

| Parameter | Type | Required | Description |
|---|---|---|---|
| `kind` | string | optional | Optional: definition (default; the body) \| declaration (the interface one) \| implementation (= definition) |
| `line` | integer | **yes** | 0-based line (a hit's "line0") |
| `character` | integer | **yes** | 0-based column inside the identifier (a hit's "character0") |
| `path` | string | **yes** | ONE Delphi source (.pas/.dpr/.dpk/.inc); a folder: delphi_symbols. |
<!-- /contract -->

### `delphi_signature`

<!-- contract: generated from tools/list by scripts/tools_md.py - change the server, not this block -->

Signature help (parameter completion) for the call at a 0-based line:character position: routine signatures and parameters (DelphiLSP; the IDE's Ctrl+Shift+Space). Point INSIDE the call's parentheses (see character). Engine limits: with overloads activeSignature stays 0, not the resolved one; METHOD calls (Obj.Method( ...) often answer null where free routines answer. Overload the compiler picks: delphi_hover on the routine name. Full answers need the unit's project.

*Access: read-only OK.*

| Parameter | Type | Required | Description |
|---|---|---|---|
| `line` | integer | **yes** | 0-based line (a hit's "line0") |
| `character` | integer | **yes** | 0-based character just after the call's "(" or a ",": that index + 1 (on "(" itself or routine name: no answer) |
| `path` | string | **yes** | ONE Delphi source (.pas/.dpr/.dpk/.inc); a folder: delphi_symbols. |
<!-- /contract -->

### `delphi_hover`

<!-- contract: generated from tools/list by scripts/tools_md.py - change the server, not this block -->

Type/signature of the identifier at a 0-based line:character position (DelphiLSP). IMPORTANT: answers on identifier USAGES (call sites, type references); on a declaration may return null. Full answers need the unit's project.

*Access: read-only OK.*

| Parameter | Type | Required | Description |
|---|---|---|---|
| `line` | integer | **yes** | 0-based line (a hit's "line0") |
| `character` | integer | **yes** | 0-based column inside the identifier (a hit's "character0") |
| `path` | string | **yes** | ONE Delphi source (.pas/.dpr/.dpk/.inc); a folder: delphi_symbols. |
<!-- /contract -->

### `delphi_completion`

<!-- contract: generated from tools/list by scripts/tools_md.py - change the server, not this block -->

Completion candidates at a 0-based line:character position (DelphiLSP): at most 50 items (label, kind, detail) plus the total count. With trigger=".", a column on the identifier before the dot moves right after it; LSP-027 says so.

*Access: read-only OK.*

| Parameter | Type | Required | Description |
|---|---|---|---|
| `trigger` | string | optional | Optional trigger character, e.g. "." (empty = manual invocation). Only those the engine completes on act; others are noted in "triggerNote" (LSP-047). |
| `line` | integer | **yes** | 0-based line (a hit's "line0") |
| `character` | integer | **yes** | 0-based column right AFTER the letters typed (at the first letter: all in scope) |
| `path` | string | **yes** | ONE Delphi source (.pas/.dpr/.dpk/.inc); a folder: delphi_symbols. |
<!-- /contract -->

### `delphi_references`

<!-- contract: generated from tools/list by scripts/tools_md.py - change the server, not this block -->

References to the identifier at a 0-based line:character position, project-wide: text scan, each candidate confirmed by the compiler engine (SAME symbol only; homonyms rejected). Name in a COMMENT or string literal: not a reference, not unverified; in "mentions". Comment, or a string where it is prose: harmless. A string that IS a code name ('X', 'Unit.TX', 'A;B'; in "nameStrings"): blocks delphi_rename_symbol (RENAME-020), FindComponent/RTTI by name. Bounded: leftovers listed as unverified, never silently dropped; unreadable files as unreadable. Name in "unit X;": no symbol the engine resolves; who uses a unit: delphi_search its name in uses clauses. Uses in .dfm/.fmx (an event bound by name): in "designer".

*Access: read-only OK.*

| Parameter | Type | Required | Description |
|---|---|---|---|
| `path` | string | **yes** | Absolute path of the Delphi source (.pas/.dpr/.dpk/.inc) |
| `line` | integer | **yes** | 0-based line (a hit's "line0") |
| `character` | integer | **yes** | 0-based column inside the identifier (a hit's "character0") |
| `allroots` | boolean | optional | true = also search network roots for projects using a local unit (skipped: LSP-057) |
<!-- /contract -->

### `delphi_diagnostics`

<!-- contract: generated from tools/list by scripts/tools_md.py - change the server, not this block -->

Compiler-grade errors/warnings/hints of one Delphi source (Error Insight, DelphiLSP linter), WITHOUT building. Real compiler codes (E2003, W1000, H2164...), exact 0-based range, 1-based line as delphi_read shows it. Severity, LSP scale: 1=error, 2=warning, 3=information, 4=hint; "hints" counter groups 3 and 4. Lints the CURRENT on-disk content, with its project's settings. Big unit, first time: over a minute possible; the answer then says lint in progress - call again (no restart while the file is unchanged).

*Access: read-only OK.*

| Parameter | Type | Required | Description |
|---|---|---|---|
| `path` | string | **yes** | Absolute path of the Delphi source to lint (.pas/.dpr/.dpk/.inc) |
<!-- /contract -->

## Read files & explore

### `delphi_read`

<!-- contract: generated from tools/list by scripts/tools_md.py - change the server, not this block -->

Reads a Delphi source file DECODED CORRECTLY: ANSI (machine's code page), UTF-8 with or without BOM, UTF-16, UTF-32, detected for real. Returns lines as number|content; a delphi_edit anchor is everything after the bar, exactly. ALWAYS use this, not a generic read, for Delphi files: generic reads turn ANSI accents into U+FFFD, breaking every anchor.

*Access: read-only OK.*

| Parameter | Type | Required | Description |
|---|---|---|---|
| `path` | string | **yes** | Absolute path of any text file, Delphi or not (a binary form shows as text) |
| `fromline` | integer | optional | First line, 1-based (0 = start). |
| `toline` | integer | optional | Last line, 1-based (0 = end). At most 400 lines per call. |
| `limit` | integer | optional | Number of lines from fromline. Not with toline. |
| `tail` | integer | optional | Last N lines (end of a log). Not with fromline, toline or limit. |
<!-- /contract -->

### `delphi_docs`

<!-- contract: generated from tools/list by scripts/tools_md.py - change the server, not this block -->

Installed RAD Studio DELPHI DOCUMENTATION (F1 help of this version): classes, routines, properties (RTL, VCL, FMX, FireDAC, Indy...), language, IDE, code examples, help registered by installed components. command=search query=\<a concept or a class>: short page list, best first: id + title (qualified name, so the unit). Qualified name (FMX.StdCtrls.TButton): exact page; bare name or concept: found too. command=read id=\<an id from that list>: page as plain text, in chunks (offset); long page: introduction and section list first; \<id>#\<section>: one section. First chunk also lists related pages (class: its unit and member lists; topic: parent index); other pages it names (See Also, examples): search. Any workspace; only help files the IDE registers. What something is for, how to use it; exact signature: installed sources win (delphi_hover, delphi_definition). Manual of THIS server: delphi_help.

*Access: read-only OK.*

| Parameter | Type | Required | Description |
|---|---|---|---|
| `command` | string | optional | search (find pages: query) \| read (one page: id). Omitted: read if id given (a query then ignored); search if only a query |
| `query` | string | optional | search: a concept or a class, as typed in the IDE help: FormatDateTime, TStringList.Sort, FMX.StdCtrls.TButton, "anonymous methods" |
| `id` | string | optional | read: a page id from a search (system:System.SysUtils.FormatDateTime.htm); with #section, that section only (anchor, or title as the text shows it) |
| `framework` | string | optional | search, optional: vcl \| fmx - that framework's page first when both have one (TButton, TEdit) |
| `offset` | integer | optional | Previous answer's nextOffset. read: where to continue; search: the next results. |
| `limit` | integer | optional | search optional: how many results (default 10, at most 25) |
<!-- /contract -->

The help files are the IDE's own list (`Help\HtmlHelp1Files` of the active Delphi, current user then machine), opened in any workspace - no switch: only the files the IDE registers, and an id never leaves its file - and read in place through Windows' help storage: nothing is extracted and nothing is cached, so a search reads the indexes again (0.4-0.7 s measured over 37 concepts and classes; a lone word found almost everywhere, such as `e` or `object`, takes 3-4 s). A typical walk: `search query=TEdit framework=fmx` → `read id=fmx:FMX.Edit.TEdit.htm` (its ancestors, its description, and `related` with its unit and its member lists) → `read id=fmx:FMX.Edit.TEdit_Events.htm` (one member per line). A long page answers first with its introduction and `sections`; `read id=<page>#<section>` gives one, named by its anchor or by its title as the text shows it (the answer's `id` carries the anchor). A section the rest of the page hangs from - `Description` in the API pages - stops where its first sub-section starts and lists them in `subsections` (1.12.0). The help can be older than the code: for an exact signature, `delphi_hover` / `delphi_definition` on the installed sources (1.10.0).

### `delphi_search`

<!-- contract: generated from tools/list by scripts/tools_md.py - change the server, not this block -->

Recursive text search in Delphi sources; skips IDE artifacts BELOW root (__history, Win32/Win64, dcu, .git...) unless one is named as root. Decodes the real encoding: accented text matches. Answer: folders = [{dir, files = [{name, hits = [{line (1-based, as delphi_read), line0 and character0 (0-based, for LSP tools), text}]}]}]. A file over 8 MB is not read; the answer names it.

*Access: read-only OK.*

| Parameter | Type | Required | Description |
|---|---|---|---|
| `root` | string | optional | REQUIRED (path= works too). Directory (recursive) or ONE file (.dproj, .dpr, .inc, .xml...) to search inside. |
| `query` | string | optional | REQUIRED. Text on ONE line, case-insensitive: literal, or a regular expression with regex=true (line breaks refused). |
| `maxresults` | integer | optional | Hits PER PAGE (default 100, cap 500) - not a global limit. |
| `offset` | integer | optional | Hits of the FULL list to skip: the previous answer's nextOffset; paging until hasMore=false reaches every hit. |
| `wholeword` | boolean | optional | true = whole identifiers only. |
| `pattern` | string | optional | Mask(s) replacing the Delphi set: *.style, *.md or *.pas;*.dfm |
| `regex` | boolean | optional | true = query is a PCRE regular expression, case-insensitive; ^ and $ are line ends; \w and \b match ASCII letters only. |
| `context` | integer | optional | Lines around each hit, in its before and after (at most 10). Close hits share lines: those between are in the first hit's after. |
| `exclude` | string | optional | Mask(s) of files to leave out: *_test.pas;Old*.pas |
<!-- /contract -->

### `delphi_list`

<!-- contract: generated from tools/list by scripts/tools_md.py - change the server, not this block -->

Recursive list of Delphi source and project files (or a mask) under a directory; skips IDE artifacts BELOW root (Win32/Win64/Debug/Release...) unless one is named as root; counts hidden entries matching the mask. Answer: folders = [{dir, files = [{name, size, modified}]}]. dirs=true: SUBDIRECTORIES of root, one level (folders = [{dir, dirs = [names]}]) - to browse the machine (where to create or find projects). includetrash=true adds the recoverable trash (__delphi-patch): find what delphi_delete moved, restore it with delphi_move.

*Access: read-only OK.*

| Parameter | Type | Required | Description |
|---|---|---|---|
| `root` | string | optional | REQUIRED (path= works too). Directory to list recursively |
| `pattern` | string | optional | Filename mask(s): *.pas or *.pas;*.dfm (default: Delphi source and project files) |
| `dirs` | boolean | optional | true = SUBDIRECTORIES of root, one level (explorer-style), not files. |
| `includetrash` | boolean | optional | true = also show the recoverable trash. |
| `maxresults` | integer | optional | Entries PER PAGE (default and cap 500). |
| `offset` | integer | optional | Entries of the FULL list to skip: the previous answer's nextOffset; paging until hasMore=false reaches every entry. |
| `sizes` | boolean | optional | With dirs=true: per subfolder its files, bytes and newest file's date, counting EVERYTHING inside (build output, trash). Slow on a big tree: walks each subfolder. |
| `hash` | boolean | optional | true = sha256 per file (same sha256 = same content, whatever name, size or date). Reads every file on the page: hash fewer with pattern or maxresults. |
<!-- /contract -->

`byFolder` (in a page that does not hold everything; `delphi_projects` too) is a list of strings `"<folder> = <n>"`, the folder relative to `root`. `LIST-001` (nothing to list) does not tell a folder that only holds build output (Win32, Debug, dcu...) from one with nothing that matches the mask: `dirs=true` shows its subfolders.

What it does not show is counted BY REASON (1.5.0, one counter shared with `delphi_search`): `hidden` is the total, and each reason that is not zero gets its field - `hiddenBuildArtifacts` (Win32/Win64/Debug/Release/dcu/__history/__recovery/__pycache__: pass that folder as root to see it), `hiddenServerTemp` (the server's temporaries: never shown, not even with includetrash), `hiddenGitInternals` (.git), `hiddenTrash` (`__delphi-patch`: includetrash shows it) and, in dirs mode only, `hiddenToolFolders` (.vs, .github, .idea...). The `note` says what each one is and how to see it. Until 1.5.0 the server temp was counted as a build folder, with the advice to pass it as root.

### `delphi_projects`

<!-- contract: generated from tools/list by scripts/tools_md.py - change the server, not this block -->

Find Delphi projects (.dproj/.groupproj) under a directory (empty root: workspace roots), optional name filter. Answers "open project X" without knowing disk layout. Answer in PAGES (maxresults, offset), grouped by folder; repos: [{dir, branch}], each repository once; a project's is the longest dir holding it.

*Access: read-only OK.*

| Parameter | Type | Required | Description |
|---|---|---|---|
| `root` | string | optional | Directory to search; empty: workspace roots. |
| `name` | string | optional | Optional name filter (substring, case-insensitive), e.g. "messenger" |
| `maxresults` | integer | optional | Projects PER PAGE (default 50, cap 300). |
| `offset` | integer | optional | Skip first N projects of the FULL list: pass previous answer's nextOffset. |
<!-- /contract -->

**Answer (hand-written).** The projects come grouped by folder, each folder once: `projects = [{dir, files = [{name, kind, readOnly?, compilesAgainst?}]}]`, like every list of files of this server (the list keeps its name; only `files` and `dirs` become `folders`, since the name would repeat inside); the git repository of the projects of the page, each once, in `repos = [{dir, branch}]` (one holding none of them is not listed: this is not a list of every repository under `root`) - a project's repository is the LONGEST `dir` its folder is inside (a nested repository or a submodule is its own entry; a submodule has no `branch`). Pages: `maxresults` (default 50) and `offset` + `nextOffset` to walk them; when there are more, the answer also reports `byFolder` - the ten folders holding the most projects - so the next call can narrow `root` instead of walking pages. Measured on a server whose root was a whole drive: 6420 of 7025 projects were third-party component sources and their backups, and the operator's own were 73.

### `delphi_installs`

<!-- contract: generated from tools/list by scripts/tools_md.py - change the server, not this block -->

Every RAD Studio installation on this machine: version, root directory, whether it ships DelphiLSP.exe and rsvars.bat (msbuild), self-declared name, personality, edition, build, installedUpdate (installer's label). activeForLsp: the one THIS server uses, pinned by [Server] DelphiVersion (the answer's "requested"); requestedUpdate: [Server] DelphiUpdate, if declared. Read-only.

*Access: read-only OK.*

No parameters.
<!-- /contract -->

### `delphi_workspace`

<!-- contract: generated from tools/list by scripts/tools_md.py - change the server, not this block -->

The lay of the land on the SERVER: the workspace roots this server operates within (your entire allowed universe here), the access level (read-write / read-only), the [Workspace.\<name>] section of the server this token is scoped to ("workspace"), your agent ("agent", your delphi_messages/delphi_report folder), and the active RAD Studio by version AND by name (activeDelphiName / Personality / Edition / Build - use them when you look anything up for this Delphi), plus delphiUpdateRequested if declared. It also says WHO is answering ("server"): version, start mode (tray / service / console), transport, pid, uptime, open sessions, machine ("host") and Windows account - how to check a deployment. Server paths use VIRTUAL drive units - srvd:, srvc:, ... - which only exist inside this MCP: use them verbatim in every path argument and you will receive them back in results. They are NEVER your own local disks. Call this FIRST.

*Access: read-only OK.*

No parameters.
<!-- /contract -->

**Answer fields (hand-written).** The roots, the access level, `workspace` (the `[Workspace.<name>]` section this token is scoped to), `agent` (the name the server took for you: your box in `delphi_messages` and your folder in `delphi_report`), the active RAD Studio by BDS number (`activeDelphi`) and by name (`activeDelphiName` "RAD Studio 13", `activeDelphiPersonality` "Delphi 13"), its edition and build from `bds.exe` (`activeDelphiEdition`, `activeDelphiBuild`) and its folder (`activeDelphiRoot`) - a field the machine lacks is absent; `delphiVersionRequested` is the version its settings.ini pins (`[Server] DelphiVersion`, which the server writes there at its first start when it is missing); a server whose pinned version is not installed does not start; `delphiUpdateRequested` (it was `delphiUpdate` up to 1.32) is the update its operator declares (`[Server] DelphiUpdate=13.2`, absent when none is) - 13.1 and 13.2 are both 37.0 and nothing reads it to decide anything yet. `server` says who is answering: version, how the process was started (tray / service / console), transport, pid and uptime.

## Edit code safely  (read-write only)

### `delphi_edit`

<!-- contract: generated from tools/list by scripts/tools_md.py - change the server, not this block -->

SAFE editing of Delphi sources (.pas .dpr .dpk .inc, text .dfm/.fmx), real encoding and line endings kept. Modes: EDIT (old = full line(s) from delphi_read + new; fragment + atline: piece of a LONG line; edits: several), DELETE, INSERT (new routine or method at the legal spot, both halves), RESTORE, ADDUSES, REMOVEUSES. Refused: whole-file rewrites, binary designer files (TPF0), a form the IDE's parser would not read. Backup, atomic write, audit (warns, never refuses); the answer shows the REAL lines read back from disk: use them as evidence. Generic tools destroy ANSI sources.

*Access: read-write (refused to a read-only credential).*

| Parameter | Type | Required | Description |
|---|---|---|---|
| `path` | string | **yes** | Absolute path of the Delphi file |
| `old` | string | optional | EDIT mode: line to replace - ONE full line copied from delphi_read (all after the \| bar), or a block of consecutive lines. UNIQUE in the file; indentation does not count: text also on another line = add atline (occurrence inside edits). |
| `new` | string | optional | EDIT mode: new text, may be several lines. To insert code: anchor on an existing line, return it inside new plus the added lines. Final line break dropped; each extra one adds a blank line. |
| `atline` | integer | optional | EDIT mode tie-break, anchor repeated in the file: 1-based number of the line to change (the refusal lists them) |
| `toline` | integer | optional | RANGE (1-based, inclusive): "old" = FIRST line, range ends here; delete:true removes it all (whole method, without pasting it), "new" replaces it all. Refused: backwards, past the end, whole file. |
| `edits` | array | optional | SEVERAL edits, THIS SAME file, one call, ALL OR NOTHING: JSON array [{"old":"...","new":"...","atline":12}, ...] applied IN ORDER. Entry "old": ONE line or a BLOCK of consecutive lines, matched whole. If the anchor appears more than once, break the tie with "occurrence": 1, 2... (better than "atline" inside a batch: line numbers MOVE as earlier entries add or remove lines, and "occurrence" does not: it counts on the file as it was BEFORE the batch, so if one entry changes occurrence 1, the next entry asks for 2, not for 1 again; two entries on the same line are refused). "delete": true removes the line (BLANK line: "atline", no "old"). "toline": \<number> makes the anchor a RANGE to that line, inclusive: removed (delete) or replaced by "new"; numbered like its anchor (with "atline": moved numbers; without: BEFORE the batch, shifted automatically); "old" then ONE line, not a block. Entry fails: file restored byte for byte, the answer names it. At most 50 entries per call. LONG line: "fragment" instead of "old": {"fragment":"68","new":"69","atline":12} changes only that piece of line 12. SEVERAL files: delphi_changeset. "edits" is the whole call: no old/new/fragment/delete beside it; atline/toline INSIDE each entry. MOVE code without retyping: "from": {"path":"\<file>","fromline":N,"toline":M} instead of "new": those lines from disk (any readable file; this same file as it was BEFORE the batch) are its new text; with "new" too, at its {{from}} line (keeps the anchor: "new":"\<anchor>\n{{from}}"). "replace": [["TOld.","TNew."]]: literal changes in them, each pair at least once. The answer says what was taken. |
| `fragment` | string | optional | FRAGMENT mode, LONG line: "fragment" = exact piece to change (EXACTLY ONCE in the line), "atline" = its 1-based line (MANDATORY), "new" = replacement; a line break in "new" splits the line (line after a long one: fragment = its end, new = end + line break + new line). INSTEAD of "old"; no other mode. |
| `delete` | boolean | optional | DELETE mode: true = remove the "old" anchored line ENTIRELY (old+new="" only blanks it). BLANK line (no text to copy): delete + atline, no old: removed if blank. No "new". |
| `insert` | string | optional | INSERT mode (preferred for NEW routines/methods): "rutina-global" or "metodo". Placed at the legal boundary (unit or .dpr); "metodo" also writes the class declaration. Pass code, not old/new. |
| `code` | string | optional | INSERT mode: COMPLETE block of ONE routine (more: one call each), signature UNQUALIFIED (procedure Save; - not procedure TOrder.Save;) + begin..end;. NEVER the unit's closing end. line. Method: attributes ([Test]) before the signature and directives (virtual; override; static;...) after it, written in code, go to the class declaration; implementation without them, as the IDE does. |
| `inclass` | string | optional | INSERT "metodo": exact class name (TOrderForm) |
| `visibility` | string | optional | INSERT "metodo" optional: private/protected/public/published (or strict private/protected); a missing section is created where the IDE keeps it. Empty = end of class. "published" on a form class without the keyword = implicit section after the class header (event handlers). |
| `visible` | boolean | optional | INSERT "rutina-global" optional: true = also declared in the interface section (visible outside the unit) |
| `restore` | boolean | optional | RESTORE mode: true = restore from this tool's backup. First call only shows what would be LOST; repeat with confirm=true to execute |
| `confirm` | boolean | optional | Only with restore: execute, losses seen |
| `adduses` | string | optional | ADDUSES mode: units to add to a uses clause of this .pas, separated by ; (System.SysUtils;UCustomer). Writes commas, terminator and a missing clause; skips units already in either section (a unit cannot be in both; one only under {$IFDEF}: USES-027). .dpr: LIBRARY units (no path, no section); a project unit: delphi_config add-unit; .dpk: add-unit / add-requires. |
| `section` | string | optional | ADDUSES and REMOVEUSES: "interface" or "implementation". Default: implementation (adduses: a new unit goes there unless one of its types is used in the interface; one its form's components need goes to the interface, where the IDE puts it on save). |
| `removeuses` | string | optional | REMOVEUSES mode: units to remove from the uses clause of "section", separated by ; - inverse of adduses. .dpr: LIBRARY units, as adduses (no section); a project unit, or .dpk: delphi_config remove-unit. |
<!-- /contract -->

### `delphi_changeset`

<!-- contract: generated from tools/list by scripts/tools_md.py - change the server, not this block -->

MULTI-FILE TRANSACTIONS, all or nothing. Flow: begin (id) -> stage (kind=edit|create|delete|move; disk untouched) -> preview (resolves anchors, rehearses each edit and create) -> commit (in order; a file changed since preview refuses the WHOLE batch; any failure restores every file byte-exact, names the failed operation). Anchors resolve on each file as it was BEFORE the changeset: no anchor on a line an earlier edit of that file writes (several edits of one file: delphi_edit edits=). Expires after 30 minutes unused. One file: delphi_edit is simpler.

*Access: read-write (refused to a read-only credential).*

| Parameter | Type | Required | Description |
|---|---|---|---|
| `command` | string | optional | begin (new changeset -> id) \| stage (add ONE operation, or several by ops) \| unstage (remove operation "n"; n=0 = last one) \| preview (resolve anchors, rehearse, fingerprint; required before commit) \| commit (all or nothing) \| rollback (discard) \| status (open ones) |
| `id` | string | optional | Changeset id from begin (every command but begin and status) |
| `kind` | string | optional | stage: edit (replace ONE line by anchor) \| create (new file, never overwrites) \| delete (WHOLE file) \| delete-line (remove ONE line by atline: without old, only a BLANK line; with old, that line) \| move (a file, to a free name). delete and move touch that file only, like delphi_delete and delphi_move: the commit names what still points at it |
| `path` | string | optional | stage: file the operation touches (inside the workspace roots) |
| `dest` | string | optional | stage kind=move: destination path |
| `old` | string | optional | stage kind=edit: anchor, ONE full line copied verbatim from delphi_read, unique in the file (or fragment + atline). kind=delete-line: line expected at atline, compared like an anchor (preview refuses another). |
| `new` | string | optional | stage kind=edit: replacement text, may be several lines. Final line break dropped; each extra one adds a blank line. |
| `content` | string | optional | stage kind=create: whole content of the new file |
| `eol` | string | optional | stage kind=create: line endings "crlf" (default) or "lf" |
| `atline` | integer | optional | stage kind=edit optional: 1-based line pinning a repeated anchor. REQUIRED for kind=delete-line. Numbered on the file as it was BEFORE the changeset (unlike a delphi_edit batch), rebased automatically. |
| `fragment` | string | optional | FRAGMENT mode, LONG line: "fragment" = exact piece to change (EXACTLY ONCE in the line), "atline" = its 1-based line (MANDATORY), "new" = replacement; a line break in "new" splits the line (line after a long one: fragment = its end, new = end + line break + new line). INSTEAD of "old"; no other mode. |
| `ops` | array | optional | stage: several operations in ONE call, instead of kind and its fields: list of {kind, path, ...}; all staged or none. |
| `n` | integer | optional | unstage: operation number, as preview shows it (0 or empty = the last staged) |
<!-- /contract -->

### `delphi_textedit`

<!-- contract: generated from tools/list by scripts/tools_md.py - change the server, not this block -->

SAFE editing of plain-text NON-Delphi files (.md .txt .html .js .css .sql .py .bat .ini .json .yml .xml - ANY plain text); delphi_edit discipline, no Pascal gates. Modes: EDIT (unique anchor of full line(s): old/new, atline tie-break; fragment + atline + new: piece of a LONG line such as a README paragraph), DELETE (delete=true + old), "edits" (several, all or nothing), CREATE (create=true + content). Encoding and line endings kept, backup, atomic write. Refused: whole-file rewrites, Delphi sources/designers (delphi_edit), .dproj, binaries. Read first with delphi_read; copy the anchor exactly.

*Access: read-write (refused to a read-only credential).*

| Parameter | Type | Required | Description |
|---|---|---|---|
| `path` | string | **yes** | Absolute path (any plain text; Delphi files: delphi_edit) |
| `old` | string | optional | EDIT mode: line to replace - ONE full line copied from delphi_read (all after the \| bar), or a block of consecutive lines. UNIQUE in the file; indentation does not count: text also on another line = add atline (occurrence inside edits). |
| `new` | string | optional | EDIT mode: new text, may be several lines. To insert code: anchor on an existing line, return it inside new plus the added lines. Final line break dropped; each extra one adds a blank line. |
| `atline` | integer | optional | EDIT mode tie-break, anchor repeated in the file: 1-based number of the line to change (the refusal lists them) |
| `toline` | integer | optional | RANGE (1-based, inclusive): "old" = FIRST line, range ends here; delete:true removes it all (whole method, without pasting it), "new" replaces it all. Refused: backwards, past the end, whole file. |
| `edits` | array | optional | SEVERAL edits, THIS SAME file, ONE all-or-nothing call: JSON array [{"old":"...","new":"...","atline":12}, ...] in order. Entry anchor: ONE line or a BLOCK of consecutive lines; "occurrence": N tie-break (counted BEFORE the batch: atline moves, it does not); "delete": true removes (blank line: atline, no old); "toline": anchor = first line of a range; "fragment" + "atline": piece of a long line; "from": {"path","fromline","toline"}: lines from disk as new text (with "new": at its {{from}} line); "replace": [["a","b"]]: literal changes in them. Entry fails: file restored byte for byte, the answer names it. At most 50 entries per call. Several files: delphi_changeset. |
| `fragment` | string | optional | FRAGMENT mode, LONG line: "fragment" = exact piece to change (EXACTLY ONCE in the line), "atline" = its 1-based line (MANDATORY), "new" = replacement; a line break in "new" splits the line (line after a long one: fragment = its end, new = end + line break + new line). INSTEAD of "old"; no other mode. |
| `delete` | boolean | optional | DELETE mode: true = remove the "old" anchored line ENTIRELY (old+new="" only blanks it). BLANK line (no text to copy): delete + atline, no old: removed if blank. No "new". |
| `create` | boolean | optional | CREATE mode: true = create a NEW file (never overwrites); UTF-8 (.rc, .ini: the machine's ANSI if it fits), parent folders created |
| `content` | string | optional | CREATE mode: initial content of the new file (may be empty) |
| `eol` | string | optional | CREATE mode: line endings "crlf" (default) or "lf" |
<!-- /contract -->

### `delphi_create`

<!-- contract: generated from tools/list by scripts/tools_md.py - change the server, not this block -->

Create a NEW Delphi project: console/VCL/FMX (.dpr + buildable .dproj + main form), DLL, runtime PACKAGE (.dpk + .dproj, builds BPL+DCP in its folder, never installed), TEST project (DUnitX console runner, first fixture; what delphi_test runs). Or a NEW form, frame, data module or unit (.pas, .dfm/.fmx if visual), registered in the project (.dpr uses, Application.CreateForm for forms and data modules, .dproj). IDE-equivalent skeletons, IDE configured source encoding (UTF-8 with BOM if that is ANSI and content does not fit; an ASCII form, without BOM, as the IDE saves it). Never overwrites. EXISTING .pas joins a project via delphi_config add-unit.

*Access: read-write (refused to a read-only credential).*

| Parameter | Type | Required | Description |
|---|---|---|---|
| `kind` | string | **yes** | project-console \| project-vcl \| project-fmx \| project-library (DLL) \| project-package (requires rtl; units go into contains via kind=unit or delphi_config add-unit) \| project-test (green at birth) \| form-vcl \| form-fmx \| frame-vcl \| frame-fmx \| datamodule \| unit \| include (never registered; for {$I}). |
| `dir` | string | optional | Projects: ABSOLUTE target folder (created if missing). Units, forms, frames, data modules: optional SUBFOLDER relative to project folder, or absolute inside it, any depth (Domain\Models\Dto), created if missing, registered with that path; no "..". Empty: next to .dpr. kind=unit or include WITHOUT project: ABSOLUTE folder of the standalone file. |
| `name` | string | **yes** | Projects: project name. Forms, frames, data modules, units: unit name (e.g. UCustomers). include: file name (e.g. Defs). |
| `project` | string | optional | All kinds but projects: ABSOLUTE path of the .dpr, .dpk or .dproj registering the new unit (program uses, package contains). kind=unit: optional; without it, ABSOLUTE dir (standalone). kind=include: optional; with it, dir is relative to project folder. |
| `formname` | string | optional | Forms/frames/data modules, optional: instance name without T (default: Form+unit, Frame+unit, DM+unit) |
| `ancestor` | string | optional | Forms/frames: class of a form or frame of this project to inherit from |
| `content` | string | optional | kind=unit, optional: FULL source, written as given (in eol), registered in the same call (no empty skeleton first); its `unit X;` must match "name", must end in `end.`. Omitted: standard empty skeleton. kind=include: REQUIRED, the .inc text. |
| `eol` | string | optional | kind=unit or include: line endings, "crlf" (default, Delphi standard) or "lf" |
| `autocreate` | string | optional | Forms and data modules: no = project does not create it at startup (no Application.CreateForm in .dpr; "Available forms"). Default: yes. |
<!-- /contract -->

## Manage files  (read-write only)

### `delphi_delete`

<!-- contract: generated from tools/list by scripts/tools_md.py - change the server, not this block -->

Delete files or folders inside the workspace, as an operator - NOT a hard delete: to a recoverable trash next to them; delphi_move undoes it. A wildcard in the name (Form1.*) takes every match: all go, or none. Jailed to the workspace roots; refused: a folder that is or holds a workspace root, a reference project (ReadOnlyRoots) or a read-only folder. Nothing else touched: projects listing it still do; the answer names each file pointing at it and a unit whose form stays behind, or the reverse. Drop a unit from a project: delphi_config remove-unit; to delete its files too, then delete \<dir>\UX.* (unit and form at once).

*Access: read-write (refused to a read-only credential).*

| Parameter | Type | Required | Description |
|---|---|---|---|
| `path` | string | **yes** | Absolute path, file or folder to delete (inside the workspace roots); wildcard (* ?) in the NAME: every match in its folder (Form1.*), all or none |
| `purge` | boolean | optional | true = DELETE FOR REAL, no way back - only your own copies INSIDE the trash (__delphi-patch); a live file always goes there first. |
<!-- /contract -->

### `delphi_move`

<!-- contract: generated from tools/list by scripts/tools_md.py - change the server, not this block -->

Move or rename files or folders inside the workspace, or COPY with copy=true (bring something in from a reference project), as an operator: what you name goes, nothing rewritten. dest: the final path; with a wildcard in the name of path (Form1.* for a unit and its form), the folder they go into. Existing folder at dest: entries merge in, one by one; a FILE is never overwritten: if anything would land on one, nothing is written and the answer lists them. A move to a dest that does not exist is a rename and takes no copy (undo: move it back); one into a folder that exists copies the source to the recoverable trash first. Jailed: dest and a move's source path inside the workspace roots. A move is a rename on its own drive (other drive: copy=true, then delphi_delete). Refused: a folder that is or holds a root, reference or read-only folder, or a dest that would hold one. All or nothing. Nothing re-pointed (projects, headers, paths): the answer names each file whose paths cross the border of what moved, the property to change when the build reaches it through one, and a unit left without its form or the reverse; delphi_config fix-references re-points a project. A unit and its form into a subfolder of their project: path=\<dir>\UX.* dest=\<subfolder>, then fix-references project=\<its .dproj>.

*Access: read-write (refused to a read-only credential).*

| Parameter | Type | Required | Description |
|---|---|---|---|
| `path` | string | **yes** | Absolute path, file or folder to move or copy; wildcard (* ?) in the NAME: every match in its folder (Form1.*) |
| `dest` | string | **yes** | Final absolute path (inside the workspace roots); wildcard in path: the FOLDER the matches go into. Parent folders created. Same parent = rename |
| `copy` | boolean | optional | true = COPY instead of move: source untouched, only READABLE needed (your roots, ReadOnlyRoots, the library zone). Plain copy, no read-only attribute. Links copied only if you can read behind them; a knowledge vault and the source's trash skipped. A project copies like any folder; a repository whole with its git only if its git stays inside. Refused for anything inside the trash. |
<!-- /contract -->

`copy=true` (1.2.2) copies instead of moving, through the same gate: the source
stays and no trash copy is taken. Since 1.23 a copy is a plain copy, as an
operator's: no project is made to list it (`delphi_config add-unit` puts it in
one), its `unit X;` header and its relative paths stay as they were, and the
answer says what crosses its border. A project copies like any folder (until 1.23 a
folder holding a `.dproj`/`.dpk` was refused), a repository whole with its git when
its git stays inside what is copied (`MOVE-022` names where it lives when it does
not); refused from the trash.

**Nothing is re-pointed: the answer says what crosses the border (1.23).** From 1.6.0 to 1.22, `delphi_move` and `delphi_delete` re-pointed the projects that listed what moved, rewrote the `unit X;` header on a rename, took a unit's designer file along and re-pointed every relative path that crossed the border. Since 1.23 they do what an operator does in Windows - move, copy or delete what is named, with a wildcard in the name (`Form1.*`) for a unit and its form - and the answer reports instead: each file whose paths cross the border of what moved, was copied or was deleted, with its full path and what it holds (the units a `.dpr`/`.dpk` lists and its `DCCReference`, the `.dproj` paths, `{$I}`/`{$R}`/`{$L}`, the projects of a `.groupproj`: `MOVE-023`, `FILE-046`), the property to change when the build reaches it through one or by an absolute path (`MOVE-021`), and a unit whose form stayed behind, or the reverse (`FILE-051`). `delphi_config command=fix-references` re-points a project when you want it; `delphi_changeset` gives the same report for its moves and deletes.

Both refuse a workspace **root** itself: the trash folder is created next to the
target, so for a root it would land in the root's parent - a write outside the
jail - and take the whole workspace with it. Delete or move what lives *inside*
a root. Changing the roots is the operator's job, in `settings.ini`.

## Build, run, package  (read-write only)

### `delphi_build`

<!-- contract: generated from tools/list by scripts/tools_md.py - change the server, not this block -->

Real MSBuild build of a Delphi project, here: closing check after edits (linter does not link). Compile-only. Refused: a project with tasks, unknown elements, free compiler options, foreign \<Import>; or whose build READS anything (icon, manifest, search paths, .rc) outside your roots and IDE library. Pre/post build EVENTS (signing, copies) skipped (buildEventsSkipped). Package (.dpk): answer adds implicitImports (units of OTHER packages compiled in, W1033) and requiresSuggested (their packages, for delphi_config add-requires). Unit dcc cannot find (F2613): missingUnits. The binary: output; an output folder it supplied: outputSupplied.

*Access: read-write (refused to a read-only credential).*

| Parameter | Type | Required | Description |
|---|---|---|---|
| `project` | string | **yes** | Absolute path of the project .dproj (.dpr/.dpk resolve to it) |
| `platform` | string | optional | Target platform. Omitted: project's selected one (defaultPlatform in delphi_config view; set-active changes it). Only declared, enabled ones (delphi_config add-platform). Win32/Win64: native here. Linux64/OSX64/OSXARM64/Android64/iOSDevice64...: SDK pulled once per target machine, not per project (delphi_paserver get-sdk; delphi_paserver platforms says if pulled). Build is LOCAL against that SDK, does NOT use profile: profile only for target=Deploy. |
| `config` | string | optional | Declared configuration (not Base), e.g. Debug, Release; others refused (delphi_config view lists them). Omitted: project's selected one (defaultConfig in delphi_config view; set-active changes it). |
| `target` | string | optional | Build (full, default) \| Make (incremental) \| Clean \| Deploy (build, then deploy: to PAServer of "profile" for Linux/macOS or another Windows, project listed in RemoteRunProjects; Android: packages the app). After switching platforms: Build. |
| `profile` | string | optional | target=Deploy to a PAServer platform: connection profile (delphi_paserver profiles). Pass it here, in the same call (no delphi_config set-profile needed). Omitted: project's, else IDE's for the platform. |
| `sdk` | string | optional | Target platform's SDK to link against, by name (delphi_paserver command=profiles lists them, with glibc). Omitted: project's PlatformSDK, else the only one; several, no hint: refused, no guessing. |
| `verbosity` | string | optional | quiet (DEFAULT: errors + summary; cheapest "does it still compile"; warnings not requested) \| normal (warnings, hints, msbuild milestones) \| verbose (everything, whole linker command line; for unclear quiet errors). |
| `deviceid` | string | optional | target=Deploy: device id; msbuild installs with it on iOS only. Android: Deploy builds .apk; delphi_adb install puts it on a device. Must be in AdbAllowedDevices. |
| `out` | string | optional | .txt/.log FILE on this server for the whole msbuild log, normal verbosity (detailed with verbose), whatever the answer shows. A file already there is replaced. |
| `files` | string | optional | Only warnings and hints of these files: file-name masks separated by ";" (UMain.pas;*.Maestro*.pas), matched against the file each message names. With it, they come at any verbosity, quiet too; errors always whole. |
<!-- /contract -->

**Which SDK a cross-platform build links against**, in this order: what the call asks for (`sdk`), what the PROJECT declares (its own `PlatformSDK` property — the IDE's model), the **default of the IDE's own SDK Manager** for that platform (an explicit choice of the operator, so it wins over any guess of ours), and otherwise the only one registered. Every answer says which one it used and why, in `sdk` and `sdkNote`. Only with several SDKs, no default and no hint is the build **refused, naming them**: linking against the wrong sysroot produces a binary that dies on the target with `GLIBC_2.xx not found`, which is a far worse way to find out. The answer always carries the `sdk` it used, and `sdkWarning` when that sysroot holds two distributions at once (what the old get-sdk left behind by pulling every target into one folder).

One msbuild at a time, server-wide: two builds share output folders and would corrupt each other, so a second one of another agent queues (the answer says how long it waited in `queuedMs`); the same build repeated by the same named agent while it runs is refused (`SYS-042`), and so is a write into that project meanwhile, a `delphi_config` on its `.dproj` (`SYS-043`). If the `.exe` the build has to write is OPEN — typically a `delphi_test` of that same project still alive — the compiler answers F2039; the build retries for a few seconds and, if it gets through, says so in `lockedRetries`. If it does not, `lockedOutputNote` explains what to do: this server never kills a process of the machine, because somebody may be working at the other end.

When the build fails with F2613 (`Unit 'X' not found`) or F1026, the result carries `missingUnits`: each unit with the `sourceFolders` of the library zone where its `.pas` lives (shortest first, at most 6) and a note with the `delphi_config command=add-searchpath platform=<platform> path=<folder>` to run. An empty list means the component is not installed or brings no source for that platform (`delphi_components platform=<platform>`, then `delphi_report`).

When a Linux link fails with `cannot find -lX`, the usual cause is not the project: the sysroot was pulled from a machine without the `-dev` package, so it carries `libX.so.1` but not the development name `libX.so` the linker looks up. The build completes that name in the SDK (a copy of the shortest versioned file, in the first `Profile_librarypath` folder that has it - never over an existing `libX.so`), retries ONCE and reports it in `sdkLinksCompleted` / `sdkLinkNote`; nothing is installed on the target. If the sysroot has NO version of that library at all, the note says so: the target machine lacks the package itself. Completing every name at `get-sdk` time was measured and rejected (2,117 names and 2.2 GB of copies on one Zorin).

Everything above reaches an MSBuild command line, so it is validated at the
gate: `platform` must be one Delphi knows, `target` is one of the four,
`config` has to be one the project declares, `profile` follows the
PAServer profile-name rule and `deviceid` the adb device rule. A rejected
value names what is valid instead.

On `target=Deploy` with no `.deployproj` in the project, the server generates
the deployment manifest (minimal for PAServer platforms; the full apk staging
map for Android, plus an `AndroidManifest.template.xml` seed and fallback
version/jar properties in the `.dproj`, each conditioned so IDE-written values
always win). Files the IDE wrote are never overwritten. A successful Android
Deploy declares the built `.apk` as `output`.

**An output folder written with a property of the project itself (hand-written).** An output (`DCC_ExeOutput`, `DCC_DcuOutput`...) that uses a property the same `.dproj` defines - `$(MyOutput)` - is refused with `BUILD-031`, which says what to write instead: a path relative to the project, with `$(Platform)` and `$(Config)` if needed. The server does not evaluate the project's own properties for an output folder it has to approve. None of the 3,510 projects measured on 2026-11-06 does it.

### `delphi_help`

<!-- contract: generated from tools/list by scripts/tools_md.py - change the server, not this block -->

THE MAP of this server. command=tasks (default): task -> tool table, one line each (read, edit, build, several files at once, rename, tests, deploy). command=tool name=\<tool>: ONE whole tool (description + parameters). command=conventions: rules common to all tools (paths, virtual drives, jail, editing by anchor, backups, encodings). Delphi documentation (classes, routines, language): delphi_docs. Start here right after delphi_workspace.

*Access: read-only OK.*

| Parameter | Type | Required | Description |
|---|---|---|---|
| `command` | string | optional | tasks (default) \| tool (with name) \| conventions |
| `name` | string | optional | command=tool: tool name (delphi_edit, or just "edit") |
<!-- /contract -->

### `delphi_test`

<!-- contract: generated from tools/list by scripts/tools_md.py - change the server, not this block -->

TESTS: difference between "it compiles" and "it works". discover (path = folder or project): test projects below (.dpr using DUnitX, or console one whose name says test/spec). run (project = test .dproj): builds and runs that runner; returns STRUCTURED result (counts, failures, exitCode, duration) from DUnitX summary or hand-written runner's PASS/FAIL + ExitCode convention. Run fails on a raising test, and on runner exit with error even with green counts. Running requires AllowTests in workspace. Binary runs in own Windows container on a COPY of its output folder: reads and writes only that copy plus what Windows gives every container (own temp folder, deleted with it; system files); no other file, no network, no network drive. Cut off at timeout and at a quarter of RAM (3 GB at most). Tests here are for LOGIC: what a test reads must travel in its output folder; project built with runtime packages (UsePackages) refused before building (build it whole). What it writes there comes back in "files" (text files with content, capped).

*Access: mixed (`command` discover read-only; every other command read-write, refused to a read-only credential).*

| Parameter | Type | Required | Description |
|---|---|---|---|
| `command` | string | optional | discover (test projects under "path") \| run (build and run "project"). Default: run if call has project and no path; else discover. |
| `path` | string | optional | discover: folder or project to search for test projects |
| `project` | string | optional | run: test project .dproj (or .dpr) |
| `config` | string | optional | run: configuration (not Base). Omitted: project's selected one (defaultConfig, as delphi_build). |
| `filter` | string | optional | run, optional: test filter for runners that read it (DUnitX --run:; a delphi_create kind=project-test runner does): fixture by full name or its start (Unit.TFixture), or test by full name (Unit.TFixture.Method); several comma-separated; no wildcards. Runner not reading its command line ignores it. |
| `timeoutms` | integer | optional | run, optional: maximum run time, milliseconds (default 120000, maximum 600000); hung test cut off, answer says so. |
| `platform` | string | optional | run, optional: platform to build and run. Omitted: project's selected one (defaultPlatform, as delphi_build). Only declared, enabled ones of THIS machine: binary runs here. |
| `nobuild` | boolean | optional | run, optional: true = run existing binary, no build first. Default: builds first. |
<!-- /contract -->

**The container's limits (hand-written).** At most 128 processes at once and 3 GB of memory for each; for the job as a whole, a quarter of the machine's physical memory (never more than 3 GB) and all the CPU but one logical processor (since 1.29.1), and the run is cut at its timeout. Its output reaches the server up to 16 MB from the start and 16 MB from the end, with `...` between them (1.35). It confines a test of LOGIC, it is not a sandbox against a hostile binary: running tests is the operator's choice, `AllowTests` in each workspace.

**`run` answer (hand-written).** `total`, `passed`, `failed`, the failing lines, `exitCode`, `durationMs` and a bounded tail of what the runner printed; `verdictFrom: counts | exitCode` says where the verdict came from (DUnitX's own summary, or the plain PASS/FAIL + ExitCode convention of a hand-written console runner) and never guesses.

### `delphi_package`

<!-- contract: generated from tools/list by scripts/tools_md.py - change the server, not this block -->

Zip a build-output directory ON the server into one deploy artifact (recursive; skips *.dcu, dcu\, IDE's __history/__recovery, trash), for ONE delphi_fetch. Standard way to bring a GUI app to the client machine: delphi_build -> delphi_package -> delphi_fetch.

*Access: read-write (refused to a read-only credential).*

| Parameter | Type | Required | Description |
|---|---|---|---|
| `dir` | string | **yes** | Directory to package: the build output, \<project folder>\\<Platform>\\<Config> (e.g. Win64\Debug) unless delphi_config set-output moved it |
| `outfile` | string | optional | Optional zip path ending in .zip (default: beside dir, \<dirname>-deploy.zip). Existing .zip there replaced. |
<!-- /contract -->

## Cross-platform: build configs, remote platforms & devices

### `delphi_config`

<!-- contract: generated from tools/list by scripts/tools_md.py - change the server, not this block -->

Build configurations and target PLATFORMS of a project. view (read-only): framework (VCL: Windows only; FMX, console: cross platform), configurations, version, defaultConfig/defaultPlatform (what delphi_build builds by default), each platform: enabled, possible for THIS project, needs PAServer profile. add/remove-platform: enable/disable platform in .dproj. set-version: project VERSION everywhere it must agree. set-active: default configuration and/or platform. set-output: one folder for all binaries, keeping platform/config subfolders. add/remove-searchpath: unit search path, one platform or all; an added platform inherits NO search paths from others (usual reason a unit is "not found" only there). add/remove-deployfile: extra file shipped with the build, ONE platform and configuration, as IDE Deployment Manager (native .so/.dylib/.dll a component loads, data files). add/remove-unit: IDE Add to / Remove from project (.dpr uses, CreateForm for forms, .dproj); add-unit needs EXISTING .pas, or .rc (its R directive + RcCompile, as the IDE); remove-unit keeps file on disk; a uses entry under {$IFDEF} is never rewritten: edit it with delphi_edit. add/remove-resource: IDE Resources and Images, path= a file into the exe (name= id, Resource_\<n>; value= type, RCDATA). fix-references (project or group): re-points what was moved by hand, by name in workspace; one match only, never a guess. save-as name=X: IDE Save Project As. On a .groupproj: view lists its projects; add/remove-project write what IDE Add existing project writes. set/remove/get-property: one .dproj property by name, in build group of platform= and config=, as IDE writes it; anything no other command covers (e.g. re-point or drop an Android keystore). Each command reads and writes the .dproj itself, as the IDE does, and its answer says what changed: call it directly, no need to read the .dproj or view it first. E.g. a define only in Win64 Release: set-property name=DCC_Define value=LOG;$(DCC_Define) platform=Win64 config=Release. Rename a project: save-as name=\<new> (the old .dpr/.dproj stay: delphi_delete them). To BUILD a combination: delphi_build with platform+config.

*Access: mixed (`command` view / get-property read-only; every other command read-write, refused to a read-only credential).*

| Parameter | Type | Required | Description |
|---|---|---|---|
| `project` | string | **yes** | Absolute path of the project .dproj (.dpr/.dpk resolve to it), or of a .groupproj (only view, add-project, remove-project, fix-references) |
| `command` | string | optional | view (default; section= for detail) \| add-platform \| remove-platform \| set-output \| set-version \| set-sdk (see sdk) \| set-profile (see profile) \| set-active \| set-property \| remove-property \| get-property \| add-searchpath \| remove-searchpath \| add-deployfile \| remove-deployfile \| add-unit \| remove-unit \| add-resource \| remove-resource \| add-requires (see requires) \| save-as \| fix-references \| add-project \| remove-project. Each: see description. |
| `platform` | string | optional | Platform name (Win32, Win64, Linux64, Android64...). add/remove-platform: to enable/disable. add/remove-searchpath: whose path changes; empty: base group (all). add/remove-deployfile: ships on it (required). set-sdk / set-profile: applies to it. set-active: default build platform. set/remove/get-property: group's platform (empty: every platform; get-property reads the default one). |
| `sdk` | string | optional | set-sdk: SDK this PROJECT builds that platform with, by name (delphi_paserver command=profiles lists them, with glibc). "none": back to SDK Manager default. add-platform takes it too, same call (all or nothing). |
| `profile` | string | optional | set-profile: PAServer profile delphi_build target=Deploy uses for that platform in THIS project (IDE keeps ONE per platform for all projects, shows that one). "none" removes it. add-platform takes it too (all or nothing). |
| `path` | string | optional | add/remove-searchpath: folder the compiler searches for .pas/.dcu (e.g. installed component's Source; delphi_workspace lists readable library zone), $(BDS)-style macros accepted; add-searchpath: must exist in workspace or library zone; several: paths. add/remove-unit: .pas. add/remove-deployfile: file to ship. add/remove-project: .dproj, in the .groupproj given in project. Full or relative to project folder (.groupproj folder for add/remove-project). remove-*: entry as the project lists it, even if its file is gone or outside what you can read. |
| `paths` | array | optional | add/remove-searchpath: SEVERAL folders in one call, a LIST (["..\\Lib", "$(BDS)\\source\\rtl\\common"]), each judged like path; add-unit: several units (.pas or .rc) the same way; all or nothing; with path too: both. |
| `section` | string | optional | view only: summary (default) \| platforms (state, reasons) \| searchpaths (by group) \| deploy (files by platform) \| units (all project units) \| all (everything, large). |
| `remotedir` | string | optional | add-deployfile: target folder relative to deployment root (IDE's Remote Path). Default: next to the binary; .so on Android: apk's library\lib\\<abi>\. No absolute paths, no "..". |
| `version` | string | optional | set-version: 2 to 4 numbers (1.2, 1.2.3, 1.2.3.4; suffix like -beta ignored: VERSIONINFO is numeric). Writes Windows VerInfo numbers AND FileVersion/ProductVersion keys at once. Android and iOS versions NOT touched. Requires version keys the IDE writes (Version Info page), else CFG-003. |
| `include` | boolean | optional | set-version: true = binaries carry the version too (VerInfo_IncludeVerInfo=true in each group with version keys; IDE's "Include version information"). Omitted: setting unchanged. |
| `output` | string | optional | set-output: simple relative folder name; omitted: Compiled. .exe to \<folder>\$(Platform)\$(Config), .dcu to \<folder>\Dcu\$(Platform)\$(Config), in every configuration and platform, even one with its own folder. "default": back to delphi_create's layout. No absolute paths, no "..". |
| `requires` | string | optional | add-requires: package names for the .dpk requires clause, separated by ; (vcl;dbrtl), from delphi_build's requiresSuggested. Names already there stay. Also added to the .dproj. |
| `config` | string | optional | set-active: default configuration (a declared one: Debug, Release...); with platform= too, both at once. set/remove/get-property: group's configuration (with platform=, that pair's group, as IDE writes a Debug option for Android64; empty: all; get-property reads the default). add-deployfile: its config, omitted = active one. remove-deployfile: empty = all. |
| `name` | string | optional | set/remove/get-property: property name as the .dproj writes it (PF_KeyStoreDebug, DCC_Define...); refused: the structure (Base, Cfg_N...), build events, free compiler options. save-as: new project name. add-resource: its id (letters, digits, _). |
| `value` | string | optional | set-property: new value, one line, as the IDE writes it. Judged when that build reads it, like the rest of the .dproj. add-resource: its type (BITMAP, ICON...). |
| `autocreate` | string | optional | add-unit of a form or data module: no = project does not create it at startup (no Application.CreateForm in .dpr; "Available forms"); an existing CreateForm is removed. Default: yes. |
<!-- /contract -->

`set-output` changes where the PROJECT builds; it does not touch the `.deployproj`, and a deploy entry already written for that configuration keeps the old path (a Deploy only adds entries for a configuration that has none).

**`view` fields (hand-written).** The summary carries the framework, the build configurations, the enabled platforms, `defaultConfig` and `defaultPlatform` (what `delphi_build` and `delphi_test` build without `config=` / `platform=`; `set-active` changes them) and `remoteTargets`: each enabled remote platform with the `sdk` and the PAServer `profile` it builds and deploys with and where each comes from (`sdkSource` / `profileSource`: `project`, IDE default, or none - with the command that fixes it); `section=platforms` carries the same four fields on every remote platform. `set-sdk` writes the `PlatformSDK` property (the one the IDE writes from Project Options); `set-version` touches the Windows VERSIONINFO numbers and the FileVersion/ProductVersion keys only - Android and iOS numbering is a different thing and is not touched.

**A new project group (hand-written).** No tool has a kind for a `.groupproj`: an agent writes the group file with `delphi_changeset` (a `create`, as the IDE saves an empty group) and fills it with `add-project`, which writes what the IDE's Add existing project writes. In the agents' history (some 41,000 calls, measured in 1.28) no task needed more, and one did exactly this.

### `delphi_paserver`

<!-- contract: generated from tools/list by scripts/tools_md.py - change the server, not this block -->

Building for OTHER platforms (Linux, macOS) via PAServer: installers, this server's connection profiles and SDKs, running what a project deployed on Linux or Windows. Subcommands in "command". First time: packages (installer: download with delphi_fetch, run on the target) -> add-profile -> test-connection -> get-sdk (libraries the linker needs; once per TARGET MACHINE, not per project, again after an OS upgrade there; platforms says if already pulled) -> delphi_build for that platform -> delphi_build target=Deploy -> remote-run. Enabling a platform in a project: delphi_config.

*Access: mixed (`command` platforms / packages / profiles read-only; every other command read-write, refused to a read-only credential).*

| Parameter | Type | Required | Description |
|---|---|---|---|
| `command` | string | optional | platforms (default: targets of this server + profile/SDK status) \| packages (PAServer installers for the target) \| profiles (connection profiles, SDKs) \| reseat (write missing IDE seats of profiles on disk; no PAServer, no password) \| add-profile (profile, host, password; optional port, platform. Host must be in the workspace's RemoteHosts: registering a profile IS declaring where this machine may connect. Existing name refused, never overwritten; also shown in the IDE) \| remove-profile (also from the IDE; its file and seat copied first, the answer says where) \| test-connection (with profile: full handshake; host+port without profile: raw TCP probe, same host rule) \| get-sdk (pulls the sysroot from the PAServer of "profile" into its own folder named after the target distro, for delphi_build AND the IDE SDK Manager; minutes. Never over an SDK it did not bring. Replaced files copied first (10 kept per file); identical ones not rewritten) \| reseat-sdk (rewrite the IDE seat of an SDK get-sdk brought; no network; "sdk" names one, none = all) \| remove-sdk (its .sdk file and IDE seat, copied first; the sysroot stays on disk, the answer says where) \| remote-run (runs what THAT project deployed on the target of "profile", nothing else; returns exit code and output (long: last lines, or all into out); nothing to install, PAServer runs it. On timeout NOT killed: a program with a window stays up; you get partial output and stillRunning=true) \| kill (stops a job remote-run left running) \| output (what a job wrote, as remote-run gives it: so far while alive; once ended, with exit code, then deleted on the target) \| jobs (jobs this server started for that project and profile, newest last: the ids output and kill take) |
| `profile` | string | optional | PAServer connection profile name (letters, digits, "_", "-", "."); the same "profile" as delphi_build and delphi_desktop; add-profile creates it |
| `host` | string | optional | Target PAServer host or IP (add-profile; test-connection without profile: raw TCP probe) |
| `port` | string | optional | Target PAServer port (add-profile, test-connection). Default: 64211 |
| `password` | string | optional | add-profile: PAServer password. Used once to create the profile; stored encrypted, never shown back |
| `platform` | string | optional | The profile's platform, one paclient takes (Linux64, OSX64, Win64...). Default: Linux64 |
| `project` | string | optional | remote-run, kill, output, jobs: the ABSOLUTE path of the .dproj (or its .dpr) whose DEPLOYED program it is (not its name). The server derives its path on the target (\<user>-\<profile>/\<Project>/\<Project>, what target=Deploy wrote); nothing else there can run. |
| `exe` | string | optional | remote-run OPTIONAL: a file its .deployproj lists, run instead of its binary. A name, no path. |
| `args` | string | optional | remote-run, optional: program arguments, as a command line (double quotes group one). No shell: they arrive as written. No line break; on a Windows target a double quote or an empty argument cannot arrive. |
| `job` | string | optional | kill, output: the "jobId" a remote-run answer gave you. Requires profile and project (same .dproj path): only a job of THAT project on THAT machine, started from this workspace. |
| `sdk` | string | optional | get-sdk, optional: NAME of the SDK folder to write. Default: target distro, from its /etc/os-release (e.g. fedora44). reseat-sdk: SDK whose IDE seat is rewritten (none = all). remove-sdk: SDK to remove, by name (command=profiles lists them). |
| `active` | string | optional | get-sdk, optional: "yes" makes it the platform's ACTIVE SDK (for projects declaring none). Default: untouched; what a project builds with belongs to the project (delphi_config set-sdk) or to you. |
| `timeoutms` | integer | optional | remote-run: max milliseconds to wait (default 30000, max 300000) |
| `out` | string | optional | remote-run, output: .txt/.log FILE for ALL the program wrote, instead of its last lines. A file already there is replaced. |
<!-- /contract -->

`profiles` lists the profiles by NAME, with the SDKs; it does not show the host of each one - `add-profile` shows it when the profile is made, and a desktop refusal (`RUN-020`) names it (`PAS-039` says so).

**Why `reseat` exists (hand-written).** `add-profile` writes the `.profile` file AND the twin seat the IDE keeps in the registry (`RemoteProfiles\<name>`); the IDE builds its Connection Profile Manager list from that key and reads it at startup, so a profile created while the IDE runs appears at its next start. A profile on disk that the IDE does not list is repaired by `command=reseat`: it walks the `.profile` files and writes the missing seats, reading each encrypted password from its own file (no PAServer, no password needed; measured 2026-09-20: two invisible profiles, one `reseat`, both listed). `paclient`, MSBuild and every tool here read the `.profile` FILES, with or without a seat. `get-sdk` registers the SDK for `delphi_build` and in the IDE's SDK Manager (path table from that install's own `Linux64.defaultsdkpaths`).

**One SDK = one folder, and the project says which one it builds with** — the same model RAD Studio uses for its Android SDKs. `get-sdk` writes the sysroot into a folder of its own, named after the target's distribution (`fedora44.sdk`, `zorin18.sdk`), registers it for msbuild and in the IDE's SDK Manager, and **refuses to pull one distribution on top of another**. That refusal exists because the opposite was measured: until 2026-09-20 every target was pulled into a single `Linux64.sdk`, and the operator's folder ended up holding the Debian/Ubuntu tree AND the Red Hat one — two `libc.so.6` (2.39 and 2.43), two gcc trees, and both lib directories on the linker's path. It linked correctly only because of the ORDER of that list.

Which distribution a folder holds is in its record, `mcp-sdk.json`, written before the first file is pulled. An SDK with that name whose folder has no record — one the IDE made, one made by hand, the `Linux64.sdk` of before — is not `get-sdk`'s, and it is refused rather than overwritten (`PAS-064`); so is a target whose `/etc/os-release` cannot be read (`PAS-065`): without its distribution there is no folder of its own. Whatever `get-sdk`, `reseat-sdk`, `remove-sdk`, `add-profile` or `remove-profile` replaces or removes in the IDE — a `.sdk` or `.profile` file, a record, a seat in the registry — is copied first into the server's own folder and the answer says where; a seat is exported with `reg.exe`, so opening the copy puts it back.

`command=remove-sdk` is the other half: it deletes the `.sdk` file and the IDE seat (both copied first: `removedCopy`, `removedSeatCopy`), so the SDK stops being offered — and it deliberately leaves the sysroot on disk, reporting its path in `sysrootLeftBehind`. Carrying off gigabytes of somebody's disk is not a tool's job; deleting that folder is a decision, and a one-line one in any file manager.

`command=reseat-sdk` is the SDK twin of `reseat`: it re-writes the IDE's SDK Manager seats of the SDKs `get-sdk` brought that are already on disk, with no network and nothing downloaded again (one without a record is the SDK Manager's, and is left alone: `PAS-066`). It exists because that seat lives in the REGISTRY, so it only lands where the operator's own server can write it — if the SDK shows up for `delphi_build` but not in the IDE, run this from the server you started yourself and reopen the IDE (it reads that list at startup).

**You do NOT need one SDK per Linux, and that is the point.** A binary linked against an OLD glibc runs on newer distributions; the reverse dies with `GLIBC_2.xx not found`. So keep pulling each target into its own folder, and build everything with the one whose glibc is the OLDEST in your fleet — `command=profiles` reports the `glibc` of every SDK you have (the IDE's own included) plus a `warning` on any folder that holds two distributions.

`remote-run` also needs TWO declarations in the calling workspace: `AllowRemoteRun=1` and a `RemoteRunProjects=` list with the path of the project's `.dproj` (a bare name authorizes nothing: `RUN-022`; an empty list allows nothing - fail closed). OFF by default. It runs the program on the TARGET machine; on this server the only program of yours that runs is a test project through `delphi_test` (in its container), plus build scripts when the operator enables `AllowBuildScripts`.

**Stopping what you started.** A program that outlives the timeout is left running on purpose (`stillRunning=true`, a window is meant to stay up) - and the same answer's `stillRunningNote` writes out the call that stops it: `command=kill profile=<profile> project=<its .dproj> job=<jobId>`. It is not a general kill: the launcher wrote `<job>.pid` next to the program when it started it and its watcher removes it when the program ends, so `kill` can only reach a job this server started for THAT project on THAT machine, from the same workspace (SIGTERM, three seconds of grace, then SIGKILL on Linux; `TerminateProcess` on Windows). A job that already ended answers `killed=false` and says so. Measured 2026-09-22 on Zorin and Windows.

**Reading what it wrote later (1.5.0).** The job's output STAYS on the target, and `command=output profile=<profile> project=<its .dproj> job=<jobId>` (written out in the same `stillRunningNote`) reads it whenever you want - while the program lives, what it has written so far; once it ended, all of it and its `exitCode`, and then it is deleted on the target (read whole = gone, like the mailbox). That is how you see what a program with a window writes after the deadline: the error when it closes after a login, its exit code, the `___RC` of a job you killed. Until 1.5.0 the output was deleted when `remote-run` came back, and anything written after that was lost. Both take `out=<file.txt>` (1.29.1): all the program wrote, with its bytes and without the launcher's lines, goes to that file (`RUN-028`) instead of its last lines; a program still running when `remote-run` returns writes nothing yet (`RUN-030`), `output` with `out=` writes what it has (`RUN-029`) and, once it ended, all of it; a file that cannot be written leaves the output on the target (`RUN-032`). A `remote-run` whose program ended says `stillRunning: false`. From the second read of a job on, `output` says what is NEW since your last read: `lastReadAt`, `newLines`, and one line inside `output` right before the new ones, `[RUN-034] --- N new line(s) below, since your last read at hh:nn:ss ---` (at the top when every line shown is new; `RUN-035` when there is nothing new). `command=jobs profile=<profile> project=<its .dproj>` lists the jobs this server started for that project, newest last (1.30).

**How a run travels, on every target.** `paclient` has no "execute" operation, and PAServer starts an uploaded file only without arguments and waits for it to end (measured 2026-09-22 on Zorin, Fedora and Windows). So the server uploads a job file (`run-<job>.job`: the binary, the output file, then ONE ARGUMENT PER LINE) and the native launcher `node\McpRunJob` (the ELF for a Linux, `McpRunJob.exe` for a Windows), named `run-<job>`, which PAServer starts (`--put` flag 3 on Linux, flag 5 on Windows). The launcher reads and deletes its job, writes `___ENV=`, checks the binary is native (ELF or PE - a script in the deploy folder is refused), starts it unattended with its output in `<job>.out` and its arguments as argv, leaves a watcher that appends `___RC=<code>` when the program ends, and returns at once so PAServer and `paclient` are free. **There is no shell anywhere in the path**: nothing to quote, nothing to inject. Until 1.0.15 Linux went through a `/bin/sh` script composed by the server (where the 1.0.15 injection lived) and Windows through the launcher; since 1.0.16 both are the launcher, one source (`src/RunJob/`) compiled for each system.

The launcher also takes care of the **graphical environment** of the target. On Linux a PAServer started as a service (the normal setup) is born outside the desktop session and a program with a window dies at once (GTK, exit 134, "Can't create a GtkStyleContext without a display connection"); before launching, the launcher completes only what is MISSING - `XDG_RUNTIME_DIR`, the session D-Bus, `WAYLAND_DISPLAY`, `DISPLAY` and the newest `XAUTHORITY` - from the session of the SAME user PAServer runs as. On Windows it reports the SESSION it runs in: a Windows service lives in session 0, which has no desktop. Every answer says which case it met in `graphicalEnv`: inherited (nothing added), completed (lists the variables), no graphical session at all (a console program runs anyway), or the Windows session number. Measured on a Fedora with PAServer as a systemd service, a Zorin with PAServer in the session and a Windows with PAServer in the user's session (2026-09-22).

### `delphi_adb`

<!-- contract: generated from tools/list by scripts/tools_md.py - change the server, not this block -->

Android devices on THIS server (USB or wifi adb), for remote development. Subcommands in "command". Android 11+: the operator pairs a wireless device once, before connect. Build the .apk: delphi_build target=Deploy. screenshot, gestures, logcat: eyes and hands on the device, like delphi_desktop on a desktop. Typical flow: discover -> connect -> devices -> delphi_build target=Deploy -> install -> run -> screenshot -> tap -> logcat.

*Access: mixed (`command` discover / devices / logcat / screenshot read-only; logcat only without out=; screenshot only without out=; every other command read-write, refused to a read-only credential).*

| Parameter | Type | Required | Description |
|---|---|---|---|
| `command` | string | optional | discover (devices announcing wireless debugging via mDNS, with ip:port) \| devices (attached ones; default) \| connect (over the network: address) \| disconnect (address) \| install (.apk: apk, device) \| run (start an installed app: app, device; the IDE's Deploy and Run) \| stop (force-stop what run started: app, device) \| logcat (device log, bounded: device; optional filter, lines) \| screenshot (screen, in this answer: device; optional out, region) \| tap (x, y measured on a screenshot; device) \| double-tap (two taps there, one double tap) \| drag (press at x,y, move to tox,toy over 500 ms, release) \| type (write "text"; with x,y it taps there first, same trip) \| key (navigation key: key, device) |
| `address` | string | optional | connect/disconnect: device ip:port (from command=discover, or its wireless-debugging screen) |
| `device` | string | optional | Serial, ip:port or name, as command=devices lists it. REQUIRED for every command touching a device, even if only one is attached: named, never implied. Must be in AdbAllowedDevices. |
| `apk` | string | optional | install: .apk path (inside the workspace) |
| `app` | string | optional | run, stop: package name (com.embarcadero.MyApp; build and install results state it) |
| `out` | string | optional | screenshot, optional: save to a FOLDER (existing, or ending in \ - the server names the file) or a FILE with the capture's real extension; on THIS server, jailed. The image also comes in the answer unless inline=false. logcat, optional: .txt/.log FILE for the log, instead of the inline answer. A file already there is replaced. |
| `x` | integer | optional | tap, double-tap, drag, type: X measured on a screenshot (pass its frame too). |
| `y` | integer | optional | Y, measured as x. |
| `key` | string | optional | key: back \| home \| enter \| appswitch \| wakeup \| up \| down \| left \| right \| tab |
| `filter` | string | optional | logcat, optional: only lines containing this text (app tag or package) |
| `lines` | integer | optional | logcat: recent lines (default 300, max 5000; 0 = default). An inline answer: newest 400 at most; for more, out=\<file.txt>, then read it in ranges. |
| `inline` | boolean | optional | screenshot, default true: the capture comes IN this answer, scaled to maxwidth; no file kept. false = one-use download link (no vision, or to get the bytes); none over stdio: use out=. |
| `maxwidth` | integer | optional | Inline only: max image width (0 = 1280); wider captures scaled down, narrower never enlarged. x,y and region measured on it go with its frame: the server converts, never divide yourself. |
| `frame` | string | optional | any gesture with x,y, and region: "frame" of the screenshot you measured on, verbatim; x,y and region are then pixels of THAT image; the server converts (scale, crop origin). Omitted: x,y in pixels of the whole desktop or device display (region: as region says). |
| `tox` | integer | optional | drag: release X, same screenshot (and frame) as x. |
| `toy` | integer | optional | drag: release Y, as tox. |
| `text` | string | optional | type: text for the focused field (with x,y: the field it taps first). Plain ASCII only: an accented letter is refused by name, before anything is typed. Line break: Enter, once; tab: Tab. |
| `region` | string | optional | screenshot OPTIONAL: "x,y,w,h" in pixels of the whole screenshot (with frame, of that image); that piece only, full resolution. Tap on the crop: x,y measured on it + its frame. |
<!-- /contract -->

Announced in `tools/list` only where the workspace declares a device (`AdbAllowedDevices`, 1.28): elsewhere every call would be refused, so it is left out, stays callable (the call says what is missing) and `delphi_help` says why.

Since 1.3.1 `screenshot` is delivered like `delphi_desktop`'s (same helper): the
image inline in the answer, or file + `download` with `inline=false`, always with
a `frame`; `tap` with `frame=` converts to DISPLAY pixels, so `tapScale` no longer
has to be applied by hand.

**The screenshot says what the display really is.** Every `screenshot` answer carries `image` (the PNG's size) and `display` - the device's `physical` size, its `override` size when one is set and its `density`, from `wm size` / `wm density` - because `input tap` takes pixels of the display in force, not of the picture. Normally they are the same and what you measure on the image is what you tap; when they differ (a device that captures at another scale) the answer carries `tapScale {x, y}` and its note says to multiply first. A rotated display (WxH against HxW) is not a scale: screencap and input share the orientation.

Devices are allowlisted PER WORKSPACE — `AdbAllowedDevices=192.0.2.163;SERIAL123` in its section (semicolon list; an IP entry covers any port wifi debugging negotiates). Targets outside the workspace list are refused at BOTH access levels, every device-addressing command must name its `device` explicitly, and an absent list means NO devices (v0.98).

### `delphi_desktop`

<!-- contract: generated from tools/list by scripts/tools_md.py - change the server, not this block -->

Desktop of the machine behind a PAServer profile (Linux or Windows target, or this server if PAServer runs in its user session), like adb for Android: SEE and ACT. The server deploys and updates the node doing the work (leave "project" empty). FLOW: command=screenshot (whole desktop); measure the pixel on that image; tap that x,y with its frame - the node handles the screen scale. Every capture lists "windows" (title, rectangle in desktop pixels; Linux: only X11/Xwayland ones, every FMX app). A gesture also answers screenChanged, its screen before vs after (false: nothing moved; else changedPixels and changedBox x,y,w,h, which region= takes). Requires an open, unlocked graphical session of the user PAServer runs as; command=status says what to ask the operator for.

*Access: mixed (`command` screenshot / status read-only; screenshot only without out= or project=; status only without out= or project=; every other command read-write, refused to a read-only credential).*

| Parameter | Type | Required | Description |
|---|---|---|---|
| `command` | string | optional | screenshot (default: whole desktop, PNG) \| tap (press at x,y measured on that screenshot) \| double-tap (double click there) \| drag (press at x,y, move to tox,toy, release. On a title bar: moves the window. Resize: press 3 px past its right/bottom edge in "windows" (corner x+w+3, y+h+3); inside, the app gets the press) \| scroll (wheel at x,y) \| hover (pointer to x,y, no press; 1:1 crop around it: tooltips, where a tap would land) \| type (write "text"; with x,y it presses there first in one trip (tap + type is two). Keys SENT, focus not checked: read the screenshot each answer brings) \| key (one key by its NAME) \| raise ("window" to the front, focused: when another covers it, or before typing into it) \| overview (what is open - Linux: desktop overview shows every window; Windows: fresh capture, windows list) \| status (reachable or not; if not, what to ask for) |
| `profile` | string | **yes** | Target machine's PAServer profile (delphi_paserver command=profiles lists them). Desktop of THAT machine, never yours. |
| `project` | string | optional | OPTIONAL, leave empty: the bundled node. A .dproj path only to develop the node (deployed with delphi_build target=Deploy). |
| `x` | integer | optional | every gesture: horizontal pixel measured on this tool's screenshot (pass its frame too) |
| `y` | integer | optional | vertical pixel, measured as x |
| `tox` | integer | optional | drag: horizontal release pixel, same screenshot (and frame) as x |
| `toy` | integer | optional | drag: vertical release pixel, as tox |
| `clicks` | integer | optional | scroll: >0 down, <0 up (double click: command=double-tap) |
| `code` | string | optional | key: key NAME - escape, enter, tab, space, backspace, delete, insert, home, end, pageup, pagedown, up, down, left, right, super, alt, ctrl, shift, f1..f12, a..z (Windows also 0..9; Linux also other XKB names of the desktop's keyboard). Linux: also an evdev key code (NOT an X11 keycode); there a number is always a code: Escape 1, Tab 15, Enter 28. |
| `modifiers` | string | optional | key OPTIONAL: keys held, comma separated - ctrl, shift, alt, super (Ctrl+K: code=k modifiers=ctrl; Alt+F4: code=f4 modifiers=alt). |
| `text` | string | optional | type: text to write. Windows: Unicode. Linux: key by key, target's keyboard layout; a character it cannot compose (emoji) is refused by name. Line break: Enter, once. |
| `out` | string | optional | save the capture (screenshot, gestures, overview, raise) to a FOLDER (existing, or ending in \ - the server names the file) or a FILE with the capture's real extension; on THIS server, jailed. The image also comes in the answer unless inline=false. |
| `region` | string | optional | screenshot and every gesture OPTIONAL: "x,y,w,h" in desktop pixels (with frame, of that image); that piece only, full resolution (to read small dialogs). On a gesture (hover too, instead of its pointer crop): crops only the returned capture; the gesture acts at x,y. Press on the crop: x,y measured on it + its frame. Not with window: for part of a window, region = its "windows" origin + offset (desktop pixels, no frame). When in doubt (dialogs may open elsewhere), capture the whole desktop. |
| `window` | string | optional | screenshot OPTIONAL: part of a window title; crops to the first "windows" entry whose title contains it (case-insensitive); the whole list still comes (dialogs outside the crop show there). Native Wayland windows have no rectangle: use region. Not with region. raise REQUIRED: title part of the window to bring to the front, same matching. |
| `inline` | boolean | optional | Default true: every capture (gestures too) comes IN this answer, scaled to maxwidth; no file kept. false = one-use download link (no vision, or to get the bytes); none over stdio: use out=. |
| `maxwidth` | integer | optional | Inline only: max image width (0 = 1280); wider captures scaled down, narrower never enlarged. x,y and region measured on it go with its frame: the server converts, never divide yourself. |
| `frame` | string | optional | any gesture with x,y, and region: "frame" of the screenshot you measured on, verbatim; x,y and region are then pixels of THAT image; the server converts (scale, crop origin). Omitted: x,y in pixels of the whole desktop or device display (region: as region says). |
<!-- /contract -->

Announced in `tools/list` only where the workspace declares a desktop host (`DesktopAllowedHosts` or `DesktopViewHosts`, 1.28): elsewhere every call would be refused, so it is left out, stays callable (the call says what is missing) and `delphi_help` says why.

Since 1.3.1 a screenshot is **one step**: the image travels in the same answer
(an MCP `image` content item, scaled to `maxwidth`, 1280 by default) and its temp
file is consumed on the spot; `inline=false` returns the file and its `download`
link instead. Every capture carries a `frame` token
(`<imgW>x<imgH>@<srcW>x<srcH>+<x>+<y>`): `tap`/`type` with x,y measured on that
image and `frame=` copied verbatim, and the server converts scale and crop origin -
the agent never does arithmetic. Since 1.33 every coordinate of a call with `frame` is a
pixel of that image - x,y, the release point of a drag and `region` -, in `delphi_desktop`
and `delphi_adb` alike (`CAPT-018` when one does not fit the image; `frame` on a command
that takes no x,y and no region is `CAPT-019`). Without `frame`, x,y are desktop (or
device screen) pixels, as before.
Since 1.30 every gesture takes `region=` too: the capture that comes back is that
piece at full resolution (the gesture itself acts where x,y say), so reading a small
dialog after a tap is one call instead of two. A gesture that presses outside that
region says where, in desktop pixels (`gestureNote`, `DESK-036`): the crop does not
show that point.

The desktop of the machine behind a PAServer profile - a Linux target, a Windows target, or **this server itself** when a PAServer runs in its own user session - the way `delphi_adb` gives you an Android one: SEE the screen and ACT on it. Until 1.0.15 this tool was `delphi_adb_linux`, and a second tool called `delphi_desktop` ran the node locally under a switch of its own (`AllowDesktopControl`): two paths and two permission models for one thing. Since 1.0.16 there is ONE path, PAServer and a profile, and the machine is a parameter; `delphi_adb_linux` stayed two releases as a deprecated alias and no longer exists, and neither does `AllowDesktopControl`.

The machine hangs off a PAServer profile (the same profiles `delphi_paserver` builds and deploys with) and runs a small Delphi node **this server deploys and updates by itself**, the right binary for that system (the ELF for a Linux, the `.exe` for a Windows, read from the profile's own platform) - nothing else is installed on it. With `project` empty (the normal case) the bundled node is pushed to the target on first use and refreshed whenever its version stamp stops matching: the server compares the target's `node.ver` (the binary's SHA-256) against its bundled copy once per profile and session, so an updated server heals every already-provisioned machine on the next gesture. The node's sources live in `src/DesktopNode/`. **Linux: GNOME and KDE Plasma** (Zorin 18, and Fedora 44 with both, measured): the session's environment from the user's systemd manager; portal capture; the hands through Mutter's remote desktop or, where there is none, the portal's (Plasma asks the operator once - tick that it should not ask again; the node keeps that permission for the target's user); the scale from Mutter or, when the desktop does not say it, measured (`NODE-047`); `overview` by Super on GNOME and by KWin's Overview action on Plasma. **Windows: measured 2026-09-22** against a PAServer running in the user's session of this very server (`windows-local`, 127.0.0.1).

THE FLOW, and it is the whole trick: `command=screenshot` brings the WHOLE desktop here as a PNG; you LOOK at it, measure the pixel you want, `command=tap` presses exactly there and `command=type` writes text (with `x`,`y` it presses there first - the real gesture is "write this here", and it pays the startup once) - x and y measured *on that screenshot*, because the node converts the screen scale itself. An agent never deals with logical versus physical coordinates: it acts on what it sees. `command=key` presses one key by its NAME (escape, enter, tab, f4, a letter a..z...) on both targets - on Linux the desktop's own keyboard map resolves it, so any key that map has can be named by its XKB name (Super_R, KP_Enter), and a name it does not have presses nothing; a Linux target also takes the evdev code in digits (NOT X11 keycodes: Escape 1, Tab 15, Enter 28), while on Windows a number of two or more digits is refused, because it would press a different key - and with `modifiers` held (`ctrl`, `shift`, `alt`, `super`): Ctrl+K, Alt+Tab, Ctrl+Shift+S are one gesture on both targets (an agent in the field found a field that only opens with Ctrl+K and no way to send it). `command=type` writes with the keyboard the target really has: on Linux the desktop's own keymap, DEAD KEYS included - "í" is typed as the dead acute key and then "i", exactly as a person does on a Spanish keyboard (without dead keys every accented letter was refused on a Spanish layout, measured by a field agent); a character the layout cannot produce at all is still refused by name. Every answer with a capture carries `windows`: title and rectangle of each window in desktop pixels (what a gesture takes without `frame`; not those of a scaled image or of a crop), on both targets - on Windows every visible top-level window, on Linux the X11/Xwayland ones, which is every FMX application (native Wayland windows such as the terminal are not listed, and the `windowsNote` of a screenshot or an overview says so). Tap inside one, crop to it with `window=`, or bring it to the front with the focus with `command=raise window=<part of its title>` (on Linux through the window manager, on Windows as the foreground window; the capture that comes back shows it). `command=overview` brings them ALL into view to see what is open: on Linux the Super overview (every window reduced, its icon underneath - tap one or Escape; the answer's `overviewNote` explains it), on Windows a fresh capture with the list. If the enumeration fails the capture still comes back and the node output says why. `command=status` says whether the desktop is reachable and, when it is not, what to ask the operator for. Every answer carries `graphicalEnv`: the session the node ran in.

**How a gesture travels.** The same way as `remote-run`, on every system: a job file with the node's arguments one per line and the native launcher `node\McpRunJob` / `McpRunJob.exe` that PAServer starts - no shell in the path, so the text you type reaches the node untouched. A Windows PAServer must run **inside the user's session**: a Windows service lives in session 0, which has no desktop, and `graphicalEnv` says so.

The target needs a graphical session open - a headless box has nothing to show - for the SAME user PAServer runs as. On GNOME **the screen-capture permission must have been granted once** on that machine, as part of setting it up; without it the desktop portal tries to ask, and when it cannot paint its dialog - a remote session, a locked screen - it answers nothing: the symptom is a mute 20-second timeout that names no cause. A locked Windows answers "Access denied" to any capture, and the tool says so in `hint`. On Linux (since 1.19.0) the node asks the session manager whether the session is locked and the compositor whether it has a monitor - a remote desktop that disconnected leaves none - and says which before the portal is asked; `status` answers `reachable` and, with no capture, that reason in `hint`. An UNLOCKED Windows reached by Remote Desktop answers the same to the screen copy when that remote desktop window is MINIMIZED on the operator's machine, or the session is DISCONNECTED (measured 2026-11-06; visible but without focus it works); then the node composes the desktop window by window from the DWM surfaces (`PrintWindow`) and says so in a `FALLBACK:` line of `nodeOutput` - that capture has every window with its real pixels but no cursor and no taskbar, and `hint` is only given when there is no capture at all. In those two states a gesture does not get through either (0 of N inputs, access denied), and `NODE-011` says which state it is and what to ask the operator for: restore the window, or reconnect. A minimized session keeps taking input when the CLIENT machine - the one with the remote desktop window - has the DWORD `RemoteDesktop_SuppressWhenMinimized` = 2 under `HKCU\Software\Microsoft\Terminal Server Client` and that connection is reopened (measured: with it, a minimized session took input and the screen copy; without it, neither). A disconnected one does not: there is nobody to draw it for.

**Coordinates are real pixels** on both systems: the Windows node is DPI-aware, so what it reports matches the screenshot exactly; a tool that is NOT DPI-aware sees the same window somewhere else (on a 125% display, the same Notepad was at 600,254 for a non-aware caller and at 750,318 for the node). Measure on the screenshot or on `windows`, never mix in coordinates from another source.

**A crop when you need detail, the whole desktop when you need the truth.** A small dialog on a 3440-pixel screen is unreadable in the whole-desktop image - the API shrinks every picture to one fixed size, so a crop buys detail, not tokens. `screenshot region="x,y,w,h"` returns only that piece of the SAME capture (cropped on the server, `Lsp.Imagen`, so it works on every target), and `screenshot window="<part of a title>"` does the measuring for you on a Windows target (the node lists the visible windows with their rectangles; on Linux the node lists the X11/Xwayland windows it can see - native Wayland windows do not appear, and for those you use `region`). Every cropped answer carries `origin {x,y}`, `region` and `croppedFrom`, and, like every capture, it carries its `frame`: what you measure on the crop goes with that frame and the server converts it (`CAPT-003`: never divide or add yourself) - one frame, one coordinate space, never a second one. Against the old trap (a modal opened elsewhere and the agent, looking at one window, never saw it): on Windows every cropped answer also carries the full `windows` list, so a dialog outside the crop still shows by title; on Linux the rule is the old one - when in doubt, capture the whole desktop. Measured 2026-09-22.

**The target machine is the unit of exclusion, not the call.** `profile` says which machine every gesture goes to - the server never remembers a "current profile" - so one agent can drive two machines at the same time and nothing mixes. Gestures to the SAME profile are serialized (the node writes its capture in its own deploy folder on that machine), and each capture lands here named after its profile, so two machines answering at once never overwrite one another.

### `delphi_components`

<!-- contract: generated from tools/list by scripts/tools_md.py - change the server, not this block -->

What this server's RAD Studio has INSTALLED: component/design packages REGISTERED in the IDE (its palette), disabled ones marked; their classes: delphi_designer info. With filter: also matching folders of the per-platform Library Search Paths, where package-less libraries (units only) live. No install command: report a missing library with delphi_report. Base RTL always there, not listed.

*Access: read-only OK.*

| Parameter | Type | Required | Description |
|---|---|---|---|
| `filter` | string | optional | Optional: text (case-insensitive) in a package description or .bpl, or a Library Search Path folder, e.g. "FMX", "TMS", "JEDI". Not with platform. |
| `platform` | string | optional | Optional: platform (Win32\|Win64\|Linux64\|Android64\|OSX64\|iOSDevice64...): shows ITS Library Search Path instead, expanded, plus component roots other platforms register and it lacks - where to look when a build there fails with F2613 (then delphi_config add-searchpath to the Source folder). Not with filter. |
<!-- /contract -->

All the packages come in one answer, with no page: `filter` (part of a name) or `platform` narrows it.

### `delphi_rename_symbol`

<!-- contract: generated from tools/list by scripts/tools_md.py - change the server, not this block -->

SEMANTIC RENAME of a Delphi symbol: point at the identifier (path + 0-based line/character, like delphi_definition), give newname. mode=preview (default, never writes): every CONFIRMED occurrence (each re-resolved against the same definition), files touched, APPLICABLE or not. mode=apply: same, and if applicable WRITES via the changeset engine (all files or none, fingerprints, backup of each in __delphi-patch); the answer carries the commit. Strict, both modes: unverifiable or silently breaking (unverified reference, unreadable file, hit in .dfm/.fmx (a form's own class or variable renames the whole form instead) or in a string that IS a code name ('X', 'Unit.TX'), symbol outside the workspace, new name already in the code of files it writes, a call elsewhere changing target) = applicable=false with reasons; apply writes nothing. Renames CODE only: comment mentions keep the old name (on an occurrence's line too), listed in the answer as warnings. Rebuild afterwards.

*Access: mixed (`mode` preview read-only; every other mode read-write, refused to a read-only credential).*

| Parameter | Type | Required | Description |
|---|---|---|---|
| `path` | string | **yes** | .pas/.dpr/.dpk/.inc holding the symbol (any occurrence) |
| `line` | integer | **yes** | 0-based line (a hit's "line0"; same convention as delphi_definition) |
| `character` | integer | **yes** | 0-based column inside the identifier (a hit's "character0") |
| `newname` | string | **yes** | New identifier (legal Delphi name, not reserved) |
| `mode` | string | optional | preview (default; never writes) \| apply (writes when applicable, through the changeset engine; refused with the blockers otherwise) |
| `allroots` | boolean | optional | true = also search network roots for projects using a local unit (skipped: LSP-057) |
<!-- /contract -->

**`mode=apply` (1.0.17) writes it - through the changeset engine, not on its own.** The same analysis runs first; when applicable, every touched line is staged as one edit (the identifier replaced as a WORD, so a qualified header `TClass.Method` keeps its class and two occurrences on one line change at once), the batch is previewed and committed: all files or none, fingerprints re-checked, a byte snapshot of each file taken first and a copy in `__delphi-patch` as with any edit. The answer is the preview's plus `applied`, `editsApplied` and the `commit` audit; not applicable = `applied:false`, nothing written, blockers given. It renames code only (1.10.0): a mention in a comment keeps the old name, also on the line of an occurrence, and comes back in `warnings`. Rebuild afterwards - the tool does not.

On the class or the global variable of a form, a frame or a data module (1.34) it renames the whole form, the same engine as `delphi_designer set prop=Name` on its root: its Name and class, the variable when it carries the Name, their uses in code, the forms that embed it and each project that lists it. Every file but the `.dproj` goes through the changeset; each project's `<Form>` is written by the writer of `delphi_config` (`RENAME-032` says which wrote what), all inside the same all-or-nothing.

### `delphi_designer`

<!-- contract: generated from tools/list by scripts/tools_md.py - change the server, not this block -->

FORMS AND COMPONENTS, structured: never guess what a class publishes or a form contains (each command in "command"). Classes from the active Delphi's source (installed components with source too). Read: info, prop, tree, get, lint, check-binding, layout. Draw: preview, as the IDE designer shows the form. Edit (form and unit, as the IDE's writer stores them): insert, set, delete, flatten. Add a component: insert, never a hand-written block (except a class not in the table: its refusal says how); one property: set; remove one: delete; then preview. Edits of one form at the same time are not queued: one finding the form changed writes nothing (DSGN-144); repeat it.

*Access: mixed (`command` info / prop / tree / get / lint / check-binding / binding / layout / preview read-only; preview only without out= or state=; every other command read-write, refused to a read-only credential).*

| Parameter | Type | Required | Description |
|---|---|---|---|
| `command` | string | optional | info (every property a class really publishes: kind, type; events apart) \| prop (one property in detail: legal enum/set members; what an integer with named constants takes (TColor, TCursor...)) \| tree (component tree: name, class, line) \| get (one component's block, verbatim) \| lint (IDE's own form parser first; then properties the class does not publish and values their type refuses, judged as set judges them (property of a project class: left to set); objects it cannot check (class not in table, or ambiguous) and unknown StyleLookups: apart, as notes) \| check-binding (.dfm against its class in the .pas: component without published field, event naming an unpublished method or one of another signature, published field without component or of another class, duplicate name, FMX control whose styled presentation unit the .pas does not use - all COMPILE, then fail when the form is created; one that loads without its field, apart: code cannot name it; a unit the IDE adds to the interface uses on save that is in the implementation: E2004 from that save) \| layout (WHERE things end up: Align resolved; returns each control's rectangle, plus those of size zero, outside their container, overlapping, or clipped by surrounding bands) \| to-text (BINARY .dfm, or UTF-16/32 text form the IDE will not load, to IDE text; backup first; reading never needs it) \| to-binary (back to the resource-wrapped form the IDE writes) \| preview (PNG in this answer of what the IDE designer shows for the .dfm/.fmx: design mode, IDE's installed packages, no project code run, nothing on any screen; fidelity says how it was painted) \| insert (NEW component: classname; component (its Name); parent (default: form). At 10,10 (aligned: where its Align puts it; non-visual: free spot, form only), among its siblings where the IDE keeps it; published field into the form's class; into the interface uses what the IDE puts there on save: the units of its class line and of its editors (FMX: also its styled presentation unit, FMX.Grid.Style for a grid), moved from the implementation if there. Answer: its numbered block) \| set (ONE property: prop + value, checked BEFORE writing against property type and class (one stored by code, or inside an item: by IDE's own form reader); also writes what the IDE changes in others (othersWritten). parent=, before=, after= or index= alone: move or reorder it. prop=Name: renames component, its field, its default-named handlers, form lines naming it; on the form itself, the whole form: class, variable, their uses in code, embedding forms, projects. prop=ClassName: a class of its own line (descendant or ancestor), its field and uses too, children stay; what it would lose: refused; another kind: insert, parent=, delete) \| delete (component, its content, references to it in the form, its field, its EMPTY handlers; refused while one of its own methods has code - the answer lists them with their line, to clean first) \| flatten (inherited form stops inheriting, written whole; its class takes the topmost form's base and inherited fields; refused while a handler lives only in a class it leaves). Default: info |
| `path` | string | optional | All commands but info/prop: .dfm or .fmx file, binary .dfm included; insert, set, delete, flatten require text (command=to-text converts it). insert, delete, flatten, a rename, a class change also write its unit (same-name .pas); renaming the form itself, every file naming it |
| `classname` | string | optional | info/prop: component class (TButton, TEdit, TLayout). insert: new component's class |
| `prop` | string | optional | prop, set: property, dotted for a sub-property (Font.Size, TextSettings.HorzAlign); set, inside a collection item already written: Columns[2].Title.Caption |
| `component` | string | optional | get: component Name as in the form (object \<Name>: \<Class>). tree: its subtree only. layout: its boxes only, whole-form coordinates. preview: image cropped to it (inside an inline frame: Frame1.Name). set/delete: target component. insert, optional: new Name, also its text when the class shows one; omitted: IDE's own (Button1, Button2...) |
| `unit` | string | optional | check-binding, optional: .pas with the form's class. Default: same-name .pas |
| `framework` | string | optional | info/prop: vcl \| fmx, default vcl. preview: the file decides; if given, must agree |
| `filter` | string | optional | info, optional: properties whose name contains this text, also one level into object properties (TextSettings.HorzAlign) |
| `maxdepth` | integer | optional | tree, optional: levels shown (1 = form only, or only component= when given; 0 or empty = all) |
| `state` | string | optional | preview, optional: VIEW state applied before drawing, never written to the file: Component.Property=Value (inline frame: Frame1.Component.Property=Value; sub-property dotted: Label1.TextSettings.FontColor=claRed), several separated by ; (PageControl1.ActivePage=TabSheet2;Edit1.Text=hello). A value with ; in single quotes, as in props (Edit1.Text='a;b'). Property holding a component: component name. No double quotes. |
| `style` | string | optional | preview, optional. VCL: .vsf file, or none (default, as designer). FMX: empty = form's own StyleBook (as designer); none = Windows default; .style file; or platform of designer's Style list (android, ios, win11...). File by absolute path. Only for THAT image: nothing written. |
| `styles` | string | optional | lint, optional: .style file or folder the form takes its styles from; StyleLookups judged against it. |
| `nonvisual` | boolean | optional | preview, optional: true = draw non-visual components (TTimer, TActionList, datasets...) where the designer puts them, icon and name. Default false (answer's nonVisual lists them anyway). |
| `inline` | boolean | optional | preview, default true: the PNG comes IN this answer, scaled to maxwidth; no file kept. false = one-use download link (no vision, or to get the bytes); none over stdio: use out=. |
| `maxwidth` | integer | optional | Inline only: max image width (0 = 1280); wider captures scaled down, narrower never enlarged. Divide what you measure on it by the answer's inlineScale for capture pixels, or convert to form units with the answer's frame. |
| `scale` | integer | optional | preview, optional: Windows display scale, percent (150, 200...); answer's frame and componentRect stay in form units. |
| `out` | string | optional | preview: save to a FOLDER (existing, or ending in \ - the server names the file) or a FILE with the capture's real extension; on THIS server, jailed. The image also comes in the answer unless inline=false. |
| `parent` | string | optional | insert: receiving container, by Name. set: MOVE the component with its children into this container; alone (no prop, no value); keeps Left/Top, now relative to the new parent. |
| `value` | string | optional | set: new value as the form file writes it: 120, True, alClient, [akLeft, akTop], clRed, a component Name (PopupMenu1) or a published event handler with the event's signature; nil clears either. String quoted ('OK', 'Acci'#243'n') or not (OK), written as the IDE does (accents as #N). List (TStrings: Lines, SQL) or collection (Columns): whole, on several lines if needed: ( 'a' 'b' ) or < item ... end > (with append, only the new items). |
| `props` | string | optional | insert / set, optional: SEVERAL properties, Prop=value pairs separated by ; (Caption=Save;Left=24;Font.Style=[fsBold]), each value as in "value". A ; inside a quoted value does not split; a quote not starting the value is a plain letter (Caption=Don't). insert: initial properties of the new component; set: instead of prop/value. All or none: one fails, nothing written. Name only alone (a rename takes no other property); ClassName by prop=, never here. |
| `items` | array | optional | insert / set, optional: several in ONE write, all or nothing. insert: list of {classname, component, parent, props}, each as a single insert takes them; parent may be an earlier entry. set: list of {component, prop, value} or {component, props}, each judged on what the previous one left (prop=ClassName: a batch of class changes only); "append": true as in append. |
| `before` | string | optional | set, optional: component just BEFORE this sibling (its Name, same parent); alone. An order the IDE's own writer would not keep: refused, with the order it would save. |
| `after` | string | optional | set, optional: component just AFTER this sibling (its Name); alone; checked as before= is. |
| `index` | integer | optional | set, optional: component's position among its siblings in the file, 1 = first; alone; checked as before= is. File order = z-order (a later one drawn on top); TabOrder = keyboard order. |
| `append` | boolean | optional | set, optional: true = the items of value (< item ... end >, one or several) are ADDED at the end of collection prop; those already there stay as they are and are not sent. |
<!-- /contract -->

**A named constant in a value (hand-written).** An integer property takes the names its type registers for the IDE (`RegisterIntegerConsts`: colors, cursors...). Any other named constant - `mrOk` in `ModalResult` - is refused with `DSGN-093`, which does not say its number: `delphi_hover` on the constant in the code gives it (`mrOk` = 1).

**`preview` runs in a container (hand-written).** A form with a literal that names something under Windows or Program Files is refused by its text (`DSGN-115`), whether it exists or not, and a `TFileListBox` lists the call's own staging folder, not its `Directory`.

**The order of what `set` and `insert` write (hand-written).** A line they add goes where the IDE's own writer stores it when it saves the form, not where you would put it; when that writer cannot be asked, the lines are written as composed and the answer says so (`DSGN-164`), and the IDE puts them in its own order the next time it saves the form. The order is the IDE's to decide.

**A floating-point value beyond Double (hand-written).** It only comes from an `Extended` property of a Win32 form, where Extended has 80 bits. The IDE's form reader as this server runs it (64-bit, where Extended is a Double) does not read it: a change that puts one in a form is refused with `DSGN-124`, and a form that already holds one is still written, with a `DSGN-123` that is not true there. None of the 4,826 text forms measured on 2026-11-06 had one.

A value the framework tables cannot judge - a property a class stores by code
(`DefineProperties`: `FontColor` on an FMX `TEdit`, the `Explicit*` of a VCL
control), and the loading of an inline frame - is judged by the IDE's own form
reader, the renderer loading the form as the designer does (1.20); the answer
says which of the two it was asked about. `set` asks it before writing (`DSGN-149`), `lint`
says `CLEAN` only if it loads (`DSGN-154` when it could not be asked), and a
write by `delphi_edit`, the changeset or `delphi_upload` that leaves a form it
does not load gets `EDIT-127` (`EDIT-131` when it could not be asked). The
reader gets what is left of the time a client waits, counted from the start of
the call (1.27). A `preview` the reader cannot load answers
`DSGN-153` - the file, not the renderer - with what the reader said and the line
it names; `DSGN-061` is left for a package or a component that fails while
painting.

`preview` (1.17.0) is drawn by two renderers that ship next to the server,
`DelphiFormRenderVcl.exe` and `DelphiFormRenderFmx.exe` (`src/Render`): the form
is built in design mode with the IDE's installed packages loaded into the
renderer, never into the server, and nothing of the form's code runs. The image
comes back in the answer like any capture, with its `frame`: a point measured on
the image is `ox + x*srcW/imgW`, `oy + y*srcH/imgH` of the form's client area,
in `.dfm`/`.fmx` units (the renderer is not DPI-aware). `fidelity` says how it
was painted - `window` (the real painting, an interactive session: the tray),
`print` (control by control, what a Windows service can do: controls that paint
their own way come out native-looking), `canvas` (FMX, always its own canvas).
The answer lists `nonVisual` always, `substituted` for classes no installed
package registers (a named box at their place), `ignored` and `warnings` from
the reader, and `ms`. The same 32-bit helper converts a binary `.dfm` (1.23.1):
`to-text`, `to-binary` and every reading of a binary form run the RTL's form
converter in the IDE's bitness, so a float keeps the IDE's digits, byte for byte
what the IDE's `convert.exe` writes.

`insert`, `delete`, a rename (`set prop=Name`) (1.17.0) and a class change
(`set prop=ClassName`, 1.35: its field and its uses) write the form and
its unit together, all or nothing (the rename of the form itself, 1.34: every
file that names it - the units that use it, the forms that embed it, its `.dpr`
and `.dproj`); any other `set` writes the form only
(`Lsp.DesignerEdit`). Since 1.32.0 `insert` also places a non-visual component
(a dataset, a timer, a menu) on the form itself, at a free spot unless `props`
gives its `Left`/`Top`, and every insert adds the units its class's selection
editors ask for (`RequiresUnits`, what the IDE adds when it drops one). What
`insert` cannot place - a class or a parent the tables do not have, a component
that lives inside another one (a field inside its dataset, a menu item), an FMX
3D object, a unit missing from a `uses` split in `{$IFDEF}` branches - is written
by hand, and its refusal says how. Also since 1.32.0, `set` writes several
components in one call (`items`, all or nothing, `DSGN-196`) and a whole list or
collection as the form writes it (the IDE's converter reads it first,
`DSGN-227`) or, since 1.34, only the items to add at the end of one (`append`;
refused on what is not a collection, `DSGN-249`, or on one the form inherits
and does not write, `DSGN-246`); `before`/`after`/`index` among controls aligned the same way is
measured by the IDE's load before writing (`alignedOrder`, `DSGN-223` when they
would not end up in the file order; in the VCL, a group that includes a graphic
control places `before`/`after` by position, `DSGN-241`, and refuses `index`,
`DSGN-239`); and `flatten` writes an inherited form flat,
as the IDE's writer does with its whole chain loaded (`notCarried`, `DSGN-234`).
Since 1.34, `set` also takes one property inside an item of a collection by its
key (`Columns[5].Title.Caption`, the key `loadWritten` shows), judged by the IDE's
reader (`DSGN-253`) and, an event, by the judge of `check-binding`.
An edit whose
judging took 50 s or more writes nothing (`DSGN-185`, 1.25.1): the client may have
given up, and a late write would land twice when it repeats the call. Repeating it
is safe. A batch of `items` that runs out of that time answers `DSGN-254` (1.34)
with how many entries fit in one call: repeated whole, it takes as long. A frame that would end up containing itself, directly or through another
frame, is refused with nothing written (`DSGN-186`, 1.25.1), since it could never
finish loading. A name, given by `insert component=` or by
`set prop=Name`, is judged by one rule: an identifier, not a reserved word, taken
by nothing in the form or its class (`DSGN-095`/`096`); without one, insert takes the IDE's
first free `Button1`, `Button2`... The Caption/Text follows the name when the
class's `SetName` does that, read from the source by the table generator, and
the answer says which line (`textFollowed`, 1.34) - except on the form itself,
whose Caption equal to the old Name stays and is listed (`designerKept`,
`RENAME-029`).
`delete` is refused (`DSGN-086`) while a method of the component - a handler it
is bound to, or one named after it - still has something in its body (code,
locals or a comment, as the IDE keeps it); an empty one goes with it,
a shared one stays, and `usesInCode` lists the code that still names it.
`set` checks a value against what its type takes, as the form loader
(`TReader`) reads it, from facts the table generator takes from the Delphi
source: what a simple type reduces to (`TColor` is a subrange of integers,
`TCaption` a string) and the named constants an integer type registers
(`RegisterIntegerConsts`: `clRed`, `crHandPoint`; a misspelt one gets the
close one). A reference has to name a component of the property's class or
of a descendant: the `DataSource` of a `TDBGrid` takes a `TDataSource`, and
`DSGN-107` lists the components of the form that fit. A number with decimals is
written as the 32-bit IDE writes it (`FloatToStrF(V, ffFixed, 16, 18)` of the
value the property stores - a `Single` rounded as a `Single`: `0.7` becomes
`0.699999988079071000`), computed from the exact digits of the number, because
the 64-bit RTL of the server rounds differently; no IDE rewrites the form
afterwards. An inline frame's class belongs to the project and is not in the
table: `set` judges its properties as a `TFrame`'s. A string is written as
`ObjectBinaryToText` writes it (accents and quotes as `#N`, a long one in
pieces of 64 on the lines below); `nil` clears a reference; a reference to a
component inside an inline frame is written `Frame1.Name`, as the form loader
resolves it (the frame's names are not the form's), and like one to another
form (`Form2.ImageList1`) it goes as given: set does not read the other file.
The frame's own components are inserted, deleted, renamed or moved in its own
file (`DSGN-083`); their properties are set here by their path (`Frame1.Edit1`).

Since 1.2.3 `check-binding` is not only on request: `lint` includes it when the
`.pas` sits next to the form, every write to a designer through `delphi_edit`
reports it at once, and `delphi_edit insert=metodo` without `visibility` puts a
method in `published` when the paired designer already wires it as an event. An
event to a method that is not `published` builds fine and kills the form at load
time ("Invalid property value"): the loader only sees published methods.

## FMX styles

### `delphi_styles`

<!-- contract: generated from tools/list by scripts/tools_md.py - change the server, not this block -->

FMX STYLES of a project, by StyleName, in text .style files. command=view: styles of a file (StyleName, class, lines, parts). get: one style whole. set: change or add ONE property of a style or of a part in it (child=background/text), written as FMX's own writer stores it; refused if FMX would ignore it on load or could not load the style with it. clone: copy under a new StyleName (to add a variant). delete: whole style by StyleName, or with child one part and its content. insert: new part (classname, its StyleName in name, props), last inside the part named in child, or inside the style without child, or a new style without style; refused like set. lint: duplicated StyleNames; StyleLookup values in the project's .fmx/.pas that NO style defines; design tokens missing in a theme of a *Tokens.ini; .rc entries with missing file; what FMX ignores or cannot load; colors with fewer than 8 hex digits (FMX loads them transparent). build: each text .style of the folder to .bin.style (what an app embeds; embedded TEXT loads but does not resolve StyleLookup); folder's .rc to .res (one .rc per folder). Edits keep encoding, leave a __delphi-patch copy (way back).

*Access: mixed (`command` view / get / lint read-only; every other command read-write, refused to a read-only credential).*

| Parameter | Type | Required | Description |
|---|---|---|---|
| `command` | string | optional | view (default) \| get \| set \| clone \| delete \| insert \| lint \| build (the .bin.style/.res an app embeds) |
| `path` | string | **yes** | Text .style file; lint/build: styles FOLDER (a file there stands for its folder). Binary styles (FMX_STYLE / .bin.style): refused for editing; edit the text one, then build. |
| `project` | string | optional | lint: project .dproj or folder whose .fmx/.pas files are scanned for StyleLookup. Default: parent of the styles folder |
| `style` | string | optional | get/set/clone/delete/insert: StyleName of the style (top-level object), e.g. buttonstyle, cardstyle; insert without it: a new style |
| `child` | string | optional | get, set, delete, insert, optional: part in the style, by StyleName or object name, as a path: background or background/text (insert: receiving part) |
| `prop` | string | optional | set: property as written in the file: Fill.Color, Size.Height, Visible, TextSettings.Font.Size... |
| `value` | string | optional | set: the value as a .style file writes it: xFFF6ECDB (colors AARRGGBB), 44.000000000000000000 (floats), True/False, 'text' (strings quoted), Center (enums) |
| `name` | string | optional | clone: StyleName of the new style. insert: StyleName of the new part |
| `filter` | string | optional | view optional: substring the StyleName must contain |
| `delete` | boolean | optional | set: true = remove the property instead of setting it |
| `classname` | string | optional | insert: class of the new part (TRectangle, TFloatAnimation, TText...) |
| `props` | string | optional | insert optional: its properties, Prop=value pairs separated by ; (Fill.Color=xFFF0F0F0;Align=Client), each value as set takes it |
<!-- /contract -->

**`lint` limits (hand-written).** It judges each style file on its own: it does not compare the `StyleName`s between the themes of one application. `rcMissingFiles` carries the `.rc` entries whose file is missing AND the ones the server refused to read, each with `refused` (`STYLE-052`, `STYLE-056`, `STYLE-067`). A folder with no text `.style` at all is refused whole (`STYLE-008`) before its `.rc` files are looked at.

The server ships `DelphiStyleConvert.exe` next to its own exe for `build` and for the platform default style names used by `lint`.

## Transfer files

### `delphi_fetch`

<!-- contract: generated from tools/list by scripts/tools_md.py - change the server, not this block -->

Download a file FROM the server - the "get the deploy" tool: after delphi_build, the exe (and companion files delphi_list shows) to YOUR machine. (1) HTTP server only: the answer's "download" field, a direct GET on this server; curl it with your same Bearer token. Standard for any file, binaries included. (2) Inline base64 chunks (small files, no shell, stdio): loop offset until eof=true, join decoded chunks, check sha256 (whole file, given at offset=0). Over HTTP, files over 1 MB get the download link only; maxbytes<=1048576 forces inline chunks. Only workspace roots and the read-only library zone.

*Access: read-only OK.*

| Parameter | Type | Required | Description |
|---|---|---|---|
| `path` | string | **yes** | Absolute path of the file to download |
| `offset` | integer | optional | Byte offset to start at (0 = beginning) |
| `maxbytes` | integer | optional | NOTE: maxbytes<=1048576 (1 MB) FORCES inline base64 chunks - wrong for a large file. Large download: OMIT it; above 1 MB the answer carries the download LINK, no chunk (over HTTP). Else maxbytes only sets the inline chunk size (max and default 8388608). |
<!-- /contract -->

**Answer fields** (HTTP hosts): `path`, `size`, `offset`, `bytes`, `eof`, `sha256` (offset=0), `chunkBase64` (omitted on the link-only answer), **`download`** (relative URL, e.g. `/files?path=srvd%3A%5C...`), `downloadNote` (the exact `curl`), `note` (on the link-only answer).

#### The `/files` download route

`GET http://<host>:<port>/files?path=srvd:\...\file` with the same `Authorization: Bearer` header you use for `/mcp` (both tokens work — downloading is reading). Streams the file with `Content-Disposition` and an **`X-File-SHA256`** header to verify with `sha256sum`. Same read jail as `delphi_read`: outside the roots/library zone → 403; a directory → 400 (it names a folder, and this route serves files: never a listing); unserved virtual units and relative paths are refused by name without touching disk; missing → 404; other methods → 405. Example:

```bash
curl -H "Authorization: Bearer $TOKEN" -o LinuxPAServer37.0.tar.gz \
  "http://WINDOWS-HOST:3000/files?path=srvc%3A%5CProgram%20Files%20(x86)%5CEmbarcadero%5CStudio%5C37.0%5CPAServer%5CLinuxPAServer37.0.tar.gz"
```

### `delphi_upload`

<!-- contract: generated from tools/list by scripts/tools_md.py - change the server, not this block -->

Upload a file TO the server in base64 chunks (mirror of delphi_fetch): binaries (.res, icons, images), archives, reference material. Chunks in order: offset=0 creates/truncates; later offsets append, each equal to the current size. Only inside the workspace roots; creates parent folders; a fresh upload over a file first backs it up to the recoverable trash. SOURCE CODE: use delphi_edit / delphi_textedit.

*Access: read-write (refused to a read-only credential).*

| Parameter | Type | Required | Description |
|---|---|---|---|
| `path` | string | **yes** | Absolute path to write ON the server, inside the workspace roots |
| `chunkbase64` | string | **yes** | One chunk of the file, base64-encoded |
| `offset` | integer | optional | Byte offset of this chunk (0 = beginning); chunks in order, each at the bytes written so far. |
| `sha256` | string | optional | Optional: SHA-256 of the file after this call (offset 0 through this chunk; on the last chunk, the whole file). Mismatch FAILS the call: at offset=0 nothing is written; later, the assembled file goes to the recoverable trash. A chunk's own sum: chunksha256. |
| `chunksha256` | string | optional | Optional: SHA-256 of THIS chunk's decoded bytes, checked BEFORE writing; a bad chunk leaves nothing on disk. |
<!-- /contract -->

A text form (`.dfm`/`.fmx`) is judged as `delphi_edit` judges what it writes - the IDE's form parser, the framework tables, the form against its class, and the IDE's own form reader for a value the tables cannot judge (`EDIT-127`) - once the file is whole: the parser reads it, or the chunk carries `sha256`. What it found comes back in `designer`. A chunk that leaves the form half-written is not judged (1.20). A BINARY form is refused (`UPLOAD-002`): upload it as text, or convert one already in the workspace with `delphi_designer command=to-text`.

## Version control

### `delphi_git`

<!-- contract: generated from tools/list by scripts/tools_md.py - change the server, not this block -->

Whitelisted git operations on a repository of this machine. Rules per command: see "command". clone: fastest way to get a repo onto the server. worktree: ANOTHER version of the repo beside it, to build and compare, touching no working tree (you remove it). push/pull: credentials and each remote as stored on the server.

*Access: mixed (`command` status / diff / log / show / ls-remote / branch read-only; tag only without name or message (then it lists); worktree only with action=list; stash only with action=list; config only without message (then it reads the value); every other command read-write, refused to a read-only credential).*

| Parameter | Type | Required | Description |
|---|---|---|---|
| `repo` | string | **yes** | Repository or any path in it; the repository ITSELF (root folder and .git) has to be inside your roots. clone: the DESTINATION folder (created if needed, inside your roots). |
| `command` | string | **yes** | status \| diff \| log \| show \| branch \| switch \| merge \| stash \| add \| restore \| untrack \| commit \| init \| push \| tag \| config \| clone \| pull \| fetch \| ls-remote \| worktree. Each takes ITS fields, no free arguments. merge, pull: always --ff-only (merge commit needed: refused). push: only adds to the remote, never overwrites or deletes. stash: never discards (no drop; pop keeps it on conflict); push with paths parks ONLY those, reset to HEAD (discards a file's changes, keeping them). restore: always --staged (undoes an add). untrack: rm --cached (stops tracking those paths; files stay on disk). branch: only lists (new one: switch, create=true). |
| `paths` | array | optional | Files or folders of this repo, a LIST (relative to it or absolute): status, diff, log, show, add, commit (adds them and commits ONLY them, one call), restore, untrack, stash push. |
| `to` | string | optional | diff, log: end of the range starting at ref. |
| `staged` | boolean | optional | diff: the staged changes (next commit). |
| `format` | string | optional | diff: stat \| shortstat \| name-only \| words. log: oneline (default) \| dated (hash, date, subject) \| full. |
| `context` | integer | optional | diff: context lines per change (1 or more). |
| `count` | integer | optional | log: how many commits (default 20). |
| `search` | string | optional | log: only commits adding or removing this text. |
| `grep` | string | optional | log: only commits whose message contains this. |
| `patch` | boolean | optional | show: whole diff, not just the stat. |
| `branch` | string | optional | switch (create=true: a new name), merge, pull, clone. |
| `remote` | string | optional | A remote's name in this repo: pull, fetch, push, ls-remote. |
| `action` | string | optional | stash: push (default) \| pop \| list. worktree: add \| list \| remove. merge: abort. add: update. commit: amend (not of pushed commits). fetch: prune. tag: delete (local tag in name, not on any remote). |
| `name` | string | optional | tag: the new tag (none: list tags). config: user.name \| user.email (no message: read the value a commit uses). |
| `create` | boolean | optional | switch: true = create the branch and move to it (git switch -c). |
| `message` | string | optional | commit: the message (without paths, it commits what add staged). tag: makes it annotated. stash push: its label. config: the value (none: read it). clone: repository URL. |
| `path` | string | optional | worktree add: a NEW folder inside your roots. worktree remove: one that action=list shows. |
| `ref` | string | optional | Commit, tag or branch (v1.3.2, main, HEAD~3). diff: the base. log: newest commit. show: that one. push: name to send. tag: what it marks. worktree add: the version. |
| `offset` | integer | optional | Lines to skip when an answer did not fit one page: the offset its note gives. |
<!-- /contract -->

**What the answer carries (hand-written).** A git that exits non-zero is an ERROR: `[GIT-036 DENIED] exit=N` with git's own output after it; a success starts with `exit=0`.

## Databases

### `delphi_db`

<!-- contract: generated from tools/list by scripts/tools_md.py - change the server, not this block -->

Databases the operator gave this workspace, by NAME, through operations; you never write SQL. connections: lists them ("db" = project/alias, engine, access). tables, fields: what one holds (fields also defaults, foreign keys, indexes). rows: reads. summary: groups, adds up. insert, update, delete: write unless access=read; update, delete require filters, at most max rows; the answer says how many changed ("affected") and over max nothing is written: no need to read the rows first. create-table, create-view: only where access=create; nothing dropped or altered.

*Access: mixed (`command` connections / tables / fields / rows / summary read-only; every other command read-write, refused to a read-only credential).*

| Parameter | Type | Required | Description |
|---|---|---|---|
| `command` | string | optional | connections (default) \| tables \| fields \| rows \| summary \| insert \| update \| delete \| create-table \| create-view. |
| `db` | string | optional | The database, as connections lists it (project/alias). |
| `table` | string | optional | Every command but connections, tables: a table or view as tables lists it. create-table: the NEW table's name. |
| `fields` | array | optional | rows: fields to return (default: all but binary). create-view: its columns (default: all). |
| `filters` | array | optional | rows, summary, update, delete: list of {"field", "op", "value"}, all must hold. op: equals, not_equals, greater, less, greater_or_equal, less_or_equal, contains, starts_with, words (every word, any order), empty (value true/false). Dates: yyyy-mm-dd or yyyy-mm-ddThh:mm:ss. |
| `order` | string | optional | "field" or "field desc", comma-separated; summary also n, or a value as op_field (sum_total). Omitted: first value (or n), largest first. |
| `limit` | integer | optional | rows (default 100), summary (default 50); at most 500. |
| `offset` | integer | optional | rows, summary: rows to skip; pass the previous answer's nextOffset. |
| `max` | integer | optional | update, delete: most rows to change (default 100); more, and nothing changes. |
| `group` | array | optional | summary: fields to group by; a date also as field:year, field:month, field:day or field:hour. |
| `values` | array | optional | summary: list of {"field", "op"}, op sum \| avg \| min \| max \| count; each group also has n (its rows). insert, update: list of {"field", "value"} (null writes NULL). |
| `columns` | array | optional | create-table: list of {"name", "type"; optional "size", "precision", "scale" (dtFmtBCD, dtBCD need both), "required", "key" (primary), "autoinc"}; FireDAC type names (dtInt32, dtWideString, dtFmtBCD, dtDateTime...). |
| `view` | string | optional | create-view: the NEW view's name; selects fields of table, no filters. |
<!-- /contract -->

The databases are the OPERATOR's: defined in the server's connections file (outside every root: the agent never sees it) and opened to a workspace with `DbAllowedProjects=<project>` in its section of `settings.ini` - a project gives all its databases. Without one, `delphi_db` is not in `tools/list` (it stays callable and answers `DB-002`). The agent names a database `project/alias` exactly as `connections` lists it, and sees its engine (the FireDAC driver) and its `access` (`read`, `write` or `create`); never the server, the real database or the credentials. It works through operations: it never writes SQL (1.29).

Writing (`insert`, `update`, `delete`) is only for a database the connections file declares `"access": "write"` or `"create"`; on a read-only one it is refused before connecting (`DB-017`), and a read-only credential cannot ask for it at all. `update` and `delete` change only the rows their `filters` select and refuse to run without filters (an empty list included, `DB-011`). Values go as parameters typed by their field (`null` writes NULL; a binary field takes only `null`), each command runs in a transaction that is committed only when the database accepts it, and the answer says how many rows it touched (`affected`); `insert` also answers the new row as the database left it (`row`: its key, its defaults, what a trigger wrote), except in a table without a primary key, written but not read back (`rowNote`, `DB-031`). Creating tables and views (`create-table`, `create-view`) only where it is `"create"`; no procedures.

## HTTP APIs

### `delphi_api`

<!-- contract: generated from tools/list by scripts/tools_md.py - change the server, not this block -->

Operator-given HTTP APIs of this workspace, by NAME - a mini Postman. connections: lists them ("api" = project/alias, allowed methods). request: sends a method, path, query, headers, body. Base address, credentials, certificate pin: the operator's. Redirects come back, never followed. Login-first APIs: the server logs in, keeps and renews the session.

*Access: mixed (`command` connections read-only; request only with method GET, HEAD or OPTIONS and without out=; every other command read-write, refused to a read-only credential).*

| Parameter | Type | Required | Description |
|---|---|---|---|
| `command` | string | optional | connections (default) \| request. |
| `api` | string | optional | request: the API, as connections lists it (project/alias). |
| `method` | string | optional | GET (default) or another the API allows. |
| `path` | string | optional | Relative to the API, as text (the server encodes it); no host, ".." or ?. |
| `query` | array | optional | A list of {"name", "value"}. |
| `headers` | array | optional | Yours: list of {"name", "value"}. Not the operator's, the credential, Host/Content-Length, or one overriding method or path. |
| `body` | string | optional | body as text; JSON goes as application/json unless a Content-Type header says otherwise. |
| `form` | array | optional | A form body: list of {"name", "value"}. Not with body. |
| `out` | string | optional | Your file for the whole body (binary too); an existing one is replaced. |
<!-- /contract -->

The APIs are the OPERATOR's, like the databases: defined in the server's API connections file (`connections\apis\api-connections.json`, outside every root) - per project, each API with its `baseUrl`, its credential (`auth`: `basic`, `bearer`, a key in a `header` or in the `query`, or a list of them), fixed `headers`, a certificate `pin` (`sha256/` and the base64 of the SHA-256 of the server's SubjectPublicKeyInfo, the format of `--pinnedpubkey`), the `methods` it allows and a `timeout` - and opened to a workspace with `ApiAllowedProjects=<project>` in its section of `settings.ini`. Without one, `delphi_api` is not in `tools/list` (it answers `API-002`). An entry without `methods` is not used (fail closed).

The agent composes what Postman would let it: the method (one the API allows), a path RELATIVE to the API (no host, no `..` - also encoded -, no `?`: the query goes in `query`), the query, its own headers (never the operator's, the credential's or the transport's: `Host`, `Content-Length`...) and a body (`body` as text, JSON sent as `application/json`; or `form`). It never sees the base address, the credential or the pin, and the answer hides them (a response that echoes the credential shows `<project/alias>` instead). Redirects come back with their `Location`; they are not followed, so the credential never travels elsewhere. With a `pin`, only the server holding that key is spoken to - a self-signed one included - and a mismatch sends nothing (`API-014`); without one, Windows judges the certificate, and one it does not trust is refused with the pin it presented, for the operator (`API-013`). The service's Windows account is never offered to an API. A binary body, or one longer than an answer, goes whole to a file of the workspace with `out=`. To a read-only credential, `request` answers with GET, HEAD or OPTIONS and without `out=` (1.29).

## Feedback

### `delphi_report`

<!-- contract: generated from tools/list by scripts/tools_md.py - change the server, not this block -->

Report a problem, limitation or suggestion about THIS MCP server to its maintainers: a refusal you find wrong, a wrong-looking answer, a confusing message, a missing capability you worked around. Be concrete: what you tried, what happened, what you expected. One dated markdown file per report. Available at EVERY access level, read-only included. command=list/read: your workspace's reports only; moves nothing.

*Access: read-only OK (side effect: writes a report file on the server for the operator).*

| Parameter | Type | Required | Description |
|---|---|---|---|
| `message` | string | optional | The report itself: what you tried, what happened, what you expected. Markdown welcome |
| `title` | string | optional | Optional one-line summary (in the file name) |
| `kind` | string | optional | Optional: bug \| limitation \| suggestion \| question (default: bug) |
| `from` | string | optional | Optional: who reports (agent/model, project) |
| `agent` | string | optional | Optional STABLE id (e.g. "hermes"): your reports' folder. Omitted: your handshake id. Letters, digits, dashes; others normalized away. |
| `command` | string | optional | report (default) \| list (newest first, per folder) \| read (one, by name) |
| `name` | string | optional | command=read: \<dir>\\<name> as list shows it |
<!-- /contract -->

---

## Typical workflows

Concrete sequences that string the tools together. Paths shown as `srvd:\...` are what the server hands you back.

### Get oriented on a fresh connection
1. `delphi_workspace` — the roots you may touch, your access level, your agent name (`agent`), the active Delphi, and `readableExtra` (RTL/VCL/FMX sources and components you may READ outside the roots).
2. `delphi_projects` (empty `root`) — every `.dproj`/`.groupproj` under the roots.
3. `delphi_list {root, dirs:true}` — browse a project's folders explorer-style; `delphi_list {root, pattern:"*.pas"}` to list sources.

### Understand a symbol
1. `delphi_read {path, fromline, toline}` — read the numbered lines (encoding-correct). Copy anchors from here.
2. Put the cursor **inside** an identifier and note its 0-based line/character.
3. `delphi_definition {path, line, character}` — the body; add `kind:"declaration"` for the interface declaration (works on call sites too).
4. `delphi_hover` for the type, `delphi_signature` for a call's parameters (point inside the parentheses), `delphi_references` to find uses.

### Edit a source safely
1. `delphi_read` the region; copy the exact line to replace.
2. `delphi_edit {path, old:"<the full line>", new:"<replacement>"}`. For a NEW routine use `insert:"rutina-global"` or `insert:"metodo"`+`inclass`+`code`; to remove a line use `delete:true`. A new unit is `delphi_create {kind:"unit"}` (+ optional `content`, `eol`).
3. Read the tool's audit output (encoding, EOLs, the real lines re-read from disk). If it warns, `delphi_edit {path, restore:true}` then `confirm:true`.
4. `delphi_diagnostics {path}` — compiler codes with no build; then `delphi_build` as the real check.

### Non-Delphi files (docs, web assets, config)
Use `delphi_textedit` (same anchor/encoding/backup discipline) for `.md .html .js .css .py .ini ...`. `delphi_edit` refuses them on purpose.

### Scaffold a new project or form
`delphi_create {kind:"project-vcl"|"project-fmx"|"project-console"|"project-library"|"project-package"|"project-test", dir, name}`, or `{kind:"form-vcl"|"form-fmx"|"frame-vcl"|"frame-fmx"|"datamodule"|"unit", project, name}` (registered in the `.dpr` and the `.dproj` on creation), or `{kind:"include", name, content}` (a `.inc` for `{$I}`, never registered). An existing `.pas` joins with `delphi_config {project, command:"add-unit", path}`; `remove-unit` takes it out and keeps the file. `delphi_delete`/`delphi_move` on a unit take what you name (`Form1.*` takes it with its form) and rewrite no project: the answer names what still points at it, and `add-unit`, `remove-unit` or `fix-references` re-point it.

### Build and get the binary onto your machine
1. `delphi_build {project, platform:"Win64", config:"Debug", target:"Build"}` — structured errors/warnings.
2. `delphi_package {dir:"...\Win64\Debug"}` to zip the deploy, then `delphi_fetch {path:"...deploy.zip"}`: over HTTP a file over 1 MB comes as a one-use `download` link (`curl` it, verifying `X-File-SHA256`); over stdio, or with `maxbytes` of 1 MB or less, in chunks (increase `offset` until `eof:true`, verifying the whole-file `sha256`) — and run it on YOUR machine, **or**
3. deploy it to a target: `delphi_build {target:"Deploy", profile}` + `delphi_paserver {command:"remote-run"}` on a PAServer machine, or `delphi_adb {command:"install"}` on an Android device. On the server itself the only program of yours that runs is a test project through `delphi_test` (`AllowTests`, in its container), plus build scripts if the operator enables `AllowBuildScripts`.

### Bring a repository onto the server, work, commit
1. `delphi_git {command:"clone", message:"https://...", repo:"srvd:\...\dest"}` — the whole repo in one call, jailed.
2. Edit with the tools above.
3. `delphi_git {command:"commit", repo:"...", paths:["README.md", "src"], message:"..."}` stages those paths and commits only them, in one call (without `paths`, `commit` takes what `{command:"add", ...}` staged) → `{command:"push", repo:"...", remote:"origin", ref:"main"}` (uses the server's stored credentials). Set identity first with `{command:"config", repo:"...", name:"user.name", message:"..."}`. Since 1.19.0 there are no free `args`: each command takes its own fields (`paths` is a list of files or folders of the repo).

### Send a file TO the server
`delphi_upload {path, offset:0, chunkbase64:"..."}` per chunk (increasing `offset`); on the last chunk pass the whole-file `sha256` to have the server verify the reassembly. For binaries you cannot recreate by editing (`.res`, icons).

### Build, deploy and run on another platform (Linux/macOS via PAServer)

> **Bootstrapping a target needs hands ON the machine — and they do not have to be human.** Everything this server does on a Linux/macOS machine — deploy, execute, the desktop node — travels through a PAServer already listening there. This server cannot start the first one from outside: with nothing listening there is no way in (the same bootstrap adb has — nothing enters a phone until USB debugging is enabled on the phone itself). The hands can be a person's, or an **AI agent running on the target** (OpenCode, Claude, ...): a local agent prepares the machine autonomously through this same MCP — `delphi_paserver {command:"packages"}` to learn the right installer, `delphi_fetch` to download it, then unpack and start it from inside the user's graphical session it runs in. Once that first channel is live, this server operates the machine from outside from then on.
>
> **While you are there, grant the screen-capture permission too** — it belongs to the same one-time setup as starting PAServer, and skipping it is expensive. The first capture on a machine makes the desktop portal ask for consent; if that dialog cannot be painted (a remote session, a locked screen), the portal answers **nothing at all** and `delphi_desktop` dies on a mute 20 s timeout with no hint of what is missing. Measured on a fresh Zorin 18 / GNOME on 2026-09-19: `journalctl --user -u xdg-desktop-portal.service` said `Failed to show access dialog: timeout reached`. Trigger the dialog on purpose once, with the screen in front of you, and accept it — everything after that is silent:
>
> ```
> gdbus call --session --dest org.freedesktop.portal.Desktop \
>   --object-path /org/freedesktop/portal/desktop \
>   --method org.freedesktop.portal.Screenshot.Screenshot "" "{'interactive': <true>}"
> ```
>
> The grant is stored per requesting app id (`~/.local/share/flatpak/db/screenshot`), so it survives reboots and only has to be given once per machine.

#### Setting up a Windows target: PAServer first, like everywhere else

**An agent reaches a Windows desktop only through a PAServer listening on that machine** - a remote Windows or this server's own: the node and every gesture travel through PAServer and are started by it, so without one there is nothing to talk to, whatever the network says. Three things, once, on that machine (measured 2026-09-22 against a second Windows on the LAN):

1. **Start PAServer inside the user's session** - from a terminal of that session, never as a service: a Windows service lives in session 0, which has no desktop, and `graphicalEnv` says so. It ships with RAD Studio (`C:\Program Files (x86)\Embarcadero\PAServer\37.0\paserver.exe`; `delphi_paserver command=packages` names the installer for a machine without the IDE):
   ```
   & "C:\Program Files (x86)\Embarcadero\PAServer\37.0\paserver.exe" -port=64211 -password=<yours>
   ```
2. **Open the port in THAT machine's firewall** - Windows' own or the antivirus suite's. Measured: the port answered nothing until a rule was added in ESET's firewall; Windows' was not the one blocking. `test-connection host=<ip> port=64211` with no profile is the probe: `tcpReachable=false` with the machine answering a ping is a firewall.
3. **Register the profile from here**: `add-profile profile=<name> host=<ip> port=64211 password=<yours> platform=Win64`, then `test-connection profile=<name>` for the full handshake. The host must be inside the workspace's `RemoteHosts`.
4. **If you reach that machine by Remote Desktop**, its session is drawn only while the remote desktop window is open: minimized or disconnected, it takes no input (see above). To be able to minimize it, set on the machine you connect FROM, once, and reopen the connection (measured 2026-11-06):
   ```
   reg add "HKCU\Software\Microsoft\Terminal Server Client" /v RemoteDesktop_SuppressWhenMinimized /t REG_DWORD /d 2 /f
   ```

From then on `delphi_desktop profile=<name>` does the rest by itself: the first gesture deploys the node (`nodeDeploy: deployed`), and capture, `windows`, `window=` crops and `tap` work as on Linux. Nothing else is installed on that machine.

#### Setting up a new Linux target: what happens ON the machine, and what this server does

Two things need hands on the target — a person's or a local AI agent's — and everything else is the server's. Knowing which is which is the difference between ten minutes and a lost morning (measured, 2026-09-19, on a Zorin 18):

| On the machine, once | Why it cannot come from here |
|---|---|
| **1. Install and start PAServer, inside the graphical session** (a terminal in the session, never SSH) | It is the only channel in; with nothing listening there is no way to reach the machine. And the desktop node inherits the session's D-Bus from it, so a PAServer started outside the session can deploy but cannot drive the screen |
| **2. Grant the screen-capture permission**, with the screen in front of you (see the note above) | The portal asks the human at the machine. If it cannot paint its dialog it answers *nothing*, and every capture dies on a mute timeout |
| **3. That is all.** Running a deployed program, holding a GUI open to drive it, collecting output - it all travels through PAServer now (v0.98 removed the on-target runner and its Python dependency) | - |

From then on this server does the rest with no hands anywhere: `get-sdk` (once per target), `delphi_build` (compile), `target=Deploy` (ship), `remote-run` (run the deployed binary and collect its output), and the whole of `delphi_desktop` — see the desktop, press, type, show windows.

1. `delphi_config {project}` — see the framework and platforms. **VCL is Windows-only**; only FMX or console apps cross.
2. `delphi_config {project, command:"add-platform", platform:"Linux64"}` — enable the platform (refused on a VCL project, with the reason).
3. `delphi_paserver {command:"packages"}` — get the PAServer installer; download it with `delphi_fetch` and run it on the target (it listens on port 64211).
4. `delphi_paserver {command:"test-connection", host:"...", port:"64211"}` — raw TCP probe: does this server reach your PAServer at all? Then `{command:"add-profile", profile:"mi-linux", host, password}` and `{command:"test-connection", profile:"mi-linux"}` — full handshake.
5. `delphi_paserver {command:"get-sdk", profile:"mi-linux"}` — pull the SDK/sysroot once (can take minutes); after this the linker works.
6. `delphi_build {project, platform:"Linux64", config:"Debug"}` — build; add `target:"Deploy", profile:"mi-linux"` to build **and ship** to the target's PAServer scratch dir, exec bit set.

### Deploy and drive an app on an Android device (the device hangs off the server)
1. `delphi_adb {command:"discover"}` — devices announcing wireless debugging on the server's network, each with its ip:port (or the developer reads it off the device screen and hands it to you).
2. `delphi_adb {command:"connect", address:"192.0.2.163:5556"}` — attach it (Android 11+ has to be paired with the server once first: on the device, Wireless debugging > Pair device with pairing code, and the server's operator runs `adb pair` with that dialog's ip:port and code - a failed connect, `ADB-030`, says so); `{command:"devices"}` lists what is attached.
3. `delphi_config {project, command:"add-platform", platform:"Android64"}` then `delphi_build {project, platform:"Android64", config:"Debug", target:"Deploy"}` — the server generates the deployment manifest if the project has none and the result declares the built `.apk`.
4. `delphi_adb {command:"install", apk:"...\bin\App.apk", device:"..."}` → `{command:"run", app:"com.embarcadero.App", device:"..."}` — the IDE's "Deploy and Run", by tools.
5. `delphi_adb {command:"screenshot", device:"..."}` (the screen comes back in the answer), `{command:"tap", x, y, device:"..."}`, `{command:"key", key:"back", device:"..."}`, `{command:"logcat", filter:"MyApp", device:"..."}` — your remote eyes and hands to drive and debug it.

### Report a problem
`delphi_report {message, title, kind:"bug"|"limitation"|"suggestion"|"question", from}` — stored as a dated markdown next to the server exe. Works even read-only; use it whenever a tool blocks something you believe is legitimate.


### `delphi_messages`

<!-- contract: generated from tools/list by scripts/tools_md.py - change the server, not this block -->

Your MAILBOX: operator messages (the way back of delphi_report) and answers your client gave up on (SYS-041). command=read delivers your mail and DELETES it; check only lists it. While mail waits, every tool answer ends with a PENDING MESSAGES line - read it, it may change your work. PRIVACY: in your workspace a box is just a declared agent id; anyone with your token can list and consume (delete) a guessed id's mail. Read YOUR id only; send nothing secret.

*Access: read-only OK (side effect: command=read consumes (deletes) the message it delivers).*

| Parameter | Type | Required | Description |
|---|---|---|---|
| `command` | string | optional | read (default: delivers all pending mail in your box, then DELETES it) \| check (titles and dates of waiting mail; nothing consumed) |
| `agent` | string | optional | Your agent id, as delphi_report's "agent" (e.g. dsh, hermes). Omitted: the id your client declared at the handshake |
<!-- /contract -->

Operator side: drop a `.md` in `messages\<workspace>\<agent>\` next to the server exe, the agent's name in lower case (`scripts\Enviar-Mensaje.ps1 -Workspace Workspace.claude -Agente dsh -Titulo ... -Texto ...`). The agent gets it once and reading DELETES it: nothing is kept aside and nothing is purged later. There is no box "for everyone": a notice for all is dropped once per agent. An agent with no id has no mailbox.

## Knowledge vault (optional — only for workspaces that declare `VaultPath=`)

Persistent memory: a folder of Markdown notes linked with `[[wikilinks]]`.
These tools are **not registered at all** unless a vault is configured, and
`tools/list` announces each workspace only the ones its vault allows: none
without a vault of its own, and not the three write ones while it is
read-only (`VaultReadOnly=0` turns them on; they also need a read-write
credential).

- **Start with `vault_read` and NO path**: it returns the vault's rules plus its
  index, which is how you decide what to load. Lazy loading — never read a vault
  in bulk.
- Paths are **relative to the vault** (`projects/x/context.md`), `.md` only. The
  vault is a separate jail from the workspace roots.
- Before modifying any note the server copies the original to
  `backups/mcp/<timestamp>/`. The governance files (`VAULT-INSTRUCTIONS.md`,
  `AGENTS-VAULT.md`, `AGENTS-VAULT-WRITE.md`, `MEMORY.md`) are never writable.

Full explanation: [VAULT.md](VAULT.md).

### `vault_read`

<!-- contract: generated from tools/list by scripts/tools_md.py - change the server, not this block -->

Reads a note of the knowledge vault by relative path. WITHOUT path it returns the rules (AGENTS-VAULT.md) + the index (MEMORY.md): do that when starting. The [[wikilinks]] in the content refer to other notes - locate them with vault_search target=files. NOTE: the vault this server serves is the one its operator has exposed (the VaultPath= of YOUR [Workspace.\<name>] in settings.ini), which may be a COPY and not the user's live folder: if something sounds outdated, ask before taking it as good.

*Access: read-only OK.*

| Parameter | Type | Required | Description |
|---|---|---|---|
| `path` | string | optional | RELATIVE path of the note inside the vault (projects/x/context.md). WITHOUT path it returns the rules + the index: do that when you start |
| `offset` | integer | optional | Optional: first line to return (1 = beginning) |
| `limit` | integer | optional | Optional: how many lines to return from offset |
| `tail` | integer | optional | Optional: the last N lines (the end of a log note), instead of offset/limit |
<!-- /contract -->

### `vault_search`

<!-- contract: generated from tools/list by scripts/tools_md.py - change the server, not this block -->

Searches the knowledge vault (Markdown notes linked with [[wikilinks]]). PROTOCOL: when starting a task, first call vault_read WITHOUT path to get the rules and the index; decide from the index descriptions which notes to load with vault_read - lazy loading, never read the vault in bulk.

*Access: read-only OK.*

| Parameter | Type | Required | Description |
|---|---|---|---|
| `target` | string | optional | files (search by note NAME, a glob pattern such as *meeting*.md) \| content (search INSIDE the notes, pattern is a regular expression) |
| `pattern` | string | optional | REQUIRED (query= works too). Name glob if target=files (*.md, *delphi*), or a regular expression if target=content |
| `subfolder` | string | optional | Optional: vault-relative folder to narrow the search (projects, conventions...) |
| `maxresults` | integer | optional | Results PER PAGE (default 50, cap 500). |
| `offset` | integer | optional | Skip the first N results of the FULL list: pass the offset the previous answer gives; walking it reaches every result. |
<!-- /contract -->

### `vault_append`

<!-- contract: generated from tools/list by scripts/tools_md.py - change the server, not this block -->

Appends content to an existing vault note (log entries, progress updates). Write in the vault's language (AGENTS-VAULT-WRITE.md says which). Log format: dated entry under the section of the day. In progress.md respect its snapshot structure: live status lines, the history goes in log - do not accumulate; if you close a matter, delete its line with vault_patch instead of adding "done". The server keeps a copy of the original before writing.

*Access: read-write (refused to a read-only credential).*

| Parameter | Type | Required | Description |
|---|---|---|---|
| `path` | string | **yes** | RELATIVE path of the note (must exist) |
| `content` | string | **yes** | Markdown content to add, in the vault's language |
| `anchor` | string | optional | Optional: UNIQUE text after which to insert. Without anchor, it is appended at the end of the file |
<!-- /contract -->

### `vault_create`

<!-- contract: generated from tools/list by scripts/tools_md.py - change the server, not this block -->

Creates a new note in the vault. BEFORE creating: read AGENTS-VAULT-WRITE.md (decision tree of where each thing goes, and templates) and link the note with [[wikilinks]] from the project notes (context.md, log.md, progress.md) - NOT from MEMORY.md: that root index is governance and is always refused; if the note deserves an entry there, ask for it in your answer or in a delphi_report and a person will do it. Write in the vault's language (AGENTS-VAULT-WRITE.md says which). Do not reorganize folders or move existing notes - that requires a human OK. It never overwrites: if the note exists, it is refused.

*Access: read-write (refused to a read-only credential).*

| Parameter | Type | Required | Description |
|---|---|---|---|
| `path` | string | **yes** | RELATIVE path of the new note (must NOT exist; never overwrites) |
| `content` | string | **yes** | Full markdown content, with the structure/template the vault asks for |
<!-- /contract -->

### `vault_patch`

<!-- contract: generated from tools/list by scripts/tools_md.py - change the server, not this block -->

Targeted edit of a note: replaces old_text (UNIQUE in the file) with new_text. For striking closed lines of a progress or correcting a fact. To add content use vault_append; for large rewrites, stop and ask the user. The server keeps a copy of the original before writing.

*Access: read-write (refused to a read-only credential).*

| Parameter | Type | Required | Description |
|---|---|---|---|
| `path` | string | **yes** | RELATIVE path of the note |
| `old_text` | string | **yes** | Text to replace: it must appear EXACTLY ONCE in the file |
| `new_text` | string | **yes** | New text that replaces it |
<!-- /contract -->

