# Changelog

All notable changes to this project are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/) and the project adheres to
[Semantic Versioning](https://semver.org/): MAJOR.MINOR.PATCH, where MINOR
adds tools/capabilities and PATCH fixes. The server reports its version in
the MCP `initialize` response (`serverInfo.version`).

## [Unreleased]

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

## [1.32.0] - 2026-12-08

A minor version: what agents asked for in their field work, what a harness of 92 questions through
Hermes measured, and what the reviews of the source found before the release. `delphi_designer set`
writes several components in one call (`items`), takes a whole list or collection as a value, and
places an aligned control where `before=`, `after=` or `index=` say on the form too (`alignedOrder`);
`insert` places non-visual components and adds the units their editors ask for; `flatten` makes an
inherited form stop inheriting; `delphi_styles` removes and adds a part inside a style; `delphi_edit
insert=metodo` creates the section a class lacks. Editing a form is faster: the IDE's judge stays
running between edits. Validated before the release through Hermes on a second machine with
qwen4-35b-a3b-nvfp4 (its full test and directed tests of what changed) and through Claude Haiku
clients against production.

### Added

- **`delphi_designer set` takes `items`: several components in ONE write, all or nothing.** A field report
  counted about 50 calls to lay out one ticket, one `set` per component. `items` is a list of
  `{component, prop, value}` or `{component, props}`; each entry is judged as a single `set` judges it, on
  what the entry before it left - its properties as the IDE's writer stores them and what it does to others
  (`othersWritten`) -, and if one is refused nothing is written (`DSGN-196`, with how many fitted when the
  time ran out). An entry that changes nothing says so and does not stop the others. A rename and a move go
  alone (`DSGN-220`); `items` with a loose `component` is refused (`DSGN-219`). `set` of one property and
  `set` with `props` are now the same code (they were two copies). `test_set_items_132` (red against 1.31).
- **`set before=`, `after=` and `index=` place an aligned control there on the form too.** Among controls
  aligned the same way in a parent (Top, Bottom, Left, Right, in FMX and VCL), their place on the form comes
  from their positions, not from the file order: three `Align = Right` buttons kept their places after
  `set index=3` of the first, and the answer said it was placed. Now the positions of the whole group are
  tied in the proposal, which the framework breaks by the file order (as `AlignObjects` does), the IDE's
  load lays them out once, their positions are written as its writer stores them, and where they end up is
  measured before writing: `alignedOrder` lists them, from left to right or from top to bottom, with
  `DSGN-222`; if they would not end up in the file order, nothing is written (`DSGN-223`). A control whose
  `Align` is its class's default, which the form does not write (a `TStatusBar`'s `alBottom`), counts in its
  group too: the IDE's own loader says each control's `Align` as its class has it (the helpers' protocol
  goes to 21). In the VCL a graphic control aligned among window controls (a `TSplitter` between two
  `alLeft` panels) cannot be placed by the file order - the IDE writes graphic controls first -: when one
  stands after a window control on the form, before the move or after it, `before=` and `after=` place the
  control next to the one they name by its position, as dragging it does, the splitter itself too, and the
  others keep their order (`DSGN-241`, checked by the load before writing, with the controls it moved
  past); `index=`, which names no neighbour, is refused and says to name one (`DSGN-239`), and a neighbour
  that is not aligned the same way is named (`DSGN-242`). Whether a control is a graphic one is said by
  the IDE's loader from its class, not by the class table, where a class without source counted as
  neither. A control already at that place in the file but not on the form is placed too: it answered
  `DSGN-141` ("already at position") with the control still on the other side, and a splitter asked to go
  after a panel answered `DSGN-136` (both measured on production, in FMX and in the VCL, by the review of
  the diff before the release); one already there on the form, with nothing to move in the file, says so
  (`DSGN-244`). Measured through three Haiku clients against production, three times: each
  placement in one call. `test_orden_alineados_132` A1-A4, A6-A8, A10, A12-A14 and A16 (red against 1.31 or
  the previous build), A5, A9, A11 and A15 as before.
- **`delphi_designer set` writes a list or a collection with its whole value.** A field report set the query
  of a dataset (a `TStrings`) and got `DSGN-091` with the value on several lines and `DSGN-092` with it on
  one, "lists ... with delphi_edit"; collections (columns, panels) the same. `value` now takes a whole list
  `( 'a' 'b' )` or a whole collection `< item ... end >` as the form writes them, on several lines if
  needed, and replaces what the property held. The IDE's own form converter (the 32-bit helper) says
  whether it reads it (`DSGN-227` with what the parser said, nothing written) and writes it as the IDE does
  - quotes, accents as `#N`, long lines cut -, then the load judges it as any `set`. A list of a `TStrings`
  goes in `Prop.Strings`, and `prop=Lines` is enough when the designer table says it is one; a list on a
  property that is not a `TStrings` is refused (`DSGN-225`). An unquoted string that starts with `(` or
  `<` (`Caption=(beta)`) is still a string, decided by the property's type. A change inside a list is now
  seen by what compares a component's properties (it saw only the list's first line, `(`).
  `test_listas_colecciones_132` (L1-L4 and L6 red against 1.31).
- **`delphi_styles` removes and adds a part INSIDE a style.** A field report turning a piece of a `.style`
  from raised to flat had to remove nested parts and add another, and `delphi_styles` only had `set` (one
  property), `clone` and `delete` of a whole style: the block was rewritten by hand with `delphi_textedit`.
  `delete` with `child` now removes that part and what it holds (`STYLE-078`); `insert` adds one
  (`classname`, its `StyleName` in `name`, `props` as in `set`) as the last part of `child` or of the style
  (`STYLE-079`). Both are judged by the FMX reader before writing, as `set` is: a class FMX does not have,
  or a property the class does not publish, is refused and nothing is written; a name another part of the
  same place already has is `STYLE-076`. `test_styles_partes_132` (E1, E2, E5 red against 1.31; E6
  `delete` of a whole style as before).
- **`delphi_designer flatten`: an inherited form stops inheriting.** A field report rebuilt what a form
  inherited by flattening it by hand - `inherited` to `object` with the effective values, and the class
  moved to the base in the unit - because the designer refuses to delete or restructure what comes from the
  ancestor (`DSGN-084`). `flatten` does it with the usual judges: the IDE's form writer, with the form loaded
  with its whole chain, writes it flat (every component an `object` with what it has from the chain); what
  that writer does not store by itself (events and references: the helper has no code) is carried from
  the forms of the chain and placed where the writer puts it, by the order of EACH component's writer
  (the helper's `--orders`, protocol 19); the class now descends from the base of the topmost form of the
  chain (found by the project's engine) and declares the fields it inherited, with their units in the
  uses; and the IDE's reader loads the result with its new unit before anything is written (`DSGN-238`).
  A handler that only a class being left declares would be lost: refused, naming it (`DSGN-234`) - declare
  it in the class first. What those classes declare besides components and handlers is listed in
  `notCarried`. `test_designer_aplana_132` (F1-F6 red against 1.31; the project compiles with the flat
  unit; F7: the chain's files are not touched).
- **`delphi_edit insert=metodo` creates the section the class lacks.** Asked for a visibility the class did
  not have (`protected` in a class with only `private`), it answered `EDIT-055` and the agent wrote the
  section by hand in a second call. The section is now created where the IDE keeps it - before the first one
  that comes later in the order strict private, private, strict protected, protected, public, published, or
  at the end of the class - and the answer says so (`EDIT-143`). A word that is not a visibility is refused
  (`EDIT-142`) instead of becoming a section. `test_v012` C7 (red against the previous build).
- **The server log says what each judgement of a form cost**: the stage, the package box, the copies and the
  form helper itself, one line per run. Measured with it: on a 180 KB FMX form the form helper takes
  1.0-2.4 s of each judgement and the form itself 0.6 s.
- **`delphi_designer insert` places non-visual components, and every insert brings the units its class's
  editors ask for.** The designer refused a non-visual class (`DSGN-079`) and the house rule sent the agent
  to write the block, the field and the uses by hand; the FireDAC datasets (`TFDMemTable`, `TFDQuery`),
  `TClientDataSet` and the like were all done that way (field report, 6 Dec). A non-visual component now
  goes where the IDE keeps it - measured in the IDE's Samples: on the form itself in every VCL form, after
  the controls in 124 of the 128 that have both; in FMX the form writes its children (an FMX `TTimer`)
  before the components with no parent, and the order judge places it - with its `Left`/`Top` in a free
  spot (or the one `props` gives), its block as the IDE's writer stores a new one (a `TFDMemTable` brings
  its `FetchOptions` and `UpdateOptions`), its field and its unit, in a form, a data module or a frame; the
  answer says `nonVisual` and its note (`DSGN-212`) where it landed. Dropping it does what it does in the
  IDE, because the form helper now CREATES it as the designer does - its class's constructor on the loaded
  form, then what `props` set -, not a rule of ours: a `TFDQuery` takes the form's connection
  (`Connection = FDConnection1`) and a VCL `TMainMenu` becomes the form's `Menu` (`othersWritten`). A
  `parent=` other than the form is refused (`DSGN-208`); so is a class that lives inside another component
  by its own `HasParent`, asked of the loaded class - a field inside its dataset, a menu item (`DSGN-210`;
  an action or a binding link says so only inside its list, and alone its class keeps it on the form) -, a
  designer root (`DSGN-079`) or an FMX 3D object (`DSGN-215`, by hand inside a `TViewport3D`); without
  the helper's answer nothing says which, so a non-visual one is not written
  (`DSGN-211`). And when the IDE drops a component it also adds what the class's selection editors ask for
  (`RequiresUnits`, the types of its events): seven FireDAC units for a `TFDMemTable` (in 23 of 23
  Samples forms), `FireDAC.VCLUI.Wait` (or `FMXUI`) for a `TFDConnection`, `FireDAC.DApt` for a
  `TFDQuery`, three `FMX.ListView` units for a `TListView`, `Data.DB` for a `TDBGrid`. The form helper now
  asks those editors themselves, only for `insert` and with the IDE's packages loaded (about 2 s more on a
  form with only standard classes), giving them a whole `IDesigner` whose `Root` is the loaded form, with
  the framework they ask for (`ActiveClassGroup`: the unit's `%CLASSGROUP`, `DesignerExtention`), and
  `insert` adds what they answer, for controls too; if the helper cannot answer with them, it is asked
  again without them, and only the units are lost. What could not be added is named in `unitsNote`: an
  editor that failed when asked (`DSGN-209`), a `uses` split in `{$IFDEF}` branches that will not take
  them - the insert is written anyway, the field compiles without them (`DSGN-213`) -, a name that is not
  a unit (`DSGN-216`), or editors that could not be asked (`DSGN-214`). The helper's protocol goes to 17.
  `test_insert_no_visual_1320` (N1, N5, N10, N11, N19 and N21 red against 1.31.x or against the first cut of
  this entry).

### Changed

From a harness of 92 questions run through Hermes with Qwen3.8 Flash Next UD-Q4_K_XL (76 right and none
that fails to compile with this server; 55-59 and 17-23 without it). Measured in its data: the errors of
this server did not decide which questions failed (0.50 per question in the failed ones, 0.83 in the rest),
they cost calls and time. Four codes were 73 % of them, and the vault was never used.

- **A path the IDE has under another name says where it is (`WS-025`).** The model guessed the source of the
  RTL and FMX (`source\rtl\common\System.SysUtils.pas`, `source\FMX\Types.pas`): 28 `WS-008` in 19
  questions, 50 calls to reach the real file, and every pause of Hermes's circuit breaker started with three
  of them in a row. When a path that a reading tool names does not exist and lies inside the IDE's
  installation or its library, the refusal (`WS-008` of `delphi_search`, `delphi_list` and `delphi_package`,
  `LSP-011` of `delphi_read` and of the engine tools) adds what the IDE's own source folders - its Browsing
  and Search Path, where the compiler and Ctrl+Click find a unit - have with that name: the same name, or the
  folder written as the namespace (`FMX\Types.pas`, and the folder `FMX\Controls`, are `FMX.Types.pas` and
  `FMX.Controls.pas`), or a few that end with it. 25 of the 28 get the real file. Nothing is suggested
  outside that zone. `test_informe_flashnext_132`.
- **`TEST-018` says how to make a console checker a test in one call:** `delphi_config command=save-as
  project=<its .dproj> name=<its name>Tests`. Six checkers named `SearchUrlCheck`, `LeapYearsHost`...
  cost 5-10 calls each, rebuilding the project under another name.
- **`delphi_create` takes an absolute `dir` that is the project's folder, or inside it,** as its relative
  part, which goes through the same check as any `dir`. Eight of the 92 sent the whole project folder and got
  `CREATE-001`; outside the project it still does. The parameter's description and `CREATE-001` say so:
  both still said "no drive, no absolute path" (the directed test of 1.31.1 through Hermes with
  qwen4-35b-a3b-nvfp4).
- **A qualified `delphi_docs` search that finds nothing tries again without its unit,** and without a `_`
  stuck to a name, and says so (`DOCS-018`): `FMX.Types.TControl.HitTest` finds
  `FMX.Controls.TControl.HitTest`, `System.Generics.Collections.TList_.Sort` finds `TList.Sort`. Six of the
  nine `DOCS-006` were that. A name of two parts (`FMX.Editors`) or a phrase is not retried.
- **`delphi_workspace` says the workspace has a vault (`WS-026`)** and how to start, when its tools are
  announced. The server's instructions say it, but a client with deferred tools does not show them; the
  vault was used 0 times in the 92 and `delphi_workspace` was the first call in 78.
- **Editing a form is faster: the IDE's judge stays running between edits.** Each judgement of `set`,
  `insert`, `delete` and `set parent=` started the form helper again - in an FMX form of 180 KB, 2.9 s of a
  judgement against 0.7 s for the form itself. The helper now starts once (`--serve`) and answers one
  judgement per line of its input, inside its container. The server keeps up to four, one per package box and
  kind (with or without the IDE's packages, which a form loads only when it needs them); it retires one after
  50 judgements, after five idle minutes, when it dies, or when its answer says it was hurt (an access
  violation or out of memory, `RECYCLE=`), and a judgement whose live helper died before answering runs again
  with one of its own. Measured on that form: a `set` from 9 s to 3.3-3.9 s, an `insert` from 15 s to 8 s,
  four items at once from 53 s to 22 s. `preview` and the other reading commands still start one helper
  each. The helper's protocol goes to 18. `test_juez_vivo_132` P0 and J1-J3 (red against 1.31).
- **A form whose frames live in another folder of its project is judged in one pass.** Each judgement of
  such a form ran the helper twice: once without the frames (it finds them substituted) and again with
  them. Within one call, what a form needed from other folders is now brought from the first pass of its
  next judgements, and forgotten when the call ends (what one session may read, another may not). If a pass
  with it does not come out, it runs again without it, as before. Measured on an FMX form of 180 KB with
  its frames elsewhere: an `insert` of four items made 12 judgements, all different, and 24 helper runs;
  now 13, and the call went from 26 s to 17 s (53 s before the live judge). `test_juez_vivo_132` L1 (red
  against the previous build: twice the runs).

### Fixed

- **An event inside a collection item survives a `set` of its component.** A `set` on a `TButtonGroup`
  (or anything whose collection items have events) dropped the `OnClick` of its items: the IDE's loader
  does not apply events (it has no code), so its writer wrote the items without them, and the answer put
  it down to the load (`loadRemoved: Items[0].OnClick`). What the loader could not apply is now kept from
  the file inside a collection too - for the component set, for the neighbours the change touches and in
  `flatten`. `test_revisores_132` R2 (red against the previous build).
- **A `set` of an inherited component to the value it already inherits writes nothing.** Setting
  `Button1.Caption` of an inherited form to its ancestor's own value wrote an `inherited Button1` block
  with that value, which the IDE does not write - and from then on a change of the caption in the
  ancestor no longer reached the child. It is now "nothing changes", as for any other component, and in
  a batch (`items`) an inherited entry that changes nothing leaves no empty block either.
  `test_revisores_132` R3, R3b.
- **`delphi_db` refuses a field named twice in `values`.** `values` is one row, but an `insert` with the
  same field twice kept the last value and said nothing - an agent that meant two rows got one, the
  second (an `update` was already refused, by the database). Now `DB-032` names the field and both
  entries, and nothing is written. `test_db_escrituras_129` E16 (red against the previous build).
- **Descriptions and messages name a parameter as the schema does.** Seven texts of `delphi_upload` said
  `chunkSha256` and the description of `delphi_list` said `includeTrash`, while the schema publishes
  `chunksha256` and `includetrash`: a client that validates arguments against the schema refused the
  name the text gave. `test_docs_consistency` now checks the server's message catalog (`Lsp.Texts`) for a
  parameter written with capitals the schema does not have.
- **`STYLE-034` names what is being created.** A `delphi_styles insert` without `name` was told "the
  StyleName of the new style"; it creates a part. `test_styles_partes_132` E7.

  These three came from the full test of the 1.32.0 candidate by Hermes with Qwen4 35B-A3B NVFP4.

- **`delphi_designer delete` writes what removing a component does to the others, as the IDE does.**
  Deleting the `TAction` of a button removed its `Action = Action1` line and nothing else, so the button
  was left with no text: while linked, the IDE does not store the `Caption`, `Hint` and `ImageIndex` the
  action gives, and when the action goes it writes them. Deleting an `alTop` panel left the controls below
  it where they were. The form helper now frees the deleted component on the loaded form, as the designer
  does (`--removed`): each class reacts to its own notification, and what that changes in the other
  components is written and listed in `othersWritten` (`DSGN-207`), as `set` and `insert` already did.
  When the helper cannot answer, the delete is written as before and `ideNote` says so (`DSGN-217`).
  `test_designer_otros_131` B1-B3 (B1 and B3 red against 1.31.0).
- **A tab inserted with the agent's own `TabOrder` is dropped as the IDE drops it.** `insert` of a
  `TTabItem` with `props=TabOrder=1` left the tab control's `TabIndex` where it was and the new tab with
  `IsSelected = False`; without `TabOrder` it became the active tab. The insert only dropped the control
  (`--dropped`) when the IDE was to give it its tab order, and the helper dropped it after applying what the
  agent set, so it was the drop that won. The IDE drops first and the Inspector sets the value afterwards: the
  helpers now do the same, and an insert always drops a control that has a tab order.
  `test_designer_otros_131` T6 (red against 1.31.0).
- **A class written with a unit that does not declare it says where it is.** `info` and `insert` of
  `Vcl.Foo.TButton` answered `DSGN-015`, "a typo, a class of the other framework or a component that is
  not installed", about a class that is installed. Now `DSGN-218` names the unit that declares it
  (`Vcl.StdCtrls`) and how to give it. `test_designer_otros_131` C4 (red against 1.31.0).
- **A form file with no object gets one answer.** `tree` answered a null root, `layout` the refusal of
  `check-binding` (`DSGN-031`), and `get`, `set`, `insert` and `delete` `DSGN-014`. Every command that
  opens the form now answers `DSGN-014`, and it says what to do: bring back a copy from the trash, write the
  whole text with `delphi_upload` (which the IDE's form parser judges) or `delphi_create` a new form - it
  said only "The file contains no object". `test_designer_otros_131` S14 (red against 1.31.0) and S14b.
- **`insert` no longer reports a `previous` value for a new component.** With `props`, each property
  listed what the block composed for the drop held before the agent's value - never written, and not the
  IDE's: a `TTabItem` with `TabOrder=1` said `previous: 1` while the IDE stores `0` in every tab
  (`storedAs`). Only `set`, which changes a component that exists, says `previous`.
  `test_designer_otros_131` T6b.
- **A changeset commit counts lines only of the text files whose content it changed.** It reported
  `-2133 lines in total` for a deleted `.res` and `-14 lines` for the source of a `move`, which loses
  none. A binary (the rule `delphi_read` uses) and a move now get no count; an edit, a create and a
  deleted text file keep theirs. `test_changeset` L1.
- **`delphi_package` never builds its zip outside the roots.** Its zip in progress is born next to the
  destination's REAL folder, and only the final placement asked the gate of replacing a file: with `outfile`
  through a junction out of the roots and a link back to a `.zip` inside, the zip was built in the folder
  outside (measured with a watcher on that folder) and only then refused. The whole placement gate is now
  asked before packing anything. `test_puerta_escribir` W4 (red against the previous build).
- **A copy in the trash is reached only by its own path there.** Named through a link that leads into the
  trash, `delphi_delete` put it into a second trash and `delphi_move` took it out without asking whose copy
  it was, leaving its owner marker behind. Both now refuse it (`GUARD-048`): a copy is restored or purged by
  its path in the trash, where its owner can be told. The changeset already refused it (`GUARD-004`).
  `test_papelera_restaura_1311` D1 (red against the previous build).
- **A changeset delete whose trash copy could not be reopened says so at preview.** It was staged with a
  clean preview and the commit rolled back with `GUARD-047`; the preview now rehearses a delete as the
  commit will do it. `test_papelera_ruta_larga_1302` P7 (red against the previous build).
- **A sealed copy in the trash with no owner marker is no longer anybody's to purge.** Every copy the trash
  stamps (deleted, replaced, before-restore, corrupt) carries the marker of the agent that made it, written
  next to it as `<copy>.by`. When that path did not fit the writer's limit - a copy of 230 to 259 characters,
  from a file of about 188 to 217 - the copy was left without it, and any agent could purge it, someone
  else's included. Now no agent purges a sealed copy with no marker (`FILE-054`), nor a folder that holds
  one (`FILE-055`) - a day, a drawer, or the copy of a folder deleted whole with its own trash inside, which
  is purged with it; the trash removes it when its day is 15 days old, and the operator (stdio with no name)
  still can. A daily copy, the one taken before the day's first edit, never carries a marker and anyone
  purges it, as before. `test_identity` I8 and I11 (red against 1.31.0).
- **What is in the trash a deleted folder carried inside it belongs to whoever deleted the folder.** The
  owner of a copy was looked for upwards only as far as that inner trash, so a daily copy in it was anyone's
  and another agent could purge it. `test_identity` I9 (red against 1.31.0).
- **A component a change realigns is written as the IDE saves it, its `Explicit*` included.** Changing the
  height of an `alTop` panel moved its `alClient` neighbour as the IDE does, but kept the neighbour's
  `ExplicitLeft`/`Top`/`Width`/`Height` from the file. Measured by saving the same form after the same change
  in the IDE: it writes the neighbour's explicit bounds as it loaded them and drops the ones equal to its new
  place (`ExplicitTop = 80` became 41; 10/10/185/89 became 41 and 379 only). `set`, `insert`, `set parent=`
  and `delete` now write a component they realign whole, as the IDE's writer stores it; one they do not touch
  stays as it is. Its events and the references the helper cannot resolve (a component of another module)
  stay too: the IDE keeps them, and the helper, which has no code, does not write them.
  `test_designer_otros_131` K13, the IDE's block line by line (red against the previous build), and K13e (red
  against the first cut of this entry, which removed a realigned memo's `OnChange`).
- **A form that names a component of a class that is not installed draws and edits again.** Such a
  component is read as a stand-in (the pink box with its class name), and the reader assigned it to the
  property that named it without looking at its class: the `DataSet` of a `TDataSource` pointing to a
  dataset of an uninstalled class ran garbage, and `preview` answered `DSGN-061` with an access violation, in
  VCL and in FMX. A reference to a stand-in now stays empty, as in the IDE, which does not create that
  component, and the server keeps its line in the file, as it keeps a reference to another module.
  `test_juez_vivo_132` A1 and A3 (red against 1.31).
- **`delphi_desktop key` finds a key in every layout of a Linux desktop.** With two layouts (`ru,us`),
  `key code=s modifiers=ctrl` answered `NODE-010`: only the first layout was read, and there that key gives a
  Cyrillic letter. A key name is now looked up in the user's layouts in their order, so the shortcut reaches
  the application; typed text still follows the first layout. Measured on a Zorin desktop: `NODE-010` before,
  the editor's Save dialog after.
- **The desktop node no longer guesses `DISPLAY=:0`.** When the session gave no X display, the node set `:0`
  blindly while the launcher of `remote-run` set none; on a GNOME machine the display manager runs X servers
  of its own, so `:0` could be another user's. Both follow one rule now: the session's display, or none.
- **What `set` reads of the ancestor to judge a reference is checked again before writing**, as every
  other read of the IDE's reader already was. `test_paisaje` (a rule and its mutant).
- **An insert into a form the IDE's reader cannot load names the line that stopped it**, as preview
  does: the judge read its proposal through the jail and lost it. `test_lector_puertas_120` L12 (red
  against the previous build).
- **`preview` says as much as `lint` about a project class it could not confirm.** Its
  `ignoredUnconfirmedNote` (`DSGN-163`) did not name the class or the property the reader needs
  (`ItemAppearanceClassName = 'TMultiDetailItemAppearance'`); both now read one summary.
  `test_lint_vistas_1202` S4b (red against the previous build).
- **A non-visual component's box in `preview` holds its name.** The box painted under its icon and given as
  `componentRect` was 28 px wide and cut the name ("ctionLis"); it is now the icon and the name as the
  canvas measures it, in VCL and FMX. `test_designer_preview` P7c and P7d (red against the previous build).
- **`layout component=` keeps only what names that component.** It filtered the findings with a pattern
  over their text, so a component called `Line` took "line 17" of another one's finding; each finding now
  carries the names it is about. `test_informes_fable_130` L1b (red against the previous build).
- **`delphi_designer insert` says in its description that a non-visual component only goes on the form.**
  The tools/list budget goes to 120,000 characters with this version's commands. `test_docs_tokens` T1.
- **A read-only session no longer writes into a repository's `.git`.** With the read-only credential (or
  `--readonly`), `delphi_git status` and `diff` of a repository inside the roots rewrote `.git\index`, as git
  does when it refreshes it. A read-only session now runs git with the same switches as a reference
  (`--no-optional-locks -c diff.autoRefreshIndex=false`); the price, as there, is that `diff format=name-only`
  also lists a file whose only change is its timestamp. The question "a query on a reference" is asked in
  one place instead of three. `test_git_referencia_intacta` G4 (red against 1.31.0) and G5.
- **`delphi_test nobuild` no longer tells whether a file exists outside the roots.** With the project's
  output folder pointed anywhere, it answered `TEST-036` when `<project>.exe` was there and `TEST-002` when
  it was not. The build output is now judged before it is looked at: a path this session cannot read is
  refused with `TEST-036` whether or not something is there. The Android package lookup after a build asks
  the same "exists and can be read" helper. `test_test_nobuild_jaula_v160` A1b (red against 1.31.0).
- **`delphi_upload` asks the gate every other writer asks before replacing a file.** It composed its own,
  without the real folder the bytes land in: through a junction out of the roots with a link back in,
  `offset=0` was refused late, by the trash, and an append wrote through the junction. Now both get the
  refusal the other writers give there (`GUARD-037`). `test_puerta_escribir` W3 and W3b (red against 1.31.0).
- **The projects that list a unit are found behind a junction of the jail again, and looking for them no
  longer holds every write.** Since 1.31.0 the search walked with the movers' walker, which never crosses
  a link: a frame known only to a `.dpr` beside a form reached through a junction was "not in the table"
  (`DSGN-015`), and the package a build suggests (`W1033`) was not found behind one. The readers now cross
  a link whose target this session can read, each real folder once; moving and `fix-references`, which
  write, still never cross one. And `add-unit` looked for the other projects inside the write lock: under
  a wide root, 3.5 s with every write of the server waiting. That search now runs before the lock, and
  inside only the project being written is read again (0.18 s). `test_buscador_enlaces_1311` (E2, E3 and
  C1 red against 1.31.0) and `test_cerrojo_motor_v173` Q8 (red against 1.31.0).
- **The trash keeps its books straight after a changeset.** A changeset `move` that brought a copy back
  out of the trash left its owner marker behind (`deleted\b.txt-NNN.by` alone), as `delphi_move` did not;
  both now drop it once the move can no longer be undone. And a changeset rolled back whole left the copies
  it had taken (the deleted file's copy, its marker, the day's copy of an edited unit), and `SYS-045`
  announced them as recoverable copies of things that never happened; now they go with the rollback, unless
  something could not be put back, when they may be all that is left. `test_papelera_restaura_1311` (red
  against 1.31.0) and `test_changeset`.
- **Nothing is deleted from inside `__history` or `__recovery`.** The changeset refused it (`GUARD-005`),
  while `delphi_delete` moved the file to a trash it created INSIDE the IDE's dead folder, from where
  `delphi_move` could not bring it back. One delete gate now answers for both, `delphi_delete` and the
  changeset's `delete`, by the path given and by where the entry really is. Purging the trash is not a
  delete of the agent's files and still works there. `test_papelera_restaura_1311` (red against 1.31.0).
- **`delphi_config remove-unit` reads its path as `add-unit` does.** It passed the path raw: a path with
  blanks around it was "not a .pas unit" (`CFG-036`), a half path that `add-unit` refuses (`CFG-109`) removed
  the unit, and a character a path cannot have threw `SYS-011` from the runtime. What the answer says about
  the file is now judged on the entry that was removed, as the project listed it: a path given another way
  no longer gets a false "lies outside" (`CFG-125`), and an entry outside the roots removed by its bare name
  is no longer looked up on disk there (its answer said whether that file existed). The bare name still
  removes the unit by its name. `test_config_relativa_131` U6-U11 (U6-U9 and U11 red against 1.31.0).
- **`add-unit` and `add-project` judge the text of the path, as `add-searchpath` and `add-deployfile` do.**
  A `;` went into the project as `<DCCReference Include="..\x;y\U8.pas"/>`, which msbuild reads as two
  items; now it is refused (`CFG-016`) and nothing is written. `remove-unit`, `remove-project` and
  `remove-deployfile` still take an entry as the project lists it, `;` included. `test_texto_de_ruta_129`
  (red against 1.31.0).
- **Three refusals said something that was not true.** `CFG-017` spoke of macros about a `|` in a path,
  `BUILD-083` stated a NAS limit measured only on a Samba share, and `EDIT-008` did not offer the way out
  that works (the whole line as `old`, the new one as `new`).
- **A refusal names a parameter as the agent typed it.** After the entry gate an alias is already the
  declared name (`name` of `delphi_paserver` is read as `profile`, `from` of `delphi_read` as `fromline`,
  `filter` of `delphi_list` as `pattern`: 30 aliases), and every refusal that named the parameter used
  the declared one. In the full test of 1.31.0 through Hermes with Qwen4 35B-A3B UD-Q4_K_XL,
  `delphi_paserver command=profiles name=x` answered `"profile" does not go with command=profiles`
  about a parameter the agent had not sent. Now the refusals of a parameter that does not go with a
  command (`PAS-051`, `LIST-015`, `DSGN-047` and the rest of that family) and the value refusal
  `SYS-016` name what the agent typed and add how it was read: `("name" is read as "profile" here.)`.
  The hand-written note that `PAS-051` carried for `name` in `reseat-sdk` and `remove-sdk` is gone:
  the general rule says it for every alias. `test_alias_tecleado_132` (red against 1.31.0).
- **A required parameter that can come under another name is no longer reported as a stale tool
  list.** Since 1.29.4, `root` of `delphi_list` and `delphi_search`, `query` of `delphi_search` and
  `pattern` of `vault_search` are not in the schema's `required` (a schema cannot say "this one or
  that one"), and when one was missing `SYS-019` said that tools/list named it there and that the
  client should reconnect. In the same test the model blamed its own schema cache. Now that case is
  `SYS-046`, which names the parameter with its other names (`Missing "root" (or "path", "dir")`) and
  says the tool list is not out of date. `SYS-019` stays for the parameters without an alias.
- **The echo of an `edits` batch quotes the final file.** `EDIT-028` quoted each entry as it was
  applied: when a later entry added lines above an earlier one, the earlier echo kept its old line
  number (`17|` where `delphi_read` then gave line 16), and an entry that wrote several lines showed
  only the first. The description promises "the REAL lines read back from disk". Now each echo is
  quoted from the file as the batch left it, read once, and an entry that wrote several lines says
  where it ends (`3|nueva a  (through line 4)`). A `ROLLBACK` keeps the echo of each moment: its
  file is no longer the one written. One batch for `delphi_edit` and `delphi_textedit`.
  `test_eco_tanda_132` (red against 1.31.0).
- **`character` of `delphi_completion` says where the cursor goes.** It shared the text of the other
  position tools, "inside the identifier (a hit's character0)", and at a hit's `character0` the
  prefix is empty: the whole scope came back (14,769 candidates) with `LSP-042`, which says to put
  the cursor after the first letters - the opposite of the parameter. It now has its own text: right
  after the letters typed. `test_completion_cursor_132` (red against 1.31.0).
- **An engine that fails inside is no longer blamed on the position.** In the same test
  `delphi_signature` answered `LSP-022` (`-32603`, "Internal server error") three times at good
  positions, with the hint `LSP-023` "the position must be INSIDE the call parentheses". Measured on a
  new console project: three requests at once on a project the engine had just loaded made one of
  them fail, three times out of three; the same call alone answered, and three at once with the
  engine already warm answered too. Now an internal failure with a project carries `LSP-056`, which
  says that and to try once more, and `delphi_signature` leaves out the `LSP-023` hint for it (the
  line with the `|` shows where the position fell). No battery provokes it: it depends on the
  engine's timing.
- **`delphi_test` always gives `errored` with the counts**, also when it is 0, as the description
  promises; it only came when a test had raised. `test_delphi_test`.
- **Smaller ones from the same test.** `delphi_designer info` adds `totalProperties` and
  `totalEvents` next to `total`, which counts both and was read as properties (83 for 63 + 20).
  `delphi_read` of a file with no line break says `eol=none (CRLF when one is written)` instead of
  `CRLF`. When `delphi_signature` answers null (`LSP-052`) or the engine fails (`LSP-023`), the
  answer shows where the position falls, with a `|` in the line: the model miscounted the column
  three times and the hint did not show it. `PAS-039` says that `profiles` does not list the hosts
  and where they show: `add-profile` and the desktop refusal `RUN-020` (`TOOLS.md` said that a run
  or a deploy names them, and neither does).
  `VAULT-021` no longer sends to link a new note from an index that may be `MEMORY.md`, which
  `VAULT-009` refuses; `VAULT-018` and `VAULT-025` say that the backup is the note before this
  session's first change, not just before this one. Rule 15 of the house rules names
  `delphi_completion` among the lists without pages, and `HELP-007` lists the tools in
  alphabetical order.
- **`delphi_designer insert` and `set parent=` write what the drop does to an aligned neighbour.**
  Inserting an `alTop` panel next to an `alClient` one left the neighbour in the file at its old
  `Top`/`Height` (0/420 with the layout at 41/379), seen in the directed test of 1.31.0 with
  gpt-5.6-luna. The form compared against ("without the change") was the proposed text with the new
  component already in it, which realigned the same way. 1.31 put the cause in the VCL not aligning
  without window handles; measured, the helper does realign, and that change was not needed. It is
  now the form as it was before the insert (or the move). The insert's own side ("with the change")
  comes from the judge that writes the new block, which scales it to the form's `PixelsPerInch` and
  applies the agent's properties after loading. At 120 PPI the neighbour follows the scaled height
  (51, not 41), and a control with no tab order (a `TLabel` with `alBottom`) moves it too. A frame
  still goes by the order judge, which loads it as the designer drops it.
- **`othersWritten` no longer mixes a component's `Explicit*` lines.** A realigned neighbour came out
  with half of its own `Explicit*` lines and half of the helper's (`10/0/185/420`); it is now written
  whole, as the IDE saves it (see the entry on `Explicit*` above). This also affected `set` since 1.31.
  `test_designer_otros_131` V2-V8: V2, V3, V4, V7 and V8 red against 1.31.0. V2 used to pass with
  nothing to compare (no `othersWritten` at all); it now requires the neighbour in it.
- **The tab that `insert` makes active is written as the IDE stores it.** The new active `TTabItem`
  now says `IsSelected = True` and the one it replaces `False` (both said `False`; `TabIndex` was
  already right), and the tab control's `Sizes` list follows. It comes with the change above: the
  insert's own side is now dropped as the designer drops it. Measured on the way: the IDE writes
  `TabOrder = 0` on every `TTabItem` (121 of 121 in the samples), as the server does.
  `test_designer_otros_131` T5 (red against 1.31.0).
- **A unit added to or removed from the library no longer waits behind the class table's pause.**
  While an older table serves, the designer's class table is regenerated at most once every 10
  minutes, because saving a `.pas` in a library folder changes the source fingerprint every time. A
  component unit just written answered `DSGN-015` for minutes (field report, 3 Dec; 1.31.0 only
  said so, `DSGN-205`). The pause now holds only while the number of units is the same (unit-tested; not
  measured end to end, which would mean writing into a real library folder). And whatever the older table
  finds missing - a class, a property, a registration: what carries `DSGN-205`, in `info`, `prop`,
  `insert`, `set`, the lint of a form and `check-binding` - asks for the current table at once: a new
  class in a `.pas` that was already there did not change the count and waited up to 10 minutes. A
  positive answer of the older table asks for nothing, and a typo costs one regeneration per change of
  the source. `test_tabla_de_antes_1311` (red against the previous build: still `DSGN-015` after 240 s;
  40 s with it, by `info` and by the lint).
- **`delphi_styles lint` says when its verdict mixes projects.** Without `project=` it reads the
  forms under the styles folder's parent, which is right for a repository (`Styles` next to
  `codigofuente\X.dproj`). With a `.style` lying in a folder of projects it read all of them and
  said nothing (full test of 1.31.0 through Hermes with Qwen4 35B-A3B UD-Q4_K_XL). `STYLE-072` now
  says how many projects it read and asks for `project=`. The default stays: changing it left the
  repository layout without a cross-check. With `project=` a `.dproj` (or `.dpr`, `.dpk`) it now reads
  the units its main source names - with `in '...'`, as the build reads them, or by a name the compiler
  finds in the project's folder - and their forms, not the project's whole folder, which took in a test
  project below it and loose units next to it. A folder still reads everything under it. `test_styles`
  S7a-S7g (S7b red against 1.31.0).
- **A refusal that is only its error comes as text, like every other refusal.** Some 40 refusals (of
  `delphi_test`, `delphi_paserver remote-run`, the rename...) answered an object whose only field was
  `error`. It travelled whole as the error text, with `ok` and `code` added, and a client escaped it
  again inside its own error (`delphi_test` of a `.dpr` that does not exist; the full test of 1.31.1
  through Hermes with qwen4-35b-a3b-nvfp4). It is now that message, with `structuredContent`
  `{text, ok, code}` as for a refusal in prose. An object with more than its error (a failed build, an
  upload whose checksum does not match) stays an object. `test_round31` R6c (red against the previous
  build).
- **What the landscape review before release found in this version's own changes:**
  - `WS-025` only names files this session can read: its folders include the IDE's Browsing Path,
    which is not in the readable library zone, so a hint could point at a refused file and tell that
    it exists. And `delphi_list`/`delphi_package` composed that note on every call, walking the
    library folders even when the folder existed; it is now composed only when it does not.
  - `delphi_workspace`'s `vault` key asks what `tools/list` announces, without going to the vault's
    folder twice (a vault on a network drive that does not answer delayed the first call).
  - An `insert` batch with a frame of the project and then an `alTop`: the second item's side "with
    the change" read the unit on disk, without the frame's `uses`, loaded a stand-in and wrote its
    values into the frame (`Caption = 'TMarco'`, `Color`). It now reads the unit as it will be, as
    the order judge does. `test_designer_otros_131` V10.
  - A line that loading adds (a `Top` that a hand-written `alClient` lacks) and the change moves is
    written, as the IDE does. V9.
  - `TEST-018` names `project=` in its `save-as` (`test_informe_flashnext_132` F5); `LSP-056` no longer
    rules out the position.
  - The range refusals name an alias too: `endline` for `toline`, `maxlines` for `limit`, `startline`
    for `fromline` (`READ-012`, `READ-013`, a read range backwards or past the end, an edit range past
    the end or backwards, a range without an anchor, a range on a block anchor).
    `test_alias_tecleado_132` T9-T10.
  - `WS-025` also follows the other refusals of a path that is READ: `delphi_fetch` (`WS-013`), the
    source of a copy (`FILE-024`) and the form `delphi_designer preview` reads (`SYS-012`). A tool that
    writes (a move, a delete with a wildcard, `set` and `insert` of the designer) says its "does not
    exist" without it: the hint would lead it to the IDE's own source. Its third step (the units that end
    with the name) asks the library's unit list, the one the compiler resolves, instead of walking every
    folder with a wildcard: a probe of 26 guessed names gave the same answers before and after. Its
    house grammar has its row in `test_paisaje`. `test_informe_flashnext_132` F2b, F3b.
  - `delphi_docs` retries without the unit inside the help search, with the help files opened and
    their indexes read once: measured with a probe, a retried query took 1.5 s and now 1.1 s.
  - Measured, no change: in a `set`, the `Explicit*` lines of the component itself that loading drops
    go whole in `loadRemoved` with `DSGN-203`, not mixed. A real save by the IDE does the same (it
    dropped a panel's `ExplicitLeft`/`ExplicitTop` when only its `ImageName` changed).
    `test_designer_otros_131` E1.
  - From three rounds through Hermes with qwen4-35b-a3b-nvfp4: `SYS-045` repeated the quarantined copy
    of `UPLOAD-011` as a copy "taken before writing" (the answer already names it, but escaped as JSON
    the note did not see it; `test_round31` R6d), and rule 11 of the house rules says that a refusal with data to recover
    with is an object whose `error` starts with the tag. And from the full test before them: `SYS-015`
    lists each valid parameter with its other names (`fromline (or from, startline, offset)`), so
    `pattern` of `vault_search` no longer hides that `query` is taken too. `test_alias_tecleado_132` T11.
  - From the rounds on the next candidate: purging the last copy inside a folder deleted whole left that
    folder's copy, empty, and its owner mark (`.by`) in the trash for good: the cleanup of emptied trash
    folders stopped at the trash the folder carried inside. It now stops at the real one.
    `test_purga_bordes_1184` G4 (red against the previous build).
- **`delphi_desktop key` on a Linux target answers a key its keyboard does not have as Windows does.** A
  key name the desktop's keyboard map does not know (or a desktop that gave no map) answered
  `NODE-011 DENIED` ("could not send the key") on Linux and `NODE-010 INVALID_PARAM` ("unknown key") on
  Windows, for the same mistake. Both nodes now read the keys of the order in one place and answer
  `NODE-010`, on Linux with what the keyboard map said; nothing is pressed, the modifiers in front neither.
  The pause before the capture after a gesture (400 ms on Windows, 800 on Linux) and the other pauses of the
  node's hands now live with their reasons in one place, with the same values. And two lines of the Linux
  node reached the agent outside the catalog: its `cgroup:` line, untagged, in `status` and in a failure -
  now a note of the node's start-up (`NODE-059`), which a gesture that worked leaves out as before - and the
  `[DISPLAY=... XAUTHORITY=...]` appended to the reason why there is no window list, the node's own
  plumbing (the reason in words stays). `test_nodo_reparto_1320` (21 checks red against the previous
  commit's source), `test_nodo_teclas` K5, unit test `NodoLinuxCgroupEsDelArranque` (red with `NODE-059`
  out of the start-up list).

### Documentation

- **The guides say what 1.32.0 added.** The agent's guide (`skills/SKILL.md`), the README, `docs/TOOLS.md`
  and the roadmap now name `set items`, a whole list or collection by `set`, `alignedOrder`, `flatten`, parts
  inside a style and the section `insert=metodo` creates; the guide no longer says that `delphi_create`'s
  `dir` takes no drive. `docs/CONFIGURATION.md` says that a form helper stays up to five minutes after the last
  edit (the live judge) and `docs/TOOL-DESCRIPTIONS.md` gives the budget of `tools/list` the battery checks
  (120,000; it still said 115,000). `src/Render/README.md` lists the helpers' arguments and keys up to
  protocol 21: it had not followed them since `--set` (1.28).

## Earlier versions

Each earlier line is kept whole, entry by entry, in `docs/changelog/`:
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
