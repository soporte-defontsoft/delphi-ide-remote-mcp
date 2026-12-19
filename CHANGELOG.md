# Changelog

All notable changes to this project are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/) and the project adheres to
[Semantic Versioning](https://semver.org/): MAJOR.MINOR.PATCH, where MINOR
adds tools/capabilities and PATCH fixes. The server reports its version in
the MCP `initialize` response (`serverInfo.version`).

## [Unreleased]

### Added

- `delphi_designer set prop=ClassName` gives a component another class of its own class line - one that
  descends from its class, or one of its ancestors, as the source declares them - and keeps its name, its place
  among its siblings, its children and its properties: its line in the form, its published field in the unit
  (in place, or out of a shared declaration to one of its own), the new class's unit in the uses and the
  units its selection editors ask for (what the IDE adds to the uses when it saves the form: `TFDCustomQuery`
  -> `TFDQuery` brings `FireDAC.DApt` and `FireDAC.Stan.Async`), as `insert` does, and its block as the IDE's
  writer stores it for the new class. Asking the editors loads the IDE's design packages: about 2 s more on
  the first change of a form with only standard classes, nothing after it. What would be lost is judged
  by the IDE's own form reader: what it skips with the new class and did not skip with the old one, in any
  component of the form; then nothing is written and the answer lists it (DSGN-256), as it does when the
  reader loads its children outside it (DSGN-258). A class of another line is refused (DSGN-268) with the way
  to get there - insert the new component, move the children into it with `set parent=`, delete the old one:
  `TEdit` -> `TSearchBox` (which descends from it) and back work, `TButton` -> `TBitBtn` (siblings under
  `TCustomButton`) does not; the cases that kept turning up in review - pages, children the new class cannot
  hold, references of another class, a `TabOrder` written for a class that has none - were all classes of
  different lines. A control changes only to another control and a non-visual component to another
  non-visual one; the form itself, an inherited component and one inside a frame are refused. In `items`, a
  batch of class changes only (each component once) is judged in one load of the form, as the IDE loads it
  when its text changes: six labels of a form from the field, from `TLabel` to a class of their own, in
  2.4 s. A batch that mixes class changes with other entries is refused.
- `delphi_designer check-binding` judges the class of each component's published field, which the README
  listed as not solved: a field declared as another class than its component's is listed in
  `fieldsOfAnotherClass` and the form is no longer `clean`; `lint` and the warnings after every write of a
  form - `delphi_edit` included - say it too. The IDE asks to correct such a declaration when it writes the
  form, also when the field is of an ancestor ("Field FormMain.Rectangle3 should be of type
  FMX.Objects.TCalloutRectangle but is declared as TRectangle"); the compiler does not look at the form, and
  the form loader puts the component in its field without checking its type, so with a class of another
  line the code reads another class's memory. That is the path left for a class the class change refuses:
  changing it by hand. When the interface uses of the unit lacks the component's unit, the warning names it
  and how to add it (`adduses=... section=interface`), or to move it when it is in the implementation uses,
  as `insert` says: the IDE does not clean up a uses clause, and a class of another component can live in
  another unit. A class the designer table does not know (a project's own, a frame)
  is not judged; the 428 text forms of the Samples with their unit list none.
- `delphi_config add-unit` takes a `.rc` file, as the IDE's Project > Add to Project does: the
  `{$R 'X.res' 'X.rc'}` directive after the program's header in the `.dpr`, and its `<RcCompile>` item in the
  `.dproj`, which is what msbuild compiles (the directive alone gave E1026). `remove-unit` takes both out; a
  package is refused (`CFG-163`), and so is a `.rc` whose path has a quote, which the compiler reads in `{$R}`
  only up to the first one (`CFG-174`), and so is one whose `.res` - msbuild compiles every `.rc` to a `.res`
  with its name in the project's folder - would be the project's own `.res` or another `.rc`'s, which one would
  overwrite without an error (`CFG-175`). Measured against a project the IDE saved after adding a `.rc`: an agent
  could not put a resource script into a build at all.
- `delphi_config add-unit` takes several files at once in `paths`, each a `.pas` or a `.rc`, written under one
  lock and all or nothing: when one fails, none is added (`CFG-166`). Preparing a dataset took 26 calls in a
  row, and two in parallel would have overwritten each other's `.dpr`.
- `delphi_config add-resource` / `remove-resource`: the IDE's Resources and Images. `path=` a file goes into
  the executable as a resource - its `<RcItem>` with `name=` (the next free `Resource_<n>` if none) and
  `value=` (its type, `RCDATA` if none), `{$R *.dres}` after the program's header and its deploy entry in the
  active configuration and platform, as the IDE writes them (measured against two projects the IDE saved, one
  adding a file and its twin removing it). Removing the last one leaves the directive's line empty, as the IDE
  does; `remove-unit` of a `.rc` now does the same, measured the same way. An agent could not put an image or
  a data file into an executable.
- `delphi_desktop`: every gesture says whether the screen changed. The node compares its capture before the
  gesture with the one after it, on the target, so no extra image travels: `screenChanged` and, when it did,
  `changedPixels` and `changedBox` (`x,y,w,h` in desktop pixels, which `region=` takes). Of 2,936 taps from the
  field, 3 % repeated the one before, and a drag cost 11 minutes before anyone knew it had done nothing. The
  Linux node reads its captures with a PNG pixel reader of its own (the RTL's zlib and the format's five
  filters), checked against the VCL's reader in the unit tests.

### Changed

- `delphi_designer preview`, `lint`, `layout` and every designer write no longer copy and judge all the other
  forms of the form's folder on every pass of the IDE's helper. They go when the helper says it lacks a class
  (an ancestor or a frame) or cannot load the form without them, as the forms of the project's other folders
  already did. On a real folder of 102 forms, the preview of a small form went from 1.6 s to 0.18 s (8.2 s
  to 1.0 s the first time); a form that does take a class from its folder pays one more pass, about 0.2 s,
  once per call. So a string value that the renderer may not read, in one form, no longer refuses another
  form of its folder that takes nothing from it (`DSGN-183` says so), nor does a damaged form next to it;
  when the forms of its folder were needed and the renderer failed with them, the form comes back drawn
  without them, with `DSGN-269` (a write is judged with them: see the fix below). A form alone in its folder
  pays no second pass.
- `delphi_references` and `delphi_rename_symbol` (and `delphi_designer set prop=Name` on the root of a form)
  of a unit on a LOCAL disk no longer look for the projects that compile against its folder in NETWORK
  roots: they read every `.dproj` of every root, and with a NAS as a second root a references call took
  69.5 s (205 s the first time) and a rename preview 70 s; now 0.8 s, 2.9 s and 1.4 s. The answer names
  the roots it did not look in (`skippedRoots`, `LSP-057`; a warning in a rename, never a blocker), and
  the new `allroots=true` looks there too. A unit in a network root is looked for everywhere, as before.
- A read or a write in a local root no longer asks the network for the roots on other drives: the gate that
  checks the path really is inside a root resolved every root on the way, so a session whose network root
  (a NAS behind a VPN) comes before its local one paid a round trip on every call - measured, 13-15 ms ->
  1.3 ms a read; seconds with the NAS down. A network root is resolved only for a path on the network, as
  the other gates already did.
- A walk of a folder tree lists each folder once. `delphi_list`, `delphi_search` and every walk that
  looks for files (the project of a unit, the units of a project, `delphi_package`...) asked Windows for a
  folder's contents once per mask and once more for its subfolders, then once per entry to know whether it
  was a link, and once per subfolder for its real path when a vault is declared: on a network share each
  question is a round trip (26.7 requests per folder, measured on a NAS over a VPN). One enumeration per
  folder now gives the files, the subfolders and which entries are links (by the reparse tag the listing
  itself returns, so a OneDrive folder is not asked once per file); a mask is matched by the same
  matcher as before and the rule for links does not change. Measured with `delphi_list pattern=*.dproj`
  over the same tree: on a local disk 0.86 s -> 0.18 s warm and 14.2 s -> 6.8 s cold; on a NAS share
  124 s -> 75 s and 81 s -> 37 s. Looking for the project of a unit no longer walks again, at each level
  it climbs, the folder it walked at the level below.
- A form's lint, and the warnings every write of a designer file returns, say the same warning once. A
  property that a class does not publish, in every component of that class, was one entry per line: 28
  identical entries, about 12 KB, in every `delphi_designer set` answer on a form from the field. It is
  now one entry that says how many lines and which (`6 lines (38, 39, 40, 41, 42, 43)  ->  <warning>`; the
  first 30, then how many more); a warning on a single line keeps its line and its text, as before. The
  count in the lint's headline (DSGN-038) is of these entries, and says so.
- Writing to a big form through the designer is several times faster. Classifying the lines of a form
  compiled a regular expression for every line (`TRegEx.Match` with the pattern as text compiles it on
  each call): ~170 ms for a frame of 8,700 lines, and one designer write classifies the form ~27 times.
  Each pattern is now compiled once per pass. Within one call, too, the string literals of a sibling form
  are judged once (they were judged again on every pass of the IDE's helper), and the files the helper
  read are read and hashed once before writing (once per pass before). Measured on a frame of 747
  components: `delphi_designer insert` with properties 12.3 s -> 2.7 s on a local disk and 15.7 s ->
  8.5 s on a NAS; `set` 7.8 s -> 1.7 s and 10.5 s -> 5.8 s. Every tool that reads a form gains from it
  (lint, tree, get, layout, preview, `delphi_edit` of a form).
- On a network share, a designer write asks the share less. A string literal of the form being written that
  looks like a file name (`'Dto. 1'` has an extension, for Windows) was looked up next to the form on every
  pass of the IDE's helper, the repeated ones too: 400-450 ms per pass on a frame from the field, on a NAS over
  a VPN (16 ms on a local disk). Within one call each one is now looked up once; a file that is then copied
  for the helper is still read through the read gate when it is copied. Measured on that frame: the lookups
  of a pass 450 ms -> 300 ms the first time in a call and 0-16 ms after it.
- `delphi_references` and `delphi_rename_symbol` look for the name in the form files several times faster.
  Every line of every form of the root went through a regular expression compiled again for that line (the
  same trap as the designer's, above): measured on a root with 20 forms and 42,121 lines, reading them took
  16-32 ms and the regular expression 9.3 s, nearly the whole call. It is now compiled once per call.
  `delphi_references` of a handler with two uses 9.9 s -> 0.3 s; of a class with 206 uses 20.5 s -> 11.5 s
  (what is left is the engine, one question per use); the answers are the same, byte for byte.
- `delphi_designer set` with `items` judges the whole batch in one load of the form when that gives the same
  result as one entry after another. Each entry cost two passes of the IDE's helper (its writer with the value
  and without it), most of the call: 13 s per entry on a virtual machine, in a report from the field. Now a
  batch costs two passes, and it is accepted only if no entry changes anything but its own properties - nothing
  in other components, nothing else in its block -; otherwise the batch falls back by itself to one entry after
  another, as before (one try more, about 1-1.5 s here). Measured on a frame of 747 components: 8 entries
  10.1 s -> 3.2 s; on seven batches of that form the file came out byte for byte the same as with the previous
  build.
- A batch of class changes (`set` with `items` of `ClassName`) reads the unit once per new class for its `uses`,
  not once per component, and changes the published fields of all of them in one read of the unit when each
  has a declaration of its own (one shared, `A, B: TLabel;`, still goes on its own). Measured in two steps on a
  unit of 13,500 lines, each against the build before it in a run of its own (so the two do not chain): 60
  changes 2.26 s -> 1.27 s (the `uses` once, and the line readers below), then 1.16 s -> 0.85 s (the fields in
  one read).
- The readers of a form's object, property and event lines compile their pattern once per pass where they still
  did it per line (the lint, `check-binding`, the style lookups, the rename of a form's root, the impact of a
  delete or a rename). Measured against the previous build on an FMX form of 8,011 lines: `lint` 1.24 s ->
  0.83 s, `check-binding` 0.29 s -> 0.17 s, `set` 1.82 s -> 1.43 s.
- Copying, merging and the other walks that touch each entry of a tree (`copy=true`, the trash, the test
  runner's snapshot) no longer ask the disk whether a plain file is a folder: the listing already says it is
  neither a folder nor a reparse point, and on a network share each question is a round trip. Whether an entry
  is a link is still asked when it is used, as before. Telling whether a name is an identifier (the lint and
  some fifty other places) no longer compiles a regular expression on every call.
- Inserting a routine into a big unit (`delphi_edit` with a `procedure` or `function` header, and the
  `insert` modes) grew with the square of the unit: each inserted header counted the lines from the start of
  the file once per routine body. Measured on a unit of 30,000 lines: one routine 1.62 s -> 0.05 s, five
  7.76 s -> 0.05 s.
- The build gate read and judged an included file again for every unit that includes it: 500 units sharing a
  large closure of `{$I}` files 3.19 s -> 1.02 s.
- Every `$(VAR)` the build gate or `add-searchpath` judges read the account's variables from the registry and
  built an environment block: a `.dproj` with 200 undefined references, `add-searchpath` 1.17 s -> 0.04 s;
  2,000 in a build, 27.3 s -> 3.8 s. Now once per call.
- `delphi_styles lint` compiled its pattern for every line of every `.pas` of the project it reads, and
  `delphi_symbols` of a folder six patterns for every line of every interface: on 144,000 lines, the lint
  1.91 s -> 0.54 s; `delphi_symbols` of this server's source folder 0.34 s -> 0.06 s.
- `delphi_designer set items=` parsed the form text again for every entry of a batch, and most of those parses
  were of the same text each time - the form before the gesture, the judge's one answer for the batch, the form
  as already set, and a second composition that read the very texts of the first. Each text is now parsed once
  per write: on a form of 1,000 components, a batch of 40 entries went from 323 parses to 86 and from ~7 s to
  ~4 s (0.13 s -> 0.05 s per entry). What it writes is byte for byte the same.

### Fixed

- `delphi_styles set` of the `StyleName` of a part (`child=`) renamed the part but answered that it had
  renamed the whole style, warning about `StyleLookup` entries that were in fact intact; and it checked the
  new name against the file's styles instead of the style's parts, so two parts of one style could end up
  with the same name. It now says it renamed the part (`STYLE-083`: the control that uses the style finds its
  parts by that name) and refuses a name another part of that style already has, at any level of it, as FMX
  indexes them (`STYLE-084`); `insert` asks the same (`STYLE-076`: it looked only at the new part's siblings,
  and a part could hide one the control uses). Renaming a style now also says when FMX would not return it by
  its name (`STYLE-082`), as `set`, `insert` and `clone` already did.
- `delphi_designer delete` of a component whose field shared a declaration written over several lines
  (`edA,` / `edB: TEdit;`) refused the last name of the list (`DSGN-099`) and left a line of blanks for the
  first; it now takes the name out as a class change does.
- `delphi_config add-resource` left the lines of its deploy entry in CRLF in a project file written in LF.
- `delphi_designer` with a command it does not have listed the valid ones without `flatten` (`DSGN-001`), which
  works since 1.32: that list was written by hand. It now comes from the table that judges each command's
  parameters, as `delphi_config`'s already did (`CFG-084`), through one helper for both; the other tools' lists,
  measured against their tables, were complete. Found by Mistral 5 Nano Preview through Hermes, in the full test
  of the 1.35.
- `delphi_help command=conventions` (rule 11) says what `"ok": true` means: the tool did its job and answered,
  not that what it found is good - a failing test run is ok with `result` "fail", a changeset preview with
  operations it cannot apply is ok with `unresolved` above 0. Mistral 5 Nano Preview asked it twice in the full
  test of the 1.35, once for each.
- `delphi_desktop type` with only one of `x` and `y` ignored it and typed wherever the focus was; it now says it
  needs both (`DESK-013`), as `delphi_adb type` does.
- A form whose unit had, in its implementation `uses`, a unit its components need stopped compiling the first
  time the IDE saved it (`E2004 Identifier redeclared`), and `delphi_designer lint` and `check-binding` said
  CLEAN. On save, the IDE adds to the interface `uses` the units of the whole class line of every component
  (`FMX.Controls.Presentation` for a `TButton`; `Data.DB` and `FireDAC.Comp.DataSet` for a `TFDMemTable`)
  without looking at the implementation; measured in the IDE. Now:
  - `delphi_designer insert`, a class change and `flatten` add those units too, and move one found in the
    implementation to the interface (`DSGN-272`). If the clause cannot take them, the component is still
    written and the answer says so (`DSGN-271`);
  - `check-binding` (and the lint) lists in `unitsTheIdeAdds` the ones the IDE will add, and in
    `unitsTheIdeRedeclares` the ones in the implementation, which make the form not clean;
  - `delphi_edit adduses` without `section`, in the unit of a form, puts there the units its components need
    (`USES-029`); the others still go to the implementation, in the same call and all or nothing.

  A clean `check-binding` now says how many units the IDE will add (`DSGN-273`).
- A `.dproj` renamed or copied without its `.dpr` stopped building (`E1026 File not found: 'X.res'`), and
  nothing pointed at the cause: msbuild names the resource and the binary after the `.dproj`, and
  `{$R *.res}` in the main source asks for the `.res` of its own name. `delphi_move` now says so when a
  `.dproj` ends up with another name than its main source (`MOVE-029`), and so does a build that fails in
  that state (`projectNameNote`, `BUILD-085`); `delphi_config save-as` renames a project whole.
- `delphi_designer set` with `items` of several entries on the same component: the `alsoWritten` of one
  entry listed what a later entry set (a `Tag` under the entry that set `Text`), and the note counted
  entries as components. Each entry now says what it did, and the note counts components.
- `delphi_designer set prop=ClassName` of a field declared in a list over several lines (`A,` / `B,` /
  `C : TLabel;`, as a project writes 71 names by hand): the last name, with others left in the list,
  was refused (`DSGN-264`); a name taken out of the list left its line blank with only its indent; and a
  batch named only the first field it could not rewrite. The last name now leaves the list too, an
  emptied line goes, and a batch names every field it cannot rewrite (`DSGN-274`).
- `delphi_create` in a virtual drive the session does not serve (`srvz:\X`) answered that the path was
  relative (`GUARD-021`), or that a standalone unit needs an absolute folder (`CREATE-002`); it now says
  that drive is not one of this server's and names those that are (`CFG-006`), as `delphi_move` does.
- `delphi_designer` writes of a form whose block was ordered by hand (an `Align` before its `Top`): the
  component the IDE realigned could come out with the same property twice, the old line and the new, and
  `othersWritten` naming a line that was not there; the lint said CLEAN. The inserted line and the replaced
  one fell on the same spot and the second overwrote the first.
- `delphi_designer set parent=` of a component with `Align = alClient` into a parent of another size kept
  its old size, `Explicit*` and `DesignSize`, while its children took the new one: a child bigger than its
  parent. The moved block now takes the lines the IDE writes for it, from the same judgement.
- `delphi_api`: a slow login of one API made every other API wait for it (one lock for all of them; measured,
  11.5 s with a login of 12 s). The lock is now per login; two requests of the same login still log in once.

- The jail and a folder that tells upper case from lower case (NTFS lets a folder be marked so with
  `fsutil file setCaseSensitiveInfo`, without admin rights on one's own folder; WSL creates its folders that
  way): inside it `Root` and `root` are two folders, and the jail compared paths ignoring case, so with a
  root `...\Root` an agent could create, read and list `...\root`, a folder outside its roots (measured, also
  in the production build of before 1.34.0). Where a root and a path differ only in case, the server now asks
  Windows whether that folder tells them apart, and if it does the path is outside, once per folder and
  call (asked per file, a tree of 3,000 sources with its root written in other case took 40 % longer). A
  network path is compared as before: measured, a Windows server does not even open such a folder over SMB.
- The build gate in such a folder: it remembered what it had judged by the path ignoring case, so an
  innocent `A.inc` judged first hid `a.inc`, whose `{$I}` named a file outside the roots, and a unit `B.pas`
  hid `b.pas`, a link to a source outside them; the compiler read it and quoted it in its errors (both
  measured). The gate now tells such files apart by their exact path (the include closure, the files of the
  project's tree, the search path, the main sources and the `#include` of a `.rc`).
- A `<MainSource>` that is not a `.dpr` or a `.dpk`, or a `DelphiCompile` item whose `Include` is not one,
  built: the compiler compiles it all the same, and what it names with `in` was judged by nobody - measured,
  `uses U in '<outside>'` in a `MainTst.pas` compiled and the error quoted the outside file (already in
  1.34.0). The build is now refused (`BUILD-084`); the IDE never writes either.
- `delphi_move` of `a.txt` to `A.txt` in a folder that tells case apart, with both files there, was taken
  for a change of case and ended in Windows' error 183 (`EDIT-106`); it is now the destination that exists.
- `delphi_move` renaming a `.dproj` in its own folder said in `MOVE-023` that two of its paths now led
  somewhere else: its output folders, written `.\$(Platform)\$(Config)` as the IDE writes them, compared as
  text with the same path without `.\`. Paths are now compared by where they lead; the same held for a
  `{$I .\Defs.inc}` in a unit renamed in its folder.
- `delphi_designer set parent=` answered `line` and `endLine` of the block before the IDE's order and the
  other components' changes moved it (29-53 for a block at 29-45), and `othersWritten` named the moved
  component itself; its own lines now go in `loadWritten` / `loadRemoved` (`DSGN-270`).
- `delphi_search` read a file whole when its size could not be asked (the 8 MB cap took it as 0); it is now
  skipped as unreadable (`SEARCH-003`). The preview of a `copy=true` counted a file link's own size, not
  what is copied.
- `STYLE-081` says that a lookup in `lookupsWithoutStyle` may be defined in one of the unreadable files.
- The second pass of the IDE's helper without what the call remembered did not check the time left, as the
  pass for what was missing does since this version: it could start with milliseconds left, and its timeout
  became the whole answer.
- `delphi_search` read a symbolic link to a file of 15 MB whole: its 8 MB cap measured the size of the link
  itself (0). The cap, and the 16 MiB budget of the forms that go to the IDE's helper, now measure what is
  read, following the link.
- `delphi_styles lint` of a folder failed whole with `SYS-027` when one `.style` was held open by another
  process, and the findings of all the others were lost. That file now comes in `unreadable` with the error
  its reader raised (`STYLE-081`, and `clean` is false); the rest is linted.
- `delphi_create` of a project in a folder so deep that only some of its files fit in the length the server
  writes refused with `GUARD-028` and left the ones before written: half a project. Every file is now judged
  before the first is written, and the folder is not created when the answer is no.
- An entry of `edits` with both `atline` and `occurrence` wrote at `atline` (it is explicit) and said nothing
  of `occurrence`; the answer now says so (`EDIT-145`), with the line it used.
- A `.rc` or an `.ini` in ASCII that gets its first accent, or that is born with one, was written in UTF-8
  without BOM, which their readers do not read: measured, msbuild compiles a project's `.rc` with brcc32 and
  the accent came out broken in the `.res`, and `GetPrivateProfileString` (TIniFile) read it broken too (with
  a BOM, brcc32 does not compile and the `.ini` loses its first section). They are now written in the
  machine's ANSI code page; what does not fit there stays in UTF-8, as before.
- With little of its time left, the IDE's helper could start one more pass with a few milliseconds, be
  stopped at once and make that failure the whole answer, losing the form already drawn (and, since a write
  is judged with what its form needs, the write's verdict). It no longer starts a pass when what is left is
  less than the pass that just ended took.
- `delphi_move` of a path ending in a separator judged a link by where it points, not by where it is: with a
  folder of a root that is a junction to a place outside the roots, and inside that place a junction back
  into the root, `path=<root>\j\back\` passed the gate and the move took the junction `back` out of the
  outside folder (measured, also in 1.34.0; without the separator it was refused, GUARD-038). The judge of
  an entry - the real path of its folder plus its name - now takes the entry the same with or without the
  separator, for every caller: three gates did not drop it and seven callers did it by hand.
- `delphi_paserver remote-run exe=` judged the project's own binary by the name of the server's binaries (the
  project name plus `.exe` or nothing): with an `OutputExt` (`bin` on Linux64) `exe=App` passed although the
  project deploys no such file, and `exe=App.bin`, its binary, was refused. It now names it as the default
  `exe` does (the project's `OutputExt`, `lib` prefix and package suffix).
- `remote-run`'s `kill` and `output` took a job id in capital letters, which the server never writes: on a
  Linux target `<ID>.out` is not `<id>.out`, so `output` found nothing and `kill` killed nothing. A job id is
  now the lowercase id the server gave, and the running jobs are looked up exactly.
- `delphi_workspace` counted as waiting mail the files in any folder of the mailboxes, also one that is no
  agent's mailbox (`mi agente`, whose box would be `mi-agente`) and that nobody reads.
- The line ending of a text with no line break at all is "none (CRLF when one is written)" everywhere, as
  `delphi_read` says: the preview of a `delphi_changeset` create and the answer of `delphi_edit` said CRLF.
- A `.dpr` that starts with `package` is a package (dcc builds it into a `.bpl`): `delphi_edit adduses` wrote
  the unit into its `contains` and said it was in the program's uses, and `insert` put a routine after its
  `contains`. Both now answer as for a `.dpk`.
- `delphi_config remove-unit`, `remove-searchpath` and `remove-project` with a network path as the project
  writes it (`\\host\share\U.pas`) were refused at the door as a foreign network path, although that entry
  is what the project says and is never opened; the floor of the gates already let it through.
- `delphi_config remove-searchpath` and `remove-deployfile` found an entry only as it was written: one the
  project lists by its 8.3 short name (`C:\PROGRA~1\Lib`) was not found by its long name, nor the other
  way round, and `add-searchpath` added the long name a second time. Both forms now name the same entry,
  as they already did for `remove-unit`.
- `DELPHI_MCP_TOOLS_PROFILE=full` lost to `[Tools] Profile=` in settings.ini: `full` was also how the
  server marked "the environment says nothing". The environment now wins whatever it says, as for the
  other keys.
- `delphi_designer set prop=Name` (renaming a component) was the only writer of the designer whose answer
  did not carry `lint`, what the form says once written.
- `delphi_config add-searchpath` and the engine's settings did not expand `$(MSBuildProjectFullPath)` and
  `$(MSBuildProjectFile)` in a search path, which the build expands and compiles with.
- Whether an SDK is seated in the SDK Manager was decided by comparing names in ASCII only; it is now asked
  of the registry, as for the profiles.
- `delphi_package` asked the write gate about its destination, created its folder and opened the zip it
  builds beside it in separate steps, outside the write lock: in between, another call could swap the
  destination folder for a junction to a place outside the roots. All three now happen in one step under
  the write lock, as for every writer, and packaging still runs outside it. Measured on a local disk and
  on the NAS: once the zip is open, its folder, and every folder above it, can be neither renamed,
  deleted nor swapped until it is closed.
- `delphi_move copy=true` put its copy in place outside the write lock, on a judgment of the destination made
  before copying: a copy can be big, and in between another call could swap a folder of the destination. The
  copying itself still runs outside the lock, into a new folder of its own; putting it in place - the file,
  or that folder renamed or merged into the destination - now happens under the write lock, with the
  destination judged again there.
- `delphi_designer check-binding` said that a form's inheritance leaves its unit (`TFormMain -> TForm`) while
  the designer table was still being generated, and listed nothing as extra or missing: without the table it
  cannot tell whether the last class of the chain is the installation's. It now says that, with the reason
  (DSGN-267), and to run it again in a moment.
- The IDE's helper reads a form from a stage the server fills with copies of what the form reads, and a
  program is never one of them. That was judged on an earlier look at the file; it is now judged on the
  very bytes that are copied, so a file swapped in between is not copied either.
- `delphi_build target=Deploy` ran a target an agent wrote into the project's `.deployproj` when the `.dproj`
  did not import it yet (a project made by `delphi_create`): the build scanned the `.dproj`, then added the
  import, and only checked what the build reads a second time. Measured with an inert probe: msbuild ran
  the agent's `InitialTargets` with the service's account. The whole scan now runs again after the import
  (BUILD-hazard).
- A `{$I}` inside an included file was not judged: a `.inc` of the workspace that includes
  `C:\Windows\win.ini` compiled, and the compiler quoted that file in its error. Every `{$I}` is now followed
  through the files it brings, judged from the folder the compiler opens it from (the compiled unit's,
  measured: a nested relative include is never looked up next to the `.inc`), and one the compiler finds
  through the project's search path when it is not next to the unit, whatever its extension (measured: an
  `{$I a.txt}` found there, with `C:\Windows\win.ini` inside, compiled) - in every folder of the search path
  that has it, not the first in the project's order: the IDE puts a configuration's folders first, and the
  compiler opened a copy the server had not judged (measured). One without an extension is looked for with
  `.pas` too, as the compiler does (measured: with `foo` and `foo.pas` it reads `foo.pas`). The search path
  includes an `<IncludePath>` or `<UnitSearchPath>` the project redefines after its imports, which reaches the
  compiler (measured: it opened `win.ini` through one).
- `delphi_designer preview` with `style=` copied the style into the helper's stage under the name the agent
  chose, after the server's own files: a style with the name of the list of packages the helper loads
  replaced it (measured: `packages 0/6104` instead of `110/150`). It now goes into a folder of its own.
- `delphi_git push` to a remote that is a folder let that repository's own hooks run: git starts the
  receiving side of a local push in the target repository, with its configuration and its hooks, and drops
  the options the server passes (measured: a `pre-receive` of the target ran). The server now names the
  receiving program for every folder remote, hooks off; a network remote is untouched. A folder remote whose
  name has an `=` is refused (GIT-102: git split the server's option at it, measured), the folder's own
  configuration goes through the same whitelist as the repository's (GIT-103: its `core.alternateRefsCommand`
  ran on a push, measured), and `branch.<b>.remote` and `.pushRemote` must name a remote of the repository,
  with its letter case, or `.` (GIT-101: a path there, or `origin` for a remote called `Origin`, took a push
  without a remote past every check, measured). A folder remote must be the repository itself: for a plain
  folder inside another repository git opens a `<folder>.git` beside it, which the server had not judged
  (GIT-104: the push landed there and ran its configuration, measured). And a repository that defines remotes
  the old way, in files of its `remotes` or `branches` folder, is refused for network commands (GIT-105): git
  uses them without them showing in its configuration or in `git remote`, and a push without a remote went to
  one and ran its hooks (measured).
- The note that says another call is changing a path (SYS-044) named that path with its real drive letter
  in the answers of `delphi_read`, `delphi_search` and the other tools that echo content, and with any note
  attached, the output that passes through untouched (a `git diff`, the anchors of references) was masked
  whole. Notes are now masked where they are written, and the answer is masked before they are attached.
- A rename of a form's root class and a changeset of another call could wait for each other for ever,
  taking every write of the server with them: they took the changeset lock and the write lock in opposite
  orders. Both take them in the same order now.
- `delphi_build` did not judge `DCC_XMLOutput`, where the compiler writes the XML documentation of each
  unit, as an output (measured: it writes there), nor the project's `PlatformSDK`, which the IDE's targets
  import from the IDE's settings folder: it must now be one of the IDE's SDKs for the platform, as `sdk=` is.
  And the server now always passes `PlatformSDK` itself, as a global property that no definition in the project
  can change (empty on a local platform without an IDE default): one under a condition the server cannot
  evaluate, or a `DefaultPlatformSDK` with `ImportEnvOptions=false`, made msbuild import an agent's file and
  run its targets with the service's account (measured). What goes on the line is the IDE's own name for that
  SDK, never the project's text. `DefaultPlatformSDK` and `ImportEnvOptions` are now reserved IDE properties
  (BUILD-019). The output folders are also judged again under the build lock, as the project's other contents
  are, and msbuild gets the ones judged there.
- `delphi_build` ran a project's build event with the service's account when the project's `<Project>` element
  carried `TreatAsLocalProperty="PreBuildEvent"`, and answered that the events had been skipped (measured;
  1.34.0 as well): that attribute lets a project override the properties the server puts on msbuild's command
  line - the emptied build events, `PlatformSDK`, the supplied output folders. `<Project>` now takes only the
  attribute the IDE writes there (`xmlns`; measured on 5,272 project files); any other is refused (BUILD-017),
  in the project and in every file it imports. So is a file that declares an XML encoding other than `utf-8`:
  msbuild reads it in that encoding and the check read it in another, and an imported `.targets` in `utf-7`
  ran its targets (measured; the IDE declares only `utf-8`).
- `delphi_test` kept everything a test wrote to its console in the server's memory: it now keeps the first
  16 MB and the last 16 MB, with `...` between them when something was dropped. The IDE's helper kept alive
  between previews stops at the same size.
- A test in its container, and the IDE's helper with the packages it loads, saw the service's environment
  without the server's own `DELPHI_MCP_*` settings: every other variable of the service's account came
  with it (measured on this machine: a user variable holding a token, readable by a test an agent wrote).
  A process in the container now gets what Windows gives a process with no user - the system's variables -
  plus what the server sets for it. And msbuild, which expands the variables an agent's `.dproj` names, no
  longer gets the variables the account defines for itself (its user variables, except `TEMP`, `TMP` and
  `Path`, which the IDE's `rsvars.bat` puts after its own folders, as in the IDE): measured, one came back to
  the agent in a compiler error.
- `delphi_edit adduses` wrote into a `uses` that is entirely inside a conditional (`{$IFDEF MSWINDOWS} uses
  ...; {$ENDIF}`) and said ADDED: the unit was then there on that platform only. It now refuses (USES-028),
  and a unit already in such a clause is one that is only under a conditional (USES-027), as one inside the
  clause's own conditional is. Renaming or removing an entry of such a clause works as before. `add-unit`,
  `add-requires` and `adduses` of a `.dpr` wrote into such a clause too, and refuse it now as well; and for a
  unit such a clause already has they answered that it was already there, where they now say USES-027 too.
- A file whose name has characters Windows' file API accepts but the RTL's pattern matcher refuses made
  `delphi_list`, `delphi_search` and the walks that filter by a mask drop every file of its folder (1.35);
  only that file is left out now.
- When generating the designer table failed, the previous table was not served for ten minutes; it is now
  served, as while a new one is being generated.
- `delphi_designer set` of the form's own size (`ClientWidth`, `ClientHeight`) left its children where they
  were: a button anchored to the right kept its `Left` and an aligned panel its `Width`. In the IDE they move
  and widen with the form, and its writer stores them so; it now does here too, as for the children of a
  resized panel, and the answer lists them in `othersWritten`.
- `delphi_designer lint` did not judge the class of a reference: a `PopupMenu` pointing at a `TMainMenu` of
  the same form was CLEAN, and the IDE loads it without a word (its form loader assigns a reference without
  checking its class). It is now judged as `set` judges one, by the same rule; a reference to a component of
  another module or of an ancestor, not in the text, is not judged.
- A walk of a folder took an error halfway through its listing (a network share that drops) for its end, and
  went on with half of it; that folder is now one that cannot be listed (GUARD-040). The walk that a folder
  move, a delete and `fix-references` use to find the sources to update did the same, and asked the disk
  about every entry it had just listed; it now walks as the others do.
- `delphi_designer set parent=` of a component whose `TabOrder` was written twice (by hand: the form loader
  keeps the last one) changed only the last line. The IDE was then asked with the first, older one: it put
  the component first and renumbered its new siblings, and the old line stayed in the file. Every
  `TabOrder` line of its own now gets the new value, as `set` does with a property written twice.
- `delphi_test` judged and named the first `<MainSource>` of a `.dproj`, while msbuild compiled the one of
  the configuration being built: a project written by hand with a different main source for Release ran
  that one and was judged by the other (refused as "not a test", or the wrong framework). The main source
  is now the one of that build, for `delphi_test` and for what the build says of a package. As it is chosen
  with the platform and the configuration, a platform or a configuration the project does not have is refused
  first, and the refusal comes alone, as `delphi_test`'s others (it carried `project` and `framework`).
- A designer write on a form whose ancestor or frame from another folder of the project does not load was
  judged on the form drawn without it - what `preview` draws, with `DSGN-181` - and written without saying so;
  the IDE loads the form with it. The value is now written with `readerNote` (`DSGN-159`: it could not be
  judged, the form no longer loaded), as for an ancestor in the form's own folder. Measured, also in 1.34.0.
- A class written with its unit in front (`UnidadB.TFoo`, an ancestor or a field's type) was looked up in
  the designer table by its last part only: when two installed units declare that class, the root of a form
  deriving from it had no judge, and `check-binding` did not judge such a field. The table is now asked for
  the class as written first, and by its last part only if it does not know it so (`Forms.TForm`).
- `delphi_test nobuild=true` looked for the binary in an output folder written with an msbuild escape
  (`out%20x`, which msbuild reads `out x`) as the text says, a folder the build never uses; such a folder
  is now one that cannot be checked, as for the build's own output.
- `delphi_diagnostics` answered no errors for a unit with errors when its path was written with a non-ASCII
  letter in another case than the disk's (`ÑANDÚ` for `Ñandú`): the engine took it for another document,
  outside its project, and its lint came out empty. Every path the engine is given now carries the disk's
  spelling of its non-ASCII names, and the engine's answers about that file are matched to it whatever the case.
- msbuild saw the environment variables the server received from whatever started it - a console where a
  secret was set, an `Environment` given to the service, a test harness -: a `.dproj` naming `$(THAT_VARIABLE)`
  read its value back in a compiler error. It now sees only what Windows gives the server's account (the
  system's variables and those of the session), still without the account's own, and the build's gate reads
  a `$(VAR)` by the same rule. The service as installed had no such variables, measured.
- A `delphi_build target=Deploy` over a `remote-run` job still running from that project's folder on the target
  rewrote the folder, and on Linux - where nothing locks a running file - took the job's output and pid with it:
  the program went on running, `jobs` listed it, and neither `output` (`RUN-018`) nor `kill` (`JOB-006`) could
  reach it. A job's output and pid now live beside that folder, in `<project>.jobs`, which a Deploy does not
  rewrite; and a Deploy to a profile where a job of that project is still running is refused (`BUILD-086`),
  naming the job and the `kill` that stops it, as the IDE asks to stop a running program first. A target that
  cannot be asked does not refuse it. A project named `<name>.jobs` cannot go to a target: it would land in the
  jobs folder of another project (`PAS-080`); nor can a `<ProjectName>` the project writes be one of the
  folders the server keeps on a target, since a Deploy cleans the `$(PROJECTNAME)` folder there (`BUILD-017`).
- The server's instructions on connect said `srvd:` paths were its disks, and `delphi_workspace`'s note gave
  `srvd:, srvc:, ...` as its example, both written by hand: on a server without a D: drive, an agent that copied
  them was refused (`CFG-006`). Both now name the units this session serves, from the same list `CFG-006` gives.
- A folder inside a workspace root that tells upper and lower case apart (Windows' case sensitivity per folder,
  as WSL sets it) was read and written like any other, while the server compares paths without case: two names
  that differ only in case were one to it. Such a folder is now refused (`GUARD-049`), whether a path names it
  or a walk reaches it, and a walk that skips one says so (`skippedNote`). A build whose project tree or search
  path holds such a folder, or one it cannot list (`GUARD-040`), is refused with that folder's reason: the
  compiler would read what the build gate could not check.
- Security: what msbuild writes into the resource scripts it generates could put a file from outside the
  workspace into the executable (measured each time: the marker of a file outside every root came out inside the
  `.exe`). msbuild copies values as they are into a line per resource: `<ResourceId> <ResourceType> "<file>"`
  for each resource item (`<RcItem>`, the IDE's Resources and Images), and the main icon, the manifest and the
  VCL styles of `Custom_Styles` into the `.vrc` of the IDE's targets. The build gate judged the item's file only
  as written, while msbuild expands its `$(...)` and unescapes its `%XX`; it did not judge an item's name or type,
  where a line break (`&#10;` in the XML) adds a line naming any file; and it did not judge the icon or a style's
  file at all - with a quote or a `|` they were "not a path". The styles one is older than this version: a
  style whose file was outside every root went into the executable. Now a resource name and type are names -
  letters, digits and `_`, as every project with resources in the roots writes them (`BUILD-087`); the item's
  file, the icon, the manifest and each style's file, as msbuild reads them, have no quote or control character
  (`BUILD-088`); a style must be in the form the IDE writes, `Name|VCLSTYLE|file` (`BUILD-089`), and its file
  is judged as a path the build reads. The IDE's stock styles and a project's own still build. Four ways
  around it were measured too, older than this version, and are closed: the resource compiler looks a relative
  path up from the folder of the `.rc` and also from the project's folder and every include folder (the search
  path and the IDE's library go to it as includes), while the gate looked only from the `.rc`'s folder - now
  what it would find from each of them is judged, and an `#include` is followed through all of them; the `.vrc`
  is generated in `BRCC_OutputDir`, and a relative icon or style is judged from there too; a project could
  write the targets' own internal names (`__Icon_MainIcon`, `__Manifest_File`), which reach the build
  without those checks - a name starting with `_` is refused (`BUILD-090`; no project in the roots has one);
  and a path with a `<`, `|` or quote in a segment that a `..` cancels was "not a path" to the gate, while
  Windows cancels the segment and opens the rest - the gate now asks Windows what it makes of such a value
  (`GetFullPathNameW`), and judges it when that can name a file.
- Security: a `target=Clean` deleted the files a project named in `<FinalOutput>` or `<DcpFilename>`, which
  the IDE's targets compute themselves and delete on a Clean, and which the build gate judged as files the
  build reads - a read-only root lets those through (measured: a file in a read-only root was deleted, the
  build in success). Those paths and the ones they are made of are not written in a project (`BUILD-091`; no
  project in the roots does), and `<OutputExt>`, which the IDE does let you write, is a piece of a file name
  (`BUILD-092`).
- A Linux64 Debug build of a project the IDE created was refused (`BUILD-051`): its `<Debugger_Launcher>`
  (`/usr/bin/xterm -e "%debuggee%"`) was taken for a path the server could not resolve. What cannot name a
  file is not a path the build reads.
- `delphi_textedit` refusing a Delphi file (`TEXT-001`) sent the agent to `delphi_edit` also when it was
  creating one, and `delphi_edit` creates nothing: it now names `delphi_create` for a new unit, form or `.inc`
  (found by Qwen4 35B-A3B through Hermes, creating a `.pas` in the directed test of the 1.35).
- A write to a `.style` - `delphi_styles set`, `insert`, `delete` and `clone`, and `delphi_textedit` - answered
  ok when it left a style that FMX does not return by its name, because another object with the same
  `StyleName` comes after it: only `lint` saw it. The write now says so (`STYLE-082`), from the converter's pass
  it already made, on the file as it was written.
- Security: a project could choose what runs during a build. The IDE's build targets run, through `cmd.exe`,
  command lines made of what a project writes - `<CustomToolCommand>` with a `<UserTool>` item (any Delphi
  project, any platform), `<JavaCCommand>` for an Android service, the arguments of keytool - and a project's
  `<GetItPackages>` makes a build that the IDE does not launch install those GetIt packages and accept their
  license. The build gate did not look at any of them (measured with inert probes: the first two ran their
  text with the service's account; older than this version). The gate now asks those targets which properties
  and items reach a command line, and where: as what chooses what runs - a program, a piece of its path, the
  packages to install (`BUILD-093`: a project does not define it) -, as an unquoted argument (no character
  `cmd` reads as part of the command, no piece starting with `-` or `@`) or as one between quotes (no quote,
  `%` or control character) (`BUILD-094`), in every file of the project's chain and without looking at any
  `Condition`. A command line that carries a list of files without quotes - the Android service's `javac` - is
  refused when its target can run in that build, by that target's own `Condition` (`BUILD-096`). None of the
  3,329 projects in the roots is refused. The same holds for the programs a task launches by a path the project
  can set - the linker dcc runs on Android64 (`<DCC_LinkerExecutable>`) and PAClient's strip on an Android
  deploy (`<NDKStripToolLocation>`) ran a probe's `.bat` -, for the options dcc passes to the linker
  (`<DCC_LinkerOptions>`: a relative `--Map=` wrote outside the roots) and for what chooses which of the IDE's
  targets run (`<BuildDependsOn>` and the like): all `BUILD-093`. The linker options cost four of Skia4Delphi's
  test projects (`--version-script`), refused here on Android, Linux, iOS and macOS, where they reach the linker.
  Both refusals say how to undo it: `delphi_config remove-property` (or `set-property`, for a value) with the
  name and the group that sets it - the first wording mixed GetIt packages into a refusal of the compiler's
  choice and said only "Remove it" (found by Mistral 5 Nano Preview through Hermes, in the directed test of the
  1.35).
- Security: what a project writes could move what the IDE's build targets write or delete - a Build or a Clean
  wrote outside the roots or deleted in a read-only root (measured, all older than this version): a
  `<Suffix>` on a `<RcCompile>` item, a `<TargetExtension>` on an `<EmbeddedResource>`, `<ObjectLinkerFile>` (a
  plain Win64 build), the pieces of the output's name (`<OutputName>`, `<DllSuffix>`...), `<CmdsFileOutput>`,
  and `<APPX_RootDir>` with `<UWP_Platform>` (a Clean removed a whole read-only folder); and the debug keystore
  that keytool creates on an Android deploy. The gate now asks the targets which names reach a path they write
  or delete in this build - each task's and target's `Condition` read by the build's own evaluator - and how: a
  whole path goes through the write gate (`BUILD-097`), a piece of a file name must be one (no separator, `..`
  or `:`; `BUILD-098`). None of the projects in the roots is refused. And a project's own `<Target>` could make
  the IDE run a target its build does not run: one that ran `CleanReadFiles` made a Clean delete every file
  listed in the project's `.filelist.txt`, outside the roots included (measured). A project's target may still
  run before or after the build's steps (`BeforeTargets`, `AfterTargets`), but it no longer runs or replaces one
  of the IDE's targets (`BUILD-099`); none of the 3,329 projects in the roots does.
- Security: a blank in `<DCC_Define>` added an option to dcc's command line (the compiler task passes it
  unquoted: `DEBUG -U..\outside` read units from outside the roots); a value the task passes as it is has no
  blank now, and none it puts between quotes has a quote (`BUILD-094`); a task's free options
  (`AdditionalSwitches`, `UserSuppliedOptions`, `ResponseFilename`) come out of the targets as what chooses what
  runs (`BUILD-093`). Which values the compiler's and the resource compiler's tasks pass as they are, which
  they quote, which values a list of values accepts and on which platforms each one reaches the command line
  now come from those tasks' own metadata, read from the IDE's installation, instead of a list of four names
  written by hand: a blank in `<DCC_StackSize>` made dcc write outside the roots and one in `<BRCC_Language>`
  made brcc32 read a file from outside them (measured; 110 options go unquoted). A value that is not one of
  its list's must be a plain name, as the task passes it alone (`false` in `<DCC_DebugInformation>`, from an
  older IDE, still builds as before). A project no longer chooses the compiler (`<DCC_PlatformTarget>`,
  `BUILD-093`: with it a Win64 build ran the Android compiler and its linker option ran a probe's `.bat`), and
  the resource compiler's options are judged on every platform (it passes them outside the platforms its
  metadata lists: measured). And four reads the gate judged from the wrong place: a `{$R}` that is not next to
  its source is looked up, as dcc does, in its resource path too (`DCC_ResourcePath`: a `.res` from outside
  went into the executable), a `{$L}` in its object path (`DCC_ObjPath`: dcc opened an object file from outside
  the roots), a `{$R}`, `{$I}` or `{$L}` in the IDE's library path for the platform, which dcc also searches (a
  relative name that climbs out of a library folder put a file from outside the roots into the executable),
  and what goes to the `.vrc` is judged from every `BRCC_OutputDir` msbuild may apply, not from the last one
  written (a decoy under a false `Condition` put a file from outside into the `.res`).

## [1.34.0] - 2026-12-15

A minor version, from the field and for the designer: `delphi_designer set` adds items at the end of a
collection without sending it whole (`append=true`) and changes one property inside an item by its key
(`Columns[5].Title.Caption`); the root of a form, a frame or a data module is renamed whole, by `set
prop=Name` on the form or by `delphi_rename_symbol` on its class or its global variable; and
`check-binding` lists apart the components that load without their field. And what the field, the reviews
of the source and the clients that tested it found before the release: a new form born in ASCII without a
BOM, as the IDE stores it; `removeuses` keeping a clause's comments in place; a batch out of time saying
how many entries fit in one call; the projects that compile a unit looked for once per call, not once per
pass; and the text that follows a component's name, now said. Validated before the release through Claude
Haiku clients against production (three rounds of a directed test of what changed).

### Added

- Renaming the root of a form, a frame or a data module. `delphi_designer command=set prop=Name` on the
  form itself (it was refused, `DSGN-085`) and `delphi_rename_symbol` on its class or its global variable
  (`RENAME-019`) now rename the whole form: its Name, its class (T + Name, as the IDE writes it), the
  global variable when it carries the Name, every use of both in code, the `inline`, `object` and
  `inherited` lines of the forms that embed it, and its Name in each project that lists it (`.dpr` and
  `.dproj`), all or nothing. Measured in the IDE first: its Object Inspector changes those lines by text
  and leaves the rest - return types and calls in the form's own unit, the other units and the form that
  embeds a frame - so the project stops compiling, and answering "Ignore" when that form is opened deletes
  the frame from it. A Caption equal to the old Name stays and is listed (`designerKept`). The rules of a
  rename apply: an unverified use, a string that names the class or the form in code, or a binary form
  blocks it and nothing is written (`RENAME-025` to `RENAME-028`, `RENAME-031`); the preview says what it
  would change (`RENAME-030`) and the result what was written and by which writer (`RENAME-032`). Only the
  forms of a program that compiles
  the unit follow (a project in a subfolder with its own form of the same class is another symbol); a value
  in another form that names the form by its Name alone (`PopupParent = FormMain`) blocks it (`RENAME-033`):
  it may be a reference or an enumeration member spelled the same. Its `.dpr` entry is read and rewritten
  by the uses clause's own reader and writer, and `Form.Component` values follow even with no global
  variable.
- `delphi_designer set` with `append=true` adds items at the end of a collection without sending it whole:
  `value` carries only the new items (`< item ... end >`, one or several), the server puts them after the ones
  already in the form, and the IDE's converter and writer store the whole collection as the IDE does; the
  answer shows what was added, not the collection. Also per entry of `items` (`"append": true` - a field of
  an entry may now be a JSON boolean), so an FMX `TImageList` gets its `Source` and `Destination` items in one
  write. Found by a field report: adding 2 icons to a `TImageList` of 25 meant sending ~4300 lines of hex.
  Refused on a property that is not a collection (`DSGN-249`, judged with the class `set` uses, the form's
  own included) and on a collection the form does not write because it comes from the ancestor form or
  from the frame it is an instance of (`DSGN-246`), where adding would replace those items.
- `delphi_designer set` changes a property inside an item of a collection by its key, `Columns[5].Header.Text`
  - the key `loadWritten` and `othersWritten` already show -, on the line where that item writes it, as the
  IDE writes it (a string stays a string, accents as `#N`). The table of the designer does not know the class
  of an item, so the IDE's own reader judges the value: one it skips, as its Ignore would, is refused
  (`DSGN-253`), and an event names a published method of the form, judged as `check-binding` judges it. A
  property the item does not write yet (`DSGN-251`) and a list or a collection inside an item (`DSGN-252`)
  still go with the whole collection. Found by a field report: seven column titles of four grids
  changed with `delphi_edit`, or with all eleven columns sent again for one accent.
- `delphi_designer check-binding` lists apart the components that load without a published field
  (`componentsLoadedWithoutField`): another published field has their class, or their unit registers it, so
  the reader creates them, but the code cannot name them (`E2003 Undeclared identifier`). They do not change
  `clean`, which still means "loads"; the note no longer says "a published field per object" then
  (`DSGN-250`). Found by a field report: an edit control with no field, among others of its class with one,
  came out clean.

### Changed

- `delphi_edit insert=metodo visibility=published` in a class with no `published` line puts the method in the
  first section, the one with no keyword after the header, only when the class is the root of a form, a
  frame or a data module of its unit - there that section is published and it is where the IDE puts event
  handlers. In any other class it now creates a `published` section, as it does for any other section the
  class lacks (`EDIT-143`): in a class without RTTI that first section is public, so "published" ended up
  public and `EDIT-144` only said so afterwards.

### Fixed

- Searching the uses of a symbol walks every root of the workspace looking for the projects that compile
  against the unit's folder, and a rename did it once per pass. With a network drive as a root, behind a
  VPN, renaming a field took 73 s and the new rename of a form's root, three passes, up to five minutes.
  Now once per call: 0.2 s and 5 s.
- `delphi_designer set prop=Name` changed the Caption or Text of a component whose text was its name, as
  the IDE's `SetName` does, without saying it: the answer now names that line (`textFollowed`). And a `set`
  that leaves no line - a property removed with `nil`, or nothing written - no longer answers `line: 0`.
  Found by the Claude Haiku clients that tested this release against production.
- `delphi_designer set props=Align=None;Position.X=296` on an FMX control aligned to the left answered
  `notStored` for the X and did not write it. What an agent sets goes to the IDE's judge on the form already
  loaded, one property after another as the Inspector sets them, and it went in the order of the lines of
  the file, where a new property goes first: the X arrived while the control was still aligned, and the
  alignment took it back to 0. It now goes in the order the agent gave, measured in the judge: in that order
  the X is written, and in the other one (`Position.X=296;Align=None`) it is not, as in the Inspector.
  Found by a field report.
- A batch of `set` or `insert` `items` that ran out of time after judging every entry, in the judgment of
  the whole form before writing it, answered `DSGN-185` "repeat the same call", and repeated it took as long.
  A batch out of time now answers `DSGN-254`: nothing written, how many entries were judged, and how many
  fit in one call. Found by a field report: 8 entries on a form of 5,300 lines.
- `delphi_move copy=true` of a unit warned that its form stayed behind (`FILE-051`) when the same form, byte
  for byte, was already at the destination.
- Undoing a write put back the read-only attribute of a file without the rules of removing it: never on a
  link, never on a file with another name (a hard link, maybe outside the roots).
- A form, frame or data module created by `delphi_create` (or by the `create` of a changeset) is born without a
  BOM, in plain ASCII, as the IDE's writer stores it. It was born with the BOM of the sources (the encoding
  configured in the IDE), and the first save in the IDE changed its first line. Measured in the IDE, VCL and
  FMX. A form whose text is not ASCII (an accented name) is born as before. The answer of a new project says
  the encodings it measured on disk, the label `delphi_read` shows (`; the form in ascii (utf8/ansi
  compatible), as the IDE stores it`), instead of the IDE's preference for every file. A component with an
  accented name in such a form turns it into UTF-8 with a BOM, the one encoding the IDE's parser reads a
  name in (`DSGN-111` refused it, with no way out for an agent without the IDE); a string with an accent
  still keeps an ASCII form in its own encoding (`EDIT-080`).
- `delphi_edit removeuses` no longer rewrites the whole clause one unit per line when the LAST unit goes
  from a clause with `//` comments in it, or from a compact clause with a `//` after its `;`. The `;` moves
  to the new last unit, in the place of its comma and before its own `//`; the `//` after the old `;`
  goes with the unit it belonged to, and a note on a line of its own stays on its line. Found by a field
  report: removing two units from a clause of twenty with two comments left a 26-line diff; now it is the
  two lines that held them. A clause with `{ }` comments or compiler directives is still written whole.
- Found by the reviews of the whole source before this release: `delphi_rename_symbol` missed the uses in a
  `.dpr` that declares an interface type; `insert=metodo` with the qualified header of a generic class wrote
  `TGen<T>.TGen<T>.Bar`; `delphi_symbols filter` cut an indexed property split over two lines at its first
  `;`; an Include that is not a path (`X:y`) in a `.dpr` stopped `delphi_create ancestor=`; `delphi_designer
  tree` named a component inside an inline frame `Edit1` where `get` and `set` take `Frame1.Edit1`;
  `to-text` chose the encoding of the form by its own rule; and a malformed one-line value (`[a,,b]`) passed
  the value grammar to fail later, now judged by the IDE's parser. In `delphi_styles set` that refusal
  (STYLE-019) names the parser and shows the closed forms as a form writes them (a list without commas,
  `('a' 'b')`): it said a style file held no lists.

## Earlier versions

Each earlier line is kept whole, entry by entry, in `docs/changelog/`:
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
