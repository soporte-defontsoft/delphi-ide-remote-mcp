# Changelog

All notable changes to this project are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/) and the project adheres to
[Semantic Versioning](https://semver.org/): MAJOR.MINOR.PATCH, where MINOR
adds tools/capabilities and PATCH fixes. The server reports its version in
the MCP `initialize` response (`serverInfo.version`).

## [Unreleased]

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

## [1.31.0] - 2026-12-04

A minor version: what agents asked for in their field work, each with its case, and what a review of
the landscape of the source found before the release. A form edit now writes what the IDE writes in
OTHER components too, and lists it (`othersWritten`): the anchored children of a resized parent, the
tab a `TTabItem` insert or move makes active. `set` takes a component of the ancestor form as a
reference, `info` and `prop` a class with its unit in front, and `vault_read` the end of a note
(`tail`). `delphi_config add-unit`, `add-project` and `remove-project` take paths relative to the
project. An Android `Deploy` no longer deletes the folder a crafted `<ProjectName>` points at, git no
longer writes into the `.git` of a reference, and `BUILD-083` names the measured cause of the Android
failures on a network share. Validated before the release through Hermes on a second machine by
gpt-5.6-luna (a directed test of what changed).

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

## Earlier versions

Each earlier line is kept whole, entry by entry, in `docs/changelog/`:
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
