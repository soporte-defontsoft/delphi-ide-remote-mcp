# Changelog

All notable changes to this project are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/) and the project adheres to
[Semantic Versioning](https://semver.org/): MAJOR.MINOR.PATCH, where MINOR
adds tools/capabilities and PATCH fixes. The server reports its version in
the MCP `initialize` response (`serverInfo.version`).

## [Unreleased]

### Added

- **`vault_read` reads the end of a note with `tail`, like `delphi_read`.** An agent asked
  `vault_read` for the last lines of a log note seven times in one day and got `SYS-015` each
  time: `delphi_read` has had `tail` since 1.29.3 (for the same reason) and its sister did not.
  `tail` goes alone, without `offset` or `limit` (`VAULT-044`), and both tools take "the last N
  lines" from one rule; when they do not fit in one answer, the last ones that fit come, and
  `VAULT-045` says so. `test_vault_tail_1302` (red against 1.30.1).

### Fixed

- **`delphi_designer set` of a parent's size now moves its anchored children, as the IDE does.** The IDE sets a
  property on the form already loaded, and the classes react: a child anchored left and right grows with its
  parent, one anchored right moves. The server's judge already worked that way and wrote the whole form, but only
  the block of the component that was set was taken from it. In a field report a card went from 780 to 832 wide and
  its button band kept its old width: 64 of right margin instead of 12, in eight cards in one afternoon. Now what
  the change makes the IDE's writer write differently in OTHER components is written too and listed in
  `othersWritten` (`DSGN-207`). It is compared with the same form loaded without the change, so what loading alone
  rewrites is left alone. Measured: in FMX, `Width` 300 -> 400 takes an `[akLeft, akTop, akRight]` child from 276
  to 376 and an `[akTop, akRight]` one from X 200 to 300; in VCL the same, with the `ExplicitWidth` the IDE writes.
  And a property that is set is now applied to the component loaded with the value the file had, not the one of
  its class: a VCL child anchored on both sides grew 215 (from the 185 of a new `TPanel`) instead of 100.
  `test_designer_otros_131` (red against 1.30.1).
- **A `TTabItem` inserted into a `TTabControl` becomes its active tab, as in the IDE.** Read from a file, FMX
  activates no tab, so `insert` left `TabIndex = -1`, and the preview showed no page until a `set TabIndex`
  (three screens of one field report). The judge now drops the new control into its parent the way the designer
  does, and FMX decides: the dropped tab becomes the active one. That is the last one dropped, as in the IDE, not
  the first. Moving one into another `TTabControl` with `set parent=` makes it the active tab there too.
  `test_designer_otros_131` T1-T4.
- **`set` takes a component of the ancestor form as a reference.** In an inherited form, `DataSource = DSFicha`,
  with `DSFicha` coming from the base form, was refused with `DSGN-098` ("there is no component DSFicha"), and
  the IDE's inspector offers it. The IDE's reader, which loads the inheritance chain, now answers, and the type
  of such a component is judged as for one of the form's own (`DSGN-107`). Found by two agents in two forms.
- **`DSGN-015` says when the table that answered is older than the last change in the library's source.** An
  agent created a unit with a new component class in an installed package's folder, asked `info` for it 84
  seconds later and got `DSGN-015` ("not in the table"), with nothing saying that the table was from before that
  unit. It concluded that the table never sees a new unit until the server restarts, and the server was
  restarted. The table does follow its source by itself (a new one within minutes), but the note that says so
  (`DSGN-205`) came only with `lint` and `check-binding`; now `info`, `prop` and `insert` carry it too.
  `test_designer_tablas` (red against 1.30.1). And so do the "does not publish" refusals of `prop`, `set` and
  `insert`, which the note names too.
- **`info` and `prop` take a class with its unit in front, as Pascal writes it** (`FMX.Grid.TColumn`). A class
  that two units declare with different published properties answers `DSGN-056` by its name alone, and the next
  try of an agent, `Tee.Grid.Columns.TColumn`, answered `DSGN-015`. Now it is looked up in that unit, and
  `DSGN-056` says how to ask for it; a nested class (`TGridPanelLayout.TColumnCollection`) is still found by its
  name. `test_designer_otros_131` C1, C3.
- **`set parent=` re-indents a moved block from the indentation it has**, not from the one its level should
  have. A block indented by hand off its level (an inherited form flattened with `delphi_edit`) kept 18 spaces
  inside a level-1 parent, where the IDE writes 4 (reproduced).
- **`delphi_config add-unit`, `add-project` and `remove-project` take a path relative to the project, or to the
  group**, as `path` promises and as their sister commands did. `add-unit Fichas\X.pas` answered `GUARD-021`
  ("relative path") while `remove-unit` of the same path worked (field report). `add-project` failed the same
  way, and a relative `remove-project` was looked up from the server process's folder and not found.
  `test_config_relativa_131` (red against 1.30.1).
- **A deletion no longer leaves in the trash a copy the server can neither restore nor purge.**
  The trash makes every path longer (its folder, the day, the drawer and the stamp: 42
  characters), and this server opens paths of up to 259 characters, a folder to be listed
  included. A folder deleted on 2026-11-14 (226 characters deep in its place) became 268 deep in
  the trash: it could not be restored, and the purge said at every start of production that the
  day stayed. Now the copy is measured before it is made (`GUARD-047`, nothing done): a deletion,
  the copy a `delphi_move` keeps before merging into a folder, and the copy of a file replaced
  whole (an upload, the designer...). Each of those used to fail with Windows' own "path not
  found" or "name too long" at best. `test_papelera_ruta_larga_1302` (red against 1.30.1).
- **The search for the projects that list a unit looks as deep as the move does.** Two walkers
  answered "who references this": the one that finds the `.dpr`/`.dpk` listing a unit looked one
  folder below each folder of the climb, and the one of a move or a deletion three, as measured
  on 8,173 real references (163 of them, at 2 and 3 levels, were out of reach of the first). Now
  it is one walker with one depth: the packages a build suggests for an implicit import
  (`requiresSuggested`), and the project a designer or a render reads a unit's forms from, are
  found where the references really are. Without a jail (a local stdio process) it still looks
  one level down: three below a drive root is 24,590 folders on `C:\`. Found by an agent's full
  test of 1.30.1. `test_buscador_proyectos_1302` (red against 1.30.1).
- **`STYLE-070` comes in its field also when `lint` or `build` refuse a folder without styles**,
  as in their success (`subfolderNote`), and it no longer says "1 more" when the folder has none.
  Found by an agent's directed test of 1.30.1. `test_completo_1301` G1c (red against 1.30.1).

- **`delphi_git` no longer writes into the `.git` of a reference project.** A query on a
  `ReadOnlyRoots` repository rewrote its `.git\index`: `status` refreshes the index in the
  background and `diff` refreshes it silently when a file only changed its stat (measured against
  1.30.1 with git 2.53, after an independent review of the read-only places). A reference is read
  and never written, its `.git` included: there git now runs with its own switches,
  `--no-optional-locks` and `diff.autoRefreshIndex=false`, so every query leaves the `.git` byte
  for byte as it was - also the index of a linked worktree in the roots whose repository is a
  reference, which lives in that repository's `.git`. Repositories in the roots are unchanged (there the refresh is the agent's,
  and without it a `name-only` diff would list files that only changed their stat).
  `test_git_referencia_intacta` (red against 1.30.1).
- **`BUILD-083` names the measured cause of the Android Deploy failures on a network drive, and
  the advice that works.** What looked random is concurrency: RAD Studio's Android chain breaks on
  a network share when ANOTHER Android Deploy runs on the same share at the same time (measured
  on a NAS: two at a time, 19 and 18 of 20 failed; one at a time, 0 of 12, 0 of 16 and 0 of 20;
  with the same concurrency on a Windows share and on a local disk, none of these failures).
  Since 1.30.1 the most frequent codes are `E0009 Cannot create file ...\res\...` and `E0018
  Unable to delete directory`, which the note did not know, so those failures came without it;
  now they carry it. And the old advice, "repeat the same call", was the one that failed: the
  project kept failing after the other Deploy stopped and came back 50 to 80 seconds later
  (three measurements). The note now says to wait until nothing else deploys there and a minute
  or two more, or to build from a local disk. `test_android_red_1301` B4 provokes it with two
  servers (red against 1.30.1: `E0009`/`E0018` without the note). An agent's field report showed the same
  failure in `library\lib\mips`, on 1.30.0, without the note.
- **An Android `Deploy` no longer deletes the folder a crafted `<ProjectName>` points at.** The
  Android package folder is `$(APK_OutputDir)$(APK_FolderName)`, and `APK_FolderName` is
  `$(PROJECTNAME)`: 1.30.1 refused the `APK_` properties, but not this other way in. RAD Studio's
  targets set `ProjectName` to the project file's name, and a `<ProjectName>` placed between their
  import and the one of the project's `.deployproj` (the way the IDE writes a `.dproj`) wins. The
  build gate judged that value as a path the build reads, from the project's folder; msbuild
  deletes it from the output folder, two levels below. Measured: `..\..\solo` passed, and the
  Deploy deleted a read-only folder inside the roots before building. A build is now refused when
  a `<ProjectName>` in the project, or in what it imports, is neither the project's own name nor a
  plain folder name (the rule paclient already applies to that name). Found by the landscape
  review of 1.31. `test_deploy_android_1301` A6 (red against the 1.31.0 candidate).

### Documentation

- **Two edits of the same form at once are not queued**, and `delphi_designer` now says so. Each one is judged on
  the form it read, and one that finds the form changed when it writes writes nothing (`DSGN-144`): repeat it. A
  field report asked whether its parallel `set` calls were guaranteed to apply in order.

- **Which read-only key does what, said first.** `ReadOnlyRoots` SHOWS the agent folders outside
  its roots (code examples, other projects of the house, a reference codebase on another drive),
  read and never written; `ReadOnlyPaths` PROTECTS folders inside the roots from every write. A
  codebase meant to be shown was put in `ReadOnlyPaths` twice on a second machine (2026-10-02 and
  2026-12-03), and the agent could not see it: the difference was written, but at the end of long
  paragraphs. `settings.example.ini` and `docs/CONFIGURATION.md` now open the two keys with a
  "which key?" box, `QUICKSTART.md` says not to mix them, and the agent's guide tells it that a
  folder meant to be shown answering `GUARD-002` was most likely declared in the wrong key.

## [1.30.1] - 2026-12-03

A patch from the first days of 1.30 in the field, from the full test of every tool before it and
from a review of the whole change. An Android `Deploy` could empty a folder outside the session's
roots through a junction, and an `APK_` property could send the package to a folder the session
may not write: both are closed. An Android `Deploy` on a network drive that fails at random inside
RAD Studio's own chain says so and what to do (`BUILD-083`). `get-property` of a version key gives
the version `set-version` wrote, and `set-property` of one is refused instead of writing what
nothing reads. `delphi_textedit`, `delphi_designer` and `delphi_styles` ask the read gate before
they look at a file, the log masks a secret of any type, and `-readonly` is honored in every form
and mode. On a Linux desktop a long `type` no longer overruns its deadline, and a gesture whose
capture failed says so. And answers that told an agent nothing now do: a kind that is not one, a
`from` key misspelled, a file named with a trailing separator, the folders of the styles below,
the files that point at what moved without naming unrelated projects. Validated before the release
through Hermes on a second machine by Qwen3.8 Flash Next UD-Q4_K_XL (a full test of every tool and
three directed tests of what changed, three rounds each).

### Fixed

- `delphi_textedit` read a file's bytes before the read gate, to tell whether it was binary. On a
  hard link whose other name is outside the session's roots it answered `TEXT-008` ("looks
  BINARY") for a binary file and the gate's `GUARD-041` for a text one: one bit about a file the
  session cannot read (measured live). The bytes now come through the gate, as in `delphi_edit`,
  and both answer `GUARD-041` (or `GUARD-042` where Windows does not list the link's names). The
  same bit leaked from `delphi_designer` edits and from `delphi_styles` set, clone and delete,
  which only asked the write gate before looking at the file's header, and from a styles folder
  that left out a binary style before its read gate: they ask the read gate first now too.
- The log masked the value of a secret key (`password`, `passkey`, `passfile`, `token`) only when it
  was a JSON string. The binder takes a number or an object into a text parameter, so
  `"password": 12345678` reached the tool and the log in clear. Every value of a secret key is
  masked now, whatever its type, in a JSON request and in the literal sweep that every log line
  goes through. That sweep had its own list of keys: it asks the JSON side's reader now, so
  `pass_word` or `pass_file`, which the binder takes as their keys, are masked there too, and so
  is a value after a line break.
- On a Linux target, when the capture after a gesture failed, the node said nothing and the answer
  carried the capture taken BEFORE the gesture, with no error. The node says it now, as on Windows,
  and a capture followed by its failure does not count: the gesture is reported done and
  `screenshotError` says why there is no image.
- `delphi_desktop type` on Linux takes 70 ms per key and had a fixed 60 s deadline: about 830
  characters were enough to pass it. The answer was `DESK-029` with the image from before typing,
  and the target's lock was released while the node kept typing, so the "call again" it suggests
  started a second node typing over the first. On a Linux target the deadline now grows with the
  text, and one `type` takes at most 1714 characters, what fits in remote-run's ceiling
  (`DESK-038`: send it in pieces); a Windows target types the whole text at once and keeps its
  deadline and no limit. `DESK-029` no longer says to call again: before a `type` is sent again,
  a screenshot.
- `delphi_create` dispatched a kind by its prefix: `form-frame-vcl`, `form-frame-fmx` and
  `form-datamodule`, which are not kinds, created a frame or a data module and skipped the check
  of parameters that do not go with the kind, so `content` and `eol` were ignored without a word.
  A kind that is not in its list never reaches the code that creates now: one whose rest, trimmed,
  is another kind (`form-frame-vcl`, or `form- frame-vcl` and `project- vcl` with a blank inside)
  gets `CREATE-034`, which lists the kinds from the table itself, and an invented one of a family
  keeps that family's refusal.
- `from` in an edit batch read a misspelled or invalid `toline` (`"toLine"`, `"24x"`) as absent
  and took one line without a word. Its keys are checked now as an entry's are (`EDIT-141`), and
  `fromline` and `toline` by the rule of a whole-number parameter (`EDIT-110`). A written
  `"toline": 0` is a range backwards (`EDIT-135`), not "one line".
- `DelphiLspMcp.exe -readonly` and `/readonly` started read-write without a word: only
  `--readonly` was read, and only `--http`. Both switches take `/x`, `-x` and `--x` now, as the
  others do. And `--readonly` makes the whole process read-only in every mode, as the exe's
  header says: the tray (`/gui`) and the service started read-write with it.
- An Android `Deploy` could empty a folder outside the session's roots. Every Android `Deploy`
  runs RAD Studio's `paclient --Clean` on the package folder, and `paclient` follows a junction in
  it: a junction there to a folder outside the roots left that folder empty (measured). The
  `Deploy` now starts by emptying the package folder with RAD Studio's own target,
  `CleanAndroidApkRootDir`, when the installation declares it: only that folder, not the compiled
  units, and a link inside it is removed as a link before `paclient` runs (on a server running as a
  service, the `Deploy` that finds such a link then stops with `MSB3231` and the next one goes
  through; measured). This does not cure the
  random `E2312 ...\assets` and `MSB4018` failures of an Android `Deploy` on a network drive
  (field report): they happen with and without it, and are still open.
- An Android `Deploy` wrote its package into the folder an `APK_` property of the project named
  (`APK_RootDir`, set after the project's imports): the build gate judged it as a path the build
  reads, so a read-only folder, a read-only root or the IDE's library passed, and the package
  landed there (measured; with the emptying above, that folder would be emptied first). These
  properties belong to RAD Studio's Android package targets and no project sets them (none in
  about 800 projects measured): a build of a project that declares one is refused now, and
  `delphi_config set-property` does not write one (`CFG-156`). `remove-property` of an `APK_`
  property takes it out of the project wherever it is, in any group (`CFG-157`): the dangerous one
  sits after the imports in a group with no condition, which is no build's group, and a removal
  scoped to one build answered "nothing to remove" (measured live), leaving the refused build with
  no way out through the tools.
- The note of a first Android build (`BUILD-039`) said the fallback properties carry "minSdk 23";
  they carry what the installed RAD Studio gives a new project, read from the IDE (24 on 13.2).
  The note no longer names a number.
- `EDIT-135` (a `from` range that is not one) said "lines 2 to 0 do not exist: it has 4" for a
  `"toline": 0`; it now states the rule - lines 1 to N, `toline` the last line taken and never
  before `fromline`, one line without it - for every bad range (field report, two rounds of the
  same directed test).
- `delphi_styles` `lint` and `build` counted the trash copy a `set` or a `clone` leaves (it keeps
  its name) as "1 more text .style in subfolders" (`STYLE-070`). The count now walks the folder
  as every reader of a code tree does: without the trash and without build output (field report,
  measured live). The note also names the folders those styles are in - it asked for a subfolder
  as `path` without saying which (first ten, then how many more; directed test of this version).
  A folder with no text style of its own (`STYLE-008`, "point to the right folder") gets the same
  note when its subfolders have some.
- `delphi_config` `get-property` of a `VerInfo_Keys` key (`FileVersion`, `ProductVersion`...)
  said "not set" right after `set-version` wrote it: a key is not a property. It now answers
  with the key the build reads, and names both when a property of that name exists too.
  `set-property` of such a key wrote a loose element nothing reads - the version information
  is built from the keys - while saying the IDE honors it; it is now refused (`CFG-158`) and
  points to `set-version`. `remove-property` still takes such an element away (field report,
  measured live).
- `GUARD-025` (a file named with a trailing separator) now says what to name: the file's full
  name, without the separator or with the file's name after it. It read "and it is a FILE (or a
  file goes there)", which told a copy of one file to `Folder\` nothing (field report).
- `delphi_delete` and `delphi_move` looked for the files that point at what moved (`FILE-046`,
  `MOVE-023`) through the whole root above it: with a root that is a whole network drive, 15 s
  to delete a folder holding one text file, and `MOVE-007` named folders of unrelated projects.
  The search now climbs from what moved as before and, from each folder, goes down at most three
  levels - where every one of 8,173 relative references of 787 real projects sits relative to
  what it names. Measured: 2.8 s on the same drive, and `MOVE-007` names only folders near the
  move (field report). `fix-references` still searches the whole root: it looks for something
  moved by hand, wherever it went.
- An Android `Deploy` of a project on a network drive fails at random inside RAD Studio's own
  Android chain (`E2312 ...\assets`, `MSB4018` in `CopyFiles` or `WriteLinesToFileIfChanged`;
  measured in 2 to 6 of 9 Deploys on a NAS, none on a local disk). The answer said nothing but
  the MSBuild/Java dump; when every error comes from RAD Studio's targets with one of those
  codes and the project is on a network drive, it now says so and what to do: repeat the call,
  or build from a local disk (`BUILD-083`). A real failure of the same chain (a deployment file
  that is missing, `E0004`) or an error in the code does not get the note (field report).

## [1.30.0] - 2026-12-01

A minor version: what agents asked for in their field work, each with its case, and what a review of
the landscape of the whole source found. On a target desktop a window comes to the front by its
title (`raise`, on Linux and on Windows) and every gesture takes `region=`; Android gets the gestures
of a desktop. `delphi_api` works with an API that needs a login first: the server logs in, keeps the
session and renews it, and the agent never sees the token. Code moves between files without
retyping it (`from` in an edit batch), `fragment` splits a long line, and an anchor copied with its
final line break is that line. `delphi_diagnostics` gives a unit in a subfolder the errors the build
gives, `delphi_config set-profile` pins a Win64 deploy profile, `delphi_paserver jobs` lists the
jobs, and `delphi_build files=` keeps the warnings of the files asked for. Validated before the
release through Hermes on a second machine by Qwen3.8 Flash Next UD-Q4_K_XL (a full test of every
tool and two directed tests of what changed), after two days of field work by another agent on
that machine.

### Added

- `delphi_desktop`: every gesture takes `region=` too (tap, double-tap, drag, scroll, hover, type,
  key). The capture that comes back is that piece of the desktop at full resolution, with its
  `origin`, `region` and `frame` as in a cropped `screenshot`; the gesture itself still acts where
  x,y say. In a week of an agent's work on a target desktop, about one gesture in four with an
  image was followed by a second call, a cropped `screenshot`, only to read a detail that the
  scaled image did not show. On `hover`, the agent's region replaces the crop around the pointer,
  and a pointer outside it is reported in desktop pixels (`DESK-035`). `window=` is still a
  `screenshot` option, and `overview` and `status` take no `region` (`DESK-004` says which does).
  A gesture that presses outside its region says so too, with that point in desktop pixels
  (`gestureNote`, `DESK-036`; a drag, where it is dropped as well): in the first hour of use an
  agent pressed with the x,y of a crop and the `frame` of the whole image, and the crop it got
  back showed another part of the screen.
- `delphi_desktop key` takes the key's NAME on a Linux target too (`enter`, `escape`, `f4`, `a`,
  `shift`), as it does on Windows: `code=k modifiers=ctrl` is Ctrl+K on both. The desktop node
  resolves the name with the desktop's own keyboard map, so any key that map has can be named by
  its XKB name (`Super_R`, `KP_Enter`), and a name it does not have presses nothing, not even the
  modifiers held with it. The evdev code still works, in digits. A Linux code is a position on
  the keyboard that an agent has to know by heart, and the X11 code it may know instead is evdev
  plus 8: an agent pressed 36 for Enter and typed two J's without noticing.
- `delphi_paserver command=jobs`: the jobs this server started for that project and profile, from
  this workspace and since it last started, newest last - the ids `output` and `kill` take. The
  list came only inside a refusal (1.29.3), and agents asked for it by name: in a week, about
  twenty calls to `jobs`, `list` or `status` were refused with `PAS-001`, most of them far from
  their `remote-run` or right after the agent's context was compacted. It takes `profile` and
  `project` (`PAS-078`) and passes the same gate as `kill` and `output`.
- `delphi_edit` and `delphi_textedit` batches (`edits`) move code without retyping it. An entry
  takes `"from": {"path", "fromline", "toline"}` instead of writing `new`: those lines, read from
  disk through the read gate (from the same file, as it was before the batch), are its new text;
  with `new` too, they go where its line `{{from}}` is, so an insertion after an anchor retypes
  only the anchor. `"replace": [["TOld.", "TNew."]]` changes literal text in them, each pair at
  least once, and the answer says what was taken and how many replacements were made
  (`EDIT-140`). A block moved inside one file and the deletion of its old place go in one
  all-or-nothing batch. Two agents moved 1,150 and 932 lines of tested code from one unit to
  another by typing them again as parameters, and checked with a `diff` outside the server that
  nothing had changed.
- `delphi_build files=<masks>` keeps in `warnings` and `hints` only those of the files that match
  (`UMain.pas;*.Maestro*.pas`), at any verbosity, `quiet` too, and `filesNote` (`BUILD-081`)
  counts what other files had; `errors` always come whole. The question after an edit is "does
  what I just touched warn about anything", and a project had 81 warnings of other units.
- `delphi_designer layout component=X`: only X and what it holds - its boxes, the findings that
  name one of them, and `clean`/`note` of what is left - measured on the whole form (`DSGN-204`),
  as `tree component=` does since 1.29.3. An agent needed the five pieces of one row of a form
  with 245 components.
- `delphi_adb` has the gestures of `delphi_desktop`: `double-tap`, `drag` (`tox`, `toy`, over
  500 ms), `type` (`text`; with x,y it taps there first, in the same trip) and `screenshot
  region=x,y,w,h`, with `origin` and its `frame`. Measured on a Galaxy Tab S6 Lite with an FMX
  app: two taps in one device command arrive 87 ms apart and FMX raises `OnDblClick` (two calls
  to the tool arrived seconds apart); a drag is a press, 16 moves in 300 ms and a release; quotes,
  `&`, `;`, `$HOME`, backquotes and backslashes reach the field as typed. `type` takes plain
  ASCII: Android's input failed on an accented letter and typed nothing, so one is refused by name
  before anything is sent (`ADB-039`); a line break presses Enter and a tab, Tab.
- `delphi_list`: `sizes=true` with `dirs=true` gives each subfolder its files, bytes and newest
  date, counting everything inside, with `hiddenFiles`/`hiddenBytes` for what a file listing
  hides (build output, trash); `hash=true` gives each file its `sha256`. An agent reorganising
  almost 10 GB used `du` and `find`, and to tell duplicates from versions one byte apart, SHA-256
  in PowerShell.
- `delphi_desktop key` takes `pageup`, `pagedown` and `insert`, by the same name on Windows and
  on Linux. On Windows there was no way to press them: an agent could not test a screen that
  pages with Page Down.
- `delphi_build` also supplies the `.hpp` folder (`DCC_HppOutput`) inside the project when a
  project with C++ output leaves it undeclared, as it already did for `.dcu`, `.bpl` and `.dcp`
  (`outputSupplied` names it). A package the IDE creates comes with `DCC_CBuilderOutput=All`, and
  none built here without editing its `.dproj` (`BUILD-030`).
- `delphi_desktop command=raise window=<part of a title>` brings the first window of `windows`
  whose title contains it to the front, with the focus: on a Linux target through the window
  manager (an EWMH `_NET_ACTIVE_WINDOW` request, the way a taskbar asks), on Windows as the
  foreground window. The capture that comes back shows it. `window` is required (`DESK-037`), and
  a title nothing matches is `NODE-058`. A native Wayland window covered the application an agent
  was testing, and the only way it had to see that application was `overview`. Measured on a GNOME
  desktop with Xwayland, between two FMX windows, and on Windows 11, in both directions; over a
  native Wayland window it is not measured yet.
- `delphi_api` works with an API that needs a login first: a call that returns a session token,
  which then travels on every request. The operator declares it in the API's entry (`"login"`:
  its `method`, `path` and `body`, which places of the body are `secret`, where the answer
  brings the `token`, how to `send` it and how the API says it `expired`), and the server does
  the login itself, keeps the token in memory and, when the API says it expired, logs in again
  and sends the request once more (`sessionNote`, `API-020`). The agent asks for its requests
  as with any other API and never sees the token, the login's secrets or its answer; a login
  that gives no token is `API-019`, with its status and headers, and with the shape of its JSON
  when it succeeded (`bodyShape`: every path, no value), which says where the token is. Measured
  live against the API that asked for it: the login, a query that only works with its session,
  and a business refusal of the login (a 400) shown with its reason. Without it, the API of the
  ERP this server's operator works with could not be used: it was declined at the close of
  1.29.1, when the credential of an API could only be fixed.

### Changed

- The notes that travel with every capture are shorter. In the same week, five fixed notes were
  about a fifth of all the text this server sent that agent.
  - `CAPT-001` no longer repeats how to press what you see: `CAPT-003`, which comes with every
    image, says it, and now adds "never divide or add yourself".
  - `CAPT-016` and `CAPT-017` say the same in a third of the text.
  - The windows note (`DESK-006`, `DESK-007`) comes with `screenshot` and `overview`, not with
    every gesture; `windows` itself still comes with every capture.
  - `graphicalEnv` in the normal case, when the target's session was inherited from PAServer, is
    `[RUN-014] inherited from PAServer` (in `remote-run` too); the cases that ask something of
    the agent (`RUN-013`, `RUN-015`, `RUN-016`) are unchanged.
  - The note of a crop (`DESK-009`) says what a crop does not show: a dialog that opened outside
    it. How to press on it is said by `CAPT-003`, and its sum by hand without `frame` was wrong
    for a crop wider than `maxwidth`, which travels scaled; the description of `region` no longer
    gives that sum either.
- A path with a control character (`GUARD-032`) says which one, how JSON writes it and where it
  is, and how many there are: `the first is U+000D, which JSON writes \r, right after "..."`.
  An agent sent twelve paths with `\r` and `\b` in them in 23 minutes, and "control character
  13" did not tell it that the slip was its own JSON escape: in the JSON of a call a backslash
  is written `\\`.
- Every `delphi_build target=Deploy` answer says which profile it went through and where that came
  from (`profile`, `profileSource`: `call`, `project` or `ide-default`), a failed one too; it was
  only in a successful one. When PAServer did not answer (`E0003`) through a profile the call did
  not name, `profileNote` (`BUILD-079`) says where it came from and lists the platform's profiles.
  An agent deployed eight times without `profile=`, all eight failed against the IDE's default
  profile for Linux64, and in four of them the next call went without `profile=` again.
- `delphi_search` with a `query` that is a lone wildcard (`*`, `*.fmx`) adds `queryNote`
  (`SEARCH-011`): it looks for those characters in the files; listing files by name is
  `delphi_list pattern=`. An agent sent it six times, believing it listed files.
- The description of `clicks` in `delphi_desktop` says that a double click is `command=double-tap`:
  three times an agent sent `tap clicks=2`, and after the refusal it did not double-click.
- `delphi_paserver output` marks what is new since your last read with ONE line inside `output`,
  right before it: `[RUN-034] --- N new line(s) below, since your last read at hh:nn:ss ---` (at
  the top when every line shown is new). The new lines came a second time, whole, in
  `newSinceLastRead`: in a week of an agent's work, 57 % of the program output sent to it was
  output it already had. `newSinceLastRead`, `newSinceLastReadTruncated` and their note are gone;
  `lastReadAt`, `newLines` and the note for nothing new (`RUN-035`) stay.
- A `remote-run` whose program is still running says what to do next in ONE note
  (`stillRunningNote`, `RUN-019`), with the calls for `output` and `kill` written out with the real
  `.dproj`. It was five notes (`RUN-017`, `RUN-019`, `RUN-002`, `RUN-004`, `RUN-030`, 1,041
  characters) and `<the same .dproj>`, and agents that had lost `project` were refused with
  `PAS-002`. `killNote` and `outputNote` are gone; `RUN-005` names the `.dproj` too. `kill` no
  longer adds `RUN-003`: what it killed, or that nothing was alive, is in its `output`.
- Shorter notes, saying the same: `CAPT-003` (`frameNote`), `DESK-020`, `DESK-034`, `FETCH-006`,
  `RUN-028`, `RUN-029`, `RUN-030`, `BUILD-006`, `BUILD-078`, how a dump is read (`ADB-009` too),
  `GIT-002`, `HELP-004`, `DSGN-020`, `DSGN-034`, `DSGN-165`, the header of `delphi_read` and the
  backup line of an edit batch. `BUILD-011` is gone: `BUILD-006` says how to count the deployed
  files. The note of hidden entries with a single reason is that reason, without the `LIST-012`
  header that repeated the count.
- A capture that travels in the answer no longer carries `inlineImage` and `inlineBytes` (the
  image is attached), `screenshotBytes` goes only with a file the agent has (`out=`) or will
  download, and `inlineScale` has three decimals: with fifteen, one ended up in the name of a tool
  an agent called (`delphi_fetch_372093023255814`).
- `delphi_search` with `context` sends each line once: when two hits of a file are close, the
  lines between them go in the first hit's `after`, and the second's `before` starts after them.
  Simulated on a week of an agent's searches: 1.3 % of all the text this server sent it, and not
  one line lost.
- `delphi_diagnostics` says so when every error of a file is `E2250` (`errorsNote`, `LSP-055`).
  The compiler says that of a call whose argument does not compile - an anonymous method given to
  `TThread.Queue` or `TTask.Run` -, and when the cause is a unit this one uses that does not compile
  in its interface, the root is not in this file's answer. An agent got 1,145 of them while editing
  several units at once, none with its root. `delphi_build` of the project, or `delphi_diagnostics`
  of the units it uses, shows it.
- `delphi_move` to a destination that does not exist is a rename and takes no copy to the trash
  (to undo it, move it back), as the operating system and `delphi_changeset` do; a move into a
  folder that exists still copies the source first. Moving 10 GB meant copying 10 GB first, and
  the agent left the server to do it.
- `delphi_build` with more than 50 hints says it: `hintsNote` (`BUILD-080`) gives how many of
  how many, and that `out=` writes the whole log or `files=` keeps those of some files.
  `hintsTotal` alone did not say it, and an agent rebuilt to find out whether the nine missing
  were its own.
- `BUILD-050` (a path the build reads outside what it may read) names the folder of THIS
  machine's IDE library that ends the same, when there is one: a project made on another machine
  named the components folder of an older version, and here the same `...\Source` hung from the
  folder of the newer one.
- `RUN-020` (the desktop of a host this workspace may not see) adds that the workspace may still
  reach that host through PAServer: `target=Deploy` and `remote-run` work there.
- When adb fails without a word (`exit=255` after wireless debugging switched itself off), the
  refusal is `ADB-037`, and the server asks adb `get-state` for that device right after and says
  what it answered (`ADB-038`): a failed capture and a lost connection read the same before.
- A batch entry refused because its anchor appears twice (`EDIT-015`, `EDIT-077`) says when it
  appears once in the file as it was before the batch: the other copy was written by an earlier
  entry, and `occurrence: 1` chooses the one you read.
- `WS-005` and `WS-006` name the parameter that brought the mask (`pattern`, `exclude`, `files`).
- `delphi_desktop command=windows`, the old name of `overview` that was still accepted without
  being announced, is refused like any unknown command (`DESK-011`, which now says that the list
  of windows comes in `windows` with every capture). An agent that asked for that list opened the
  activities view of a Linux desktop.
- The description of `out` of a capture (`delphi_designer preview`, `delphi_desktop`, `delphi_adb`)
  says that the image also comes in the answer unless `inline=false`. An agent read "Empty = it
  travels as inline says" as "with out=, nothing travels in the answer".
- In fragment mode (`delphi_edit`, `delphi_textedit`, a batch entry, a `delphi_changeset` stage),
  `new` may carry line breaks: the line is split there. To add a line after a line of thousands
  of characters, `fragment` is its end and `new` that end, a line break and the new line;
  `fragment` itself is still one line (`EDIT-004`). An agent edited a Markdown file whose table
  rows were that long with its own editor, outside this server.
- A rename by `delphi_move` says that nothing was copied to the trash and how to undo it
  (`MOVE-028`).
- The refusal of a parameter that does not go with a mode (`LIST-015`, `PAS-051`, `DSGN-047`...,
  every tool with several modes) and of a field an entry does not have (`EDIT-012` of `edits`,
  `items` of `delphi_designer`, `columns` of `delphi_db`) names all of them at once, as
  `SYS-015` does: each one left out cost another refusal. When no mode takes them all, it says
  which mode each one goes with (it said it of the first only).

### Fixed

- The windows note said the rectangles were "in pixels of THIS capture", which read as the image
  in the answer. They are desktop pixels, the ones a gesture takes without `frame`, neither those
  of the scaled image nor those of a crop. It says so now.
- A good capture could be refused as `crc error`: a crop failed (`CAPT-008`) and a whole capture
  came as a download link instead of in the answer (`CAPT-009`). The PNG reader of the VCL reads
  the image data in pieces of 65,535 bytes and stops as soon as it has every row; when a data chunk
  is longer than that and its last few bytes fall in a piece of their own, it takes the next four
  bytes of data for the chunk's checksum. A PNG of `gnome-screenshot` has a single data chunk, so
  about one image in ten thousand hit it, and with a screen that did not move the same capture
  failed five times in a row. The server now splits such a chunk into pieces of 65,535 bytes or
  less before reading - the same compressed data, after checking its checksum, so a damaged PNG
  is still refused - and the desktop node writes its own captures that way.
- `CAPT-008` was answered as `INVALID_PARAM`, as if the agent had sent a wrong parameter; it is
  `INTERNAL` now.
- On a Linux target, `delphi_desktop key` read `code` as a Pascal number, which takes a sign, `$`
  and `x`: `$1B` (Escape among Windows virtual keys) pressed evdev 27, which is `]`, and `+5`
  pressed key 5. Only digits are a code now; anything else is a key name or is refused
  (`DESK-014`). The same was fixed for Windows targets in 1.29.
- The description of `maxwidth` in `delphi_desktop` and `delphi_adb` said "divide what you measure
  on it by the answer's inlineScale", while the note that comes with every image says "never
  divide or add yourself". An agent read the description and went on to send gestures with
  coordinates worked out by hand. Both now say to pass the image's `frame`; the division stays
  only in `delphi_designer preview`, which has no gestures.
- The schemas of `delphi_search`, `delphi_list` and `vault_search` listed `root`, `query` and
  `pattern` as required, while the server also takes them by an alias (`path` for `root`). A client
  that checks calls against the schema refused calls the server would have accepted: 101 in one
  agent's week, 42 of them with `path`. A required parameter that has an alias is no longer listed
  as required; the server still asks for it, and its description says so.
- `delphi_styles lint`: if looking for the styles that FMX shadows had failed, a style that loads
  would have been reported as not loading, and what FMX ignores in it would have been lost. Now
  what FMX ignores comes first, and a failure of that look is not taken for a failure to load
  (measured with a converter forced to fail there: before, an error and no ignored line; now, the
  ignored line and the load).
- The desktop node on Linux sent a `scroll` to the wheel device without waiting for the desktop
  to resume that device, when it was not the pointer: its events would have been dropped and the
  answer would have said it scrolled. It now waits for it, up to two seconds, and otherwise says
  so. Found reviewing the node; not seen in the field.
- `delphi_workspace` listed a library folder that is also a root under `readableExtra`, whose note
  says writing tools never enter it. An agent took a root it had been given for read-only and
  stopped. What is a root, or inside one, no longer appears there: it is in `roots`.
- The `(+N registered subfolders)` counter of `readableExtra` was wrong when the library
  registered a folder after some of its subfolders: it set another folder's counter to zero and
  dropped the subfolders it took in. Taking that root out of the list moved the zero onto a real
  counter, and a component folder went from `+3` to `+1` with the same library. The counter now
  adds what each folder takes in, whatever the order.
- The startup log named the workspaces and not what it loaded for each, so a root added to
  `settings.ini` after the server started looked the same as a root the server had dropped. Each
  open workspace now has its own line with its roots and its read-only roots; a closed one keeps
  only its warning.
- A PAServer profile with a dot in its name (`windows-13.2`, as the IDE lets you name one) was
  listed by `delphi_paserver command=profiles` and refused by every tool that takes a profile
  (`PAS-015`). paclient writes and finds `<name>.profile` with the dot, so the name rule now takes
  a dot inside the name - not first or last: Windows drops a trailing dot from a folder name, and
  the profile's SDK folder would be another profile's. `delphi_config set-profile` pins such a
  profile the way the build takes it.
- `settingsChangedNote` (`SYS-001`) of `delphi_workspace` said to restart the service with
  `sc.exe` also when the server runs in the tray or from a console; it now says how this process
  restarts. `delphi_help command=conventions` says that `settings.ini` is read once at start-up,
  and how to tell an edit that is not loaded yet from one that does not grant what was asked.
- `delphi_designer check-binding` and `lint`, and the warnings after a form edit, could judge with
  the class table from before the last change in the library source (it answers while the new one
  is built, at most once every ten minutes) and said nothing: a `RegisterFmxClasses` just added came
  out as "no unit of the installation registers that class". They now say so (`DSGN-205`, and
  `tableNote` in check-binding).
- `delphi_edit adduses` rewrote a compact uses clause one unit per line when its only comment was
  the one after the `;`: 22 lines of diff to add one unit. The new unit now goes after the last
  one, which keeps its comment. `removeuses` rewrote such a clause too once a comment was inside
  it; it now removes a unit in place from a clause with `//` comments: the `//` at the end of a
  line goes with the unit when it is the last one there, and a line left without units goes.
- `EDIT-127` said that the app dies creating the form for properties the IDE's form reader does
  not load because the package installed in the IDE is older than its source: a program compiled
  from that source opened the form. The reader loads the installed packages; when the class table,
  read from the library source, publishes a property the reader says the class does not have, the
  answer says so (`DSGN-206`: in lint, after an edit, and in preview as `ignoredPackageNote`), and
  `EDIT-127` says the app dies when it is built with the classes the IDE has installed.
- `delphi_config remove-searchpath` did not find a folder written another way than in the project
  (`N:\\X` against `N:\X`, or with a trailing backslash) and answered `CFG-022`, and
  `add-searchpath` added it a second time. Both now take an absolute folder without macros as the
  same entry when Windows normalizes the two to the same path; a relative one, or one with
  `$(...)`, is still compared as written.
- `PROJ-004` of `delphi_projects` sent to the `vault_*` tools also in a workspace that has none;
  it now says so only where they are.
- `delphi_desktop key` on Linux refused an XKB name that is not the main one of its key:
  `Page_Down` gave `NODE-011` ("no key named") because the keyboard map calls that key `Next`. The
  name is now asked of libxkbcommon, and any name of the key is pressed.
- An `old` of one line copied with its final line break was refused (`EDIT-013`: "send it as it
  is"); it is that line now, also with `toline` and in a `delphi_changeset` stage. With an empty
  `new` it is still refused, with how to delete the line.
- The desktop node wrote the scale in its messages with the decimal comma of a Spanish desktop
  (`scale 1,25`); it now writes a point, like the server.
- `filesNote` of `delphi_build` and `EDIT-140` said "1 hints", "(1 lines)" and "1 times".
- `logfileNote` of `delphi_build` said "this build's whole msbuild log" also when msbuild left no
  log and the `out` file held its console; that case now says so (`BUILD-082`).
- `delphi_diagnostics` of a unit in a subfolder of its project gave errors the build does not
  give when a unit it uses, named in the `.dpr` with its path (`UProv in 'Sub2\UProv.pas'`), had
  an old copy next to the project or next to the unit (`E2003` for what only the new one has). Such
  a unit is linted with settings of its own, because with the project's the engine publishes only
  its errors, and those settings do not carry the `.dpr`'s map of units. Its errors now come from
  an engine with the project's real settings, which applies the map; its warnings and hints, as
  before. The two lints run at once.
- `delphi_config set-profile` refused a profile for Win32 and Win64 (`CFG-012`: "compiled and run
  on this machine") while `BUILD-058` sent a Win64 `target=Deploy` without one there, and `view`
  said `needsProfileForDeploy=false`. The IDE's own deploy target asks every platform but Android
  for a profile (a Windows Store package aside), and a Win64 project deploys to another Windows
  through one. `set-profile` now pins a Windows profile on a Windows platform (one of another
  system is still refused), and `view` shows the profile of the Windows platforms too.
- A package whose `.dproj` does not say `AppType=Package` - the source is what makes it one - had
  its `.bpl` and `.dcp` folders left to the IDE's defaults, which are outside the roots. The build
  now supplies them inside the project, as for any package.
- `delphi_db`: a key nobody reads in an entry of `filters`, `values` or `aggregates` is refused
  with all of them named, before anything runs. It was ignored, and a misspelt key in a filter of
  an `update` or `delete` would have touched more rows than asked.
- Dates and times in answers and in the server's log were written with the separators of the
  machine's regional settings; they now use fixed ones (`2026-11-30 23:48:00`).
- `delphi_desktop type` on a Windows target sent a tab as a character that moves no focus; it is
  the Tab key now, as on Linux, and any other control character is refused before anything is
  typed (on Windows a backspace would have deleted).
- `delphi_changeset move` refused a rename that only changes the case of a name (the destination
  "exists": it is the same entry), and its `preview` and commit said so too; `delphi_move` did it.
  It renames now.
- The descriptions of `frame` and `maxwidth` in `delphi_adb` said "tap" when they go with every
  gesture; `delphi_adb` and `delphi_desktop` now share them.
- Seventeen more messages said "1 edits", "1 files" or "1 days" (`EDIT-018`, `CHSET-029`,
  `RENAME-019`, `READ-001`...); they say it in the singular now.
- `delphi_desktop key` took `esc`, `return`, `win` and `back` on a Windows target and refused them
  on Linux; they work on both.

## Earlier versions

Each earlier line is kept whole, entry by entry, in `docs/changelog/`:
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
