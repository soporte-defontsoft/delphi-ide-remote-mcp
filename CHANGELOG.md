# Changelog

All notable changes to this project are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/) and the project adheres to
[Semantic Versioning](https://semver.org/): MAJOR.MINOR.PATCH, where MINOR
adds tools/capabilities and PATCH fixes. The server reports its version in
the MCP `initialize` response (`serverInfo.version`).

## [1.36.0] - 2026-12-21

A minor version, from an external audit of 1.35.0 by GPT Astra 6.3 and from the field. A write that spans several
files keeps other writers' work: an undo gives back only what the call itself wrote and still finds as it left it,
and names any file another process changed instead of overwriting it (`SYS-018`); a batch that meets foreign work
on a file it has not written yet stops before writing it (`SYS-047`); a preview approves the whole batch or nothing
(`CHSET-037`); and a chunked upload belongs to whoever started it (`UPLOAD-016`). Diagnostics no longer fail with a
single engine and answer two callers of the same text at once, git output keeps its significant spaces, an explicit
test error is never a pass, a resource directive found only inside a conditional is refused instead of half-applied
(`CFG-177`), and `delphi_styles insert` without `style` creates a new top-level style. The harness now records which
batteries and which binaries a regression ran. Validated before the release through Hermes on a second machine by
Qwen4 35B-A3B NVFP4 (a directed test of the new behaviour and a full test of every tool).

### Added

- `delphi_styles insert` without `style` creates a new style at the top level of the file, inside its
  `TStyleContainer`: its class in `classname`, its StyleName in `name` and its properties in `props`, written by
  FMX's own writer and judged as a part is (`STYLE-086`; `STYLE-087` when FMX's converter did not answer; what FMX
  could not load, `STYLE-088`). A name another style of the file has is refused (`STYLE-007`), and so is a file whose
  root is not a `TStyleContainer` (`STYLE-085`: two of the 70 text styles of the machine, Samples of C++). Then its
  parts go in with `insert style=<it>`. An agent could only clone a similar style and delete its parts (a report
  from the field).

### Fixed

From an external audit of v1.35.0 by GPT Astra 6.3, measured item by item on Windows; each fix comes with a
battery that is red against 1.35.0.

- **The undo of a multi-file operation no longer overwrites what another process wrote** (F09, measured in
  production). When a step of a changeset failed, the rollback put back to its snapshot every file that differed -
  also one whose step had not started, or the file of the failing step, which another process (the IDE saving) had
  written meanwhile - and lost that work without a copy while answering `CHSET-026` "ALL the files are back". The
  writers of a call now note what they leave in each path, and the undo gives back only what the call wrote and is
  still as it left it; anything else stays and is named (`SYS-018`). The same rule covers every all-or-nothing writer:
  the `edits=` batches, the designer's form and unit, project files, `add-platform`, project creation, and a rename
  around a changeset (an outer undo no longer undoes what an inner one kept on purpose).
- **An operation stops when another process changes one of its files while it runs, instead of mixing** (F10 and a
  finding of ours, R1: nothing is written over a version the operation did not see). A changeset commit or an
  `edits=` batch that finds a file changed by someone else (the IDE saving, another agent) stops BEFORE writing it,
  undoes its own writes and leaves that file as the other left it (`SYS-047`); it went on to `COMMIT COMPLETE` with
  both works mixed. And the atomic writer no longer replaces, on a retry, a file that whoever held it wrote
  meanwhile: its retries were meant for a reader of an instant, and they replaced that work with an edit computed
  against the older version.
- **A changeset preview approves the whole batch or nothing** (F01/F02). A second preview that failed half way left
  the first one's approval with half of the fingerprints, and `commit` checked only those: a `delete` removed a file
  changed after the only clean preview. The approval is now cleared on entry, the fingerprints of every file are
  taken before the anchors are read and again at the end (`CHSET-037` if one changed meanwhile), and `commit` requires
  the fingerprint of every path.
- **`[Server] MaxEngines=1` no longer breaks `delphi_diagnostics` of a unit in a project subfolder** (F03): such a unit
  asks two engines, and registering the second retired the first one the same call was about to wait on - always
  `LSP-033`. An engine is now reserved while an operation depends on it; `delphi_references` reserves the target's
  engine the same way (it used to lose its judge).
- **Two identical `delphi_diagnostics` at once both answer** (F04): DelphiLSP publishes once per change, and the second
  caller waited its whole timeout to answer "in-progress".
- **`delphi_git` keeps significant spaces** (F12): a successful answer was trimmed at both ends, so `status` with an
  offset turned ` M file` (changed in the work tree) into `M file` (staged), and a diff lost a trailing blank context
  line.
- **`delphi_upload` does not mix two uploads to the same name** (F06): a resumed upload is checked against who started
  it and what its last chunk left; a continuation over another agent's upload, or over a file changed since, is
  refused (`UPLOAD-016`), and the other upload's verified file stays.
- **A resource directive only inside a conditional is not taken as linked** (F22): `add-resource` and `add-unit` of a
  `.rc` refuse it (`CFG-177`; the release build came out without the resource), and removing a resource or a `.rc`
  removes its directive in every branch. `CFG-167` and `CFG-169` say what was done with the deploy entry (F23).
- **`delphi_test` no longer passes a run whose output carries an explicit error** (F16): with a runner that exits 0, an
  incomplete summary with `Tests Errored` > 0, or a full summary followed by a failure message whose next line looks
  like a count, answered `pass`.
- **`delphi_designer set ClassName`** with a class of another unit that has the same short name no longer answers
  "already a ..." (F24: `DSGN-268`, or `DSGN-276` when the form cannot tell which one it is).
- `vault_read` with an offset and a huge `limit` no longer loops (F13). `delphi_messages` names the messages it could not
  delete, which will come back (`MSGS-008`; it promised "they will not appear again" before deleting). `check-binding`
  no longer says "MATCH ... no extra field" next to a partial check (`DSGN-275`). A build that fails after the
  locked-output retries no longer says "the result is good". `delphi_fetch` over HTTP with an offset and no `maxbytes`
  returns a 1 MiB chunk, not up to 8 MB inline. `DSGN-063` names the runtime packages the renderers need (`rtl370`...)
  instead of the server's Delphi version.

### Changed

- The harness (F18, F19, A16): `run_all` lists the batteries of the previous full run that did not run, and
  `release_check` does not publish with them; a `-k` filter that matches nothing fails; the regression log records the
  sha256 of every binary it tested, and `--skip-regression` requires the packaged ones to be those bytes.
- The zip ships `skills/SKILL.md`, `scripts/firewall-allow.ps1`, `scripts/Enviar-Mensaje.ps1` and `examples/vault/`,
  which the guides point to (A07).
- The contract no longer promises more than the server does (A01, A03-A06, A08-A14, A17-A24 of the audit): a failed
  batch restores what IT wrote and names what another process changed; `screenChanged` absent means "not measured";
  the designer's helpers need RAD Studio 13 while the core works from Delphi 11; a read-only client changes nothing
  in the projects (its effects: a report, its own mail); a PAServer target can be this machine; `download` is
  relative to the server's origin and `maxbytes` is 1..1048576; the mailbox notice is a field in JSON; the alias list
  of TOOLS.md is generated from the server's table; engines are per project and mode, not per workspace; the vault's
  first-copy window is the server process's; the `delphi_list` hash is a cached fingerprint.

## Earlier versions

Each earlier line is kept whole, entry by entry, in `docs/changelog/`:
- [1.35](docs/changelog/1.35.md)
- [1.34](docs/changelog/1.34.md)
- [1.33](docs/changelog/1.33.md)
- [1.32](docs/changelog/1.32.md)
- [1.31](docs/changelog/1.31.md)
- [1.30](docs/changelog/1.30.md)
- [1.29](docs/changelog/1.29.md)
- [1.28](docs/changelog/1.28.md)
- [1.27](docs/changelog/1.27.md)
- [1.26](docs/changelog/1.26.md)
- [1.25](docs/changelog/1.25.md)
- [1.24](docs/changelog/1.24.md)
- [1.23](docs/changelog/1.23.md)
- [1.22](docs/changelog/1.22.md)
- [1.21](docs/changelog/1.21.md)
- [1.20](docs/changelog/1.20.md)
- [1.19](docs/changelog/1.19.md)
- [1.18](docs/changelog/1.18.md)
- [1.17](docs/changelog/1.17.md)
- [1.16](docs/changelog/1.16.md)
- [1.15](docs/changelog/1.15.md)
- [1.14](docs/changelog/1.14.md)
- [1.13](docs/changelog/1.13.md)
- [1.12](docs/changelog/1.12.md)
- [1.11](docs/changelog/1.11.md)
- [1.10](docs/changelog/1.10.md)
- [1.9](docs/changelog/1.9.md)
- [1.8](docs/changelog/1.8.md)
- [1.7](docs/changelog/1.7.md)
- [1.6](docs/changelog/1.6.md)
- [1.5](docs/changelog/1.5.md)
- [1.4](docs/changelog/1.4.md)
- [1.3](docs/changelog/1.3.md)
- [1.2](docs/changelog/1.2.md)
- [1.1](docs/changelog/1.1.md)
- [1.0](docs/changelog/1.0.md)
- [0.x](docs/changelog/0.x.md)
