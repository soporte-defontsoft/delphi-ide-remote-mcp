# Changelog

All notable changes to this project are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/) and the project adheres to
[Semantic Versioning](https://semver.org/): MAJOR.MINOR.PATCH, where MINOR
adds tools/capabilities and PATCH fixes. The server reports its version in
the MCP `initialize` response (`serverInfo.version`).

## [Unreleased]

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
  blocks it and nothing is written (`RENAME-025` to `RENAME-031`). Only the forms of a program that compiles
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
  (`DSGN-253`). A property the item does not write yet (`DSGN-251`) and a list or a collection inside an item
  (`DSGN-252`) still go with the whole collection. Found by a field report: seven column titles of four grids
  changed with `delphi_edit`, or with all eleven columns sent again for one accent.
- `delphi_designer check-binding` lists apart the components that load without a published field
  (`componentsLoadedWithoutField`): another published field has their class, or their unit registers it, so
  the reader creates them, but the code cannot name them (`E2003 Undeclared identifier`). They do not change
  `clean`, which still means "loads"; the note no longer says "a published field per object" then
  (`DSGN-250`). Found by a field report: a `TDFSDBEdit` with no field among others with one came out clean.

### Changed

- `delphi_edit insert=metodo visibility=published` in a class with no `published` line puts the method in the
  first section, the one with no keyword after the header, only when the class is the root of a form, a
  frame or a data module of its unit - there that section is published and it is where the IDE puts event
  handlers. In any other class it now creates a `published` section, as it does for any other section the
  class lacks (`EDIT-143`): in a class without RTTI that first section is public, so "published" ended up
  public and `EDIT-144` only said so afterwards.

### Fixed

- Searching the uses of a symbol walks every root of the workspace looking for the projects that compile
  against the unit's folder, and renaming a form's root did it once per pass, three times. With a network
  drive as a root, behind a VPN, a rename took up to five minutes. Now once per call.
- A batch of `set` or `insert` `items` that ran out of time after judging every entry, in the judgment of
  the whole form before writing it, answered `DSGN-185` "repeat the same call", and repeated it took as long.
  A batch out of time now answers `DSGN-254`: nothing written, how many entries were judged, and how many
  fit in one call. Found by a field report: 8 entries on a form of 5,300 lines.
- `delphi_package` built its zip next to the destination, in the agent's folder, for as long as packaging
  took; now in the server's own temp, and placed at the end by the writer every product goes through.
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

## [1.33.0] - 2026-12-11

A minor version: `delphi_git commit` takes `paths` and commits only those files, in one call; with
`frame`, `region` is measured on the image like `x,y`; and the tool descriptions are 16% shorter, judged by
what two local models do with them on a bench of 149 tasks. And what that bench, the reviews of the
source, Hermes' tests and Claude Haiku clients found before the release: the repositories and projects a
folder holds, named where an agent pointed; a rename a message no longer blocks; the root form set to its
default as the IDE stores it; a unit only under `{$IFDEF}` not taken as there; the build asking a project
what it compiles; and four answers that made a client stop and guess. Validated before the release
through Hermes on a second machine with qwen3.8-flash-next-unsloth-ud-q4_k_xl (a directed test and its
full test) and through Claude Haiku clients against production.

### Added

- **`region` is measured on the image of `frame`, like `x,y`, in `delphi_desktop` and `delphi_adb`.** To crop
  what it saw on a shrunk capture, an agent had to divide by the scale by hand - the very thing `CAPT-003`
  forbids for a tap. Now, with `frame`, every coordinate of the call is a pixel of that image: `x,y`, the
  release point of a drag and `region`; the server converts them with one converter for both tools
  (`Lsp.InlineImages.FrameRegion`, next to `FramePoint`, sharing its reader of the frame). `delphi_desktop`
  takes `frame` on `screenshot` and `key` too; `delphi_adb` on `screenshot`, where the screen and its scale
  are now measured BEFORE the crop, because the region arrives in screen pixels and the crop is of the PNG
  (the answer is the same as before: the same fields, from the same measurement). A region that does not
  fit the image of its frame is refused before anything is sent (`CAPT-018`). Changed for whoever relies
  on it: a gesture of `delphi_desktop` that carried `frame` AND a `region` in desktop pixels now reads that
  region on the image; one that does not fit the image is refused, one that fits is taken as the image's.
  `test_region_frame_133` (red against 1.32.0 in its eight new checks; its two controls, region without
  frame, green against both). Closed in the review before the release: `frame` on a command that takes no
  `x,y` and no `region` is refused (`CAPT-019`) - it was taken and ignored -; a region so large that its
  edge overflows an integer is refused as one that does not fit, where it wrapped and passed; and a
  `region` measured on a `frame` of another desktop size gets the same note a gesture already got
  (`DESK-039`). Four more checks, red against the build before them.
- **`delphi_git commit` takes `paths`: it stages those files and commits ONLY them, in one call.** Measured
  in the bench of the tool descriptions on two local models: "change the port in config.ini and commit
  it" took read, edit, `add` and `commit`, and both ran out of turns looking for the repository and
  staging. Now the server runs the `add` of `command=add` on those paths (the server's own folders kept
  out, as there) and git commits only them (`--only`, what git does with paths; a new file needs the
  `add` first, measured with git 2.53): whatever was staged apart stays staged. `action=amend` takes them
  too. A path git ignores is refused before anything is staged, with its rule (`GIT-098`; the `add` used
  to stage the others and stop there, saying nothing of them; its note on the ignored path, `GIT-078`,
  said that `status` showed what "did get staged", and now what "is staged now"); with a merge in
  progress, where git does not commit part of one, nothing is staged (`GIT-099`); a commit that fails
  AFTER staging (no identity, a hook) says which
  paths it left staged and how to unstage them (`GIT-100`); paths with no change against HEAD answer
  `GIT-097` with the working tree as `command=status` shows it, not git's own status; a link inside the
  tree to where the session cannot read stops it before git, as for `add` (`GIT-076`).
  `test_git_commit_rutas_133` (15 checks; red against 1.32.0 wherever `paths` with `commit` was
  `GIT-038`; its control and fixture green against both).

### Changed

- **The tool descriptions are 16% shorter: `tools/list` goes from 116,321 to 97,384 characters** (96,514 on
  the bench below), some 4,800 tokens less in every request, measured by what a small local model does with
  them, not by how they read.
  A bench of 149 tasks across the 39 tools ran each candidate text against `qwen4-35b-a3b-nvfp4` with no
  harness - the tool list as functions, the server's instructions as the system prompt, every call
  executed against a test server on a fresh copy of a fixture, what has no real target (a device, a
  PAServer, a database, an API) answered by a simulator - and judged each call by the server (was it
  valid?) and by the task (was it the right one?). A first round of trims by six reviewers kept what held
  and gave back ten that lost; a second round in telegram style - without ambiguity, every parameter name
  kept by a guard - held on every tool once tested tool by tool with five
  attempts per task, except the description of `delphi_workspace`, whose telegram made the model look
  before acting in 54 more attempts: it keeps its fuller text. Where tasks still failed, the descriptions
  of `delphi_config`, `delphi_move`, `delphi_delete`, `delphi_db`, `delphi_package`, `delphi_build`,
  `delphi_styles` and `delphi_git` now say more (+909 characters): what the server does so the model need
  not look first (`config` reads and writes the `.dproj` itself and says what changed; `db` answers how
  many rows changed and writes nothing over `max`), and the step the model missed (a conditional define,
  renaming a project, moving or deleting a unit with its form, where a build leaves its output); on the
  23 tasks that failed most, 71 of 115 attempts became 85, with no loss on the 17 that already passed. A
  shared rule text of the captures (`out`, `inline`, `maxwidth`) is now one text for `delphi_desktop`,
  `delphi_adb` and `delphi_designer`. The guard was meant to keep every message code, number and negation
  too, and it did not: measured afterwards, 24 codes left 12 descriptions (their refusals still carry them)
  and 7 numbers went. A review of every changed text against the code found 13 facts an agent needs that had
  gone with them - the project listed in `RemoteRunProjects` for a Deploy, `AdbAllowedDevices` for a
  device, what `set-property` refuses, who converts with `frame`, the shape of `repos`, where a build's
  binary is (`output`, `outputSupplied`), that full answers of definition/hover/signature need the unit's
  project, among others - and a fourteenth, the fields `requested` and `requestedUpdate` of
  `delphi_installs`, was found by the directed test of this version (the model did not know what
  `requested` was), measured afterwards across every description; they are back (with `commit`'s
  `paths`, +835 characters; `test_un_delphi` U9b, red against the build before). Then the whole
  bench, old list against new, 149 tasks twice each, on two
  models: `qwen4-35b-a3b-nvfp4` 88.9% -> 89.6% of hits, 1,321 -> 1,370 output tokens per hit (the
  difference sits in a handful of long attempts: without the 5 longest, 1% fewer), 2.50 -> 2.57 turns per
  hit, 8.8 -> 8.9 s per attempt; `qwen3.8-flash-next-unsloth-ud-q4_k_xl` 89.9% -> 92.3%, 441 -> 354
  tokens per hit, 2.28 -> 2.13 turns, 7.9 -> 6.7 s per attempt. Every call was also checked against the
  schema it was given (a tool, a parameter or a command that does not exist, a null value, arguments
  that are not JSON): 6 -> 0 in 870 and 901 calls with the first model, 2 -> 0 in 683 and 629 with the
  second.
- **`delphi_workspace` names the declared update `delphiUpdateRequested`** (it was `delphiUpdate`), as its
  sibling `delphiVersionRequested`; `delphi_installs` says `requestedUpdate` and `installedUpdate`. The
  value is the same, `[Server] DelphiUpdate` of the server's settings; a client that read `delphiUpdate`
  reads the new name. `test_un_delphi` U9/U10.
- **Building from source: a Release build leaves what to deploy in one folder.** `BuildGroup.bat`
  ends a Release build by assembling `DistribuirEjecutables/` in the shape of the server's folder
  (the four `.exe` and `node/`), so an installation is updated by copying its content over it with the
  service stopped; `BuildGroup.bat distribuir` rebuilds the folder alone. Never versioned; no
  `settings.ini`, tokens or connection files.

### Fixed

- **`GIT-082` names the repositories below the folder before it suggests `init`.** Measured with a small
  model in a bench of the tool descriptions (qwen4-35b-a3b-nvfp4, 2 of 3 attempts): asked to commit a file
  of `<root>\Facturas`, it ran `status` on `<root>`, read "command=init makes one there" and initialised a
  NEW repository above the one it was looking for. Now, when the folders right below are repositories,
  `GIT-082` lists them and says to pass one as `repo` (and that `init` would make a new one above them);
  `init` and `clone` are only suggested when there is none. The folders are judged by the one question the
  tool already asked (`TieneGit`), only those this session reads are named, and a link is not crossed.
  `test_git_repos_debajo_133` (G1 red against 1.32.0; G4, the link not crossed, red against a mutant that
  crosses it).
- **A tool that takes a project names the projects it finds where the agent pointed.** Same bench: given
  `<root>\Facturas`, the model passed the FOLDER as `delphi_config`'s `project` 22 times, read `LSP-016`
  "use delphi_list" and spent two or three of its turns finding `Facturas.dproj`; 11 more times it passed
  `<root>\Facturas.dproj`, which does not exist, with the project in `<root>\Facturas\`. The one helper
  every tool asks "a folder where a file goes?" (`Lsp.Guard.CarpetaEnVezDeFichero` / `NoEsFichero`) takes
  now the extensions the tool wants: the `LSP-016` of a folder names the files of those extensions in it,
  and the "does not exist" of `<dir>\X.ext` names them in `<dir>\X`. Only files this session reads are
  named, one level, no links, at most ten. `delphi_config` asks for `.dproj`/`.groupproj`, `delphi_build`
  and `delphi_paserver` for `.dproj`; every other caller keeps its text, byte for byte. In the same way,
  `delphi_styles` `view`/`get`/`set`/`clone`/`delete`/`insert` on a folder of styles names its `.style`
  files and says that `lint` and `build` take the folder (`STYLE-002`; the bench asked for "the version
  that is embedded", and the model ran `view` on the folder and never `build`), and the plain `STYLE-002`
  lists `insert` too, which it refused without naming. `delphi_help` `tasks` says how a project is renamed
  (`save-as`, then delete the old `.dpr`/`.dproj`): asked to rename one, the model read that table and found
  nothing, 0 of 5. `test_carpeta_proyecto_133` and two checks of `test_remoterun` (red against 1.32.0 in
  their new checks; the controls - a folder with no project, `delphi_read` of a project's folder, a missing
  project with no folder of that name - green against both). Closed in the review before the release: the
  note of a folder of styles names only the text styles that `lint` and `build` take (it listed
  `.bin.style` files too); and `delphi_create` of a unit, form, frame or data module with a FOLDER as
  `project` names the projects in it like every other tool, where it only said it was not one (`CFG-033`):
  one answer (`Lsp.Guard.NoEsProyecto`) for every tool that takes a project. C11 and C12 of the same
  battery, red against the build before them.
- **`delphi_rename_symbol` blocks on a string that IS a code name, not on prose that names it.** A field
  report (an agent on a real FMX project, 1.32.0): renaming a routine was refused with `RENAME-020` by the
  text of its own exception, `'<Routine>: %s has no window of its own...'`, and the agent renamed four
  files by hand - less safe than the semantic rename it was denied. Measured in that project (103 files): 24
  such messages blocked the rename of 19 routines, while every lookup by name it has (`FindComponent`,
  its own helper over it, `MethodName`, `GetStrProp`) passes the bare name. The blocker exists for what code
  finds BY NAME at run time; it fired on any string holding the word. Now a string blocks when it IS a code
  name - one or several, dotted, separated by `,` `;` or `|`, with an optional `()`: `'X'`, `'Unit.TX'` for
  `FindType`, `'A;B'` for a dispatcher, `'Owner.X()'` - and one segment is the symbol; a string where the
  name is prose (a message, a log) only warns, like a comment (`RENAME-007`). The rule is one grammar of our
  own, named and declared (`Lsp.Pascal.CadenaQueNombra`: no compiler or IDE knows which string is looked up
  by name), and `delphi_references` lists those strings in `nameStrings` (`stringMentionsCount` still counts
  them all). `RENAME-020` names the unit and line of each one (it said how many, not where), and the preview
  note says that a name built at run time - concatenated or read from data - is seen by no check.
  `test_rename_prosa_133` (red against 1.32.0 in its four new checks; the three shapes that must keep
  blocking, a qualified name, a list and an expression, green against both, and pinned by the unit tests of
  the grammar); `test_rename`'s fixture string, prose until now, is the bare name. Closed in the review
  before the release: a string is told from code by the whole text, as the compiler reads it, not by its
  own line - after a `{` comment of several lines that closed on a line with an apostrophe,
  `FindComponent('Edit1')` was taken for code and the rename went ahead (P8 of the same battery, red
  against the build before).
- **`delphi_designer set` on the ROOT form to its property's default stores nothing, as the IDE.** A field
  report (an agent on a real FMX project): `set Quality=SystemDefault` on the form - its default - left
  `Quality = SystemDefault` in the file, while the same on a component inside answers `notStored`
  (`DSGN-165`) and writes nothing. The judge of the IDE's writer was never asked for the root, since 1.22.1
  ("the root, as is"). It is now, narrowly: only whether the writer stores what was SET. A property it does
  not store is taken out and answered `DSGN-165`, as for a component; the rest of the root's block is not
  touched (its class is the project's, which the helper replaces with its ancestor, and its lines are the
  most edited); and nothing changes when the writer writes something of the root that is not already there
  (a property stored under another name would be lost), when its reader skipped the property (one the
  project's class declares) or when it does not answer. `test_designer_raiz_defecto_133`, FMX and VCL (red
  against 1.32.0 in its five new checks; a non-default root value and a component inside, green against
  both). Closed in the review before the release: the root is judged as its components are, on the object
  the IDE's reader loaded and with the line where the file has it - an event or a reference set on the root
  (`OnCreate=FormCreate`) was taken out as not stored, and `Width` next to `ClientWidth` answered
  `DSGN-165` where the IDE keeps it -, and what the judge read counts when the file changes before the
  write (R7 and R8 of the same battery, red against the build before). And `DSGN-165` says the file has
  no line for the property, one that was there taken out: the directed test of this version found the
  model reading the file again to know.
- **Three answers said what the server does not do.** `delphi_styles`'s missing `path` (`STYLE-030`) named
  the file commands `view/get/set/clone`, and `delete` and `insert` take one too; `delphi_config
  set-profile` (`CFG-014`) said the project "will deploy and run" through that profile, and `remote-run`
  takes its own `profile`; and the note of a listing that hid the server's temporaries (`LIST-004`) named
  the internal folder they live in, which an agent has no reason to know.
- **The build asks a project what it compiles: its `<MainSource>`.** Every gate of `delphi_build` that
  needs the project's main source - the output of a package with no folder declared, the `{$I}`/`{$R}`
  and `in` paths of the sources, the notes of `W1033` - and the reader of a project's units and the
  stamp of its settings took the `.dpr` or `.dpk` with the NAME of the `.dproj`, while msbuild compiles
  the `<MainSource>` it names. Measured: a `.dproj` with no `AppType` whose `<MainSource>` is a `.dpk`
  went to dcc64 with the IDE's shared `Bpl` and `Dcp` folders as its output, outside every root (the
  package was broken on purpose: nothing was written); and the `in` paths of a `<MainSource>` in another
  folder were judged by nobody. One reader now answers them all (`Lsp.Dproj.FuentesDelProyecto`); the
  name of the `.dproj` is only for what the server creates. `test_fuente_principal_133` (K1 and K2 red
  against 1.32.0; its controls green against both).
- **A unit that a `uses` has ONLY under `{$IFDEF}` is not taken as there.** Measured on a VCL form with
  `Vcl.Dialogs {$IFDEF DEBUG}, Data.DB{$ENDIF};`: `delphi_designer insert` of a `TDataSource` added nothing
  and said nothing - the reader of the unit joins the branches - and the project built in Debug and failed
  in Release with `E2003`; `delphi_edit adduses` said it was already there. Now both see it, by the reader
  of directives (`Lsp.ProjectUnits.UnidadSoloEnCondicional`): `adduses` and `insert` refuse with `USES-027`,
  writing nothing. A unit after the `{$ENDIF}` is not conditional. Found walking the directed test before
  it went to a model: `adduses` with no `section` (the implementation) of a unit the interface has only
  under the conditional still answered `USES-009`, "already in the interface uses"; it is `USES-027` too
  now. The other way round stays `USES-009` (the implementation never serves the interface, and that
  answer already says to move it). `test_uses_condicional_133` (U1, U2 and U5 red against the build
  before; U3, U4, U6 and U7, controls, green against both).
- **The daily copy in the trash asks the write gate about itself, not only about its folder.** A link left
  where the copy goes, to a file outside the roots, answered "already there" and the edit went on with no
  copy; a dangling one ended in `SYS-009`. Now the copy and the trash path of a delete ask the same judge
  (`Lsp.Papelera.DestinoDePapeleraDenegado`): its folder and the copy itself, by the real path, and the
  edit is refused with nothing touched. Measured first that the hole a reviewer proposed does not exist:
  `CopyFileW` that does not overwrite does not follow a dangling link (error 80) and creates no victim.
  `test_papelera_enlace_133` (E1 and E2 red against the build before; C1, the plain edit, green).
- **`delphi_config` says the framework and application type msbuild sets for the default build.**
  `frameworkType` and `appType` were the FIRST in the text, also one of a group whose condition does not
  apply; now they are read by the judge of every other property (`EffectiveProperty`), which the settings
  of the engine already used. `test_revisores_tanda3_133` P5 (red against the build before: FMX and
  Console for a VCL application).
- **`delphi_api` reads a declared charset with blanks around `=` or in quotes**
  (`Content-Type: text/plain; charset = "iso-8859-1"`), as the help pages already were: it only looked
  for `charset=` and returned the text as binary. One reader of the label for both
  (`Lsp.Codificacion.SiguienteCharset`). `test_api_129` A13b (red against the build before).
- **One rule, one place: what the landscape review before 1.33 found written twice.** No answer changes
  (the batteries that walk each one stay green; `test_paisaje` keeps one row per rule): the walkers that
  follow a link while reading (`Lsp.Guard.TEnlacesSeguidos`, for the jail's walker and the mover's, which
  now also skips a vault reached through a link); a caller over HTTP with no valid name gets its own
  identity, never the operator's (`NuncaElOperador`, three copies); the `WxH` of a capture (`TamanoEnTexto`); a
  declared place that a path falls in (`LugarDeclaradoQueCubre`: a list that denies denies a path it cannot
  resolve, one that grants grants nothing); the text of a source as the engine reads it; a whole
  identifier in a line; the unit of a new form, frame or data module (one composer, byte for byte as the
  five templates wrote it: `test_revisores_tanda3_133` P7); the lines of the form helper's protocol, each
  with one writer, and its error with the exception's class; a property reference and the class of an HTTP
  failure as fields, not text joined and split again; component names compared as Pascal compares them;
  the server's folder cut off a path by the path judge. The Align a VCL class does not store, guessed by
  a list where the loaded class is the judge, is declared as such: it can only shrink.
- **Four answers two clients had to work out on their own.** Three from the full test of 1.33.0
  (qwen3.8-flash-next through Hermes; its verdict was to publish, with no wall and no description that
  lies). `vault_search` by name
  matches a glob against the WHOLE name, so "test-1330" does not find `test-1330-completo.md`; `VAULT-013`
  said only names were searched, and now says that too (`*part*` for a piece of one). `DSGN-086` refused
  to delete a component whose handler held only a comment, which is right (the body is not empty and the
  IDE keeps it too), but said "with code": it now says code, locals or a comment. And the house rules say
  that `accents=` counts the bytes of the whole file, not of the lines shown. A Haiku client against
  production then asked `delphi_edit insert=metodo visibility=published` in a form class with no
  `published` line, did not see the word in the file and could not tell where the method went: `EDIT-144`
  now says it, the first section, with no keyword - published in a form or any class with RTTI, public in
  a plain class. None of them is in `tools/list`. `test_vault`, `test_designer_edit` V6 and
  `test_menores_133` M1 and M2 (each red against the build before).

### Documentation

- **The documents, read against this version before the release.** `docs/TOOLS.md`: the field
  `delphiUpdateRequested`, `region` and a drag's release point measured on the image of `frame`, a crop
  that carries its `frame` (the old rule of adding its origin by hand was gone from the answers since
  1.29.4), `commit` with `paths` in the workflow of a repository, and the server's temporaries no longer
  named. `README.md`: a string that IS a code name blocks a rename and one that is prose does not; what a
  Release build leaves to deploy; which models test before each release. `skills/SKILL.md`: `frame` for
  the taps of Android, `RemoteRunProjects` for a Deploy, where `published` goes (`EDIT-144`), how a project
  is renamed. `docs/VAULT.md`: a name search matches the whole name. `docs/ROADMAP.md`: non-visual
  components and collections were still listed as declined after 1.32.0 delivered them.
  `src/UnitTests/README.md`: two fixtures it did not list, and the grammar the Pascal one pins. And the
  description of `adduses` says that a
  unit only under `{$IFDEF}` is refused (`USES-027`), where it said it was skipped.

## Earlier versions

Each earlier line is kept whole, entry by entry, in `docs/changelog/`:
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
