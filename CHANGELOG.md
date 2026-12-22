# Changelog

All notable changes to this project are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/) and the project adheres to
[Semantic Versioning](https://semver.org/): MAJOR.MINOR.PATCH, where MINOR
adds tools/capabilities and PATCH fixes. The server reports its version in
the MCP `initialize` response (`serverInfo.version`).

## [Unreleased]

Work towards 1.37. There is no 1.36.3: the findings left from the differential audit of 1.36.2 by GPT Astra 6.3
(K01-K10, H1, D04) were weighed against a new rule of the project, rule 8 of `CLAUDE.md` ("Is it worth it?": what
is the server's responsibility and what is the operator's), with the auditor in agreement. H1 and D04 are the
server's own and are the first thing in 1.37.

### Fixed

- **A write no longer replaces a file another process saved since the call knew it** (H1, found by the review of
  1.36.2, and D04, K01, K02 and K04 of the differential audits of 1.36.0 and 1.36.2 by GPT Astra 6.3). Before it
  replaces a file of the work tree, the writer compares the file's Windows stamp (its last write time and size) with
  the one the call knows: the first it saw - its snapshot, or what it read inside the write lock - or the one it left
  with its own last write. A re-read in between does not change it. If they differ, it does not write and says so
  (`SYS-047`), and the undo leaves the file as the other process left it. The same question goes before the delete and
  the source of a move in a changeset. It covered `delphi_edit` losing a save made between its read and its write,
  and every all-or-nothing writer that wrote over a save made between its snapshot and a step. Its cost: two metadata
  calls per write (the check, and the stamp of what it left) and one the first time the call reads a file inside the
  write lock, taken before the read; no content is read for it, and nothing walks the workspaces. A DUnitX unit
  (`LspTests.LoConocido`, the auditor's cases: one single write after the snapshot, a save between two steps, an edit
  prepared from the bytes read before the save, the delete and the move, and the control) is red with the check taken
  out (4 of its 7 tests; the control, the note of the undo and a save before a moved file is noted do not depend on
  it) and green with it. The limits are declared in docs/ROADMAP.md.
  A file the call knows did not exist is not asked for: Windows itself refuses to put it over another one. On a network
  drive, with the temporary just written, Windows answered for an instant that the new file was already there, and
  `delphi_create` was refused as "another process" (4 of 5 on a NAS, only in candidates of this version).
- **The build gate reads an `in '...'` from the folder the compiler opens it from**, the one of the `.dproj`. It was judged
  from the folder of the main source: with `<MainSource>a\b\c\P.dpr</MainSource>`, a relative path that looked inside from
  there compiled a file from outside the roots, and its content went into the executable (measured, also in 1.36.2;
  `BUILD-061` now). **And it reads all of them, in the source the build really compiles**: only the first `uses` of the
  `<MainSource>` as written was read, so a `DelphiCompile` item with another `.dpr`, a `$(X)` or a `%2E` in the name, a second
  `uses` in the other branch of an `$IFDEF`, or a clause brought by an `$I` got past it the same way. An `in` whose path is
  not written whole after it (in pieces, or in an included file) is refused (`BUILD-062`). `test_build_in_fuera_1230`
  I12-I14: 12 checks red against 1.36.2.
- **`delphi_rename_symbol` no longer refuses what an agent does every day**: a name used in more than 40 files (it said "not
  confirmed" of the uses it had not asked about; the only limit is now the 4,000 uses of `RENAME-034`), and a method that
  is called like the text of a button (`Caption = 'Guardar'`): what is inside a string of a form stays and is listed
  (`designerKept`, `RENAME-038`). It also finds the uses in the other folders of the project's search path, in units nobody
  lists: they were left with the old name and the project stopped compiling. And an inherited form that binds the method
  (`OnClick = X`) without its unit writing it, when the forms are in another folder than the `.dproj`: the rename was applied
  and the form no longer loaded; it is refused now (`RENAME-019`). `delphi_references` finds them too, marks what
  is inside a string of a form (`inString`), and says how many of "unverified" it did not ask (`LSP-059`).
- **What a rename finds through the search path is whole, or it is refused** (the review of the last candidate; each case
  measured first, `test_rename_search_path_137`: 11 checks red against 1.36.2). It said `applied` and the project stopped
  compiling, without a word, when the use was in a read-only folder (`ReadOnlyPaths`, `ReadOnlyRoots`: now the preview
  names the file that cannot be written, `RENAME-028`; `delphi_references` lists it), in the `override` of a class that
  descends through a unit that does not write the name (it is renamed too), or in an `.inc` (`RENAME-018`). A string with
  the name in a unit that has nothing to do with it (`FieldByName('Name')` in a common folder) is a mention and no longer
  refuses it. And renaming a data module, or a form, changes the forms that name it (`DataSource = DM.DS1`) also when
  they come by the search path and nobody lists them: they kept the old name and nothing said so.
- `delphi_upload` with a wrong `offset` in one's own upload says which one goes; it said that the file had changed on disk
  (`UPLOAD-016`), which was not true.
- **The answer after an undo says whether anything of the call's own is left to look at** (P3 of the review of
  1.36.1). A file the operation has no record of writing that another process changed is no longer a `SYS-018` ("the
  undo could NOT put everything back"): as far as the server knows nothing of the operation is in it, so the answer is
  the operation's own rollback with a
  note that names it (`SYS-048`). `SYS-018` stays for what the operation did write. One composer for every
  all-or-nothing writer (`TFotoDeFicheros.Deshaz`): it was written by hand in eleven places.
- **The root of another workspace, named by its 8.3 alias, is recognized also under a folder the server cannot list**:
  `delphi_move` and `delphi_delete` took it for an ordinary folder. What is not a link is now judged by its own real
  path (`RutaDelEnlace`), and the patch only `BorradoDenegado` had is gone. The folder without permission is the
  operator's doing: no tool of an agent writes permissions.
- **A comma in the alias, the key store or the passwords of an Android signature is refused** (`BUILD-094`). PAClient takes them in a
  comma-separated list: `<AliasKey>a,..\..\x.keystore</AliasKey>` moved the fields and `java` opened a key store outside
  the jail (measured with a Deploy of Android64). No Android signature that worked is lost: PAClient cuts such a value at
  the comma. Like the rest of that gate, it is refused whatever the platform of the build. A blank opened nothing: with
  an option behind it was already refused.
- **Found by the review of the whole source before this release** (measured red against 1.36.2 unless it says so;
  `test_paisaje_137`, `test_paisaje_137_forms`, `test_paisaje_137_build`, `test_paisaje_137_resto`):
  - `delphi_rename_symbol` changed the first 400 uses of a name and left the rest, saying `applicable`: the project
    stopped compiling. It now checks up to 4,000 and refuses beyond (`RENAME-034`); `delphi_references` says how many it
    did not check (`notChecked`, `LSP-058`). It takes what the uses take: 26 s with 1,500 of them and 59 s with 3,900, in
    a project made for it.
  - `delphi_references` and `delphi_rename_symbol` did not see the other projects that LIST a unit (their `.dpr` names it,
    what the IDE writes when a unit is added), only those that reach it by search path: with a unit listed by two
    projects, the rename broke one of them saying `applicable`. `delphi_references` finds them now, with the units each
    one lists, and from the unit that declares the symbol, not from the one asked on (`test_unidad_compartida_137`).
  - With a big workspace on a network drive (560 projects, 31,000 files), `delphi_references` took 948 s: the project of a
    unit was looked for again, in all of them, for each question of one call. It is remembered during the call, until it
    writes. And `delphi_designer insert` of a frame of the project was always refused (`DSGN-185`, 78 s) after walking
    the whole workspace: the projects are looked at from the nearest, until one has the frame.
  - `delphi_git stash` took a change a person had made in a `ReadOnlyPaths` place, and `stash pop` then refused to bring
    it back. It is refused before (`GIT-065`), looking only at the paths asked for.
  - `delphi_git worktree action=remove` deleted a tree that is, or contains, a protected place, which `delphi_delete`
    refuses. It asks the same question now (`MOVE-001`).
  - A unit that automates Office (`V.Range['A1'].End.Row`) read as broken: an edit below answered "BROKEN STRUCTURE" and
    an `insert` was refused. A word after a dot is not the keyword `end`.
  - `add-resource` (and `add-unit` of a `.rc`) put its directive inside a comment of several lines that begins on the
    `program` line, and the `.dpr` stopped compiling.
  - `switch`, `merge`, `stash` and `worktree add` get the ten minutes `clone` had: they download LFS objects too. With
    a download of more than a minute git was killed half way: the branch not changed and an `index.lock` left behind
    (measured by hand with an LFS server of 83 s). While one runs, the edits of the other agents wait.
  - The event of a sub-object (`EditLabel.OnClick`) is an event: renaming a component renamed its handler and left that
    line with the old name, so the form no longer loaded, and `check-binding` did not see it.
  - `check-binding` looks at the events inside an inline frame (one without its method answered `clean`), and no longer
    calls the controls of two inherited frames a repeated name.
  - `delphi_designer tree` names what is inside an inherited frame by its path (`Frame11.Edit1`), as `get` and `set`.
  - `set` works on the root of an FMX view (`Unit1.LgXhdpiPh.fmx`), and `to-text`/`to-binary` on the `.dfm` of an FMX
    data module, which was refused as "a .fmx".
  - The second Android platform of a project gets its version keys and system jars: its Deploy failed with `E8712`.
  - `delphi_references` and `delphi_rename_symbol` see a project that searches a folder through a property of its own or
    with `%20` in the path: a rename in a shared unit broke it.
  - `set-output` of a package moves its `.bpl` and `.dcp` too, when the project declares their folders.
  - A configuration name may have letters outside ASCII, as an output folder already could.
  - `add-project` of a project with parentheses in its name left the whole group unable to load in msbuild.
  - `delphi_config view` shows the SDK a build takes when there is no default one (`sdkSource: installed`); it said
    `none`.
  - `delphi_adb devices` with an adb that failed listed its error message as a device; `devices` and `discover` answer
    the failure.
  - A program the server stops because its time ran out (msbuild, git, paclient, adb) says so (`SYS-049`): it came out
    as one more "exit 1".
  - `command=kill` of a remote job on Linux checks that the process runs a binary of that project, as on Windows: after
    a restart of the target, its number could belong to another program, which was killed (measured on a Linux target);
    one that no longer exists is a job that ended, not a failure.
  - The undo of a changeset gives back its name to a file whose move only changed capitals.
  - `delphi_list dirs=true` of a folder that cannot be listed answers `GUARD-040`, not zero folders.
  - Purging a folder of the trash no longer counts copies behind a link inside it, which the purge does not touch: it
    was refused for the copies of another agent. And a connection profile that is removed or added again has its desktop
    node checked again: on the new machine it was never deployed.
- **Answers that promised more than they knew**: `CHSET-026` said "ALL the files are back, byte for byte", and now says
  the files the commit wrote are back to the version they had when it began (the auditor's wording); the same in
  `EDIT-099`, `EDIT-074`, `RENAME-010` and `CFG-008`; `EDIT-073` said "the file has NOT changed" when another process
  had changed it (K05); `SYS-047` said "what it had written is undone" also when the stopped file held a step of the
  operation. A batch of edits that stops before writing anything, because another process changed the file, no
  longer answers `EDIT-099 INVALID_PARAM` telling the agent to fix its entry: it takes the outcome of the row that
  stopped it (`DENIED`), and `EDIT-099` says that nothing of the batch is in the file and to do what that row says.

### Changed

- **`delphi_styles` accepts a part named like another part elsewhere in its style** (a field report of 20 December: a
  project's palette puts a `TStyleTag` named `roles` in each part and walks them all; `insert` answered `STYLE-076`, a
  refusal of ours since 1.35). It now adds or renames the part and says so (`STYLE-089`: where the other is, and that
  FMX, which indexes the parts of a style by name, finds only the last one). Two parts side by side with one name are
  still refused (`STYLE-076`, `STYLE-084`), and say why: `child=` could not tell them apart. `test_styles`: 5 checks
  red against 1.36.2.
- **A rename changes one project, the one it is asked from** (`delphi_rename_symbol`, and `delphi_designer set
  prop=Name` on the root of a form), and does not look for the others that use the symbol: as with the IDE, they are put
  right when somebody works on them. The answer names the project and says so (`RENAME-035`); who the others are,
  `delphi_references` tells, before the rename; once applied, a `delphi_search` for the old name (`RENAME-037`). Files with
  that name that the project does not compile are named and left alone (`otherFiles`). Until now it changed the other
  projects too, one of them could refuse the whole rename, and looking for them took minutes on a big network root.
  `allroots=true` renames it in all of them, as before. The class of a form that another project serves is refused
  (`RENAME-036`).
- **References look for the projects that compile a unit on its own drive only**, local or network (`skippedRoots`,
  `LSP-057`). Since 1.35 only the network roots of a local unit were left out; a root on another local drive, or any root
  for a unit on the network, was searched. `allroots=true` looks in all of them, as before.
- **`delphi_changeset preview` answers `ready`** (`true` | `false`): whether the preview is clean and `commit` can be
  called. Two models asked whether `ok` meant that (it means the call was carried out).
- **`delphi_styles view` gives the names of the parts** of each style (`partNames`), not only how many. And a `child=`
  of only slashes is refused: it was taken for the whole style, and `delete` removed it calling it a part.
- **`delphi_report list` gives an agent's folder without `.\`** in front: read through a client that escapes twice, a
  model copied it as `.agent\...` and `read` refused it. `read` still takes both.
- **Texts agents tripped on**: `delphi_config` says `name=` and `value=` are of `add-resource`; `delphi_styles` that a
  class FMX lacks is among what it ignores; `delphi_hover` that it does not show the source line; `LSP-016` names
  `delphi_symbols` for a folder, as the parameter does; and a refused `delphi_git tag action=delete` says why deleting
  a local tag asks the remotes.
- **Less machinery for races with another process** (rule 8 of `CLAUDE.md`; no report from real use ever asked for it).
  Gone: the snapshot's watching between steps (`TFotoDeFicheros.Vigila` and `Anota`: each step read the whole file twice to
  see what the writer now sees with one question to Windows); the test pauses in the shipped server
  (`DELPHI_MCP_TEST_PAUSES`), with the two batteries of races that used them and the one that tested those batteries; and
  two checks of `delphi_changeset preview` that `commit` already makes (`CHSET-037`). The retry of a rename that
  bounces compares the file's Windows stamp, the writer's own check, instead of a hash of its bytes that fell back to
  a stamp when the file could not be read (two formats that never match).

### Documentation

- What the verdict of `delphi_test` rests on, and two outputs it reads wrong; what `MaxEngines=1` leaves idle; and the 2 GiB
  limit of `delphi_fetch` and `delphi_upload`.

### Tests

- `test_deshacer_ajeno_136` (D1, D2) expects the note of what was left (`SYS-048`, `mc.dejado_nombra`, by the full path of a
  row of its list) where the operation never wrote the file; a DUnitX unit (`LspTests.LoConocido`) holds the rule of the
  writer without a second process.
- The homonymous-class battery requires "already" to open the answer, and measures the DSGN-218 branch with a class whose
  answer does not depend on what is installed (K06 of that audit).

## [1.36.2] - 2026-12-21

A patch, from a differential audit of 1.36.1 by GPT Astra 6.3 (E01-E07), measured item by item on Windows. The fix of
the product comes with batteries that are red without it: the changeset's against the 1.36.1 exe itself, which already
had their test pauses, and those of `delphi_edit` against 1.36.1 built with the two pauses this version adds. E04 (a
count after a DUnitX summary that is already complete) is left for 1.37, and so is the same gap in the other writes
that undo themselves as a whole, which the review of this version found (below).

### Fixed

- **A changeset commit, a batch of `delphi_edit` or `delphi_textedit` and an `insert` no longer take another
  process's save as their own when the call had not written that file yet** (E01). The undo already treated such a
  file as foreign (1.36.0), but the record taken after each step did not: a save on the destination of a changeset
  `move` right after the rename became the base of the next step, so a `delete` of it sent it to the trash and, if
  the batch was undone, its copy was purged with `CHSET-026` "ALL the files are back"; an `edit` of it ended in
  `COMMIT COMPLETE` with the two edits mixed. The same in `delphi_edit` and `delphi_textedit`: in a batch, a save
  after an entry that changes nothing (`UNCHANGED`) was lost when a later entry failed (`EDIT-099`) or mixed with
  the next entries (`EDIT-028`), and `insert=metodo` of a method the class already declared wrote its
  implementation over it (`EDIT-104`). Now what a step finds changed, and the call did not write, is foreign, as the
  undo sees it: the next step stops before writing that file, which is left as the other process left it and named
  (`SYS-018`; for `insert=metodo`, `EDIT-073` with `SYS-047` as the cause). The other writes that undo themselves
  as a whole (`add-unit` and the other project-file commands of `delphi_config`, `add-platform` with an SDK or a
  profile, the designer's, `delphi_create`'s) do not check between their steps yet: another process's save between
  their snapshot and one of their writes, followed by a failure, is undone with them and the answer says that
  everything came back. Measured with a probe of the mechanism, it is left for 1.37, where the writer itself will
  check before overwriting.
- `docs/TOOLS.md`, `delphi_upload` (E06): what the server knows of an upload idle for more than a day is forgotten
  only when another chunk is recorded, and the identity that may continue an upload is the client's name, not its
  session.
- The README, `tests/README.md` and the 1.36.1 entry of this changelog no longer call every battery end-to-end, nor
  every fix red against 1.36.0 (E07).

### Changed

- The harness (E02, E03, E05): `mc.fin(sin_checks=)` says why a battery skipped even after some checks passed
  (the auditor's case: `test_clase_homonima_136` counts a check before it skips), and that battery's judges require
  the diagnostic to open the answer; it also skips on what `info` really answers without TeeGrid, `DSGN-218`
  (measured with a unit no machine has): it skipped only on `DSGN-015`, which that name never gets, so without
  TeeGrid it failed; `test_carreras_changeset_1361` checks whole files and whole answers, that the pause arrived
  without an error, that a `SYS-018` names the file in its own list and not only in its cause (`mc.no_volvio`), and
  that the batch was staged and previewed clean; `test_handles_lanzadores` no longer takes `McpRunJob.exe` from an
  environment variable instead of the one the regression inventories. The client of the test pause is one
  (`mc.Pausa`), shared by the two race batteries.
- Two more test pauses (`tanda-anota` in a batch of `delphi_edit`/`delphi_textedit`, `insert-anota` in
  `insert`), for `test_carreras_edit_1362`. Like the others, they do nothing without `DELPHI_MCP_TEST_PAUSES`.

## [1.36.1] - 2026-12-21

A patch, from a differential audit of 1.36.0 by GPT Astra 6.3 (D01-D13), measured item by item on Windows except
D09, a hypothesis that was not measured. Each fix of the product's behaviour comes with a battery that is red
against the 1.36.0 exe (D01, D05, D08) or, for the two races inside a changeset commit (D02, D03), against a copy of
1.36.0 built with the same test pause, which the exe of the tag never reaches. The fixes of the harness (D06, D07,
D11, D12) are checked on the auditor's cases and, for D12, on the 1.36.0 zip: a battery of the harness runs the
Python of the revision it is imported from, so an older exe does not bring its old judges back. D01c (a change to
an earlier chunk of an upload with the same size and time), D04 (`delphi_edit` losing a save made while it replaces
the file) and D10 (two idle engines with `MaxEngines=1`) are left for 1.37.

### Fixed

- **`delphi_test` no longer passes a DUnitX run whose summary is split** (D05, a regression of 1.36.0): with
  `Tests Failed: 0`, a blank line and then `Tests Errored: 1`, and the runner exiting 0, 1.36.0 answered `pass`
  (1.35.0 said `fail`). The summary is read forward: a part of it after a blank line or a separator fills in the
  missing counts and the larger `Failed`/`Errored` wins; once a block of failures starts, only a full summary counts.
- **An upload started by a named agent cannot be continued by another one after a request with no identity redid it**
  (D01): the exemption for requests with no name and no session (1.36.0) looked only at who started the upload, so a
  named agent continued what such a request had uploaded and verified (`bbbbcccc` with `ok`). It now applies only
  when both are such requests (`UPLOAD-016`; its reason no longer claims that another upload started the name, since
  it can be your own client in an earlier session that is gone). The limits that remain are in docs/TOOLS.md,
  `delphi_upload`.
- **The undo of a changeset no longer deletes what another process saved to the destination of a `move`** (D02): the
  destination was recorded by re-reading it after the rename, so a save in that window counted as the call's own work;
  when a later step failed, the undo deleted it without a copy and answered `CHSET-026` "ALL the files are back". What
  the call brought is now the bytes it moved, read before the rename, and only if the destination still holds them;
  otherwise the undo leaves it and says so (`SYS-018`). The same for **two steps on one file**: a save between a step
  and the next (the auditor's control) was taken as the call's own and lost; the commit now stops before writing over
  it and keeps it (`SYS-018`), with or without a later failure.
- **A changeset `delete` no longer removes a version nobody approved** (D03): between checking the preview's
  fingerprints and taking the commit's snapshot, a save by another process became the base, and the commit sent it to
  the trash with `COMMIT COMPLETE`. The snapshot is taken first and the fingerprints are checked against its bytes;
  a change after that stops the commit, which leaves the file and names it (`SYS-018`, with `SYS-047` as the cause).
- **`add-resource` and `add-unit` of a `.rc` refuse a place inside a conditional** (D08): with no resource
  directive yet and `program X; {$IFDEF DEBUG}` on the header line, the new `{$R ...}` went inside the conditional
  and the release build came out without the resource. Now `CFG-178`, and nothing is written.
- `delphi_fetch`'s description says that over HTTP a file over 1 MB gets the link only at `offset=0`, and, without
  `maxbytes`, up to 1 MB inline at a later offset (D13).

### Changed

- The harness (D06, D07, D11, D12): the regression log records the sha256 of all eight binaries the zip ships, those
  of `node/` included and by their path in the zip, and fails if one changes during the run; `release_check` checks
  the zip's own members against those lines and refuses an executable that is not in the table;
  `--skip-regression` requires the last full run to have run today's batteries, by name and by bytes (theirs and
  those of the other `.py` files of `tests/`); every relative link of the zip's `.md` files must reach a member of
  the zip (six reached only the repository: they now link it); `test_clase_homonima_136` requires
  `DSGN-268`/`DSGN-276`, and skips only when `info` says the class is not installed (`DSGN-015`), not on a timeout
  or an internal error.
- A test seam for the batteries (`DELPHI_MCP_TEST_PAUSES`, an environment variable of the server process, never set
  in production): at a named point, if a file of that name is in that folder, the server waits there until the
  battery lets it go (two minutes at most). It writes nothing; without the variable it does nothing.
  `test_carreras_changeset_1361` uses it for D02 and D03.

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
