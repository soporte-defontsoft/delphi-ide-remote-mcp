# Changelog

All notable changes to this project are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/) and the project adheres to
[Semantic Versioning](https://semver.org/): MAJOR.MINOR.PATCH, where MINOR
adds tools/capabilities and PATCH fixes. The server reports its version in
the MCP `initialize` response (`serverInfo.version`).

## [Unreleased]

Work towards 1.38: what the agents that use the server every day asked for in their reports.

### Added

- **The compiler judges a rename.** `delphi_rename_symbol` builds the project where it is, with the compiler of the IDE,
  before writing and after. Before, the compiler says where every use goes: what the engine could not tell is settled
  (RENAME-046: the symbol, or another one of the same name) and the uses the engine never looked at come into
  `changes` (`foundByCompiler`). After, what the compiler says that it did not say before is the list of what is left:
  a new error, or a use that went to one declaration and now goes to another - which compiles and does something else -,
  each with its file and line (`compilerFindings`, RENAME-043); a new warning is named too (RENAME-047). Nothing is
  undone, as in the IDE: who renames fixes what the compiler points at. `compilerChecked` says whether it could: a
  project that did not build before, one with no `.dproj` or a call with no time left is renamed as in 1.37 and says so
  (RENAME-045). The project is not touched nor copied, and its build is the one of `delphi_build`: one place in the
  server runs msbuild, with the same gate, platform, configuration, project options and generated resources, and every
  output goes to the server's own folder. What refuses a rename without a build - a form that binds the name, a string
  that names it, the new name already written - is said first, with no build (RENAME-048 says that the engine's doubts
  were left unasked). A rename takes two builds of the project longer; a build known not to
  fit in what is left of a client's wait is not started, and RENAME-045 says why (how long the last one took, or after
  how long the last one was cut): a project too large to build within one call is renamed as in 1.37, after a first
  call that finds it out. That build runs nothing of the project - its pre and post build events are emptied, with
  `AllowBuildScripts` or without - and waits behind another build only as long as its client does. What the compiler's
  index leaves without a destination - a constant, a call through an interface, the field of a generic class through an instance,
  a method resolution clause, code under a conditional that is off - it says nothing about: there the engine's answer
  stands, and a use it could not tell still refuses the rename (RENAME-018). The namesakes the compiler tells apart no
  longer refuse it and stay listed (`lookalikes`, with where each one is declared), also when their uses carry the unit in
  front (`UOne.TItem`, `UTwo.TItem`), which is how two classes of one name are told apart in the code. An inline variable
  (`var Parts := ...`) of the same name in any unit refused the rename of a field or a constant too: the index says nothing
  of those; the engine says which variable it is, and the line that declares it confirms it.
- **A routine is read by its name**: `delphi_read routine=TForm1.SaveClick` (or just `SaveClick`; `symbol=` and
  `method=` work too) returns that routine whole, from its header to its `end`. A name that several routines have
  is answered with each one and its lines (READ-017), a global one that a class has too is read and the others named
  (READ-020), and a misspelled one with the nearest (READ-016). An agent
  knows the name of what it wants to read, not its lines: `delphi_symbols` gave where it starts and not where it ends.
- **`delphi_search` says in which routine each hit is** (`in`), and with `routine=` looks only inside the routines of
  that name (SEARCH-012 when none of the files has it, instead of a bare "0 hits").
- **`delphi_styles insert` starts the first `.style` of a project** (STYLE-090): without `style=`, in a file that does
  not exist yet, it creates it with its `TStyleContainer` and the new style inside, through the same judge as always
  (FMX loads it, or nothing is written). A model had to read a `.style` of the IDE and write the root by hand.
- **`delphi_db`: `op` `in`**, equal to one of a list (up to 500 values), to check many in one call.
- **A `drag` can wait after pressing and pass through several points**, on Android (`delphi_adb`) and on a desktop
  (`delphi_desktop`). `holdms=600` keeps the finger still before moving: a long press, without which many apps do not start
  a drag (measured on a tablet with an FMX app: the drag of before gave 29 moves and no long press). `via="x,y;x,y"`
  passes through those points without releasing: a drag to a limit and back is one gesture. Without them, `drag` is the
  one of before; an Android whose `input` has no `motionevent` says so (ADB-049).
- **Writing a file that somebody has half edited in the Delphi IDE says so** (SYS-050, `unsavedInIde` in a JSON answer).
  The IDE keeps a copy of what is not saved in `__recovery`, next to the file, and takes it away on save. The write is
  done as always; the agent knows it has to tell the person before they reload or save. A copy left by an IDE that
  crashed does not count: an IDE has to be running on this machine since before the copy was made. No note does not mean
  nobody is editing: the IDE takes some minutes to leave that copy (ten, measured in 13.1).

### Fixed

- **A project whose main source lives in another folder than its `.dproj` owns the units it lists.** They were read
  from the folder of the `.dpr`, where the compiler does not look: it opens an `in '...'` from the folder of the build
  (the one of the `.dproj`), and looks for a bare file name next to the main source too (measured with dcc). The unit
  was taken for one of no project. And `project`, in `delphi_references`, `delphi_rename_symbol` and
  `delphi_diagnostics`, named the `.dpr` - also for a `.dproj` with another name than its main source -: it is the
  `.dproj`.
- Security: **`delphi_references` no longer says where a namesake declared OUTSIDE the workspace is.** A unit that the
  `.dpr` names with a path outside the roots is resolved by the engine all the same, and `rejected` gave its path and the
  line of the declaration (also in 1.37). `resolvedTo` is now `outside this workspace`, with no line, in every list that
  carries it.
- **`delphi_test` reads DUnit, the test framework that comes with the IDE.** A DUnit runner on the console prints its own
  summary (`OK: 3 tests`, or `FAILURES!!!` and `Run` / `Failures` / `Errors`), and the server read none of it: a green
  suite of three tests came back as ONE test passed (the line `OK: 3 tests` taken for one PASS line), and a red one,
  which DUnit ends with exit code 0, as `no-tests` ("it finished fine"). Its counts decide now, each failure and error
  comes with its message, and `framework` says `DUnit (its console summary)`. A test program that writes nothing and
  ends with an error - DUnit's window runner does, in the container of the service, which has no desktop - is a fail
  that says so (TEST-041) and how the IDE's DUnit project becomes a console one (`CONSOLE_TESTRUNNER`), where it sent
  the agent to an empty `outputTail`. Found by Fable 5.2 in a session of another project.
- **`EDIT-128` no longer says that `delphi_create` writes a new `.groupproj`**: it does not create groups. For a group
  it says that no tool creates one, that `delphi_upload` writes one as given and that `delphi_config add-project` says
  what it lacks (GROUP-005). Hermes with `qwen4-35b-a3b-nvfp4` spent ten turns on it. The description of
  `delphi_textedit` names `.groupproj` among what it refuses, next to `.dproj`.
- **The warning of a `.style` that FMX cannot load (STYLE-055) no longer speaks of a copy from before** when the file
  is new: there is none. On an edit the copy is named by the edit itself, as always.
- **`delphi_styles build` no longer turns a `.style` that FMX cannot load into an empty one.** A text that is not a
  style at all (`EParserError` on its line 1) came out of the converter as an empty container, with `ok: true`, while
  lint (STYLE-054) and STYLE-055 said that build refuses it. FMX is asked first now, as lint and `set` ask it: such a
  file is not converted (STYLE-091) and nothing is written.
- **EDIT-062 says on which line(s) the anchor is**, and that in a batch they are the lines of the file as the earlier
  entries left it: it said "Actual occurrences: 7" of an anchor that was there once, on line 7.
- **In a package, the engine sees its packages.** `delphi_diagnostics` gave errors that the compiler does not (up to 75 in
  one unit of a design-time package: "F2063 Could not compile used unit 'ToolsAPI'"), and `delphi_definition`,
  `delphi_references` and `delphi_hover` were silent inside the bodies of its units: the engine was not told the `requires`
  of the `.dpk` (`-LU`). In the 17 packages of the IDE's samples, 13 units of 42 no longer show an error, and the compiler
  says the same.
- **The first answer of a project comes in 0.6 s instead of 2.4** (in some, 3 to 6), and each file that the engine opens
  half a second sooner, which `delphi_references` paid for each one. A name the engine knows and has no definition for is
  answered at once, not after 3 s of asking again (in none of 800 questions, in 120 units just opened, did the wait win
  the answer). They were waits by guess; the engine takes the questions in order and answers each when it can.
- **A unit that no project compiles is read too.** `delphi_symbols` promised to need no project and answered `LSP-022`
  (`-32603`) for any unit that says `TArray<string>` - `System.SysUtils` and `System.Classes` among them -, and the next call
  took the engine down. The engine was started with no settings at all; it gets the IDE's library now, so
  `delphi_definition`, `delphi_hover` and `delphi_references` also answer there for what the unit and the RTL declare. That
  no project compiles it is said as before (LSP-021). `delphi_rename_symbol` renames there in its own folder, the only
  place it looks at, and says so (RENAME-040).
  `delphi_references` says so there too (`noProjectNote`).
- **`delphi_definition` answers what was asked.** Its answers were measured one by one: every way of declaring and using a
  name in Pascal (77 of them, checked with the compiler), the same questions to the engine without this server, and names
  taken at random from real code. The engine gives the line and never the column, and the server put there the first name
  of that line: of `A, B: Integer`, asking for `B` gave `A`, and the `I` of `for var I` came back as `for` (1 in 4 answers
  in real code). `kind=declaration` asked it for something it only knows on a header - anywhere else it answers the routine
  around - so 1 in 3 in real code was the wrong line; it now goes from one header to the other, and of a variable, a field
  or a type gives the only one there is. A line of the same file that does not name what was asked is no longer an answer.
- **A declaration the engine is silent about is found**: an array, set or procedural type, a property, a label, the `E` of
  an `on E:`, the `I` of a `for var I`, a parameter in the second line of a header. On those it answers nothing, or the
  routine around; its own list of symbols has some, and asked from another place where the name is, it points at that
  line. With nothing else in the unit that names it - a property of a class or of an interface, a method of an interface,
  used from other units only -, that list is enough: `delphi_symbols` gave the position and the others answered that no
  symbol was there (LSP-003). `delphi_references` takes the same into account and does not leave its own declaration unverified, so
  `delphi_rename_symbol` renames, from any of the places, a third of what it refused.
- **Names that are alike are told apart in more cases**: the second `on E:` of an `except` is not the first (the engine
  says it is), and a variable of the unit with the name of a private field is that variable when asked where it is declared
  (the engine does not look at the visibility), so a rename of either says so (RENAME-017) instead of changing both.
- LSP-002, LSP-025, LSP-029 and LSP-060 name what the engine never answers (a type parameter, a field inside its generic
  class, a getter of an interface's property): they said to repeat the call until it did.
- **`delphi_definition` on the header of a routine's body answers the body**, as its description says, also with
  `kind=implementation`: it answered the declaration of the interface or the class, which is what the engine gives
  there and what `kind=declaration` is for. Overloads get the body of their own.
- **The name of a class in the header of one of its methods is that class** (`TCalc` in `function TCalc.Doble`), also of a
  generic, a nested one or a record. The engine answers the method there: `delphi_references` said that the class was only
  on that line and rejected its own declaration as a namesake, `delphi_definition` gave the method, and a rename of the
  class from there was refused (RENAME-017). It gives now what it gives from the declaration.
- **A property with the name of its type** (`property State: State`) is itself for `delphi_definition`, and has its own
  references and rename: the engine answers the type there, and both were taken for one symbol (also in 1.37).
- **`delphi_definition` of a name the compiler carries inside** (`Integer`, `string`, `Length`) says that no source declares
  it (LSP-063): the engine points at `unit System;`, which was taken for its declaration.
- **A comment of a unit that does not even name the one of the symbol is not a mention of it**: 19 "doble clic" of a library
  of the search path were mentions of a method `Doble`, and the rename warned about them.
- The answer of an applied rename says that the lines of `changes` are shown as they were before.
- **The `total` of a `delphi_docs` search is the same on every page**: it counted pages that only lead to another one of
  the list, so it said 5 on the first page and 4 on the last. Of a list of more than 200 it still counts them, and the
  note says so (DOCS-019).
- **The lines that `delphi_textedit` and `delphi_edit` show after writing are announced as what they are, the ones around
  the change.** After deleting the last line of three, `delphi_textedit` answered "Verification" and "Lines 2-2 of 2",
  and an agent took it for the whole file.
- **`delphi_config remove-property` says what is left** (CFG-138): the value another group still sets and in which one, or
  that no other group of the `.dproj` sets it. And LIST-019, the folders a walk could not look into, says which walk.
- **The map of `delphi_help` says where a file is copied** (`delphi_move copy=true`): it said "delete / move (rename) a
  file", and an agent copied one with its own file system, outside the server.
- **A name written right before `<` or `<=` is a reference like any other.** The engine answers nothing for it
  (`if Total < 10`; with `=`, `>` and `<>` it does; measured in 13.1 and 13.2), so `delphi_references` left it
  "unverified", `delphi_definition` answered null and `delphi_rename_symbol` refused (RENAME-018). The text the engine is
  asked about now carries those comparisons as `>`, same columns; the file, and what `delphi_diagnostics` reads, do not
  change. In the declaration of a constant it stays as it was: there the engine works out the value and hover shows it.
- **Two questions at once to the same engine no longer come back empty.** DelphiLSP does not take two document requests at
  the same time: of two simultaneous ones, nearly half came back null and a few as an error, so two `delphi_references`
  sent together answered LSP-003 at a good position and left calls "unverified" that the engine resolves. They take turns
  now, and are not slower.
- **A `delphi_designer set items=` whose entries move other components is judged in one load of the form** when the
  result is the same as one by one, also when what moves is not in the batch: 2 to 16 times faster on the sample forms
  of the IDE (18 s to 1.1 s the biggest). Several entries of the same component are judged and answered as one. When
  it still goes one by one, DSGN-221 and DSGN-254 say why.
- **A `delphi_designer insert items=` is judged in one load of the form too, however many entries it has.** Each piece
  took three loads: in a form of 240 components an agent could insert 4 per call (217 pieces in 22 minutes), and larger
  batches ran out of time with nothing written. The helper now drops them one after another in the same loaded form, each
  with its own properties before the next, which is what a person does in the IDE: 4 or 5 loads for the whole batch.
  Checked against the inserts one by one with random batches on the sample forms of the IDE: the same `.fmx`/`.dfm` and
  `.pas`, but for the `Explicit*` lines of a VCL form, a label with `AutoSize` that is given a size, and a few where one
  load is the coherent one (a `TabOrder` or `Anchors` asked together with an event, which one by one were lost). A piece
  that is not visual, a frame, or one whose parent comes from an ancestor still makes its batch go one by one, and
  `DSGN-254` names it. What the batch moves outside it is said once, in its `othersWritten`.
- **Rows and columns come out in the order they are inserted.** Both frameworks order aligned controls by their position,
  and a new one enters at 10,10: of five inserted with `Align=Top` (`alTop`) or `Left`, the last ones went before the
  second (1 5 4 3 2), one by one or in a batch, and nothing said so. Without a position of its own, a new control now goes
  after the ones already aligned to that side (with FMX, those it stacks together: `Top`, `TopLeft`, `TopCenter` and
  `TopRight`, or `Left` and its three); one that gives its position goes where it says. A client model found it:
  it took eight more calls to put five rows in order. A frame of the project follows the same rule: its block was written
  at 10,10 whatever its `Align`, and three aligned frames between two panels came out 1 4 3 2 5.
- **A control that its parent does not take is refused, and nothing is written**, with `insert` and with
  `set parent=`. A `TButton` inside a `TCategoryPanelGroup` was written and answered ok, and the form no longer loaded
  (DSGN-279; also in 1.37). A fifth control in a `TGridPanel` with four fixed cells was written outside the cells of
  its parent, and the IDE removed it on its next save (DSGN-280). The refusal carries what the VCL itself says when it
  loads or drops it.
- **A control taken out of a `TGridPanel`, a `TRelativePanel` or a `TStackPanel` with `set parent=` leaves the
  collection of its old parent**, as when it is dragged out in the designer (`othersWritten` shows it). Its item stayed
  there, the IDE then saved the control twice and the saved form could not be read ("A component named B1 already
  exists"). When the IDE's loader cannot say how the form is left - another component of it does not load -, that move
  is refused with the reason (DSGN-281): it is the loader that takes the control out of the collection.
- **A child of a `TGridPanel`, a `TRelativePanel` or a `TStackPanel` goes into the collection of its parent**, as when
  it is dropped in the designer: with `insert`, one by one or in a batch, and with `set parent=`. It was written with
  the collection empty, and the IDE removed the child on its next save (also in 1.37); the note said that the IDE might
  move it. The parent's `ControlCollection` comes back in `othersWritten`. FMX: a control without a tab stop (a `TText`,
  a `TRectangle`) inserted alone into a `TGridPanelLayout` gets its cell, as in a batch.
- **An `insert` without `component` does not take a name that a form inheriting from this one already uses.** The first
  free name of the ancestor was the `Button1` of its descendant, which then failed to be created ("A component named
  Button1 already exists"; also in 1.37). The forms of the project whose class inherits from this one, directly or through
  another, are read for it - only when the server chooses the name: with `component` given, the name is the caller's.
- **`delphi_search routine=` says which routines of that name it did not search** (SEARCH-013, `notSearchedNote`): one
  nested in another routine, or one in an IFDEF branch that could not be read as a routine - a method or a global
  routine -, with its file and its line.
  With a `Save` read in one file, the hits inside a nested `Save` of another were left out and nothing said so. And
  READ-016 lists first the headers written with the class that was asked, and says how many more there are: of 28
  `WaitFor` in `System.SyncObjs` it gave the first ten, without the one of `TSemaphore`.
- **An `insert` or a `set` with an event keeps everything else asked with it.** An event cannot be set on the loaded form
  (the helper has no code), and one was enough to send the whole request through the text of the form, where a `TabOrder`
  lost to the one of the drop and the `Anchors` to the `Align`. Now the helper names what it could not set and only that
  goes in the text.
- **VCL: a `set` of the height and the width of an `alTop` panel leaves its children where they were.** The width does not
  stay (`storedAs` says so), but the button anchored to its right had already moved with it, out of the panel.
- **A form that inherits refuses the name of a component of its ancestor also when that one has no field in the unit**
  (DSGN-096). It was written, and from then on the form did not open: "A component named ... already exists".
- **`delphi_designer set` of the `Width` or the `Height` of a form changes it.** The IDE keeps the size of a form in its
  `ClientWidth` and `ClientHeight`; the answer was `ok`, `Width = 800` was written in front of the `ClientWidth` that was
  there, and the form loads with that one. Now what the IDE stores is what is written, with what the new size moves inside,
  and `storedIn` says it (VCL and FMX; a component that is not installed does not get in the way). When the IDE's writer
  cannot answer for the form itself, the answer says so as it does for any component (DSGN-164): it was silent.
- **A value that something else in the same call changed says so** (DSGN-278). Of two radio buttons checked in one batch the
  form was right, and the answer said of the first that `True` is the value its class already gives. The helper compares
  what each property held right after it was set with what it holds at the end.
- **A property repeated by hand in a form is changed where it counts.** When a `set` moved a neighbour that had one twice,
  the first copy was changed and the form went on loading the second.
- **`adduses` and `add-unit` of a unit that every branch of a conditional already has** (`{$IFDEF X} A, U {$ELSE} B, U
  {$ENDIF}`) say that it is there; USES-027 said that some builds did not have it. USES-027 and USES-028 read right with
  several units and do not send to a branch that may not exist.
- **A project whose `.dpr` has a unit per branch in one entry builds** (`{$IFDEF X} A {$ELSE} B {$ENDIF},`, valid Pascal and
  common in libraries): USES-026 refused the build and asked to fix a line that was right. Every branch is read, by the build
  gate too, and `view section=units` lists all of them. `adduses` and the others still do not rewrite such a clause, and say
  so (USES-030).
- **The warning of broken accents (EDIT-083) no longer fires on correct text**: an accented lowercase letter next to a
  typographic quote, an ellipsis, a dash or an opening mark is also how a sequence of three or four UTF-8 bytes begins, and
  two of them were enough. Now the whole sequence has to be there.
- **A `StyleLookup` to a part of a style** (`fondo`, or `tarjeta.fondo` for the one inside `tarjeta`) is no longer reported
  as undefined by `delphi_designer lint` and `delphi_styles lint`: FMX finds it.
- **`delphi_config view` shows the SDK a build takes**: the declared one by the name the IDE has it registered with, or
  `sdkSource: project-not-installed` when this machine does not have it and the build refuses it; also on a Windows
  platform, where nothing was shown.
- **A property name with its letters in another order gets its suggestion** (`RadiusX`: `XRadius`): it was as near to
  `YRadius`, and with a tie none was given.
- **`delphi_references` and `delphi_rename_symbol` say why something is left unverified**: LSP-060 when the engine was
  asked and has no answer there (an `asm` block, a routine inside an IFDEF this build skips, a `<` in a constant), and
  LSP-021 when no project compiles the unit, which only `delphi_definition` said.
- **A parameter in the header of its routine is that parameter.** On it the engine answered the field of the class with
  the same name (a private one), or nothing: `delphi_references` gave the header as a use of the field, `delphi_definition`
  pointed at the field, and asked at that parameter, `delphi_references` answered LSP-003. The engine's own list of
  symbols says which parameters each routine has, and the place is now the declaration of the parameter: in a header
  that only declares (the interface, the class), the one of the implementation, which the engine gives for the routine.
  References of a parameter, from either header or from a use, give both headers and its uses, and
  `delphi_rename_symbol` renames it (it could not before), also when another routine of the project has a parameter
  with its name: the compiler tells them apart (below).
- **`delphi_diagnostics` says when its `project` is only the nearest one** (LSP-062): it neither lists the unit nor
  searches its folder, and lent its settings. It was taken for the project of the unit.
- **`byFolder`, in a list that does not fit one page, says when it does not name every folder** (`byFolderNotShown`): it
  has the ten with most entries, and with eleven the last one was missing with nothing to tell.
- **The house rules (`delphi_help command=conventions`) say how to keep the trash out of a git repository that does not
  ignore it**: a line in its `.git/info/exclude`. `delphi_git status` never lists it; another git does.
- **The Pascal reader no longer loses every routine after a variable of a routine type with a calling convention**
  (`P: function(A: Integer): Integer; stdcall;` followed by another one): it took the second for a routine that never
  ended. In `System.SysUtils` it hid 667 methods from whoever looks for a routine's body.
- **On a network drive what walks a tree no longer takes minutes.** Folders and files were asked one after another, and
  each question is a trip to the NAS; now several at a time, with the same answer in the same order. Measured on a root of
  4,861 folders and 562 projects: `delphi_list` 138 s -> 15, `delphi_projects` 128 -> 15, `delphi_references` of a
  unit no project lists 279 -> 39 (948 in 1.36.2), `delphi_delete` of a folder 104 -> 22. The threads only read, and they
  carry the call - its workspace, its read-only mode -, so the read gate decides there what it decides here. A local
  disk is read as before (sharing out the work cost more than doing it: measured).
  A folder that cannot be listed is now said by a move or a delete too, which skipped it in silence.
- **Three renames that broke a project, or changed what it does and still compiled.** From the external audit of 1.37
  (GPT Astra 6.3), measured by running the program before and after.
  - A new name that is already a function of another unit is refused (RENAME-023) also when who calls it is in a folder of
    the search path where nobody writes the old name. That folder was not looked at: the calls went to the renamed one,
    which came later in their `uses`. The same in 1.36.2.
  - In a line with the symbol and something else of the same name (`Client.Balance := Balance`) only the symbol changes,
    in the column the engine confirmed. Both were changed: the project stopped compiling or, with another global of the
    new name in sight, compiled with its value. The places that keep the old name in a file the rename writes are named,
    in `keptPlaces` (RENAME-039): what is another symbol, with the line that declares it, and what the engine cannot tell
    (that parameter in the header, with the line that declares it).
  - With another project in the scope, the rename changes also the uses it has in the folders of ITS search path, which nobody lists, and
    `delphi_references` lists them. That project was said to be in the scope and stopped compiling. What only another
    project compiles is judged by its own engine (LSP-061 when it does not answer), the overrides that reach it through a
    class of its own too, and its forms count: a `DataSource = DM.DS1` stayed there with the old name of a shared data
    module, which compiles and leaves the grid empty.
- **A VCL form bigger than the desktop of the server is sized as asked.** Windows cuts a window to the desktop of its
  session, and that of a service is 1024 x 768: in a form of 1600, a panel aligned to its top was written with
  `Width = 1028`, and what is anchored to its right moved by that. Measured in production, 1.37.0; a server started from
  the tray cuts at its own screen.
- **`set Width` or `Height` on a form that INHERITS changes it**: the `ClientWidth` it needs is written, as the IDE does. A
  `Width` was left that loses against the one of its ancestor, and the answer said ok. A value that is the one of the class
  but covers the one of the ancestor (`Color = clBtnFace` over a red one) stays.
- **The size and an event of a form in one call are both set**: with `OnCreate` beside it, the `Width` was lost.
- **A rename that could not be applied no longer says that everything is back** (RENAME-010): the reason it carries says how
  each file was left, and it can be the opposite (SYS-018).
- The size limit of `delphi_fetch` and `delphi_upload` in the manual was wrong: 2,147,483,647 is where a chunk can start, not
  how big the file can be, and a download by its direct link has no such limit (measured with 3 GiB).
- **`delphi_edit restore=true` says when its copy was made also on a network drive.** A disk that does not keep the
  creation date gives the one of the original instead, and the preview said "104 days ago" of a copy of that afternoon.
  There it says the day, the one of the copy's folder; where the disk knows the hour, the hour as before.
- **`delphi_create kind=unit` with the line breaks of `content` escaped twice says so** (CREATE-042). They arrive as a
  backslash and an n written in one line, and "it looks cut off" (CREATE-020) sent a local model to try the same three times.
- **`delphi_config add-resource` of a file outside the project's folder, with the project on a network drive, says that the
  build will fail** (CFG-179) and what does work. There the IDE's resource compiler does not open a path that goes up
  (`..\`); on a local disk it does.
- Security: **`delphi_completion`, `delphi_signature` and `delphi_symbols` no longer show what an include from OUTSIDE
  the workspace brings in.** With a `{$I ..\..\outside\x.inc}` in a unit, or in a unit that the asked one uses, the
  engine reads that file, and completion gave the names and the VALUES of its constants (also in 1.37). They refuse it
  (LSP-065) by the judge of the build's gate, with its nested includes and its search path - an include that sits in
  the project's folder or in one of its search path, and not beside the unit, too -, in every way of writing the
  directive. `delphi_hover` refuses too when the engine gives no definition for the name and the project brings in
  something from outside: it gave the signature of a field of a generic class declared there. Only the sources that can
  carry an include are judged, and over a network drive they are read several at a time.
- **`delphi_rename_symbol` and `delphi_references` do not take the nearest `.dproj` for the project of a unit.** A unit
  that a project only has next to it - it neither lists it nor reaches its folder - was renamed inside that folder, and
  the project that does compile it, elsewhere, kept the old name and stopped compiling. It is refused as a unit that no
  project compiles (RENAME-040), `delphi_references` says so (LSP-064), and for a program, which no other source uses,
  neither says anything.
- **`delphi_diagnostics` says that an error inside an include is not in its answer** (LSP-066): the engine does not
  publish it, and a unit whose `{$I}` did not compile came back with 0 errors. The lint of the include itself (LSP-051)
  no longer sends to lint the unit, which does not show them either: `delphi_build` does.
- **`delphi_config add-unit` of a form does not write an `Application.CreateForm` that will not compile.** It wrote it
  with the Name of the designer's root, and a unit that does not declare that global variable left the project with
  `E2003 Undeclared identifier`. The line carries the variable of that class that the unit declares, and with none it is
  not written and the answer says so (CFG-180).
- **`delphi_definition` and `delphi_references` hold while another agent writes the unit they ask about.** The engine is
  brought up to date with the disk when a call starts; a unit written between that moment and the answer left the
  engine's line pointing into another text: a definition quoted `begin` or `Result := ...` as the declaration, and
  references gave every use as another symbol. With one agent editing the unit once a second, 19 of 769 definitions and
  10 of 155 references came out wrong (also in 1.37); now each asks once more when what it is about to answer does not
  match the disk, and it was 0 of 1,489 and 2 of 257. It is not a lock: with the unit written during that second answer
  too - several agents asking at once, one writing every second: about 7 in 100 - `delphi_references` says so (LSP-069,
  `changedNote`; a preview of `delphi_rename_symbol`, in its warnings) instead of giving the uses as another symbol in
  silence. A rename applied meanwhile writes nothing by halves: 25 of 25 were refused, with every file as it was.
- **`delphi_hover` does not describe another declaration of the same name** (LSP-067). The engine describes what its
  own definition points at, and where that definition is corrected the text was of another symbol, with its type: the
  second `on E:` of an `except` came out as the first, and a parameter named like a field as the field. The answer is
  then the line where this one is declared, as it is written, and it says so.
- **`delphi_definition` tells a class with type parameters from one of the same name without them** in the header of a
  method (`procedure TPair<K, V>.Run`): it gave the first class of that name in the unit.
- **A name the engine does not resolve costs three questions, not forty.** To find a declaration the engine is silent
  about, the other places that write the name are asked whether they point at it; with a name it does not know at all
  (an undeclared one, a unit with no project) and written many times, that was 40 questions on every call: 6.6 s in a
  unit of 12,000 lines, where 1.37 took 0.09. It stops at the third place the engine is silent in (measured: when
  another place does point at the declaration, at most one silent place comes before it), and takes 0.35 s.
- **`delphi_test` takes a DUnit project whatever its name.** A console program was a test project only by its name
  (`...Tests`), and a DUnit one called otherwise was refused (TEST-018). It is one, too, when it uses a unit of DUnit:
  one whose source is in the DUnit folder of the installed Delphi, with no list of names. Only what is the name of a
  unit is looked for there: a `uses` entry half written does not stop `discover`.
- **Calls that create the same new folder at the same instant no longer fail when more than one level of it is
  missing** (SYS-006, "cannot create a file that already exists"). The helper every tool creates a folder through
  tolerated another call creating that folder at once, but not its parent: the runtime library gives up at the first
  level it could not create, so whoever lost the race for the parent never tried the folder itself. Measured: of 8
  reports sent at once to a server that had none yet, 7 were written; with eight threads on a branch of three new
  levels, 168 rounds of 200 failed, and none with one level. It now tries again while the branch has grown since its
  last attempt.
- **A rename of a project's symbol no longer walks the IDE's library folders.** Since 1.37 the folders of the IDE's
  Library path that are inside the write roots - the source of a house component - count as compiled by the project,
  and every rename and `delphi_references` read their sources: a project that did not use the library got its folder
  in `scope` and its strings among the mentions (RENAME-007), next to a note saying that nothing outside the project is
  looked for. Measured with a console project of three units: 17 files scanned, 14 of them of a library it does not
  use. They are walked only for a symbol that is declared or used in one of them: a library does not use what a
  project declares.
- **A rename in a unit no project compiles no longer speaks of "this project"**: RENAME-035 and RENAME-037 are not
  added (RENAME-040 says where it looked), and RENAME-040 says which `.dproj` is not its project. Nor does the rename
  of a form that has no project.
- **RENAME-043 said that each file as it was is in `__delphi-patch`.** The copy there is the file before its FIRST
  change of the day: in a file edited earlier, restoring it to undo the rename loses that work. It says so now, and
  "the build is not what it was" in place of "does not build as it did" - a use that goes to another declaration
  compiles. And the way out it gives depends on what the compiler found. With errors alone: change those places, or
  rename it back - by hand, with the lines of `changes`, when that rename is refused (the old name is still written in
  the file: an `inherited Clear` after renaming an override of `Clear`). With a use that went to one declaration and
  now goes to another: those places, by hand. Renaming back does not bring them back - for the tool they belong to
  the other declaration now - and it answered green while it left them, or took with it a line the first rename had
  not written, and the program went on doing something else (measured three ways by a client test). The note also
  says what "a new use of" and "is not one any more" mean.
- **RENAME-020 said that the string IS a code name.** It knows only that the whole text of a string is the name: it
  says that, and what to do when it is a text and when it is a name.
- **A name a form binds comes with its line and what it binds** (RENAME-005: `line 12 (OnClick = Button1Click)`; it
  gave the file alone), and RENAME-019 says how an event handler is renamed: unbind, rename, bind again.
- **The preview of a rename says that the compiler can tell what the new name breaks only once it is written**
  (RENAME-008), and LSP-060 names an include file among the places where the engine has no answer.
- **A method that another class also has can be renamed, and a field with the name of a parameter of a method of its
  own class.** Two classes with a method of the same name - `Load`, `Clear`, `Execute` - are the normal state of a
  project, and the rename of one was refused for a single line (RENAME-017, "1 occurrence" next to its lookalikes)
  that the compiler's index says nothing about: the name of the other method in the header of its implementation,
  which the engine resolves to its declaration in the class; or, for the field, the parameter in the header of the
  implementation, which the engine resolves to itself. A line where the engine or the compiler puts what the compiler
  has just told to be another symbol, and where the engine puts nothing of the renamed one, is of that other symbol:
  it no longer refuses, and stays in `lookalikes`. So with the method of a nested class and that of its outer one, the
  methods of two helpers, and a parameter that another routine also has. A homonymous parameter that nobody uses still
  refuses, and so does one overload of a routine - of the second overload the compiler's index says nothing at all,
  neither its declaration nor its uses -: no judge says what they are.
- **A `remote-run` that could not be sent to its target stayed in `delphi_paserver command=jobs`** as one this server
  had started (RUN-010 came back, and the job was noted before the sending): `output` of it answered RUN-018 with three
  causes, none of them true, and every later Deploy asked the target about it. It is taken off the list.
- **The preview of an FMX form with a grid drew "A descendant of TStyledPresentationProxy has not been registered
  for class TStringGrid"** in place of the grid, when no component of the form made the renderer load a package: the
  renderer linked `FMX.Grid` and not `FMX.Grid.Style`, the unit the IDE adds to the form on save.
- Texts of the rename that said more, or less, than what happens. RENAME-007 counts compiler directives with comments
  and strings, and says that a directive that reads the name (`{$IF Declared(X)}`) is not prose: left as it is, the
  build takes another branch. RENAME-046 no longer says that the engine "could not tell" a use it resolved to another
  declaration. RENAME-019 says which component to unbind (the object of the line RENAME-005 names) and that until the
  event is set again the handler is never called. RENAME-045 names the file with its own letters (the compiler says
  it in lower case, and that is the name pasted into the next call). And the answer of an applied rename and the two
  descriptions no longer ask to rebuild what the compiler has just built.
- **`delphi_read routine=` with the overloads of one routine** said "send the name with its class", and with the class
  it answered the same READ-017. When all of them carry one name it says so, and that each is read by its lines.
- **`delphi_designer set` of the `Width` and the `Height` of a form in one call listed `ClientWidth` as written
  "also"** (`alsoWritten`) and not `ClientHeight`: of what `storedIn` already names, only the first property was
  left out.
- **The note of the folders a walk did not look into (LIST-019) said "7 folder(s)" and named five.** It says how
  many it does not name.
- **`vault_read` without `path` ignored `offset`, `limit` and `tail`** and answered the rules whole: it refuses them
  (VAULT-046; `offset=1`, the beginning, is not one of them). Its header and its description say that the index comes
  in the same answer only when both fit.
- **`delphi_git pull`, `push`, `fetch` and `ls-remote` in a repository with no remotes**, with none named, went to git:
  it advises `git remote add`, which this tool does not do, and `fetch` said "done" having done nothing. GIT-106. A
  branch that follows another local branch has somewhere to go without remotes, and goes.
- **`delphi_diagnostics` offered `.inc` in the description of `path`** and always refuses one (LSP-051).
- **The `.cfg` next to the main source goes through the build gate** (BUILD-101, also in 1.37). The command-line
  compiler reads `<main source>.cfg` on every build, from msbuild too, and the IDE does not: a file of an old Delphi, or
  one an agent leaves there, added options the `.dproj` does not say. With `-U` or `-I` a build compiled sources from
  outside the workspace, and quoted them in its errors; with `-E`, or `--doc` and `-NX`, it wrote the binary or an
  `.xml` of each unit outside. A folder it reads is judged like one of the project's search path, a folder it writes to
  has to be one the session writes, and an option the gate does not know is refused. The usual file of Delphi 7 - its
  switches, `-LE`, `-LN` and `-N` where the project declares those outputs, `-U` to a folder of the workspace - builds
  as before. A main source written with a dot or a blank at its end (`P.dpr.`) is refused (BUILD-051): Windows opens it
  and the compiler reads the `.cfg` of another name.
- **A namespace with a path in it is refused** (BUILD-102, also in 1.37). The compiler writes `DCC_Namespace` in front of
  the name of a unit in every folder where it looks for one, and `DCC_DefaultNamespace` in front of every `.dcu` it
  leaves: with a `..\` in them a build read a file from outside the workspace, quoted it in its errors, and left a
  `.dcu` outside. They were judged as paths from the project's folder, which is not where the compiler starts from.
- **A package whose output folder something empties no longer leaves its `.bpl` outside the workspace** (also in 1.37).
  Declared in the `.dproj` and left empty further down - under a condition this server cannot evaluate, or in a `.optset` -,
  `DCC_BplOutput` counted as declared, msbuild got it empty, and the package went to the IDE's global folder. An output
  that any element can leave empty is supplied by the build, inside the project, and the answer says so
  (`outputSupplied`); none of 4,594 real projects has one.
- **The build gate reads two more ways of leaving the workspace.** An `E` or `EXTENSION` directive with a path in it
  (`{$E ..\..\out\x}`) made the compiler write the binary outside the roots: refused (BUILD-100). And a file directive
  written inside a list of directives - a short switch, a comma and the directive, as in `{$R+,I file}` - was not seen
  as one: it is read like any other, for `delphi_build`, `delphi_test` and the tools of the engine.
- **`delphi_read routine=` and the `in` of `delphi_search` with two forms that compile.** A block word after a dot, as
  late binding writes it (`Obj.Begin`, `Selection.Range.Case`), left the routine open to the end of the unit; a record
  type declared inside the body (in an anonymous method, or an inline `var R: record ... end`) closed it at the `end`
  of the record. The routines after it were not found by their name.
- **A rename with namesakes of the same name in one unit.** Asked for a field, a variable of the unit with the same
  name was renamed too, declaration and uses, and the answer was green: the engine confirmed one use by mistake and the
  compiler then took its declaration for the symbol. A use both judges send elsewhere stays out (`lookalikes`), and so
  does one the compiler sends to a declaration of that name in the library: a field named `Now` took with it the calls
  to the `Now` of the RTL. Of an alias (`type TIdent = Integer`) the compiler gives the type behind it, and says nothing
  of the alias: the engine's answer stands. An alias with the very name of its type, as a unit that gathers others writes
  it (`TItem = UBase.TItem;`, `TStringList = System.Classes.TStringList;`) or a routine for itself, can be renamed, and so
  can the type behind it, each with its own uses: where the compiler cannot tell the two, the engine has to name one of
  them. 1.37 refused it. The
  columns of a source saved in ANSI are counted in its bytes, as the compiler counts them: a letter with an accent
  before a use refused the rename. A unit that brings code in through an include is not resolved by line and column.
  `lookalikes` shows the first 25 and says how many there are (`lookalikesCount`): past 25 the rest kept refusing
  without being listed.
- **What the compiler says after a rename.** With a new error the uses are not compared, and `compilerChecked` says
  false - it said true, and once the error was fixed a use could have changed declaration unseen. `compilerFindings`
  lists the uses that changed declaration before the errors, up to 100, and the note says when it is cut. In a project
  group, a project that compiles a file the rename changes is built too, and what breaks there is said.
- **A rename says two things that change without anybody seeing them.** RENAME-049: calls that already carry the new
  name and that the compiler does not resolve (through an interface, on an instance of a generic class or in the methods
  of a class that descends from one), with their file and line; with the new name they may reach the renamed member, which
  compiles and does something else.
  RENAME-050: a routine a DLL exports without a `name` of its own: the exported name changes with it, and how to keep it.
- **`delphi_config add-project` on a `.groupproj` that does not exist** says how a group is born - no tool creates
  one yet -, where it treated it as a mistyped project (CFG-094): two client tests took six calls to have one.
- **A batch of `insert items=` goes in one load of a form that has a control of a class without a package.** One such
  control next to the new ones sent the whole batch one by one: a batch of 18 took 47 loads and ran out
  of time (DSGN-254) without saying that it was the form, not the list; now 6, and all of them written. The new ones
  stay last in that parent, with the note that says why.
- **A component of a class without a package no longer gets the properties of its substitute.** When an edit moved one -
  its parent changed its size, a new control went before it in the tab order - the form was written with the `Caption`,
  the `Color` and the `ParentBackground` of the control the IDE's loader puts in its place, and the program did not load
  it ("Property Caption does not exist"); 1.37 did it too. Of such a one, only what the form already said is updated: its
  place, its size, its `TabOrder`.
- **A batch of `set items=` with an event of the form itself** (its `OnCreate` next to the `OnClick` of its buttons, what is
  wired when a form is made) no longer goes one by one: 6 events took 18 loads of the form and, in a slow one, the time
  of the call; now 5 at most. Another property of the form still does: its size moves the rest.
- **A long edit of a form has the time its client gives it**: four minutes when the call asked for progress (its
  heartbeats keep the client waiting), and the 50 s of always when it did not. It was 50 s for everybody.
- **The edits of a big form are quicker.** One batch of 18 controls on a form of more than 10,000 lines classified the whole form
  708 times and read its unit 187 times, most of them the same text; and an event among the properties cost two loads
  of the form that could not help.
- **Two edits of one form at the same time, or an edit during a rename**: the second is refused while the first runs
  (SYS-043), instead of judging for a minute to find that the form had changed. Only that file: a new unit in the folder
  of the form, or a commit of its repository, goes on; moving or deleting that folder does not.
- **Changing the size of an inherited form writes what it moves in the components it inherits**, as the IDE does: a
  button of the ancestor anchored to the right stayed, when the program ran, where the ancestor had it.
- **`delphi_diagnostics` shows at most 50, errors first**, and says how many there are (LSP-068): a unit with a broken
  `uses` answered with hundreds.
- **A source that starts with two byte order marks** is said by the audit of every answer (`secondBOM`), and by
  `delphi_designer` (DSGN-282), which took such a unit for one without its `uses`; replacing line 1 with its own text
  removes the mark. The compiler refuses such a file (E2029) and nothing on screen shows why.
- **BUILD-050 no longer refuses a project for `DCC_DependencyCheckOutputName`**, which an old Delphi wrote and no
  target of today reads.
- **Inserting a component that lives inside another** (a menu item with `parent=` its menu) says that it is added by
  hand and how, at the first call; it advised a call that was refused too.
- **`delphi_config set-version` keeps the commercial version of a project**: a `ProductVersion` written with fewer than four
  numbers (`3.1`) keeps that many, and stays as it is when it does not follow the file version. It wrote the whole
  version over it, in every group, and no tool brought it back. The answer says what it was.
- **`delphi_build` with `out=` answers short**: the whole log is in the file, and the tail that comes with it no longer
  carries the lines of thousands of characters of `verbosity=verbose` (36 KB in one answer).
- A new unit that no project lists: the note says that `add-unit` also takes a `.dpr` without a `.dproj`.

### Changed

- **A rename covers the project and its project group, and nothing else.** The project of the file it is asked from and,
  if a `.groupproj` in its folder or in one above lists it, the projects of that group that compile the unit: each one is
  searched by its own engine and built by the compiler. `allroots` is gone from `delphi_rename_symbol`: no drive is
  walked looking for who else uses a unit. A project elsewhere that shares it says so when it is built, as with the IDE;
  what unrelated projects share belongs in a package. `delphi_references` keeps its `allroots`: it only reads.
- **A unit that no project compiles is renamed**, in its own folder, and the answer says that nothing else was looked
  at (RENAME-040, now a note: it refused).
- **`delphi_db` says that the connection it could not open is hidden in the message** (DB-009). The engine's own words come
  with the name of the connection in place of its server, port, user and database, and an agent took that for the error.
- **The search for files has a unit of its own, `Lsp.Busqueda`, with its rules of use.** The walk that reads, the one that
  never crosses a link, the one of a move and what is always skipped lived in three units.
- **A note that several entries of one `delphi_designer` batch repeat goes whole once**, and after that as
  `[CODE] as above, in this answer.`: the answer of a 10-entry batch is 40 to 50 % shorter.
- **`delphi_config` says what an empty `platform` or `config` means for a property**: the base group (the IDE's "All
  platforms"), or the group of all configurations, and a group with its own value keeps it and wins. It said "every
  platform", and an agent that wanted a value in every build edited the `.dproj` by hand instead; the answer already
  named the group it wrote and the ones that win over it (CFG-136).
- **The refusal of a path outside the workspace names `ReadOnlyRoots`** (GUARD-002), where a folder that is only read is
  declared. It named `Roots` alone, and an agent asked for a kind of root that already exists.

### Tests

- **The batteries were reviewed as the code is**, for the first time: do they measure what their names say? 103 findings, all
  applied. The harness now says every answer that broke (a timeout, an internal error), which many checks took for a yes;
  checks that a gesture that is refused reached no target, and that an image an answer announces travels in it; and
  `test_paisaje` keeps out a condition that is always true and counts, so that they only shrink, the checks that only deny.
  The real faults it uncovered in the server are above.
- `tools/list` has one budget, 110,000 characters, measured with everything a client can be served, the vault tools
  included (docs/TOOL-DESCRIPTIONS.md).
- **`test_matriz_del_motor_138` asks for every occurrence of every name** in 78 ways of declaring and using one
  (`formas_pascal.py`; the compiler checked which occurrences are of which name): `delphi_definition` in 846 places,
  `delphi_references` and `delphi_rename_symbol` from 347 declarations, and the first call of a server that has just
  started. What the engine does not answer is a list that can only shrink.
- `test_clase_en_cabecera_138` asks for a class from the header of its methods.
- `test_plazo_con_latidos_138`, `test_informes_138` and `test_rename_avisos_138`: the time of a call with and without
  progress, what four reports of one day asked for, and the two warnings of a rename.
- `test_dunit_138` runs the IDE's DUnit project template through `delphi_test`: green, red, a program that writes
  nothing, the console define that TEST-041 advises, and a runner written by hand that is not DUnit.
- **`test_banco_del_rename_138` judges a rename with the compiler.** 243 small projects made to break one
  (`tests/banco_rename/`): each is compiled and run before, renamed, and compiled and run after. A rename that is
  applied must leave a program that compiles and writes the same; a DLL, one that exports the same. The ones that
  break today are a list that can only shrink, and the ones that go well may not come to be refused. Measured with it:
  1.37.0 applied and broke 41 of the first 148, and no battery saw it - they looked at the answer, not at the program.
- `test_rename_compilador_138`: a rename that is right, one that stops compiling, one that compiles and does something
  else, a project that did not build, an include from outside the workspace, two projects of one project group, the same
  two without it, and what is left in the project and in the server's folder (nothing).
- `test_juez_por_msbuild_138`: what `delphi_build` builds, the judge of a rename builds too - a `.dproj` option, a
  resource the build generates, a long search path, a first `MainSource` under a condition that is false -, and what the
  gate refuses for one it refuses for the other.
- `test_compilacion_aparte_138`: the build a rename asks for leaves nothing in the project, in a read-only root nor
  outside, runs no event, reads nothing from the server's folder, finds the `.dcp` of a package that another requires
  and answers in time behind another build.
- `test_cfg_del_principal_138`: the `.cfg` of the main source, in the ways of writing it the compiler takes, measured
  one by one with the compiler alone.
- `test_rename_revisores_138`: what four reviewers found in the rename judged by the compiler, each case reproduced
  before it was fixed.
- `test_motor_fuera` asks for what an include from outside brings in, in eight ways of writing it;
  `test_rutina_por_nombre_138`, for a routine after a directive of several lines and for the ones of a branch that is
  not compiled, with directives inside, and for what `routine=` does not search.
- `test_edita_y_pregunta_138` has one agent editing a unit while two ask for its declarations and one for their uses,
  over HTTP; `test_matriz_del_motor_138` also asks `delphi_hover` in every place.
- The engine's own suite has eight threads creating the same folder at once, with one level to make and with three
  (`LspTests.ReclamaArbol`), and what the judge of a rename remembers of how long a project takes to build
  (`LspTests.JuezCompilador`), and where a rename looks for a symbol when folders of the IDE's library are in the
  write roots (`LspTests.RutasOrdinal`). `test_engine_dunitx` asks for at least 649 tests (it had stayed at 613 with
  638 there).
- `test_rename_compilador_138` renames a field named like a parameter of a method of its class, a function of a unit
  no project compiles, a method a form binds, and a method with a namesake in another class, in another helper and in
  the outer class of a nested one; and it follows the two ways out of RENAME-043, renaming back what the note says
  does not come back.
- Seven folders that a walk skips (`test_carpeta_distingue_135`), the four network commands of `delphi_git` in a
  repository with no remotes (`test_round9`), `vault_read` with `limit` and no `path` (`test_vault_tail_1302`), the
  size of a form in one call (`test_raiz_tamano_138`), the overloads of `delphi_read routine=`
  (`test_rutina_por_nombre_138`) and `add-project` on a group that is not there (`test_carpeta_proyecto_133`).
- A battery that fails keeps its folder, renamed, with the log of its server inside, and up to 6,000 characters of what
  failed instead of 300: a failure seen once in a whole regression can be read afterwards
  (`test_arnes_reutilizar_1361`).

## [1.37.0] - 2026-12-23

A minor version, from the differential audits of 1.36 by GPT Astra 6.3, a reading of the whole source and the field. What
they found was weighed against a new rule of the project, rule 8 of `CLAUDE.md` ("Is it worth it?": what is the server's
responsibility and what is the operator's), with the auditor in agreement; there was no 1.36.3. A rename changes the
project it is asked from, as in the IDE, finds everything that project compiles through its search path and is refused
when it cannot be whole (`RENAME-035`, `RENAME-028`, `RENAME-019`); before it replaces a file, the writer checks with
Windows that it is still what the call knows (`SYS-047`); the build gate reads every `in '...'` of the source that is
really compiled, from the folder the compiler opens it from (`BUILD-061`, `BUILD-062`: a hole in the jail, also in
1.36.2 and earlier); a style part may be named like a part elsewhere in its style (`STYLE-089`), and a changeset preview
says whether it is `ready`. Validated before the release through Hermes on a second machine by Qwen4 35B-A3B NVFP4 (a
directed test of the new behaviour and a full test of every tool).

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
- A limit of the engine, measured on 13.1 and 13.2 and now written down (docs/DELPHILSP-NOTES.md, the skill): it does not
  answer for a name written right before `<` or `<=` (`if Total < 10`), so a rename with such a use is refused
  (`RENAME-018`); between parentheses it answers. As before; the next line looks for a way round it.

### Tests

- `test_deshacer_ajeno_136` (D1, D2) expects the note of what was left (`SYS-048`, `mc.dejado_nombra`, by the full path of a
  row of its list) where the operation never wrote the file; a DUnitX unit (`LspTests.LoConocido`) holds the rule of the
  writer without a second process.
- The homonymous-class battery requires "already" to open the answer, and measures the DSGN-218 branch with a class whose
  answer does not depend on what is installed (K06 of that audit).
- The regression tells the Windows atoms its own programs leave from those of a program outside it (`mc.VigiaDeAjenos`):
  the gate of this version came out red twice with no failure, because of an IDE being closed and of another session's
  test programs. Only what is seen alive and outside is left out; in doubt it counts. And `test_binding_sin_tabla_135`
  no longer depends on how fast the machine is to measure its first case.

## Earlier versions

Each earlier line is kept whole, entry by entry, in `docs/changelog/`:
- [1.36](docs/changelog/1.36.md)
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
