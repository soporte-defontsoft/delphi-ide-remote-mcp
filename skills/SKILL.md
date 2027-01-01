---
name: delphi-mcp
description: Work a remote RAD Studio (Delphi IDE) machine through the Delphi IDE Remote MCP Server (delphi_* / vault_* tools). Load when connected to an MCP server exposing delphi_workspace, delphi_build, delphi_edit and friends - it teaches the path model, the safe-editing contract, the build/deploy chains (Windows, Linux via PAServer, Android via adb, the desktop of any PAServer target - Linux or Windows, this server included - via delphi_desktop) and how to move files and logs the right way.
---

# Delphi IDE Remote MCP - field guide for agents

You are talking to a Windows machine that has RAD Studio installed. The
projects, the compiler, the devices and the files all live THERE. You
build, edit, deploy and drive apps through tools; you never need Delphi
on your side.

## First contact (always, in this order)

**Before the first call: identify yourself.** Your `clientInfo.name`, in the
MCP handshake or on each request of protocol 2026-07-28, which has no handshake,
is your identity here: the mailbox, the trash purge and the
sessions list use it. Set it to your agent id (e.g. `hermes`). If your client
cannot set it (it says `mcp` or a generic name), pass `agent=<your id>` in
`delphi_report` and `delphi_messages` on EVERY call: `agent=` wins over
it. With no name, each request of that protocol is a stranger to the one before.
`delphi_workspace` says the name the server took for you (`agent`); the
answers your client did not get go to THAT name's mailbox.

1. `delphi_workspace` - your allowed roots, your access level, WHICH
   Delphi you are working with (`activeDelphiName` "RAD Studio 13",
   `activeDelphiPersonality` "Delphi 13", edition and build - use those
   words when you search the web for anything version-specific) and the
   path model. **Server paths use virtual drive units**: `srvd:\...`,
   `srvc:\...`. They only exist inside this MCP. Always send paths in
   that form (`delphi_workspace` names the units this server serves); never invent local-looking paths of your own.
   One server is ONE Delphi: another version is another MCP server the
   operator gives you, never a parameter. The name of an MCP entry is only
   the operator's label - the same version may run on several machines.
   What a server IS: `activeDelphiName`, `activeDelphiBuild`,
   `delphiUpdateRequested` (13.1 and 13.2 are both "RAD Studio 13": the operator
   declares which, when it matters) and `server.host`, the machine.
2. `delphi_help` - the map: `command=tasks` gives a task -> tool table,
   `command=tool name=<tool>` one tool with every parameter it takes, and
   `command=conventions` the house rules (the `[AREA-NNN OUTCOME]` tag an
   answer starts with, the trash, identity, the mailbox).
3. `delphi_components` - what the server's RAD Studio has installed to
   program with (design packages, any install channel). Check BEFORE
   writing uses clauses for third-party libraries. Base RTL/VCL/FMX are
   always available and not listed. `filter=` narrows (e.g. `filter=FMX`).
4. If a vault is announced in the instructions, `vault_read` its index -
   it holds the operator's conventions and project context.

## Reading files and logs

- You know the routine's NAME: `delphi_read routine=TForm1.SaveClick` reads it whole, no line numbers
  needed. `delphi_search` says in which routine each hit is (`in`), and with `routine=` looks only inside it.
- `delphi_read` pages at 400 lines per call - read in RANGES: `fromline` with
  `toline`, or with `limit` (how many lines); the end of a log is `tail=N`
  (in `vault_read` too).
- `delphi_search` / `delphi_list` to locate; never read whole trees.
  `delphi_search context=3` brings the lines around each hit in the same
  answer, so a hit does not need a read of its own.
- A `READ-007`, `READ-008` or `READ-009` note on a read (bytes that do not
  fit the file's encoding; a UTF-8 source - or a text form - without a BOM,
  which the compiler and the IDE read as ANSI: the note shows both readings)
  says what to do: follow it, and never write U+FFFD back. Converting a
  file's encoding is the operator's decision, never a side effect of an edit -
  except what the IDE itself would write: in a form in plain ASCII, a
  component with an accented name makes it UTF-8 with a BOM, the one encoding
  the IDE's parser reads a name in (an accented string keeps it as it is).
- A folder name the engine cannot carry in a URI - a character beyond
  U+FFFF (an emoji) or half a character, anywhere in a project's tree -
  makes DelphiLSP lose folders or lint nothing: the answer says so
  (`LSP-043`, `LSP-044`, `LSP-045`) and the fix is the folder's name
  (`delphi_move`), not another call.
- **An API you do not know** (what a class or routine is for, how it is
  used): `delphi_docs search query=<it>` and then `read id=<a result>` -
  the RAD Studio help installed on the server, in small pieces. Do not
  guess and do not read a whole RTL unit for it; for the exact signature,
  the installed sources win: `delphi_hover` / `delphi_definition`.
- **A name the compiler does not find** (`E2003 Undeclared identifier: 'X'`:
  search X; `F2613 Unit 'U' not found`: search the type you wanted from U):
  `delphi_docs search query=<the name>` names its unit in ONE call - a
  page's title is the qualified name
  (`FMX.SpinBox.TSpinBox`, `System.DateUtils.DecodeDateTime`): add that unit
  to the `uses`. An enumeration value (`alClient`) has no page of its own:
  search its type (`TAlignLayout`). Do not walk the RTL/FMX sources for it -
  measured: 44 calls and 18 minutes for what one search answers.
- Big dumps (logcat, a remote-run's output, a whole build log) have a file
  mode (`out=`): use it, then read the file in ranges - its end with
  `tail=N` - or download it.
- **Getting a file onto YOUR machine** (an installer, an .apk, a
  screenshot PNG, a long unit to grep locally): call `delphi_fetch` once
  and use the `download` field it returns - a `GET /files?path=...` on
  the same host:port as `/mcp`, with the same `Authorization: Bearer`
  header:
  `curl -H "Authorization: Bearer $TOKEN" -o file "http://host:port/files?path=..."`.
  Verify with `sha256sum` against the `X-File-SHA256` header. This is the
  standard way for any size; files over 1 MB answer with the link only at
  `offset=0` (at a later offset without `maxbytes`, up to 1 MB inline).
  Inline base64 chunks (`maxbytes` from 1 to 1048576, loop `offset` until `eof`)
  are for clients without a shell.

## Editing safely (`delphi_edit`)

- Anchor edits: `old` must be copied EXACTLY from a fresh `delphi_read`,
  as small and unique as possible. An edit error is a diagnosis - re-read
  and fix the anchor; do not retry blindly. Indentation does not count in
  an anchor (the rest of the line does, to its end). `old` may be one line
  or several consecutive ones, in a single edit as in an `edits` entry.
- **Fragment mode, for a long line**: `fragment` + `atline` + `new`
  changes just that piece of ONE line - no need to paste a 600-character
  README paragraph to turn "68" into "69". The same in `delphi_edit`,
  `delphi_textedit`, batches (`edits`) and `delphi_changeset` stage.
- Pascal traps: a method signature exists TWICE (interface +
  implementation); there are TWO uses clauses; one single `end.` at the
  file end. Half an edit is not an edit.
- A NEW routine or method goes in with `insert` (`rutina-global`, or
  `metodo` + `inclass`): ONE routine per call - a `code` with two is
  refused (`EDIT-129`) naming them, and nothing is written. A visibility
  the class lacks is created where the IDE keeps it (`EDIT-143`);
  `published` in a FORM's class (the root of a form, frame or data module
  of its unit) with no `published` line goes to its first, keyword-less
  section, where the IDE puts handlers (`EDIT-144`); any other class gets
  a `published` section (`EDIT-143`).
- `.fmx`/`.dfm` are DATA, not code. The compiler only checks their text
  grammar - a wrong property name or enum value compiles fine and then
  **crashes the form at load time on the target, silently**. The server
  lints designer edits against tables generated from the framework's own
  metadata: a `DESIGNER WARNING` in the edit result is measured
  truth - fix it before building. FMX property spelling is not VCL:
  `Size.Width` (not `Size.X`), `TextSettings.Font.Size` (not
  `Font.Size`), `TextSettings.HorzAlign = Center` (not `taCenter`).
- A binary `.dfm` (TPF0 stream or `$FF` resource wrapper, the legacy shape)
  is READ on the fly everywhere - `delphi_read`, `delphi_search`,
  `delphi_designer tree/get/lint/check-binding/layout/preview` - and the answer says
  so. To EDIT it: `delphi_designer command=to-text` (the IDE's own
  conversion, backup first), edit as text, then `lint` and `check-binding`
  (what the IDE reports when it reopens the form); `to-binary` is the way
  back. Editing the binary directly is refused. `.fmx` is always text.
  Accents in a text `.dfm` go as `#NNN` outside the quotes
  (`'Configuraci'#243'n'`), the way the IDE and `to-text` write them; a raw
  one is read the way the IDE's parser reads the file: through the machine's
  ANSI code page when it has no BOM (there, a character ANSI cannot hold is
  refused when written), as Unicode when it has one - `to-binary` included.
- Prefer `Align`/anchors over absolute Position/Size in forms: absolute
  coordinates designed on a desktop form overflow phone screens.

## Tests: does it WORK, not just compile

- `delphi_test command=discover path=<folder>` finds the test projects (DUnitX,
  DUnit on the console, or a console program that prints PASS/FAIL);
  `command=run project=<the test .dproj>` builds and runs one and answers
  `total`/`passed`/`failed` with the failing lines. That is your red-green
  loop: edit -> diagnostics -> build -> **test** -> commit (`delphi_git command=commit
  paths=<the files>` stages those and commits only them, in one call). `filter` takes
  what DUnitX matches - a fixture by its full name or the start of it
  (`Unit.TFixture`), a test by its full name (`Unit.TFixture.Method`) - and
  no wildcards, several separated by commas (one with a double quote or a control character, a tab included, is refused: `TEST-037`); one that ran nothing says so (`filterNote`).
- `delphi_diagnostics` is the quick check and `delphi_build` the real one.
  The answer names the project it linted with (`project`) and shows at most
  50, errors first, with how many there are (`LSP-068`). A unit that no
  project compiles is refused (`LSP-035`): `delphi_config command=add-unit`
  first.
- It needs `AllowTests=1` declared in YOUR workspace on the server. Without
  it `discover` works and `run` says so - that is a switch, not a bug.
- The test runs in a Windows container on a COPY of its output folder (what this session can read of it): it
  sees that folder and, besides it, only what Windows gives every container
  (its own temp, the system files), and has no network; its processes together get at
  most a quarter of the RAM (3 GB at most) and every processor but one, and running out of
  that memory is said in the answer (`memoryCapNote`, `TEST-039`). Write tests of
  LOGIC; a data file a test reads goes in the output folder, a project
  built with runtime packages is refused (build it whole), and what the test
  writes there comes back in `files`. A test that needs a database or the
  network belongs on a
  target machine (`delphi_paserver remote-run`).

## Renaming a symbol

- `delphi_rename_symbol path=<unit> line=<0-based> character=<0-based>
  newname=<NewName>` (a hit's `line0` and `character0`: its `line` is the
  1-based one `delphi_read` shows) previews a semantic rename: every occurrence
  re-confirmed, and `applicable` tells you if it is safe. NEVER rename by
  search-and-replace: the preview exists precisely because designers,
  string literals (FindComponent/RTTI/StyleLookup) and homonyms break
  silently: a string that IS the name, in ANY unit of the scope - `'X'`,
  `'Unit.TX'`, a list like `'A;B'` - is not renamed, and `RENAME-051` gives you
  each with its unit, its line and its text: change the ones the program looks
  up at run time, leave the captions; a string where the name is prose, a
  message, only counts, like a comment. A namesake in another unit (a second
  `TFoo`) or an overload is
  never taken for yours: `via: "override"` in `delphi_references` is the
  inheritance family as the engine resolves it, and a namesake leaves the
  rename not applicable (`RENAME-017`) instead of being renamed with it -
  unless it lives in ANOTHER project and that project's own engine says it
  is another definition: then it is only a warning (`RENAME-024`), and it
  shows in `delphi_references` `rejected` with its `project`. There, and in a
  rename over a project group, every line of another project is judged by that
  project's engine, a confirmed one too (one it cannot ask stays `unverified`,
  `LSP-054`). In a rename the COMPILER then settles what the engines could not
  tell (`RENAME-046`): it builds the project and knows where each use goes.
  `delphi_references` lists the lines of the form files that name it as
  well (`designer`) - the ones a rename blocks on (`RENAME-019`), but not one
  inside a string (`inString`, such as a Caption: it stays, `designerKept`); a
  component of the form is renamed with `delphi_designer command=set
  prop=Name`, and so is the form itself, or with this tool on its class or
  its global variable: the whole form - its Name, its class (T + Name, as
  the IDE), the variable that carries the Name, every use, the forms that
  embed it and its project. A Caption equal to the old Name stays
  (`designerKept`). An event handler a form binds (`OnClick = X`; `RENAME-005`
  gives its line): `delphi_designer command=set` on the component with
  `prop=OnClick value=nil`, rename the method, then set it again.
- If `applicable=true`, repeat the same call with `mode=apply`: the tool
  writes it through the changeset engine (all files or none, a backup of
  each; if it fails, the reason says how each file was left, and `SYS-018` names
  one that could not be put back), builds the project again and answers with the commit and with what
  the compiler says. `compilerChecked: true` and no `compilerFindings`: it
  builds as before. With `compilerFindings` (`RENAME-043`) the rename IS
  written and each entry is a place to look at: an error is a place still to
  change or a name that cannot be used there, and a use that "went to" one
  declaration and "now goes to" another compiles and does something else. Fix
  them with `delphi_edit`; nothing is undone for you. Renaming it back undoes
  errors only: a use that changed declaration does not come back with it - it
  is the other symbol's now -, and the note says which way out applies.
  `compilerChecked: false` (`RENAME-045`): the compiler could not check (the
  project did not build before, no `.dproj`, a build too long for one call),
  so `delphi_build` after applying; for a project that did not build, the
  answer to `apply` says whether it builds now (`RENAME-052`, `RENAME-053`). It is false too next to a new error of
  `RENAME-043`: fix that error first, the uses were not compared. If `applicable` is false, the
  blockers say exactly why - fix them or leave the name alone; apply
  writes nothing in that case. One of them is `RENAME-023`: a unit the
  rename does not write would silently call your new name instead of what
  it calls today (`retargeted` names it), and that compiles. Three warnings
  to read before applying: `RENAME-049` (calls that already carry the new
  name and that the compiler does not resolve, with their lines),
  `RENAME-050` (a routine of a DLL: the exported name changes too) and
  `RENAME-054` (files the rename does not write already call the new name,
  which reaches nothing today: with the rename they reach your symbol).
- Renaming a UNIT is renaming its file, by hand: `delphi_move` the `.pas`
  and its form; with `delphi_edit`, its `unit` line and its entry in the
  `.dpr` or `.dpk`; then `delphi_config add-unit` with the new `.pas` and
  `remove-unit` with the old one (not before that entry is changed: it would
  take its `CreateForm` out); then the uses the next build names.
  `fix-references` does not find a renamed file (`CFG-189`). A project is
  `delphi_config save-as`.
- A local is looked for in its routine only, and the answer says so
  (`localTo`), so a common name like `I` can be renamed. A parameter is not
  a local: its header lives in two places.
- A rename covers the project of the file you point from and, if a project
  group (`.groupproj`, in its folder or one above) lists it, the projects of
  that group (`RENAME-035`). Nothing outside them is looked for, as with the
  IDE: a project elsewhere that uses the symbol says so when it is built. For
  projects that share units, put them in one project group (`delphi_config
  command=add-project`). Want to know who else uses it? `delphi_references`
  BEFORE the rename (after it, `delphi_search` for the old name).
- A unit that no project compiles is renamed in its own folder, and the
  answer says so (`RENAME-040`). A use in a place you cannot write leaves
  it not applicable too (`RENAME-028` names the file), and so does a use the
  engine cannot tell (`unverified`, `RENAME-018`).
- `delphi_references` shows every project that compiles the unit (they list
  it, or search its folder), on the unit's OWN DRIVE: the answer names the
  other roots (`skippedRoots`, `LSP-057`), and `allroots=true` looks there too.
  With `changedNote` (`LSP-069`) somebody else was writing the unit while you
  were answered: ask again.

## Forms (.dfm/.fmx)

- Never guess what a class publishes: `delphi_designer info classname=TButton`
  (add `framework=fmx` for FMX) lists the REAL published properties and
  events; `prop classname=TPanel prop=Align` gives the legal enum members,
  and takes a dotted path as `set` does (`TextSettings.HorzAlign`). A
  property of kind class whose type is not a component is an object: `info
  classname=<its type>` lists its own, and `filter=` on `info` looks one
  level inside them. A class two units declare (`TColumn`, `DSGN-056`)
  goes with its unit in front, as Pascal writes it (`FMX.Grid.TColumn`). A
  `DSGN-015` with the note `DSGN-205` means the table is older than the
  library's source: it catches up by itself within minutes - do not ask
  for a restart.
  `tree path=<form>` shows the component tree; `get component=<Name>` one
  block.
- Edit a form with the designer commands, not by hand: `insert` adds a
  control or a non-visual component - a dataset, a timer, a menu: on the form
  itself, at a free spot unless `props` gives its `Left`/`Top`; what lives
  inside another one, with `parent=`: a `TMenuItem` in its menu or in another
  item, a field in its dataset, an action or a binding link in its list, an
  FMX animation or effect in its control - (its block,
  its published field and its unit in the uses, plus the units its selection
  editors add when the IDE drops it, where the IDE keeps it), `set` changes a
  property (several with `props`,
  all or none) after checking it against the class (on the form itself, a
  property your own base class publishes is judged by the type it
  declares), `delete` removes one
  with its empty handlers. The properties go in as the IDE's own writer
  stores them - its order, the size a control's constructor gives (in a `.dfm`
  saved at another `PixelsPerInch`, scaled to it as the IDE drops it), the
  companions it adds (`Size.PlatformDefault`, `ParentFont`) - and the answer
  says when that is not the value you gave: `notStored` (the class already
  gives it, or something else in the same call changed it back: checking a
  radio button unchecks the others), `storedAs` (the component turns it into
  another when it loads)
  or `storedIn` (its class keeps it in other properties: in FMX, `Width` and
  `Height` go in `Size`). What the change makes the IDE write in OTHER
  components - an anchored child that grows with its parent, the tab that
  becomes active, a button that keeps the Caption its deleted action gave
  it - is written too and listed in `othersWritten`. One edit of a form at
  a time: another call meanwhile (`SYS-043`), or one that finds the form
  changed (`DSGN-144`), writes nothing - repeat it. Each writes the form and its unit together, all
  or nothing, and a refusal says exactly what to do instead - including how
  to add by hand what insert cannot place (a class the tables do not have:
  its block, its published field, its unit in the uses, then
  `check-binding`). A frame of the project goes by `insert` too, by its class
  (one that would end up containing itself is refused, `DSGN-186`);
  a new form or frame that inherits from one of the project is `delphi_create`
  with `ancestor`.
- Another class for a component: `set prop=ClassName value=<class>`, only
  along its class line (`TEdit` <-> `TSearchBox`); its field and its uses go
  with it. Another line (`TButton` -> `TBitBtn`) is refused (`DSGN-268`) with
  the way: insert the new one, `set parent=` the children, delete the old.
- Several components in ONE write: `set items=[{component, prop, value} or
  {component, props}, ...]`, all or nothing (a rename or a move goes alone,
  `DSGN-220`). `value` may be a whole list `( 'a' 'b' )` (a `TStrings`: a
  query's `SQL`, a memo's `Lines`) or a whole collection `< item ... end >`,
  as the form writes it: it replaces what the property held. With
  `append=true` (or `"append": true` in an entry of `items`) `value` carries
  only the NEW items and they go after the ones already there, which are not
  sent: an FMX `TImageList` gets its `Source` and `Destination` items in one
  write. ONE property of an item already written goes by its key, the one
  `loadWritten` shows: `prop=Columns[5].Title.Caption value=Total` (items count
  from 0), without sending the collection. `before=`,
  `after=` or `index=` on a control aligned like its siblings (Top, Bottom,
  Left, Right) places it on the form too: `alignedOrder` lists the group as
  the IDE lays it out. In the VCL, among aligned controls that include a
  graphic one (a `TSplitter` between panels), `before=`/`after=` place it by
  its position (`DSGN-241` names what it moved past) and `index=` is refused
  (`DSGN-239`): name the neighbour instead. `flatten` makes an inherited
  form stop inheriting
  (every component an `object`, the class descending from the chain's base);
  a handler only a class being left declares is refused (`DSGN-234`), and
  what is not carried is listed in `notCarried`.
- After a form edit made with `delphi_edit`, run `delphi_designer lint
  path=<form>`: a property the class does not publish, or a value its type
  does not take, will not stream, and nobody tells you at build time.
  `lint`, `set` and an edit also say when a string value names a path
  `preview` refuses (`DSGN-183`, a note): the form stays valid, but neither
  it nor a form of its folder that takes a class from it (an ancestor, a
  frame) previews until that value changes.
- `RENDER-027` (the IDE's design packages still loading), `DSGN-185` (an
  edit judged too slowly, nothing written) or `DSGN-290` (it waited too long
  for its turn, behind a build or another write): repeat the same call.
  `DSGN-289` is not one to repeat: the form loads now and would not with your
  change, so nothing was written; it carries the reader's words. A batch of
  `items` out of that time answers `DSGN-254` instead: repeated whole it
  takes as long - put the entry it names in another call or, if it names
  none, send at most the number it gives. A write
  that ends with `EDIT-131` (or a `lint` with `DSGN-154`) is on disk, but
  the IDE's reader did not confirm the form loads - `DSGN-188` when the
  call had used up the client's time: run `delphi_designer lint` on it. An
  antivirus checking packages it has not seen takes that long once, and the
  repeat goes on from there. A `RENDER-027` that stops twice on the same
  package names a package that hangs while it loads: tell the operator which
  one. `RENDER-007` is the form itself: something in it waits when it loads. When the server stops a renderer itself it says which phase: `DSGN-187` while it loaded packages (repeat the call), `DSGN-062` after (the form).
- SEE the form instead of imagining it: `delphi_designer command=preview
  path=<form>` returns a PNG of what the IDE designer shows. The loop is
  insert/set -> `lint` -> `preview` -> fix. To place something, measure on
  the image and convert with its `frame` (image pixels to form units;
  `Left`/`Top` - `Position.X`/`Position.Y` in FMX - are relative to the
  parent, whose rectangle `component=<parent>` gives as `componentRect`).
  `ignored` in the answer lists each property the form loader could not
  read: the rest is drawn, but the form will not open until you fix them -
  except those your own classes publish, which the renderer cannot load and
  the real form reads (`ignoredUserNote` names them).

## FMX styles

- A project's look lives in text `.style` files (one master per theme, or a
  master plus a tokens `.ini`). Treat them BY NAME with `delphi_styles`,
  never by line: `view` lists the StyleNames a `StyleLookup` can use and the
  names of each one's parts (`partNames`), `get`
  shows one, `set style=cardstyle child=background prop=Fill.Color
  value=xFF112233` changes one property (value exactly as the file writes
  it), `clone style=cardstyle name=cardstyle_alt` adds a variant and
  `delete style=cardstyle_alt` removes one; inside a style, `insert
  style=cardstyle classname=TRectangle name=fondo` adds a part (the last of
  `child`, or of the style) and `delete style=cardstyle child=<part>` removes
  one with what it holds. A part may carry the name of a part elsewhere in
  its style, and the answer says that FMX finds only the last one
  (`STYLE-089`); two parts side by side may not (`STYLE-076`). WITHOUT
  `style`, `insert classname=TLayout
  name=mystyle` creates a new top-level style, and the `.style` file itself if
  it does not exist yet (`STYLE-090`). `set` refuses a change FMX
  would ignore when it loads the style (`STYLE-050`: a property the class
  does not publish, a value it cannot read - `delphi_designer command=prop`
  says what the class publishes) or with which it could not load the style
  at all (`STYLE-053`: a color goes as `xAARRGGBB`, never `$AARRGGBB`), and
  `lint`/`build` list what FMX ignores in a file already written
  (`ignoredByFmx`) and what it cannot load (`fmxCannotLoad`). The way back is the
  `__delphi-patch\<day>\` copy, which is the file BEFORE ITS FIRST CHANGE
  TODAY: putting it back (`delphi_delete` the file, then `delphi_move` the
  copy to its name - `delphi_move` never overwrites) undoes the day's other
  changes too; to undo only one, read its lines in that copy and put them
  back with `delphi_textedit`.
- Before and after touching a `.fmx`: `delphi_styles command=lint
  path=<Styles folder> project=<.dproj>` judges each `StyleLookup` against
  your styles. `delphi_designer lint`, `set` and an edit of the form judge it
  against the platform's default style only (`DSGN-175`, a note): FMX draws a
  lookup with no style with the default look. A form or frame whose styles may
  come from a StyleBook that cannot be read is set apart there
  (`formsWithAStyleBook`, `STYLE-057`); `delphi_designer lint
  styles=<.style or folder>` judges it against those styles (`DSGN-192` for a
  name none defines, with the closest one that does: `Did you mean`).
- After editing styles: `command=build path=<Styles folder>` (text ->
  `.bin.style` -> `.res`; one `.rc` per styles folder, else `STYLE-067`), then `delphi_build target=Build`: the app embeds
  the binary form; the text form loads but does not resolve `StyleLookup`.
- `delphi_search pattern=*.style` (or `*.ini`, `*.md`) searches files
  outside the Delphi set.

## Mail from the operator

- Any tool answer may end with `PENDING MESSAGES: N` (in a JSON answer, its
  `mailbox` field). When it does, make
  the `delphi_messages command=read agent=...` call that line names before
  going on, with THAT `agent=` even if you pass your own elsewhere: the
  operator answered a report of yours or changed the plan, or an answer
  your client did not get waits there. A message is delivered once, unless
  its delete fails: then it comes again and the reading answer says so
  (`MSGS-008`) - the same message, not a new one to act on twice. Act on
  them and, when an answer is due, reply with `delphi_report`.
- A long call (a build, the tests) may come back before it ends, as a
  task that goes on by itself: do something else meanwhile, not on the
  same files, and its result reaches you when it ends. Do not repeat it.
- If your client gave up on a call (its own timeout), look in that
  mailbox: when the client hung up or said it gave up (its
  `notifications/cancelled`), the server finished the call and left its
  answer there (`SYS-041`). Do not run it again blind: while it still
  runs, the same call is refused (`SYS-042`), a write where it works is
  refused (`SYS-043`) and a read there says what it shows may be half
  done (`SYS-044`).
- `SYS-050` in the answer of a write: a person has that file half edited in
  the Delphi IDE. Your change is on disk; tell them before they reload
  (their changes would be lost) or save (yours would). Without that note
  they may still have it open: the IDE takes minutes to show it.

## The operator's databases and HTTP APIs (`delphi_db`, `delphi_api`)

Only where the operator opened them: if `tools/list` does not show them,
your workspace does not have them (the operator opens them with
`DbAllowedProjects` / `ApiAllowedProjects`). Everything goes by NAME:
`command=connections` lists `project/alias`,
the name every other command takes. You never see the server, the real
database, the base URL or the credential, and what comes back has them
masked (`<project/alias>`).

- `delphi_db`: `tables`, `fields`, `rows` (`filters` as a list of
  `{field, op, value}` with ops such as equals, in (a list), contains, starts_with,
  words, empty; plus `fields`, `order`, `limit`/`offset`, and always the
  `total`) and `summary` (group and add up). You never write SQL: the
  server composes it for every engine. `insert`, `update` and `delete` only
  where the operator made the database writable; `update` and `delete`
  need filters, and a text filter needs something to look for. Pages
  follow your `order` and then the primary key, so `offset` neither
  repeats nor skips a row (`summary` pages too); `fields` also lists the
  table's foreign keys and indexes, to join without guessing; a very long
  text comes as `{text, length, truncated}`. `insert` returns the new row
  as the database left it (`row`: the key it gave it, its defaults and
  what a trigger wrote), so you do not look for it; in a table without a
  primary key it is written but cannot be read back (`rowNote`, `DB-031`).
- `delphi_api`: `request` with a method the API allows, a path RELATIVE to
  the API (no host, no `..`, no `?` - `query` is its own list), your own
  `headers` (never the operator's, the credential, Host, or one that
  overrides the method or the path) and a `body` (JSON goes as
  application/json) or a `form`. Redirects come back, never followed; a
  binary or long body is saved whole with `out=`.

## Running on the target (here only when its host is this machine)

- `delphi_build target=Deploy` ships the binary to the host of its PAServer
  profile (the call's `profile`, else the project's `set-profile`, else the
  IDE's for the platform), which has to be in `RemoteHosts`, and the project
  in `RemoteRunProjects` (both the operator's); to RUN it there use
  `delphi_paserver command=remote-run profile=<profile> project=<the .dproj>
  args=... timeoutms=...`. It returns `exitCode` and the program's output (a
  long one as its last 400 lines, at most 64K characters, with
  `outputTruncated` and `RUN-023`). When the head matters (a verdict printed
  first), pass `out=srvd:\...\run.txt`: all of it goes to that file (`RUN-028`),
  read it in ranges with `delphi_read` - a read output is deleted from the
  target, so ask for the file on the call that reads it (`output` takes `out=`
  too). On a Windows target an argument reaches
  the program as Delphi's `ParamStr` reads it: one with a double quote, or
  an empty one, is refused before anything runs (`RUN-025`); on any target,
  so is one with a line break or a NUL (`RUN-026`).
  You never give a remote path: the server runs what THAT project deployed
  and nothing else on that machine (a script in the same folder is refused
  too - only native binaries).
- Nothing has to be installed on the target: PAServer itself runs
  what this server sends. If the program has not finished when the timeout
  expires it is NOT killed - you get `stillRunning: true` and its partial
  output (one that ended says `stillRunning: false`); a GUI app stays up,
  ready to be driven with delphi_desktop. With `out=`, a program still
  running writes nothing yet (`RUN-030`): `output` with that `job` and
  `out=` writes what it has, and all of it once it ends. The same
  answer's `stillRunningNote` writes out the calls for that job, with its
  `.dproj`: `command=output` reads what it wrote since (a line
  `[RUN-034] --- N new line(s) below` marks what is new since your last
  read) and `command=kill` stops only that job, on that machine.
  `command=jobs profile= project=` lists the jobs of that project. The
  three answer while a `remote-run` of that project is still waiting for its
  program: `jobs` gives its id and `kill` stops it.
- Only the NATIVE binary that project deployed can run (the native
  launcher, McpRunJob, verifies the file signature). Remember
  `target=Deploy` REWRITES that folder: copy state you need before
  redeploying. A Deploy while a job of that project still runs there is
  refused (`BUILD-086`, naming the `kill`).

## The desktop of a target (`delphi_desktop`) - eyes and hands

The same idea as adb, for the machine behind a PAServer profile: a Linux
(GNOME or KDE Plasma, Zorin and Fedora measured), a Windows with PAServer,
or this very server when a PAServer runs in its user session. ALWAYS
through a PAServer listening on that machine, Windows included: without one
there is no desktop to reach, whatever the network says. The machine is the
`profile` parameter; leave `project` empty - the node bundled with the
server deploys and updates itself on the target, nothing is compiled or
installed by hand.

**One step, no arithmetic:** `screenshot` comes back IN the answer as an
image with a `frame` token. Measure x,y ON THAT IMAGE and call `tap` (or
`type`, which presses there first: one trip) with those x,y and
`frame=<the token, copied as it is>`: the server converts scale and crop
origin for you - never divide by a scale or add an origin yourself.
**Work on the window, not on the whole desktop**: `screenshot
window="<title>"` once, and then every gesture with the `frame` of that image
(`key` and `type` take it too) answers with that same window, at the same
size: look at the answer, no other screenshot needed. Without a `frame`, `key`
and `type` answer with the window that has the focus. When something changed
outside it - a dialog, a window that closed - the answer is the whole desktop
and says so (`DESK-041`): `windows` names what opened, `screenshot window=`
shows it.
`double-tap` is the double click there (a row or an icon that opens on it):
two `tap` calls are two runs of the node, never one double click. `drag`
presses at x,y and releases at `tox,toy`, both on the same screenshot: a
title bar moves a window, and pressed just past the right or bottom edge of
its `windows` rectangle it resizes it. If the app needs a long press before a
drag, `holdms=600`; if the path matters (to a limit and back), `via="x,y;x,y"`,
the points it passes without releasing - in `delphi_adb` too.
`scroll` turns the mouse wheel over
x,y, `clicks` notches (positive down, negative up): a long list or a
scroll box goes down that way, not by dragging its content. `hover` only
moves the pointer to x,y - nothing is pressed - and answers with a 1:1 crop
around it: the way to read a tooltip (which button is this?) BEFORE pressing
something that may open a dialog, and to see where a tap at that x,y would
land (`hoverNote` marks the pixel; a tap with that frame presses it). Every
capture lists `windows` (title + rectangle); `raise window="<title>"`
brings a covered one to the front with the focus (Linux and Windows), and
`overview` shows them all (Linux: the desktop's overview); `screenshot region="x,y,w,h"`
(measured on the image of a `frame` if you pass it, like x,y)
or `window="<title>"` brings a piece at full resolution to read a small
dialog - go back to the whole desktop whenever something may have opened
elsewhere. `key` takes a key NAME (`enter`, `escape`, `f4`, `a`) on Linux
and on Windows - on Linux the desktop's own keyboard map resolves it, and
an evdev code (digits) works too; `modifiers=ctrl` holds keys while
it goes down. `type` on Linux uses the desktop's own keymap, accents
included; the text is typed, never run. A line break in `text` presses
Enter, one per break, on Linux and on Windows: a multi-line text is ONE
`type`. On Linux it types about 14 keys a second and one `type` takes at
most 1714 characters (`DESK-038`: send the rest in another `type`); after
a `DESK-029` take a `screenshot` before typing again - the node may still
be typing. When the capture after a gesture fails, the gesture WAS done:
`screenshotError` says why there is no image - ask for a `screenshot`,
do not repeat the gesture. A gesture the node could compare answers
`screenChanged`, its screen before vs after: `false` = the two captures are
identical (an effect that shows nothing - a save, a send - may still have
happened); `true` comes with `changedPixels` and `changedBox` (`x,y,w,h` in
desktop pixels, what `region=` takes: a caret blink is a few pixels, a
dialog is a box). No `screenChanged` = not measured (a fallback capture, a
change of screen size, a failed capture, an older node). That capture is taken
about a second after the gesture: what the application answers later (a query,
a report) is not in it yet, and it did not fail for that. Take a `screenshot`
before repeating a gesture, and never repeat blind one that saves or sends.

It needs `AllowRemoteRun` and the profile's host in `RemoteHosts`, as remote-run,
and that host in `DesktopAllowedHosts` (`DesktopViewHosts` only lets you
`screenshot` and `status`); the server's own desktop is the profile whose host
is 127.0.0.1. The target needs a graphical session open for the user PAServer
runs as: on Linux PAServer may run as a service (the server completes
DISPLAY from the session); on Windows PAServer must run INSIDE the user's
session - a service lives in session 0, which has no desktop - and the
session must be unlocked. On Linux the node names a locked session, or a
desktop with no monitor (a remote desktop that disconnected), instead of
failing in the portal; `command=status` says what to ask the operator for.
On a Windows reached by Remote Desktop, a minimized remote desktop window or a
disconnected session takes no input: `NODE-011` says which, and what to ask for.
Through the desktop portal (KDE Plasma, or several monitors: `status` says it,
`NODE-061`) the screen-capture permission must have been granted once: a
mute screenshot timeout means exactly that.

Coordinates are REAL pixels on both systems and the Windows node is
DPI-aware: never mix in coordinates from a tool that is not (on a 125%
display the same window sits 250 px away). **When the profile is someone's
own machine, its screen and mouse are theirs**: whatever they have open is
in frame. Do the gesture you came for and nothing else.

## Projects and builds

- `delphi_create` scaffolds console/VCL/FMX projects, DLLs, runtime packages
  and DUnitX test projects (`project-test`: runner + first fixture, green
  at birth; `delphi_test` runs it), an empty group (`project-group`; then
  `delphi_config command=add-project`, once per project), and inside a
  project: `form-vcl`/`form-fmx`, `frame-vcl`/`frame-fmx`, `datamodule`
  and `unit` (a plain .pas; with no project and an absolute `dir`,
  standalone), plus `include` (a .inc for `{$I}`, never registered).
  Everything compiles at birth and is already
  registered in the `.dpr` and the `.dproj`. Then `delphi_config
  command=add-platform` for extra targets. A new project carries the
  version information the IDE writes: `delphi_config command=set-version
  version=1.2.3` keeps the numbers and the keys together, and
  `include=true` makes the binaries carry it (a console is born, as in the
  IDE, without it - the answer says so); `view` reads it back (`version`, `versionIncluded`, and `versionMismatch` / `versionElsewhere` when the file says more than one).
- **Renaming a project**: `delphi_config command=save-as name=<new>` writes
  the new `.dpr`/`.dproj` beside the old ones, which stay: `delphi_delete`
  them (the units are shared, not copied).
- **The folder layout is yours**: inside a project, `dir=` is a SUBFOLDER
  of the project (relative, as deep as you like, no `..`; an absolute one only
  if it is the project's folder or inside it); the
  unit is born there and registered with its relative path.
- **Project membership is the server's job, never a hand edit of the
  `.dpr`/`.dproj`**: an existing `.pas` joins with `delphi_config
  command=add-unit path=<.pas>` (forms get their `CreateForm`, frames do
  not; a `.rc` gets its `{$R}` and its `<RcCompile>`; `paths=[...]` adds
  several, all or nothing), `remove-unit` drops it from the project and keeps the file (even an entry whose file is gone or lies outside what you can read: the way out of a `BUILD-050` on a `<DCCReference>`),
  `delphi_move`, `delphi_delete` and a `delphi_changeset` move, copy and
  delete files as an operator does: what you name goes (`Form1.*` takes a
  unit and its form), and NO project, header or path is rewritten - the
  answer names each file that still points across (`MOVE-023`, `FILE-046`)
  and a pair split in two (`FILE-051`). Then re-point it yourself:
  `add-unit` / `remove-unit`, or `fix-references` for a whole project.
  `view` lists the project's `units`. A file INTO the executable (an
  image, data) is `add-resource path=<file>` (`name=` its id, `value=` its
  type, RCDATA): the IDE's Resources and Images, read at run time with
  `TResourceStream`; `remove-resource` takes it out. A `.jar` of your own in
  an Android project is `add-jar path=<file>` (the IDE's Libraries > Add);
  `remove-jar` takes it out.
- `delphi_build` runs MSBuild. The result declares the real `output`
  path - trust it, do not guess - and `errors`, `warnings` and `hints` as
  MSBuild classifies them (warnings and hints only with `verbosity=normal` or `verbose`: the default `quiet` does not ask for them). `target=Deploy` on Android builds the
  full `.apk`, or the `.aab` for a store build of Android64
  (`BT_BuildType=AppStore`; `BUILD-064`: it does not install on a device);
  a Deploy that stops with `MSB3231` in `CleanAndroidApkRootDir` goes
  through the second time. On a network drive an Android Deploy fails inside
  RAD Studio's own chain when ANOTHER Android Deploy runs on the same share
  at the same time (`E0009`, `E0018`, `E2312`, `MSB4018`, or `MSB3061` with "Could not find a
  part of the path"): the answer says so
  (`networkDriveNote`, `BUILD-083`). Repeating at once fails again: wait a
  minute or two with nothing else deploying there and repeat, or build from a
  local disk; without that note the failure is another one. The
  server generates the deployment manifest if missing, and adds the project
  output to a configuration it does not list (`BUILD-014`).
  It is compile-only and its gate is a whitelist: an element a build does
  not understand, a task, free compiler options or a foreign `<Import>`
  is refused by name (`BUILD-017`), and what the build reads through the
  project - the icon, the manifest, the search paths, a `.rc` - has to
  lie inside your roots or the IDE's library (`BUILD-050`); the refusal names the
  element and the value, so fix the `.dproj`, do not retry. An output
  folder the project does not declare (the `.dcu`, `.bpl` or `.dcp` one)
  is supplied inside the project for that build (`outputSupplied` says
  where; `BUILD-054`), never written to the `.dproj`: a project that
  compiles in the IDE with its `.dcu` next to the sources compiles here
  the same, with them in its binary output folder.
- **A build is what the IDE would build**: only a platform the project
  declares and has enabled (another is refused with `BUILD-046`:
  `delphi_config command=add-platform` declares it, as the IDE does; a `.dproj` whose `<Project>` never closes - an upload cut short - is `BUILD-055`, which says how to put it back, not `BUILD-046`), and
  without `platform` or `config` the ones the project has selected
  (`delphi_config view`: `defaultPlatform`, `defaultConfig`; `set-active`
  changes them, as *Activate* in the IDE). What you build, the
  operator builds the same in the IDE without reconfiguring anything.
- **"Unit 'X' not found" on a platform you just added** (and only
  there): the unit belongs to an installed component whose folder is in
  the IDE's library path for the other platforms only. The failed build
  already says where: `missingUnits[].sourceFolders` - run the
  `delphi_config command=add-searchpath platform=<the one> path=<folder>` (several folders at once: `paths=[...]`, all or nothing, one write)
  it names and build again (one round per library, not two). Before the
  first build on a new platform, `delphi_components platform=<the one>`
  lists the components registered elsewhere and not there. An empty
  `sourceFolders` means no source for that platform: `delphi_report`.
  A unit that only exists under a scope (`Dialogs`: `FMX.Dialogs`,
  `Vcl.Dialogs`) comes back in `qualified`: write it qualified in the
  uses (`BUILD-049`) - there is no folder to add.
- **A project option no other command covers** (an Android keystore, a
  define, a search path of one configuration):
  `delphi_config command=set-property name=<property> value=<text>
  platform=<the one> config=<the one>` writes it in the group the IDE
  would use for that build (neither: the base group, inherited by every
  build); `get-property` says what that build reads and every group that
  sets it; `remove-property` drops it. The value is judged when that
  build reads it, like the rest of the `.dproj`: a keystore outside your
  roots refuses the Android build with `BUILD-050` - re-point it to one
  inside or remove it. The structure of the `.dproj` (`Config`,
  `Platform`, `Base`, `Cfg_N`), the build events and the free compiler
  options are refused (`CFG-132`, `CFG-133`). The version keys
  (`FileVersion`, `ProductVersion`...) live inside `VerInfo_Keys` and are
  not properties: `get-property name=FileVersion` shows the one the build
  reads, `set-version` writes the version, and `set-property` of a key is
  refused (`CFG-158`). A version that counts its builds: `set-property
  name=VerInfo_AutoIncVersion value=true` with the `platform` and the
  `config` of each build you make, and it goes on from the version that
  build has. The `APK_*` properties belong to RAD Studio's
  Android targets: `set-property` of one is refused (`CFG-156`), a project
  that carries one does not build (`BUILD-017`), and `remove-property
  name=APK_RootDir` takes it out wherever it is (`CFG-157`). A
  `<ProjectName>` that is not the project's own name (a path, `..\x`) does
  not build either (`BUILD-017`): write the project's name there.
- **A component that loads a native library at runtime** (a `.so` on
  Linux, `.dylib` on macOS, `.dll` on Windows - OBR's `libzbar`, for
  instance) needs that file shipped with the binary:
  `delphi_config command=add-deployfile platform=<one> path=<the .so>`
  (found under the component's `Library\<platform>\` folder; it is for ONE
  configuration - `config=`, else the active one - and a Deploy of another
  goes without it and says so, `BUILD-068`), then
  `delphi_build target=Deploy`. The file lands next to the binary on the
  target; `view` lists the deployment entries. If you run the binary by
  hand instead, put the library next to it (`LD_LIBRARY_PATH=.`).

## Linux (PAServer)

`delphi_paserver` end to end: `packages` (the PAServer installer ships
with the IDE - `delphi_fetch` its path and `curl` the `download` link, it
is ~70 MB) -> install and start it on the target, from a terminal INSIDE
its graphical session (a GUI launched later through an out-of-session
PAServer aborts with no DISPLAY - measured) -> `add-profile` (an existing
name is refused, never overwritten. It also writes the seat the IDE
reads for its own list - the IDE picks it up at its NEXT start, so do
not expect it to appear in a running IDE. If a profile is on disk but
missing from the IDE, `command=reseat` writes the missing seats
from the files themselves, no PAServer and no passwords needed)
-> `test-connection` -> `get-sdk` ONCE PER TARGET MACHINE, not per
project (pulls the sysroot; minutes. Look first: `command=platforms`
says `ready (SDK present)` when it is already there - then skip it;
re-running is safe and incremental: `already up to date` is success) ->
`delphi_config command=add-platform platform=Linux64` (once per project)
-> `delphi_build platform=Linux64` -> `delphi_package` -> `delphi_fetch`
(`download` link, sha256) to run the ELF on YOUR machine - or run it ON
the target with `command=remote-run` and drive its window with
`delphi_desktop`.

One PAServer per Delphi version: a machine can run several, each on its
own port, and a profile has to point to the one of THIS server's Delphi
(`delphi_paserver packages` gives its installer; 13.1 and 13.2 both say
37.0, so the version number does not tell them apart). Another Delphi's
PAServer refuses paclient, and the answer says so (`PAS-056`).

## Windows (PAServer too)

A Windows target - another PC, or this server's own desktop - is set up
the same way, and without PAServer there is nothing to talk to. On that
machine, once: start `paserver.exe` (it ships with RAD Studio under
`C:\Program Files (x86)\Embarcadero\PAServer\37.0\`; `packages` names the
installer for a machine without the IDE) from a terminal INSIDE the user's
session - never as a service, session 0 has no desktop - and open its port
in that machine's firewall, Windows' or the antivirus suite's (measured:
ESET's was the one blocking). From here: `test-connection host= port=`
(no profile) is the probe - unreachable with the machine answering a ping is
a firewall - then `add-profile ... platform=Win64`, `test-connection
profile=`, and `delphi_desktop profile=` deploys the node on its first gesture.

## Android (`delphi_adb`) - eyes and hands

Flow: `discover` (mDNS) -> `connect address=ip:port` -> `devices` ->
`delphi_build target=Deploy` -> `install` -> `run` -> `logcat` ->
`screenshot` -> `tap`/`key` -> `stop` (force-stops what `run` starts: a hung
app does not close with `key=back`).

- Devices are allowlisted PER WORKSPACE (`AdbAllowedDevices`; absent =
  none): always name your `device=` explicitly, as `devices` lists it, a
  name like `adb-X (2)._adb-tls-connect._tcp` included.
- `logcat`: default 300 lines, inline answers carry the newest 400, at most
  64K characters.
  For the full dump pass `out=srvd:\...\dump.txt`, then read it in
  ranges or download it. Validate app behaviour by logging from your app
  and filtering on your own tag: `filter=MyTag`.
- `screenshot` returns the device screen **in the same answer** (with
  `inline=false`, a download link that works once; over stdio there is
  none - pass `out=` to keep the file). If you
  cannot view images,
  do not guess from pixel heuristics - a nearly-empty FMX form is a
  uniform (238,238,238) gray that looks like a launcher. Prefer logcat
  evidence.
- `tap` coordinates are measured on the screenshot and travel with its
  `frame=` (the server converts them to the device's PHYSICAL pixels) -
  never your .fmx logical coordinates. Phones scale (a 360-logical-wide
  form is 720 physical at scale 2.0). `screenshot region=` with that
  `frame` crops a piece measured on the same image. If your taps land
  nowhere, your layout probably overflowed the screen: fix the form with
  `Align`.
- A wifi-adb device can drop its connection by itself. An
  `[ADB-007 DENIED] NO CONNECTION TO THE DEVICE` answer tells you the
  recovery path; reconnecting may need a human hand
  on the device - say so instead of looping.

## After the server is updated

Your client caches the tool schemas when it connects. If a refusal asks
for a parameter your schema does not have (e.g. `Missing "path"`), the
server was updated after you connected: reconnect the MCP session (or
restart your client) and fetch the tools again. `initialize` tells you
the server version. A NEW optional parameter your cached schema does not
list (e.g. `fragment`) still travels if you send it; the contract you can
trust is `delphi_help command=tool name=<tool>` (`HELP-010`: that tool exists,
but not for this session). A 404 on your session id
also happens when the session expired by inactivity (`[Server]
SessionTimeoutMinutes`, default 720): re-initialize, it is not a failure
(protocol 2026-07-28 has no sessions, so none of this applies).

## When you hit a wall

Every refusal or failure starts with its tag, `[AREA-NNN OUTCOME]`, and
the OUTCOME says what to do (rule 11 of `delphi_help command=conventions`):
`INVALID_PARAM` - fix the call and repeat; `NOT_FOUND` - find the right
name and repeat; `DENIED` - the same call will fail again: do what the
reason says, or change course; `INTERNAL` - the server broke: report it.
And `"ok": true` means the tool did its job and answered, not that what it
found is good: a test run that fails is ok with `result` "fail", a changeset
preview with operations it cannot apply is ok with `unresolved` above 0
and `ready` false (`ready` true: you can commit) -
read those fields.

`delphi_report` files your report (bug / limitation / suggestion /
question) on the server for the operator - it works at EVERY access
level and it is the correct move on an `INTERNAL`, when something looks
broken, when a `DENIED` stops work you need (a feature the operator
turned off), or when a package you need is missing. One honest report
beats twenty blind retries. `command=list` shows the reports of your
workspace (yours and its other agents') and `command=read name=<name>` (or
`<dir>\<name>`, as `list` shows it) one whole - before filing, look whether it
was already reported.

## Access levels

A read-only credential can read, search, navigate, diagnose, list
components, fetch files, file reports and look: `delphi_adb screenshot` /
`logcat`, `delphi_desktop screenshot` / `status` and `delphi_designer
preview` answer it as long as they keep nothing (no `out=`, `state=` or
`project=`) - `tools/list` announces what each tool allows in this
mode (`annotations.readOnlyHint`, `_meta.access`, `readOnlyCommands`) - but
every mutating tool (edit/create/build/run/install/tap...) is refused at
the gate. If you are read-only and need a change, report it; do not fish
for bypasses (there are none).

A workspace may also declare `ReadOnlyRoots`: reference projects outside
your roots that you can read, search and navigate to learn how things are
done in this house, never write (bring a unit, a folder or a whole project
in with `delphi_move copy=true`; a repository with its git, when its git is inside) -
`delphi_workspace` lists them and `delphi_projects` flags them `readOnly`.
If a folder the operator meant to show you answers `GUARD-002`, it was most
likely declared in `ReadOnlyPaths` (which only protects folders INSIDE your
roots) instead of `ReadOnlyRoots`: `delphi_report` it, naming the folder.

You always work inside ONE workspace: what its declaration grants is ALL
there is (an absent switch is off - writing the vault too: an absent
`VaultReadOnly` keeps it read-only -, an absent list is empty - hosts,
projects, devices, vault). A refusal naming `RemoteHosts`,
`RemoteRunProjects`, `DesktopAllowedHosts` or `AdbAllowedDevices` is your workspace's declared
reach, not a server bug: `delphi_report` it if you need more. Where it
declares no device or desktop host, `delphi_adb` and `delphi_desktop` are
not even in `tools/list` (`delphi_help` says which key opens them). A `403` with
`SYS-034` on the handshake means your token is right and its workspace is
closed (one of its settings - its roots, a protection - did not load): the operator's side, not yours.

<!-- contract reviewed: v1.41.0 -->
