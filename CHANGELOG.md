# Changelog

All notable changes to this project are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/) and the project adheres to
[Semantic Versioning](https://semver.org/): MAJOR.MINOR.PATCH, where MINOR
adds tools/capabilities and PATCH fixes. The server reports its version in
the MCP `initialize` response (`serverInfo.version`).

## [Unreleased]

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

## [1.29.3] - 2026-11-22

A patch from the field: what an agent hit doing real work over a week, and what a review of the
whole change found. On a target desktop the wheel turns (`scroll`) and the pointer moves without
pressing (`hover`), and a desktop that changes size says so. `delphi_read` counts lines (`limit`,
`tail`), `delphi_designer tree` takes `component=`, and `delphi_build out=` writes the whole log to
a file. Answers that left an agent without a way on now give one: every unknown parameter at once,
a path that does not exist, what a Linux key code is, a style FMX does not return by its own name,
a crop that is not the component, a `set` that changes nothing. And a `remote-run` job belongs to
the workspace that started it.

### Added

- `delphi_desktop command=scroll` turns the mouse wheel over x,y: `clicks` notches, positive down and
  negative up (up to 50), with `frame` as in `tap`. A long list or a scroll box on a target desktop
  could not be moved: dragging its content does nothing on a desktop, and in a scaled capture the
  thumb of its scrollbar is a few pixels wide. The node moves the pointer there first and sends one
  notch at a time (Windows: `SendInput`; Linux: libei, asking the desktop for the wheel only for this
  gesture, so the other gestures open the input channel exactly as before). `clicks` is published as
  a signed integer: every other number of the schema keeps its `minimum: 0`, and a client that
  validates against the schema would not have sent -2.
- `delphi_desktop command=hover` moves the pointer to x,y without pressing anything and waits for a
  tooltip (on Windows as long as the system says a tooltip waits, the double-click time). The answer
  is a 1:1 crop around the pointer, grown to take in whole any window of `windows` that touches it
  and fits in it (on Linux an FMX tooltip is a window of its own), with its `frame`, the full
  `windows` list and `hoverNote`, which says where the pointer is in the crop. A tooltip that says
  which button is which could only be seen after pressing the button, and pressing the wrong
  neighbour opened a modal dialog each time. It is also the way to see where a tap at that x,y would
  land before pressing, and the tool's description says so. `DESK-013` now names the gesture that
  lacks x and y: it said "tap" to a `double-tap` too.
- `delphi_read limit=N` reads N lines from `fromline` (from the first line without it) instead of
  naming the last one with `toline`, and `tail=N` reads the last N lines - the end of a log - on its
  own: at most the 400 lines a call shows, and then the LAST 400, which `READ-014` says. `offset`
  and `maxlines` are accepted as `fromline` and `limit`, as `vault_read` calls them. `limit` with
  `toline` is refused (`READ-012`), and `tail` with any of the three (`READ-013`). Between 12 and 20
  November an agent sent 13 reads that counted lines instead of naming the last one - `offset` and
  `limit` 8 times, `maxlines` 4 - and 2 that asked for the end of a log; each cost a
  refusal and another call. The notes of a dump written to a file (`logcat`, `remote-run` and
  `output`, and `delphi_build`'s below) now say that `tail=N` reads its end.
- `delphi_designer tree component=X` shows the subtree of X, with X at the root, and `maxdepth`
  counts levels from it. A component the form does not have gets the refusal of `get` (`DSGN-078`),
  and one that only comes from an ancestor, what `get` says of it. On 17 and 18 November an agent
  asked for it four times, and each time it was refused (`DSGN-047`) and sent to `get`. The note of a tree cut at
  `maxdepth` (`DSGN-059`) now points to `component=`.
- `delphi_build out=<file.log>` writes the whole msbuild log of the build to a `.txt` or `.log`
  file - msbuild's own file log at normal verbosity, detailed with `verbosity=verbose`, whatever the
  answer shows - and the answer adds `logfile`, `lines`, `size` and `logfileNote` (`BUILD-078`), as
  `remote-run out=` does. The file is judged before building: another extension is `BUILD-077`, and a
  file outside the workspace, or behind a link that leads out of it, is refused. A file already there
  is replaced, and one that cannot be written is a note: the build stands. Its paths read as in the
  answer (`srvd:\...`, never the server's drive letters), and so do those of a `delphi_adb logcat out=`
  file. Between 12 and 20 November an agent sent `out` to `delphi_build` 10 times, 5 of them with
  `verbosity=quiet`: a short answer and the whole log in a file, the way it keeps the output of
  `remote-run`. With `quiet` msbuild's console writes nothing on a clean build, which is why the file
  is msbuild's file log and not the console.
  The budget of `tools/list` rises to 115,000 characters with these three.

### Changed

- `delphi_desktop key` on a Linux target says what the code is on that desktop's keyboard:
  `KEY 36 sent - on this desktop's keyboard that code is j (Spanish)`. A Linux `key` takes an evdev
  code, a position on the keyboard; on 18 November an agent pressed 36 twice believing it was Enter
  (36 is the X11 code of Return, evdev + 8; in evdev it is J) and typed two J's without noticing,
  because the answer said only `KEY 36 sent`. The node reads the name from the keyboard map the
  desktop hands over, the one `type` already reads, and says nothing more when the desktop gives no
  map. Windows takes a key by its name and is unchanged.
- `delphi_designer` (`set`, `insert`, and the lint) says how to go on when `StyleLookup` is set on an
  FMX object that takes no part from a style - one that does not descend from `TStyledControl`, such
  as `TRectangle` or `TLayout`: it draws itself with its own properties, `StyleName` only names an
  object inside a style, and a part of the `.style` needs a class that has `StyleLookup`. The
  refusal (`DSGN-087`) was right and said nothing more, and the closest property it offered was
  `StyleName`, which is written and applies nothing: on 16 November an agent turned three window
  parts into grey rectangles with a black border that way. The closest-name suggestion no longer
  offers it.
- `delphi_build` for a platform that runs through PAServer (Linux, macOS) without
  `target=Deploy` adds `runNote` (`BUILD-076`): the program was built here, and the target still
  runs what was last deployed. On 17 November an agent built for Linux64, ran it with
  `remote-run`, and got a binary deployed ten days earlier with nothing saying so.
- An entry of `edits` whose `old` is one line with its line break and whose `new` is empty
  (`EDIT-013`) now says how to remove that line: `"delete": true`. It said to send the line as it
  is, and an empty `new` only blanks it.
- The task map of `delphi_help` says that `delphi_styles build` turns a text style into its binary
  (`.bin.style` and the `.res`). An agent looking for "binary" wrote a program of its own to do it.
- `delphi_designer preview component=X` of an FMX form says when the crop is not X (`componentNote`):
  X, or one of its parents, has `Visible = False` - FMX does not draw a hidden control at design
  time, nor does the IDE, so the crop shows what lies under it (`DSGN-200`, with the `state=` that
  draws it) - or a sibling written after it in the file covers the same area and is painted on top
  (`DSGN-201`, naming it with its line). The preview was faithful and said nothing: on 16 November
  an agent took the crop of a hidden panel - the grid behind it - for the panel. The boxes come from
  the same render as the image (the form renderers' protocol goes to 16: deploy them with the
  server), judged as `layout` judges them. A VCL form is not concerned: the VCL designer draws hidden
  controls.
- `delphi_desktop` says when the desktop of a profile changes size. The server remembers, per
  workspace and per profile and in its own folder (it survives a restart; the agent never sees it),
  the size of the whole desktop at the last capture, and a capture - a screenshot, or the one every
  gesture brings back - of another size adds `desktopSizeNote` (`DESK-030`): positions measured
  before do not hold. The `frame` of a desktop capture now carries that whole desktop behind it
  (`.../3440x1440`; with `region=` or `window=` the captured size is not the desktop's), and a frame
  without it works as before. A gesture whose frame names another desktop than the last one captured
  is refused before pressing (`DESK-031`), and a gesture whose own capture is of another size than
  its frame says so (`gestureFrameNote`, `DESK-032`). On 17 November a desktop went from 1920x1080
  to 3440x1440 through a remote session, and an agent kept the positions of the day before: its
  first press landed beside the target, and opening one panel took twenty minutes.
- `delphi_paserver output` says what is new since the last time the same workspace read that job
  (`remote-run` counts as the first read): `lastReadAt`, `newSinceLastRead` with the lines written
  since then, `newLines` and `RUN-034`, or `RUN-035` when nothing is new. `output` itself is
  unchanged - it is the program's output, read or parsed as it is. The server keeps this in memory,
  per workspace and per job. On 17 November an agent read, with everything its application had
  written since it started, two lines it could not tie to any of its last three presses.
- `delphi_paserver kill` and `output` with a job id this server did not give for that workspace,
  project and profile (`RUN-021`), with one that is not a job id at all (`RUN-001`), or with no `job`
  (`PAS-002`) now end with the jobs that do hold: the last five this server started for that
  workspace, project and profile, newest last, or that it has started none since it last started.
  The list comes only after
  the remote-run gate of that project and profile, so a `kill` or `output` without `job` on a project
  that may not run is answered by the gate first. On the night of 18 November an agent, after
  compacting its context, read and then killed a job id it had made up; before that it had tried
  `command=jobs` and `command=list` looking for that list.
- An unknown parameter (`SYS-015`) now names every unknown parameter of the call at once: the first
  as before, the others after it (`Unknown parameter "root" (and also "readtype", "tailchars")`). It
  named only the first, and the next one cost another refusal: of 171 such answers an agent got
  between 12 and 20 November, 39 carried two or more unknown parameters (the aliases the server
  already accepts not counted). It does not guess which parameter was meant: measured on the same
  answers, the closest valid name was usually none, and when there was one it was the wrong one.
- A parameter sent twice under two names with different values (`GUARD-045`) now says what to send
  instead, for the three cases agents actually hit: `delphi_search` with `path` set to a file and
  `root` to its folder (send the file alone as `root`, which takes one file as well as a folder),
  `delphi_build` with `command=build` and `target=Deploy` (it always builds; `target` alone says what
  else it does) and `delphi_list` with a mask in `path` (it goes in `pattern`). The refusal itself is
  unchanged. Between 12 and 20 November an agent got it 28 times from `delphi_search` and 12 from
  `delphi_build`.
- A path the agent names that does not exist is answered the same way by every tool: after its own
  "does not exist" comes "Check the name and the folder: delphi_list root=<the folder it should be in>
  shows what is really there, and delphi_search finds it by content." Only `delphi_read` said it
  (`LSP-011`, then with `root=<folder>`);
  about twenty other answers had their own sentence and no way on (`WS-008` of `delphi_search` and
  `delphi_list`, `EDIT-027`, `TEXT-007`, `GIT-026`, `SYS-012`...). After a `WS-008`, an agent needed
  two tries or more half of the time; after an `LSP-011`, it almost always found the file at the
  next call. The texts that name something else than a path of this server (a profile, a vault
  note, a path on the target), or that already say how to go on, keep their own.
- `delphi_test run` with `filter` on a console runner (PASS/FAIL lines and an exit code, not
  DUnitX) says that the filter went to the program as `--run:<filter>` and applies only if the
  program reads its command line (`filterNote`, `TEST-040`); the counts of the answer say what ran.
  It said nothing, and a filter on a suite of 99 ran the 99. The DUnitX note for a filter that
  matched no test (`TEST-035`) is no longer given to a console runner.
- `delphi_paserver remote-run` and `output` of a program that ended with a code from 129 to 192 on a
  Linux target say what that code is (`signalNote`, `RUN-036`): the launcher reports a
  program killed by a signal as 128 + the signal number, as the shell does - 139 is signal 11 -
  unless the program returned that number itself. `delphi_desktop` passes it on when its node ends
  that way. An agent got 139 and an output cut short, with nothing saying it was a signal.
- `delphi_test discover` gives the format a console runner is counted by (`countsFormat`) once, at
  the top of the answer, instead of inside every console project: it was the same text each time,
  and over a folder with 62 of them it was 44 of the 63 KB of the answer, which went past what the
  client accepts.

### Fixed

- `delphi_paserver remote-run` and `kill` and `delphi_desktop` with a macOS profile sent that
  machine the Linux launcher and the Linux node: the binaries next to the server are built for
  Linux and Windows, and a macOS executable has no extension either, so the Linux one was picked
  (measured with a test OSX64 profile). They are refused now: `remote-run` and `kill` with
  `RUN-037`, which says building and deploying for macOS do not need the launcher, and
  `delphi_desktop` with its `DESK-021` (no node for that system; `project=` takes one of your own).
  The description of `delphi_paserver` no longer promises running on macOS.
- `delphi_paserver kill` gave, next to `job` (the one it killed), a `jobId`: the id of the
  server's own helper that does the killing. The list of the jobs that are valid for `kill` and
  `output` (`RUN-021`, `RUN-001`, `PAS-002`) had it too, as a job of that project: after a kill it
  ended with the helper. Neither does now; nor does a `kill` that outlives its 20 seconds say to
  kill or read the helper. A `remote-run` refused because there is no launcher no longer leaves a
  job in that list either.
- `EDIT-013` (an "old" of one line plus its line break) told how to remove the line - `"delete": true`
  with the same "old" - and doing exactly that got the same refusal, in `edits` and in a single call
  (which also turned `delete` into an empty `new`). Such an "old" with `delete` now removes that line.
- `delphi_paserver output` of a job that has written more than 256 KB said what is new since the
  last read (`newSinceLastRead`) wrongly, or that nothing was: it counted characters of the answer's
  text, the end of the output, which moves as the program writes. It counts bytes of the output
  file now; when more than that end was written between two reads, what is new is cut and says so.
- `delphi_desktop` kept the desktop size it last saw per profile under a name that two profiles
  could share (`choque_1293` and `choque-1293`, or two long names alike): one profile's capture
  told the other that its desktop had changed, or refused a gesture measured right.
- A number parameter that travels as text (`x`, `y`, `tox`, `toy`, `clicks` of `delphi_desktop`;
  `x`, `y`, `lines` of `delphi_adb`) now goes through the integer rule of every other parameter:
  `x=10.0` reached the desktop as -1, `clicks=2.0` was refused, and `x="-5"` was sent as it came.
- `delphi_desktop` looked at what it remembered of a desktop before the operator's permission for
  it: a profile it does not allow answered `DESK-031` instead of its refusal. And `DESK-032` (the
  gesture's capture is of another desktop than its frame) no longer comes with a `type` that aimed
  at nothing (no x,y).
- `delphi_styles lint` listed two top-level styles with the same name in `shadowedByInnerName` too,
  telling to rename an inner object that does not exist; they are in `duplicatedStyleNames`. The
  style converter's protocol goes to 4: deploy it with the server.
- `BUILD-076` (built here, not deployed) no longer suggests `remote-run` after a macOS or iOS build.
- A `delphi_build target=Deploy` that could not reach PAServer (`E0003 Connection to ... failed`)
  listed each of its errors twice and said, with `BUILD-074`, that the compiler had cut the start
  of two of its messages. Those lines come from the deployment step, not from the compiler, and
  MSBuild did classify them: they only looked like the compiler's cut messages. A line now counts
  as cut only when MSBuild's own error and warning logs do not have it; the compiler's really cut
  messages (1.29.2) still come first, with the note.
- A `remote-run` job belongs to the workspace that started it, not only to its project and profile.
  Another workspace with the same project in its roots and the same profile could read the job's
  output with its id - and output read whole is deleted from the target - or kill it; it now gets
  `RUN-021`, and the list of jobs above never shows it another workspace's jobs.
- The notes and refusals about a capture's `frame` (`CAPT-003`, `CAPT-004`, `CAPT-005`, `DESK-031`,
  `DESK-032`, and `maxwidth`) spoke of a tap or a press; they hold for any gesture with x,y.
- `delphi_styles lint` said `clean` for a style that FMX does not return by its own name. FMX
  indexes every object with a `StyleName` - parts inside other styles and palette roles too,
  without case - and the last one wins: a control with that `StyleLookup` gets the other object,
  or comes out empty, with no error. Three real cases on 17 November (an inner icon named like the
  style 15 search buttons used, a palette role, an inner separator), all with the lint clean. The
  lint now asks FMX itself - the style converter calls `FindStyleResource` for every top-level
  style - and lists what it returns instead in `shadowedByInnerName` (`STYLE-071`), which takes
  `clean` away. The converter's protocol goes to 3: deploy it together with the server.
- The note of `delphi_search` on hidden build folders (`LIST-003`, its `(here: ...)` part, new in
  1.29.1) named the folder with the server's real drive letter and path. `delphi_list` masked it;
  `delphi_search` writes its own answer and did not. The note is now masked where it is composed.
- `delphi_designer set` of a value the component already had wrote the file anyway. On 18 November
  `HitTest=False` on a label and on a layout, which is already their class's value, rewrote a
  `TabOrder` and the `Size.Height` of an aligned layout, and `DSGN-189` said that setting the
  property did it; the agent undid both lines by hand. They come from loading the form: FMX
  renumbers a `TabOrder` and realigns an aligned control, and the IDE writes them so whenever it
  saves. Now a `set` (one property or several) that changes nothing it was asked for writes nothing
  and says so (`DSGN-202`), with its `notStored` note as before. When a `set` does change something,
  what loading the form rewrites anyway goes apart from what the property changed: `loadWritten` and
  `loadRemoved`, with `DSGN-203`, while `alsoWritten` keeps only what setting the property did (the
  `StyledSettings` of an FMX `TextSettings` value, for one). To tell them apart the IDE's writer is
  asked once more, without the change, and only when there is something to tell.

## [1.29.2] - 2026-11-14

A patch from the field: what agents hit doing real work, and what a model checking the candidate
found. A compiler message that dcc cut short - a unit with a long path - is no longer lost: it
comes first in `errors`, as dcc printed it, and `cutMessagesNote` (`BUILD-074`) says so. A mode
that is a boolean is named the way it is asked (`create=true`, `restore=true`). A name the compiler
does not know leads to its unit: `delphi_docs` says a page's title is the qualified name, a build
that fails with `E2003` names the search that gives it (`undeclaredNote`, `BUILD-075`), and
`BUILD-042` says first that a unit with no candidate folder may not exist. And `delphi_hover`'s
note on an empty answer says what its description says.

### Changed

- `delphi_docs` says that a page's title is its qualified name, so a search names the unit of a
  type or routine; the skill turns that into a step: when the compiler does not find a name
  (`E2003`, or an `F2613` on a unit that does not exist), search it - or the type wanted from
  that unit - and add the unit the title names; an enumeration value has no page, its type
  has. Measured on 13 November with a 27B model working through this server: it spent 18
  minutes and 44 calls walking the FireMonkey sources for the unit of `TSpinBox`, which one
  search answers (`FMX.SpinBox.TSpinBox`), and used `delphi_docs` in 10 of 383 calls.
- The same step now comes in the answer, which any model reads, and not only in the skill, which
  that 27B model opened in 4 of 20 tasks. A build that fails on a name the compiler does not know
  (`E2003`) - `delphi_build`, and the build `delphi_test` runs first - adds `undeclaredNote`
  (`BUILD-075`): the first such name and the `delphi_docs` search that gives its unit. And when a
  unit the compiler cannot find has no candidate folder, `BUILD-042` now says first that the unit
  may not exist - a name from memory - and how to find the real one, before "not installed". Both
  measured on 14 November: a model checking this version spent two failed builds and four help
  pages on two names, and read "not installed" for a unit that does not exist.

### Fixed

- `delphi_build` (and the build `delphi_test` runs first) lost a compiler message when its line
  passed 128 characters. dcc cuts the start of such a line - the file name and the line number -
  and msbuild then no longer recognises it as an error or a warning, so it reached neither
  `errors` nor `warnings`: an error in a unit with a long path came back as the `.dpr`'s
  `F2063 Could not compile used unit` alone, a missing unit as `MSB6006 "dcc" exited with code 1`
  alone, with no `missingUnits`, and a warning or a hint not at all. The build now also reads
  the messages msbuild could not classify (a third file log, `minimal`, which keeps them with
  any `verbosity`) and puts each where its code says - `E`/`F` first in `errors`, ahead of the
  `F2063` or `MSB6006` it caused (so `firstError` is the cause), `W` in `warnings`, `H` in
  `hints` - as dcc printed them, and `cutMessagesNote` (`BUILD-074`) says the file name and the
  line number were cut. `missingUnits` finds the unit of a cut `F2613`, and the retry on an
  `F2039` (the `.exe` in use) reads them too. Measured on 12 and 13 November with the broken
  examples of the fine-tuning dataset, whose paths are long; with a short path nothing changes.
- `delphi_textedit` and `delphi_edit` name a mode that is a boolean the way it is asked: a parameter
  that does not go with the call's mode now says `"content" goes with: create=true.` (and
  `"confirm" goes with: restore=true.`), as `delphi_list` already said `dirs=true` (`LIST-015`).
  It said `goes with: create`, and an agent read it as `command=create`: three failed calls in a
  row, until its client warned of a loop (12 November).
- `delphi_hover`'s note on an empty answer (`LSP-024`) said hover answers on usages, "not on
  declarations", while the tool's description says a declaration "may" return null - and on a
  type's declaration it does answer (measured on 14 November). The note now says what the
  description says.

## [1.29.1] - 2026-11-11

A patch of the closing line. A long call keeps its client informed and what it did is not
lost: it sends `notifications/progress` while it runs, and an answer its client did not get -
it hung up or said it gave up - goes to that agent's mailbox (`SYS-041`), over HTTP and
stdio. While a long operation writes, the other calls say so instead of answering that a
folder does not exist (`SYS-042`, `SYS-043`, `SYS-044`). `delphi_db insert` returns the row
the database wrote, and `delphi_paserver remote-run` and `output` keep all of a program's
output in a file (`out=`). The server loads its DLLs only from its own folder and
`System32`, never from the `PATH`. For operators: the database connections file takes one
key, `access`, instead of `readonly` and `allowCreate`, and PostgreSQL's DLLs need the
Visual C++ runtime in `System32`. And it closes the project's last list: foreign code runs in
a Job Object capped in memory and CPU, `delphi_desktop` gets a double click and types what
the desktop composes, `delphi_db summary` adds and averages integers on SQL Server without
overflowing or truncating, an insert in a form at another `PixelsPerInch` is scaled as the
IDE drops it, the start says which `settings.ini` keys nobody reads, and `delphi_git`
deletes a local tag no remote has. After it, the project is in maintenance: patches only.

### Added

- `delphi_git command=tag action=delete name=<tag>` deletes a LOCAL tag that no remote has:
  `ls-remote` asks every remote of the repository first, through the same gate as an
  agent's own `ls-remote`. A tag a remote has is refused (`GIT-094`, naming the remote):
  deleted here it would come back with the next fetch, and this tool never deletes on a
  remote (push only adds). A remote that does not answer refuses it too (`GIT-095`): it
  cannot be known. The answer says which remotes were asked and how to put the tag back
  (`GIT-096`: `command=tag name=<tag> ref=<the id git printed>`). Until now a mistaken
  local tag needed a console - the release of this version had to do it that way.
- A call still running tells its client so: every `[Server] ProgressSeconds` (15 by default;
  0 = none) it sends a `notifications/progress` with the `progressToken` the client sent,
  the seconds it has been running and `SYS-040` naming the tool. Measured: Claude Code (the
  app and the CLI) gave up on a call after 300 s with no news and opencode after 60, and a
  progress notification starts their count again; until now the server sent none, so a
  long copy, delete or build was taken for lost although it finished, and an agent ran it
  again on top. One heartbeat for every tool and both transports (`Lsp.Progreso`): by
  stdio it is one more line; over HTTP, to a client that accepts `text/event-stream`, the
  first one opens the answer as a stream sent in chunks and the answer comes as its last
  event. A call that ends before the first one is answered byte for byte as before. The
  log line of a request without a session now carries its `Accept` header.
- The answer of a call whose client stopped waiting for it is not lost: when a heartbeat or
  the answer itself cannot be written (the client left), or when the client says it gave up
  (`notifications/cancelled` with the call's id, from the same workspace and session -
  and, without a session, from the same agent when the cancel says who it is: two agents
  of one token number their ids each; over stdio too, whose input is now read by a thread
  of its own, so a cancel is seen while the call still runs - it was read after it), the server
  finishes the call and leaves its answer in that agent's mailbox, once (`SYS-041`, read
  with `delphi_messages`), and
  every answer of the agent says mail is waiting until it reads it - so it does not run
  again, blind, what was already done (measured on 7-nov: a `remote-run` cut by its client
  ran twice on the target). The cancel is what Hermes sends: measured on 9-nov, its client
  cuts a call at 300 s, says so and keeps the connection open, so the heartbeat still got
  through and in its three test rounds the answer of a cut call never reached its mailbox;
  with this build, in three more rounds on 10-nov, all three reached it. An answer left in
  the mailbox goes without the "mail is waiting" note it carried when the call ended: it is
  read with the rest, and a cut answer read that night still said "PENDING MESSAGES: 1"
  about the one delivered with it. Writing a new document in the server's house without
  overwriting one is now one helper (`EscribeDocumentoNuevo`), used by `delphi_report` too,
  and a message whose text is still being written is not delivered empty. The mailbox is
  the one of the name the client gave at the handshake (`agent` in `delphi_workspace`), so
  the "mail is waiting" line now names the call that reads it (`delphi_messages
  command=read agent=<name>`), and `delphi_messages` reading any other mailbox carries
  that line too: an agent that passes its own `agent=`, as Hermes did in its full test of
  1.29.1, read another mailbox and got "No messages" while its answer waited (measured
  with a probe).
- A long operation that writes (`delphi_move`, `delphi_delete`, `delphi_build`,
  `delphi_package`, `delphi_test`, `delphi_git`, `delphi_paserver`) tells the other calls
  while it runs. Measured on 7-nov: while a `delphi_move` copy still ran, `delphi_list` of
  its destination said `WS-008` "does not exist" and repeating a delete already done said
  `SYS-012`, and the agent ran them again on top. Now the same call (the same named agent,
  the same arguments) is refused while it runs (`SYS-042`: its answer goes to the call that
  started it, or to that agent's mailbox if its client hung up; clients without a name are
  not "the same agent", and theirs is judged as any other write there); a call that writes
  where it is working is refused (`SYS-043`, which operation and since when; before, a
  `delphi_config set-version` rewrote a `.dproj` in the middle of its build) - a
  `delphi_changeset commit` too, whose paths go in its staged operations and not in its
  arguments -, except a build or a test over another build or test of another agent, which
  wait their turn as before (one msbuild at a time, each test in its own container); and one
  that reads there answers as always, with a note that what it shows may be half done
  (`SYS-044`, an `inProgressNote` field when the answer is JSON; a refusal does not carry
  it). One registry for the
  process (`Lsp.EnCurso`), filled at the
  gate with the paths the gate already reads and emptied when each call ends, whatever
  happens to it. A short write (an edit) is not registered: it queues on the write lock as
  before.
- `delphi_db insert` returns the new row as the database left it (`row`): the key it gave
  it (an identity or a `serial`), its defaults and what a trigger wrote in that row, in
  SQL Server and PostgreSQL - the agent no longer has to look for the row it just wrote.
  It goes through a FireDAC dataset that re-reads the whole row after posting (as ADO's
  resync does), names exactly the fields given (a `null` writes NULL, not the default)
  and leaves the rest to the database. A table without a primary key leaves FireDAC no way
  to find the row again: it is written as before and not read back, and the answer says so
  (`rowNote`, `DB-031`) - re-reading it there made SQL Server refuse an insert that left a
  field to its default. On 8-nov this path had been taken out because a
  call stayed hung when the network went silent; measured on 9-nov, that was the test
  harness, not FireDAC: its proxy did not pass on the database closing the cancel
  connection, which libpq waits for. With the harness fixed, a silent network is answered
  in time and the server still exits clean, and an insert waiting on a row another
  session holds is cancelled by its timeout and answered.
- `delphi_paserver` `remote-run` and `output` take `out=`, a `.txt`/`.log` file of the
  workspace that receives ALL the program wrote, with its own bytes and without the
  launcher's two lines (`RUN-028`); the answer names it, with its lines and size, instead
  of carrying the last 400 lines. Reported by Hermes on 9-nov: its measuring tool writes
  its verdict at the head of ~412 lines, the tail lost it, and a read output is deleted
  from the target, so there was no way back. A program still running when `remote-run`
  returns writes nothing yet (`RUN-030`); `output` with `out=` writes what it has so far
  (`RUN-029`) and, once it ended, all of it. If the file cannot be written, the output
  stays on the target (`RUN-032`). `RUN-023` says how to keep all of it, and counts the
  program's bytes, the same as the file's `size` (it counted the launcher's two lines too:
  Hermes saw 12527 against 12508 for one output, 10-nov). A `remote-run` whose program
  ended says so (`stillRunning: false`), as `output` did: it was there only while it ran,
  and an `exitCode` with `durationMs` equal to the timeout did not say who ended it. The check that
  such a file ends in `.txt`/`.log` is now one, shared with `delphi_adb logcat out=`.
- The answer of a call that changed or replaced files names the copies it left in the trash
  for them (`SYS-045`, the path of each copy: `delphi_move` brings one back). About 25
  answers said "Backup in `__delphi-patch`." without the file - a project setting, a unit
  added to a `.dpr`, a style, the summary of a changeset; one note for all of them, only
  for a copy the call made (the first change of the day), not for one that already existed
  nor for one the answer already names (its `backup`, also inside a JSON answer).
- At start, the server says which sections and keys of `settings.ini` it does not read: a
  misspelled name, or one this version does not have, did nothing and nothing said so. The
  reader itself is the catalogue - what the server asks is noted, and what the file holds
  and nobody asked is said - so a key added tomorrow needs no list. Measured: the
  `settings.ini` of the machine this server is built on still had
  `[Server] MessagesRetentionDays`, gone in 1.3. A misspelled workspace section keeps its
  own warning, which says how it is written.
- `delphi_desktop command=double-tap`: the double click, at `x`,`y` like `tap`. Two `tap`
  calls never made one - each is a run of the node, a second or two apart, and a desktop
  takes two presses as a double click only within its interval (400 ms in GNOME) - so a
  row that opens on a double click could not be opened: Hermes spent some 30 calls on a
  grid in three days and asked its operator to try it on a tablet. The node presses twice
  at the same point (libei on Linux; on Windows one `SendInput` with both, judged by the
  system's double-click time). Measured on Fedora 44 with GNOME: a word double-clicked in
  the text editor is selected, and one `tap` there only moves the cursor. A gesture like
  the others: a host the workspace only lets see refuses it.

### Changed

- **Operators: the database connections file changes.** What an agent may do in each
  database is now ONE key, `"access"`: `"read"` (only reads), `"write"` (also inserts,
  updates and deletes) or `"create"` (also creates tables and views). In 1.29.0 it was two
  yes/no keys, `readonly` and `allowCreate`, with a combination that made no sense
  (`readonly: true` with `allowCreate: true`). An entry that still has either of them, or
  no `access`, is not used, and `delphi_db connections` lists it under `unusable` saying
  why: change `"readonly": true` to `"access": "read"`, `"readonly": false` to
  `"access": "write"`, and `"readonly": false` with `"allowCreate": true` to
  `"access": "create"`. `connections` shows each database's `access` instead of the two
  keys; the example in the zip and `docs/CONFIGURATION.md` use the new key.

### Security

- The DLLs the server loads come from its own folder, `System32` and the folders it adds -
  never from the `PATH`. With `libpq.dll` alone in `drivers\PG\lib\`, the five DLLs it
  loads were taken from the folders of the `PATH` (measured: the OpenSSL of Git for Windows
  and a `pgsql\bin`), code nobody put in the server's house running with the service's
  account; FireDAC sets its folder with `SetDllDirectory` and Windows looked for the rest
  in the `PATH` too. The server now calls `SetDefaultDllDirectories` when it starts.
  Measured before changing it: everything the process loaded (FireDAC with PostgreSQL and
  SQL Server, the help through COM, the XML of a `.dproj`) already came from those three
  places. It is not inherited: msbuild, the compiler, the engine and the form renderers
  (which load the IDE's packages through their `PATH`) are as they were. An operator who
  serves HTTPS (`[SSL] Enabled`) with OpenSSL libraries found in the `PATH` puts them next to
  the server's exe. On updating, PostgreSQL in `delphi_db` answers `DB-030` until
  `drivers\PG\lib\` holds the five companions of `libpq.dll` (if only `libpq.dll` was there)
  and the Visual C++ runtime they need is in `System32` (its redistributable), if it was
  found only in the `PATH`.
- The Job Object that confines foreign code - a `delphi_test` run, a form render, the
  `brcc32` of a style `.rc` - caps the memory of all its processes together at a quarter
  of the machine's RAM (never more than the 3 GB a process already had) and its CPU at
  every logical processor but one (a hard cap). Until now only each process had a cap
  (3 GB, and 128 processes), so a test could take the machine - the IDE's, the server's
  and the other agents' - for up to its timeout. Measured before choosing them: the
  server's own unit suite peaks at 32 MB and a render with 110 packages at 170 MB, on a
  machine of 8 GB and 4 processors (2047 MB and 75 %). What a test asks for past the cap
  Windows refuses; Windows says so through the job, and `delphi_test` tells why the test
  saw an out-of-memory error (`memoryCapNote`, `TEST-039`). Its description names the cap
  next to the timeout, so a test can be written for it.

### Fixed

- `delphi_desktop` answered `"ran": false` and nothing else when the node on the target
  ended with an error code or was still running at the end of its 60 s, even with the
  capture taken and in the answer: the agent could not tell a failed node from a slow one,
  or know whether the capture was good. It now says which: `exitCode` and `DESK-028`, or
  `stillRunning` and `DESK-029`, and the capture stays. Found by Hermes's directed test of
  this version, right after the Fedora target restarted.
- The DUnitX runner of `delphi_create kind=project-test` ran only the fixtures registered
  with `TDUnitX.RegisterTestFixture`: a `[TestFixture]` class without that line never ran,
  and the run said `pass` with one test less. It now finds them by RTTI, as the runner of the
  IDE's DUnitX wizard does (`{$STRONGLINKTYPES ON}` and `UseRTTI`; measured on a project
  created in the IDE: 2 tests there, 1 here). A registered one is not counted twice. The
  rest of the wizard's runner stays out: on an exception its exit code is 0, and its NUnit
  XML file would come back in `files` on every run.
- `delphi_db summary` on SQL Server: the sum of an integer column past 2^31-1 refused the
  whole query (`DB-010`, arithmetic overflow) and the average of integers came truncated
  (1 and 2 gave 1, where PostgreSQL gives 1.5): SQL Server adds and averages an `int` as an
  `int`. An integer column is now added as `BIGINT` and averaged as `FLOAT` through
  FireDAC's `CONVERT` escape, which writes each engine's form, and the counts use
  `COUNT_BIG` there (`COUNT` is an `int` too). Measured on both engines with the same
  rows: 4000000000 and 1.5.
- `delphi_designer insert` in a `.dfm` saved at another `PixelsPerInch` than 96 wrote the
  size its constructor gives at 96 (a button 75x25 in a form at 120, where the IDE had saved
  its buttons at 94x31 and their margins at 4): loaded on a screen at 96, the new one came
  out smaller than its neighbours. The IDE scales a control it drops to the designer's PPI
  (`TControl.SetParent`); the form's own file says that PPI here, and the VCL scales it
  (`ChangeScale`, in the renderer, before it writes): 94x31 and margins 4, still at 10,10. A
  `.fmx` has no `PixelsPerInch`; what the agent gives in the insert (`props: Width=200`) is in
  the file's units and stays as given; a `set` or `set parent=` of a control already there is
  not scaled again.
- `delphi_desktop type` on a Linux desktop composes a character the way that desktop
  does, asking its compose table (libxkbcommon's, for the session's locale) what each dead
  key gives with a space and with every other key. On a Spanish keyboard "^" and "`" exist
  only as a dead key and a space, and `type` refused them (`NODE-009`, Hermes on 9-nov);
  and the table, not Unicode, says what comes out: measured on Fedora with GNOME, a dead
  key and a space give "^" and "`" with the circumflex and the grave, but "'" and "\""
  with the acute and the diaeresis. `a^b`c` and the accented letters are typed as a person
  types them there (measured). Where the table cannot be read, the node composes from
  Unicode as before.
- `x`, `y`, `tox`, `toy` of `delphi_desktop` and `x`, `y`, `lines` of `delphi_adb` are
  integers from 0 in the schema: a client that checks the arguments against it refused `152`
  ("is not of type 'string'", nine times in Hermes' sessions). Text still works.
- A vault declared but unreachable (a network folder that does not answer) said
  "no vault configured": it now says it is declared and cannot be reached (`VAULT-043`),
  and `prompts/list` no longer asks the disk on every request for it (the first look at a
  server that does not answer took 21 s, measured). One unreachable when the server
  started had no vault tools, prompt or instructions until a restart, so `VAULT-043`
  never came: they now go by what is declared, as the rest of what the server announces.
- `delphi_paserver remote-run` and `output` took a program that writes a line tagged like
  one of this server's refusals (`[NODE-015 DENIED] ...`, the desktop node run by hand)
  and exits with an error for the launcher refusing to run it: the answer came as a
  failure with that line as its `error`, and `out=` was not written. Only the launcher's
  own refusals (`JOB-`) are taken as its now.
- Small texts an agent met, each where it happens: the preview of a `delphi_changeset`
  create writes the line ending as the files say it (`LF`, `CRLF`); `delphi_designer` reading a
  binary `.dfm` no longer calls its tree the TEXT designer's (`DSGN-019`);
  `delphi_config view` says what remote targets need only for a project that has one
  (`CFG-073`); `LIST-003` names the build folders it left out; and `delphi_styles lint`
  and `build` say when there are `.style` files in subfolders, which they do not walk
  (`STYLE-070`).

- `delphi_db` without its engine's client library said `DB-009` with FireDAC's text and its
  hint "check it is in the PATH or application EXE directories", which does not apply here;
  it is now `DB-030`, told apart by FireDAC's error code and not its text, and it names the
  file FireDAC looked for next to the server (`drivers\PG\lib\libpq.dll`), where it goes
  with the DLLs it loads, 64-bit; that the server takes them from there, its own folder and
  `System32`, so a runtime Windows does not bring goes in `System32` with its installer; and
  that the next call tries again, without a restart. Measured on a new Windows with the six
  in place and no Visual C++ runtime: `DB-030`, and with the redistributable installed the
  next call opened (the first text said "nowhere else", which sent the operator to copy the
  runtime into that folder).
- Docs: what an operator puts next to the server for `delphi_db`, which the zip does not
  carry. `docs/CONFIGURATION.md` named only `drivers\PG\lib\libpq.dll` "with the DLLs it
  depends on" and `QUICKSTART.md` nothing; both now name the five (`libssl-3-x64`, `libcrypto-3-x64`,
  `libintl-9`, `libiconv-2`, `libwinpthread-1` with the 18.3 x64 build), say all six are
  64-bit, where to take them from and that all six are needed, plus Microsoft's Visual C++
  runtime they import (`VCRUNTIME140.dll`), which Windows does not bring. For SQL Server, the order
  in which FireDAC picks the system's ODBC driver (ODBC Driver 18, 17, Native Client
  11.0...; measured here: Native Client 11.0).
- Small things an agent met in the 1.29 test rounds, each said where it happens:
  `delphi_move` and copy create the missing folders of `dest` and now say so (`MOVE-027`);
  `delphi_adb discover` and `devices` gave adb's lines with its column tab inside the text,
  now two blanks as a console shows them; `delphi_git config` read a value without saying
  whether it was the repository's or the server account's, and now says it as git does
  (`--show-scope`, `GIT-088`), and a value set says it went to this repository's config
  (`GIT-089`); `delphi_report` without a title says its name is only date, time and kind
  (`REPORT-015`); `delphi_workspace` says the agent's name, its folder in
  `delphi_messages` and `delphi_report` (`agent`); `delphi_signature` says the position is
  the index of the `(` or `,` plus one (measured: on the `(` itself the engine has none);
  `delphi_test discover` with a file searches the folder that holds it and, finding no test
  project there, now says which folder that was (`TEST-038`); and the preview of a
  `delphi_changeset` create says the line ending it will write (`eol`).
- `delphi_desktop` on KDE Plasma (Wayland): the rectangle of a window in `windows`, and
  the crop of `screenshot window=`, left out its title bar (35 px short at the top,
  measured on Fedora 45). KWin draws that bar outside the X11 window and declares it in
  `_NET_FRAME_EXTENTS`, which the node now adds; on GNOME, where an FMX window draws its
  own frame, nothing changes (both measured with an FMX application).
- `delphi_db create-table` refuses a decimal column (`dtFmtBCD`, `dtBCD`) without its
  `precision` and `scale` (`DB-014`, which says why and gives 18 and 2 as an example).
  Without them FireDAC writes `DECIMAL(64)`: PostgreSQL created it with scale 0 and stored
  12.34 as 12 without a word, and SQL Server refused it (its maximum is 38); with only the
  precision both made a column with no decimals, and with only the scale SQL Server refused
  it again (measured on both engines; found by Hermes' full test of 1.29.1).
- `delphi_textedit` gives the path of the copy it keeps of a file before its first change
  of the day (`backup=`), as `delphi_edit` does, and says on the next changes that it
  already existed; it said "backup in `__delphi-patch\`", without the file or the day
  (Hermes' full test of 1.29.1).

## [1.29.0] - 2026-11-09

A minor version that closes the project's list: what follows are patches. Two new tools give
an agent the databases and the HTTP APIs the operator defines, by name and through
operations: `delphi_db` reads, sums up and writes (at most `max` rows at a time) without ever
writing SQL, and creates tables and views where the operator allows it; `delphi_api` sends
requests to an API, and the server keeps its address and credential. The agent never sees a
server, an address or a credential; the operator writes them in two files of the server's
own house (examples in the zip, `connections\`) and opens them per workspace with the new
keys `DbAllowedProjects` and `ApiAllowedProjects`. The designer binds events (`set
OnClick=<method>`, judged by the event's signature), inserts several controls in one write,
draws a form at another display scale and an MDI child, and judges a form's style names
against a `.style`; `delphi_config save-as` copies a project under another name as the IDE's Save As does, and
`delphi_create` makes a DLL as the IDE does. An edit that would leave a unit without its
final `end.`, or rewrite a file through one block anchor, is refused before writing, and the
help of Delphi 13.2 reads as 13.1's. Pending tests: an API that needs a login call first.
Deploy the server with its two form renderers (protocol 14) and the style converter
(protocol 2). Validated before the release through Hermes on a second machine by Qwen3.8
Flash Next (a directed test of what changed, a full test of every tool, and three rounds of
what those found); the databases and APIs were measured here against SQL Server, PostgreSQL
and a real API.

### Added

- `delphi_db`: the databases the operator gives a workspace, used by NAME and through operations - the agent never writes SQL. The operator defines them in the server's connections file (`connections\databases\db-connections.json`, next to `settings.ini` and outside every root: projects, each with its databases - server, database, user, password, port, engine, readonly) and opens projects to a workspace with `DbAllowedProjects=` in its section of `settings.ini` (`*` = all); without one, `delphi_db` is not in `tools/list` and a call answers `DB-002`. `command=connections` lists the databases of the workspace as `project/alias` - the name every command takes - with their engine (the FireDAC driver) and whether they are read-only; the ones declared wrong come under `unusable` with why (`DB-001`, `DB-005`). The agent never sees the server, the real database or the credentials. `command=tables` and `fields` say what a database holds (its tables and views in the connection's schema; each field with the database's own type, length, precision, nullability and key); `rows` reads a table - `filters` as a list of `{field, op, value}` with a closed set of ops (equals, not_equals, greater, less, greater_or_equal, less_or_equal, contains, starts_with, words, empty), `fields`, `order`, `limit`/`offset`, and always the `total` with the same filters - and `summary` groups (also by a date's year, month, day or hour) and adds up (`sum`, `avg`, `min`, `max`, `count`, and `n` per group). The server composes the SQL once for every engine and FireDAC turns it into each dialect: names come from the database's catalog and are quoted by FireDAC, every value travels as a parameter typed by its field (PostgreSQL does not compare an integer with a text), and text compares as the database's collation does. Reads run in a transaction that is always rolled back; a database that does not answer is given up after 12 seconds (`DB-007`: SQL Server took 42 with its own login timeout of 5), and one that opens and then goes silent in the middle of a call after 65 (`DB-022`; nothing that call does afterwards is committed): FireDAC's own connection orders - BEGIN, COMMIT, ROLLBACK, the preparing of a command - carry no command timeout, the cancel of one that does comes back through the same silent connection, and the call did not come back in 240 seconds (measured with a proxy that goes silent); with such a call still waiting on PostgreSQL the server now stops at once (it closes that connection's socket, the only thing measured to wake libpq: it hung, or ended with an access violation), while one waiting on SQL Server keeps it from stopping on its own, as before (its ODBC driver gives no way to wake the call; the service manager ends it), a refused login is `DB-008`, and whatever the database says comes back with the operator's server, user, port, password and real database name masked. A PostgreSQL connection never reads the server account's `pgpass` file: it connected without a password through it (measured). `insert`, `update` and `delete` write, only where the connections file says `"readonly": false` (on a read-only database they are refused before connecting, `DB-017`, and a read-only credential cannot ask for them): `values` is a list of `{field, value}` (`null` writes NULL; a binary field takes only `null`), `update` and `delete` change only the rows their `filters` select and never run without filters - an empty list included (`DB-011`) -, each runs in a transaction committed only when the database accepts it, and the answer says how many rows it touched (`affected`); no DDL, no procedures. A date without a zone is the one written: it is never moved to the server's time zone. The engines are the FireDAC drivers the server links (MSSQL and PostgreSQL); a driver that needs a client library loads it from `drivers\<DriverID>\` of the server, never from anywhere else. The budget of `tools/list` rises to 110,000 characters for the new tools.

- `delphi_api`: the HTTP APIs the operator gives a workspace, used by NAME - a generic mini Postman. The operator defines them in the server's API connections file (`connections\apis\api-connections.json`, outside every root): per project, each API with its `baseUrl`, its credential (`auth`: `basic`, `bearer`, a key in a `header` or in the `query`, or a list of them), fixed `headers`, an optional certificate `pin` (`sha256/<base64 of the SHA-256 of its SubjectPublicKeyInfo>`), the `methods` it allows (an entry without them is not used) and a `timeout`; `ApiAllowedProjects=` opens projects to a workspace, and without one `delphi_api` is not in `tools/list` (`API-002`). `command=connections` lists them as `project/alias` with their methods; `command=request` sends a method, a path RELATIVE to the API (no host, no `..` even encoded, no `?`), `query`, the agent's own `headers` and a `body` (JSON goes as `application/json`) or a `form`, and answers with the status, the headers, the time and the body (JSON as JSON; a binary or very long body is saved whole with `out=`). The base address, the credential and the pin never travel from the agent and are hidden in what comes back (an API that echoes the credential shows `<project/alias>`). Redirects are returned, never followed; the service's Windows account is never offered (the RTL offers it by default); headers that the operator, the credential or the transport set cannot be overridden, nor can a header carry a line break. With a pin, only the server holding that key is spoken to, checked on the very connection that carries the request before anything is sent (a mismatch sends nothing, `API-014`, measured); without one, Windows judges the certificate, and one it does not trust is refused with the pin it presented, for the operator to pin (`API-013`). To a read-only credential, `request` answers only with GET, HEAD or OPTIONS and without `out=`. Pending tests: an API that needs a login call first, and then the session token it returns on every request, cannot be used yet - the operator's credential is static, and the agent cannot make that login without the password travelling from it (measured against a real API: every call answered 403 without the session token).

- `delphi_designer preview scale=`: the form as an application shows it on a display at that Windows scale, in percent (125, 150, 200...; 100 to 500), whatever the scale of the server's own display. Each framework does it its own way: the VCL scales the form as it does when a form moves to a display of another DPI (`ScaleForPPI`, from the PixelsPerInch the form was saved at; a form with `Scaled = False` is drawn at its own size and the answer says so, `RENDER-031`), before showing it, as an application that scales its forms does; FMX draws with the window's scale forced to it, so the style picks its bitmaps for that scale (stretching the image instead blurred them, and a scaled layout left seams in nine-patch bitmaps; measured). `componentRect` and `frame` stay in form units, so what an agent measures on the bigger image still goes into the file. In the VCL, the parts Windows paints natively (the square of a check box, the arrow of a combo box) stay at their 100% size: the renderer does not follow the machine's DPI, and the answer's `scaleNote` says so (`DSGN-191`). A scale outside the range is `DSGN-190`.

- `delphi_designer lint styles=<a .style, or a folder of them>`: the form's `StyleLookup` values are judged against those styles and the platform's default one even when the form takes its styles from a StyleBook the lint does not read, or is a frame (it takes the hosting form's): until now they were only counted as not judged (`DSGN-178`), and `delphi_styles lint` set such a form apart, so a misspelt name - which FMX draws with the class's own style, with no error - had no judge (an agent's report: 167 in one frame). The ones neither defines come under `DSGN-192`; a `.style` whose lines the IDE's parser would read differently does not count and is named (`DSGN-194`); a path that gives no style, or a VCL form, is `DSGN-193`.

- `delphi_db command=create-table` and `command=create-view`, only where the connections file gives that database `"allowCreate": true` (and `readonly: false`; an `allowCreate` that is not true or false makes the entry unusable). create-table takes `columns=[{name, type, size, precision, scale, required, key, autoinc}]`, the type as FireDAC names it (`dtInt32`, `dtWideString`, `dtFmtBCD`...), and the SQL is what FireDAC's own generator writes for that engine - an identity column, `NVARCHAR(MAX)` or `TEXT`, a quoted reserved word - run in one transaction and returned in the answer; a type the engine does not have is refused by FireDAC (`-353`), never skipped (FireDAC's `TFDTable.CreateTable` skips it silently). create-view is `CREATE VIEW` over the chosen `fields` of one table, with no filters: a view's `WHERE` would carry its values as literals, and FireDAC's literal macros leave the SQL unterminated when a value holds a quote (measured on SQL Server and PostgreSQL). Nothing is ever dropped or altered: an existing name is `DB-024`; a name that is not an identifier, `DB-025`; no permission, `DB-023`. New names follow the generator's rule (PostgreSQL folds them to lower case, as unquoted names).

- `delphi_designer insert items=[{classname, component, parent, props}, ...]`: several inserts in ONE write, all or nothing - each exactly as a single insert puts it (its properties as the IDE's writer stores them, its place among its siblings, its published field and its units), applied on what the one before left, so a parent may be an earlier entry. A refused entry refuses them all and says which (`DSGN-196`); a malformed list is `DSGN-195`, and `items` with the single-insert parameters is `DSGN-198`. The limit of one call is the client's wait (`DSGN-185`, which now says how many fitted): about 2.5 s per control measured on this server. An agent rebuilding a screen of about 150 controls wrote the form and the class fields by hand, without the IDE's writer (its report).

- `delphi_designer set` binds an event to its handler: `prop=OnClick value=Button1Click` writes the line as the IDE does (the name, unquoted) when the method is the one the form loader will find - the first published method of that name in the form's class and its ancestors of the unit, not a class method - and has the shape of the event's signature: procedure or function, how many parameters, the mode of each (`var`, `const`, `out`), an open array, a result. The names of the types are not judged: whether two are the same type is the compiler's to say, and the IDE writes `Char` where FMX's `TKeyEvent` declares `WideChar` (the 12 `OnKeyDown` handlers of the samples). The signature comes from the source of the event's type, in the designer's tables (generation 20; an event type is now known by its unit too, as an enumeration: the FMX table also reads VCL editors, and the two `TKeyEvent` were one with two signatures). `value=nil` removes the line. Otherwise `DSGN-088` says why - not declared, not published, a class method, another signature (both shown), or the class goes on in a unit the server cannot see - and how to create it (`delphi_edit insert=metodo visibility=published`). Until now `set` refused every event and the agent wrote the line by hand. `prop` of an event gives its handler's `signature`. `check-binding` judges with the same rule and lists a handler of another shape, or a class method, under `eventsWithOtherSignature` (it compiles and loads, and the event calls the method with other parameters); `lint` and the warnings after a write say it too. Measured on the 669 forms of the IDE's samples (about 4,000 event lines): every list `check-binding` already had comes out the same, and none has another signature.

- `delphi_create kind=project-library`: a DLL as the IDE creates one (File > New > Dynamic-link Library, measured on a project the IDE had just created): a `.dpr` that starts with `library`, with `System.SysUtils` and `System.Classes`, its resource and an empty block, and a `.dproj` with `AppType=Library` and `GenDll` in the base, without the manifest, icon or DPI awareness of an application; Win32 and Win64 active, as the other kinds. An agent started from a console project and changed the header, and the project stayed without `GenDll`: the compiler wrote the DLL with an executable's name (`BUILD-072` says so since this version).

### Changed

- `delphi_config command=save-as name=X`: the IDE's Save Project As, as measured on three copies saved in the IDE. It COPIES: `X.dpr` (or `.dpk`) is the old main source with `program X;`, and `X.dproj` is the old project with its main source, its names (`ProjectName`, `SanitizedProjectName`, the `MainSource` of its extensions) and the binary of each deployed output (its local and remote name, as the compiler names it), both beside the old ones, which stay - deleting them is up to the operator. The `.res` comes with the first build and the `.deployproj` is not copied: its remote folder carries the old name. The units are not copied either - both projects list the same `.pas` files, as after the IDE's Save As - and the answer says so. Nothing is overwritten, and the name is judged as `delphi_create` judges a project's. An agent had no way to rename a project: `MainSource` is structure (`CFG-132`, which now points here) and `delphi_textedit` does not write a `.dproj`.
- `delphi_desktop type` presses Enter for each line break in `text` (LF, CRLF or a lone CR: one press each), on Windows and on Linux: the Enter key, as a person presses it - not a character, so a dialog's default button and a key handler see it - and on Linux the same key whatever the keyboard layout. In 1.28 a line break was refused with `DESK-027`, which now refuses only a NUL character (it does not travel to the target). What the node echoes it typed shows each line break as `\n`, on one line. Measured on Fedora 44 with KDE Plasma (a Spanish layout: three lines in a new document) and on Windows 11 (the Enter of a typed line launched the search result, which a character 13 does not do).
- `delphi_build deviceid` must be one of the devices the workspace allows (`AdbAllowedDevices`, the list `delphi_adb` already uses): it reached msbuild's line (`/p:DeviceId=`) as free text with only its characters judged. Outside the list it is refused with `ADB-005` before anything runs.
- `delphi_create` of a form or a data module and `delphi_config add-unit` take `autocreate=no`: the unit is registered (uses of the `.dpr`, the `.dproj`) without its `Application.CreateForm`, as the IDE's "Available forms", for a project whose code creates it on demand (an agent's report: with both ways it was created twice, `EComponentError`). On `add-unit`, a `CreateForm` the unit already had goes. The answer says it went without one (`CFG-155`). Default `yes`, as the IDE does; a value that is not a yes or a no is `CREATE-041`.
- The notes that come with every deploy, remote run and desktop capture are shorter (`BUILD-006`, `RUN-017`, `RUN-019`, `RUN-003`, `RUN-004`, `DESK-007`): the same instructions in about half the text, about 1,200 characters less per deploy-run-look cycle, which an agent iterating on a screen repeats dozens of times (an agent's report).
- `delphi_db rows` pages in a TOTAL order: the `order` asked for and then the primary key (without `order`, the key alone), so the next page neither repeats nor skips a row - without `ORDER BY` no engine promises the same order twice (measured on PostgreSQL: an updated row moved to the end, and `offset=2` gave rows 4 and 5 instead of 3 and 4). SQL Server now pages in the engine too: without `ORDER BY`, FireDAC asked for `TOP offset+limit` and dropped the first rows itself (read in its SQL generator). A table without a primary key says so (`DB-021`). `rows` and `summary` answer their page as every list of the server does - `total`, `shown`, `offset`, `hasMore` and `nextOffset`, and a note when `limit` asks for more than the cap (500), which was lowered in silence - and `summary` counts its groups in the database; it takes `offset` and orders its groups by their fields after the value it ranks by. `fields` also lists the table's foreign keys (with the table and fields they point to) and its indexes (primary, unique), from the database's catalog. A text longer than a third of an answer comes cut as `{"text", "length", "truncated"}`: the first row of a page always goes, and a 1 MB memo went whole.
- The two form renderers speak protocol 14: the values their arguments and answers share with the server (form or frame, the fidelity, the style, the packages, text or binary, the separators of the non-visual list) are named once in the protocol, on the wire the same, and they take the scale of a preview and say how many pixels of the image make a unit of the file (`--scale`, `SCALE=`). The suffix of the installation's packages, which an FMX platform style is read from (`fmxdesigner370.bpl`), is the one the server measures in the IDE's `bin` (`--bplsuffix`): the renderer deduced it from the BDS number, which matches only from Delphi 13 - Delphi 12 is BDS 23.0 and its packages are 290. Deploy them with the server, as always: a renderer of an older protocol is refused by name. The style converter speaks protocol 2: what FMX ignores of a style travels in its parts (the object's class, the property, the reason), split by the converter with the format of its own RTL, as the renderers do; deploy it with the server too.
- `delphi_designer layout` of a VCL form lists hidden controls (`Visible = False`) in `boxes`, and every box carries `visible`, as an FMX form's already did: the VCL left them out, so an agent placing a control did not know a hidden panel was in that spot. Measured or worked out from the text, a hidden control still takes no band and is not judged (it does not overlap, it has no size of zero); without the renderer its rectangle is the one the `.dfm` writes. What is inside a hidden container comes too, each with its own `Visible`, as the renderer gives it, and is not judged at any depth (with the renderer only the hidden control and its children were exempt: a grandchild of a hidden panel was judged, and not from the text). `preview` draws a hidden control, as the VCL designer shows it.
- `delphi_designer lint` and `delphi_styles lint` name, next to a `StyleLookup` no style defines, the closest name one does define when one is clearly closest (`Did you mean 'tarjetastyle'?`; `didYouMean` in an entry of `delphi_styles lint`): the agent had the styles' names in another file to find it in (found by Hermes' directed test of 1.29). One rule for a name almost right (`NombreParecido`) - a third of its length, at least 2 - which `set` and the value judge of the designer wrote by hand.

- `delphi_db update` and `delete` change at most `max` rows (default 100): with more, nothing is changed - the transaction is rolled back - and the answer says how many it would have changed and how to repeat it (`DB-028`). A filter that selects more than the agent meant touched them all, and a row of a database does not go to a trash; found using `delphi_db` as an agent against a real database. `fields` says what the database fills in by itself when an insert does not give it: `autoinc` (an identity or serial column; SQL Server's catalog does not say it of an identity, so it is read from the table as FireDAC opens it) and `default` (a column with a default value), measured in SQL Server and PostgreSQL: an agent found out which required fields it had to give one error at a time. `tables` of a database whose schema has no tables or views says which schema it looked in (`DB-029`): the agent could not tell an empty database from one it did not see. The new row's key is not returned by `insert` yet: through a FireDAC dataset it came back in both engines, but its INSERT left in execution with its timeout and, with the network silent, the cancel left the worker thread hung for good (measured); that is for 1.29.1.

### Fixed

- `delphi_edit` (one edit, a batch) and `delphi_changeset` refuse, before writing, a change that leaves a Delphi source without the final `end.` it had (`EDIT-133`); a batch or a changeset is judged on what remains, so one entry may take it out and another put it back. It was written, and `EDIT-085` said afterwards to restore and stop (Hermes' directed test of 1.29: an edit took the `end.` of a unit).
- `delphi_edit` and `delphi_textedit` refuse a BLOCK anchor that takes the whole file, as they already refused a range from the first line to the last (`EDIT-019`, which now says which of the two it was): a block with every line and a `new` rewrote the file whole (Hermes' full test of 1.29). `delphi_changeset` takes one-line anchors only.
- `delphi_changeset stage kind=create` takes `eol` (`crlf`, the default, or `lf`), as `delphi_textedit create` and `delphi_create` do: it always wrote CRLF, without saying so (Hermes' full test of 1.29). Another value is refused by the same rule as theirs.
- `delphi_report command=read` by the report's name alone (as `REPORT-012` offers) finds it in its agent's folder, where reports go since this version: it looked only at the root of the mailbox and answered `REPORT-008` (Hermes' full test of 1.29). A name in two agents' folders is `REPORT-014`, which names both as `list` shows them; nothing is read.

- `delphi_designer preview` of a VCL form draws a hidden control (`Visible = False`) the same from a Windows service as from a desktop session, as the IDE designer shows it (the VCL shows hidden controls while designing: `UpdateShowing` and `AlignControls`). The service's way of painting (`fidelity=print`) walked the child windows by `Visible` and left them out, so the same form gave two images: Hermes' directed test of 1.29 saw a hidden panel over a button on a desktop session, and here it did not show (measured: a hidden red panel came red with `window` and white with `print`). It now asks the VCL's own `Showing`.

- `delphi_designer preview` and `layout` draw an MDI child form (`FormStyle = fsMDIChild`): it never drew, from a service or a desktop, and answered `DSGN-061`, blaming a design package. The renderer hid the form after taking the picture by asking the VCL to, and the VCL does not hide an MDI child without its parent, not even while designing (`Cannot hide an MDI Child Form`); it now hides the window itself. And from a Windows service an empty edit or combo box shows its `TextHint`, in grey, as the IDE designer does: there Windows paints none of those controls' text and the server painted only `Text`, so they came blank (measured on the service). Found by comparing the two ways of painting pixel by pixel on the 355 forms of RAD Studio's samples: 257 identical, the rest in the native look (a control's border, the weight of a group box's caption), none in size or geometry.
- `delphi_changeset stage` says what a kind takes when it refuses a parameter that is not of it: `kind=delete takes path no parameters` is now `kind=delete takes path` (Hermes' directed test of 1.29). A clean `preview` says that each operation was rehearsed on its own and that `commit` judges each file as the whole batch leaves it (its final `end.`, a form the IDE can read): Hermes took a clean preview for a batch the commit would refuse.
- Every document that says how many tools the server has says 44: three still said 42, and the check that counts them only read the README.

- `delphi_designer preview` and `layout` name the file that keeps the renderer from drawing when a form of the same folder cannot be read (`DSGN-116`). The renderer may load any form of the folder as a frame or an ancestor, so one that cannot be checked still refuses the render, as before; but the answer said "the form strings" and sent the agent to look at the form it had asked for, which was fine, and `layout` fell back to the text with that same answer (measured: one damaged binary `.dfm` left every form beside it without the renderer).

- A Linux64 build against a sysroot that lacks the development name of a library (`libz.so`, when the target machine has only `libz.so.1`) completes it and builds again with Delphi 13.2 too: its linker, lld, says `unable to find library -lz`, and the server only recognised the `cannot find -lz` of 13.1's linker - in the check that starts the completion and in the completion itself. One reader now knows both (measured on a 13.2 machine: a project using `System.ZLib` against `fedora44.sdk`).
- `delphi_desktop type` on a Linux target checks the whole text before pressing a key: a character the keyboard cannot compose half way through left the first part typed in the window and answered that nothing could be typed (measured on a Fedora desktop: `ab<TAB>cd` left `ab`). A tab is the Tab key, as a line break is the Enter key; any other control character is refused before typing, by its code, and a character outside the basic plane (an emoji) is refused by its name, not as `?`.
- `delphi_adb logcat` with `filter` searches the device's whole log and returns the most recent `lines` that match: it took the last lines first and filtered those, so an app's lines further back never came (measured on a tablet: 302,624 lines, the app's 27,000 back; `filter` answered `ADB-022`, empty). A dump adb did not finish (the device dropped half way) says so (`ADB-036`) with what arrived: it came as the whole log, or, when the device's own log carried words such as `offline`, as a refusal with the raw dump inside.
- `remote-run` sweeps on the target only the watchers of its own jobs: the cleanup after a run asked PAServer to remove `*.wait*.exe` in the project's folder, so a deployed file of the project such as `Bus.waitlist.exe` went with them. The mask now has the shape of a job's id (`*-*-*.wait.*.exe`), composed by the namer of those files.
- `delphi_db rows` orders by a field whose name holds a space (`order="Fecha Alta desc"`): the order was split at every space and refused with `DB-016`. A space that is not part of a real field is still `DB-016`. `summary` refuses two columns of a group with the same name - a field to group by called `n` beside the count `n`, or `sum_x` beside the sum of `x` - with `DB-027`: each group came with the key twice. An entry of the connections file whose project or name is empty or holds `/` is not used and says why: `a/b` + `c` and `a` + `b/c` made the same name, and the first hid the other.
- `delphi_docs`: a link of one help to a file that two installed helps share (two vendors' `IDE.chm`) leads to the one in its own folder, as HTML Help opens it; it led to the first one (none shares a name in a standard installation, measured in the IDE's registry).
- `delphi_docs` with the help of Delphi 13.2 reads an inherited member as 13.1 does: `FMX.Forms.TForm.StyleBook inherits from FMX.Forms.TCommonCustomForm.StyleBook`. Its help files (September 2026) carry the wiki's templates unresolved - three `{{#multireplace:NAME|H21=&#33;|H28=&#40;...}}` in the inherited line of about 25,900 pages, some 300 characters each -, and an operator came as `operator H28H29` instead of `operator ()`. Each template now leaves its name with the substitutions it declares itself; any other template, or one that does not close, stays as the page has it. Measured against the 13.1 help, which the wiki resolved: 25,831 of the 25,835 pages both versions have read the same (the other 4 changed their content). Nothing on this side resolves them: neither the IDE's installation nor the pages' own script and style sheet mention the template (measured).
- `delphi_desktop` on Windows: a window title or an error text with a line break no longer splits the node's line (`STATE`, the reason it could not do something).
- A process that a launched program leaves running inside its Job - a component inside the renderer that starts a helper, a test that starts another program - is killed when the Job closes, and if it was a VCL or FMX program its global atoms stayed behind: the server cleaned only the program it launched. They are now taken alive before the Job closes, and what they leave is cleaned (measured: three atoms for every preview cut by the deadline of such a form). A full atom table stops Windows from starting any process.
- `delphi_config add-requires` also writes the package's `.dproj` as the IDE does: a `DCCReference` to the `.dcp` of each package it asks for, after the last `.dcp` and ahead of the units (measured in the 17 packages of the RAD Studio Samples, each with one per `requires`). It wrote only the `.dpk`. The answer names what the `.dproj` received (`CFG-154`), and a package already in the `requires` whose reference the `.dproj` lacks gets it, and the answer says so (`CFG-153`); with no `.dproj` at all, `CFG-048` names the `.dpk` that was written (it said `.dpr`, from `add-unit` too); the two files change all or nothing, as with `add-unit`. And `delphi_create kind=project-package` makes the `.dproj` with the reference to `rtl.dcp` that its `.dpk` requires.
- A path longer than Windows opens for this server (260 characters or more, on its long form) is refused by its length in any tool (`GUARD-046`): each tool said `does not exist` (`LSP-011`, `SYS-012`...) with the file there, and a write said reading it was fine. Measured on a machine with `LongPathsEnabled`: 259 characters read, 260 did not. Writes keep their own limit of 232 (`GUARD-028`).
- `delphi_paserver get-sdk` pulls the libraries, and writes in the `.sdk` the folders and the linker's startup objects, that the installation's `Linux64.defaultsdkpaths` lists: they were written in the server, copies of that file (the same for 37.0). Without the file it says so (`PAS-075`).

- `delphi_designer lint` (and the note after a write) no longer says `CLEAN` of an FMX form with a `StyleLookup` nobody judged. Its judge is the platform's default style, which the style converter gives; when the server could not read it - the converter not deployed with the server, or it failed - the lint said nothing and called the form clean (measured: the same insert says `DSGN-175` with the converter). It now says how many were not judged and why (`DSGN-199`). `delphi_styles lint` said the converter was missing whatever the cause, and ran it twice when it failed: it says the cause once (`STYLE-017`).

- `delphi_build target=Deploy` for Android with a `.deployproj` that already existed but did not deploy Android - written by a deploy to another platform, or by the IDE with an empty Android group: msbuild stopped with `E8712` (`AndroidManifest.xml does not exist`), because the server generated the Android entries only when there was no `.deployproj` at all, while for the other platforms it completes an existing one (`BUILD-014`). It now adds the standard Android entries - the generated AndroidManifest, styles/strings/colors, default icons and splash artwork, the compiled library - for each configuration that has none, without touching the other platforms' entries, and says so (`BUILD-073`). Reported twice by agents (31-oct and 7-nov; the second measured it: with the `.deployproj` deleted the `.apk` came out and ran).

- `delphi_designer preview` with a `.vsf` style of a VCL form saved at another PixelsPerInch (120, say): out of design mode the VCL scales such a form to the display's DPI as it loads it, so the image was 96/120 of the file, while `componentRect` and `frame` said it was in the file's units (measured: a button at 375,10,94,31 in the `.dfm` came as 300,8,75,25). The renderer now says how many pixels of the image make a unit of the file, and `componentRect` and `frame` are in the file's units again.

- `delphi_build` says when the project's main source is a `library` but the build does not ask dcc for one (no `GenDll`): dcc wrote the library under an executable's name (`MideLib.exe`, measured) and the answer pointed at it as if it were the program. A project that became a library through the tools - a console project with its header changed - stayed that way. The note next to the output (`BUILD-072`) says how to fix it: `GenDll=true`, as a library project has.
- `delphi_designer` on a form that inherits a frame placed in an ancestor form: `get` and `set` reach the frame's components by their path (`Frame11.Edit1`) whether or not the inherited form has a block for them. The IDE writes such a frame in the inherited form as `inherited Frame11: TFrame1` (measured), and the designer knew a frame only by the word `inline`: `Frame11.Edit1` was `DSGN-078` with its block right there, a bare `Edit1` took the frame's, and without a block not even `Frame11` was found. Which inherited blocks are frames is what the IDE's form reader says, and a block written for one carries the frame's class as the ancestor writes it - not `TFrame`, the class the reader loads a project frame with.
- `delphi_config remove-deployfile` takes the entry as the project lists it, even one that points outside the workspace, as `remove-unit`, `remove-searchpath` and `remove-project` already did: a `DeployFile` that a project copied from another machine names on that machine's disk was refused with `GUARD-002`, and the `.dproj` - which only `delphi_config` writes - kept it, so `delphi_build` kept refusing the project with `BUILD-050` (found by an agent, 6-nov). The entry goes from the `.dproj` and the `.deployproj`, and the file it names is never opened. `BUILD-050` now says that `remove-deployfile` removes a file to ship.
- Security: a UNC path that a project names - its search path, a `{$I}` - is no longer resolved on disk before it is refused. The read gate of the IDE's, the vault's and the library's places resolved it, and `delphi_projects` looked whether the folder existed before the jail did: both reached the named host over SMB with the service's account (measured: 21 s and 23 s against an address that does not answer, against 0.02 and 2 s with a local folder that does not exist). A UNC is resolved only when its text falls inside a place of that kind.
- Security: a symbolic link inside the roots to a hard link whose other name is outside them was read and written through (`delphi_read` returned the outside file, measured): the hard-link judge counted the names of the link itself. It judges the file behind a link now.
- Security: a project's search path can no longer hand the language engine the IDE's user data folder, where the `.profile` files keep the PAServer password; the build already refused it.
- Security: `delphi_db` refuses a `contains`, `starts_with` or `words` filter with nothing to look for: it matched every row, and an `update` or a `delete` with it passed the guard that refuses one without filters.
- Security: what a database says comes back without any IP address and without the operator's user in the database's own language. With the server given by NAME in the connections file, PostgreSQL's refusal carried the address it resolved (`(fe80::...)`) and, from its `pg_hba`, this server's own; and a PostgreSQL that answers in Spanish quotes the user between angle quotation marks (U+00AB, U+00BB), which the masking took for part of a word and left in clear (measured). Whether a piece of the text is an address is decided by Windows' own parser.
- Security: `delphi_api` does not use an entry with a `pin` and an `http` base address: a pin checks a certificate, there is none without TLS, and the request (with its credential) went out before the refusal said that nothing had been sent.
- Security: `delphi_git` writes to the server's log only the host of a clone's address, never the address, which may carry `user:password@`.
- Security: the desktop node's folder on a target belongs to the server. A project named like the node (`McpDesktopNode`) is refused on every door that sends a project to a target (`PAS-074`): `remote-run` ran the agent's binary from the node's folder (measured), and its `Deploy` put it there. And a deployment entry lands in its own project's folder: PAServer places a `DeployFile` relative to the profile's folder and the IDE starts its `RemoteDir` with the project's name, so another first folder - the node's, or that of a project the operator lets run - overwrote it, and the desktop sessions of other agents, or a `remote-run` of the other project, then ran what was put there. Off macOS and iOS a `RemoteDir` must start with the project's folder, without `..` or a macro, and a `RemoteName` never goes up (`BUILD-070`); measured on the 68 `.deployproj` of the IDE's samples and of real projects, 1,393 entries of Linux64, Win32, Win64 and Android, all of them in that folder. On macOS and iOS, whose bundles the IDE names `P.app\..\` and `$(PROJECTNAME)`, nothing may go above the profile's folder. Only a build that deploys judges them, and only the entries it deploys: those of another platform's group are not, and a build that only compiles never was (a project renamed by hand whose manifest still names its old folder compiles as before).
- Security: `delphi_db` on PostgreSQL opens a database with its connections file and nothing else. libpq filled what the file does not say from the server account's environment (`PGSSLMODE=require` changed the connection, `PGHOSTADDR` would send it to another machine, `PGSERVICE` to a service file; measured): the server removes the `PG*` variables from its own environment when it starts. It never offers the account's client certificate, its Kerberos encryption or its Windows identity (`sslcertmode=disable`, `gssencmode=disable`, `require_auth=!gss,!sspi`): the file gives a user and a password. These need libpq 16 or later; an older one refuses to open, saying so.
- Security: `delphi_git clone` judges the branch it is given without asking the repository above the destination, which may be outside the roots: `@{-1}` read that repository's reflog, and whether the clone went ahead told whether it had a previous branch (measured). The name is checked as a full ref (`refs/heads/<name>`), which git does without reading any repository.
- Security: `delphi_db` and `delphi_api` hide a credential also as it comes back ESCAPED or ENCODED: an API that returned its token inside a JSON with its `/` written `\/` or its `+` as a `\u` escape, or inside a URL as `%2F` and `%2B`, showed it - and a JSON body, parsed after the masking, gave it in clear (measured). A JSON body is masked as the server's own encoder writes it, so any mix of escapes is covered, and the raw text (a truncated body, what `out=` saves) with the usual JSON and URL forms of each secret.
- Security: `delphi_api` refuses the agent's headers that override the method or the path the API serves (`X-HTTP-Method-Override`, `X-HTTP-Method`, `X-Method-Override`, `X-Original-URL`, `X-Rewrite-URL`) with `API-010`: on an API whose `methods` allow only GET, a GET carrying `X-HTTP-Method-Override: DELETE` reached the server, and one that honours it would delete. `API-010` now says what it judges in a header's name (a space, a colon or a control character): it promised the HTTP token of RFC 9110, which it did not check.
- `adduses` and the reference tools find a unit's `implementation` and `interface` as whole words also next to an accented letter: in a unit that declares a `procedure MenuImplementation;` with an accented `u`, `adduses section=implementation` wrote the clause inside that declaration (`procedure ...Implementation uses System.Classes;;`, measured).
- `delphi_references` and `delphi_rename_symbol` read a binary `.dfm` as the form it is: its uses came back with the binary's bytes as their text and a meaningless line, or not at all when a neighbouring byte was a letter. They come with the text and the line `delphi_designer to-text` gives.
- `delphi_create kind=include` takes a file name (`my-defs`, `Vcl.Defs`): it was judged as a unit name and refused (`CREATE-007`). A name with a folder, a drive or a stream is refused with `CREATE-040`; a standalone unit still takes a unit name.
- `delphi_create`'s subfolder of a project and `delphi_config set-output` take letters of any alphabet (an accented `Modulos`, a Cyrillic name): only ASCII letters passed (`CREATE-001`). What the `.dproj`'s XML, msbuild or the `.dpr`'s literal would read as syntax is still refused.
- `delphi_config set-output output=default` says what it restores: the layout `delphi_create` writes (the binary in `.\$(Platform)\$(Config)`, the `.dcu` in a `dcu` folder below it). Its description and its answer called it the RAD Studio layout, but the IDE's own project templates put the `.dcu` next to the binary (measured in its seven `.dproj` templates). What it writes is unchanged.
- The connections files of `delphi_db` and `delphi_api` are read while another program has them open for writing, as `settings.ini` is: the call failed with `SYS-027` (measured).
- `delphi_db` on SQL Server no longer searches the network for SQL servers: reading the driver's parameter table started FireDAC's server browse (`SQLBrowseConnect`, about 16 seconds of network enumeration) in a task that outlived the call, and when the server stopped it returned into the ODBC library already unloaded - an access violation on every exit (a service stop included) and the RTL's global atoms left behind (measured with a debugger and the event log).
- `delphi_designer preview state=` reads a number's sign as the form parser does: `--5` and `- 5`, which the IDE refuses, were read as 5 and -5. An integer the form parser does not read is refused with `RENDER-028` and a value its property's type does not take (an enumeration's unknown name) with `RENDER-029`, both `INVALID_PARAM`: they came out as `DSGN-061 INTERNAL`, an error of ours.
- `delphi_upload` with an `offset` into a folder that does not exist refuses before creating the folder, which stayed behind empty.
- `delphi_db` writes and finds a path as the database holds it: what a database says goes out with the server's drives as their virtual units (`D:\` as `srvd:\`), and the agent hands it back as it read it, so an `update` wrote `srvd:\` into the database and an `equals` with it found nothing (measured). A text value that starts with a served virtual unit goes back to its real drive, by the same rule as every argument of a call.
- `delphi_search regex=true` and `vault_search` find what they should in a line with a lone surrogate (a UTF-16 source keeps one as it is): the engine joined two of them as if they were a pair, so `[^a]X` missed one line and gave another one character early (measured). Each lone surrogate is searched as U+FFFD, one for one, and the positions are the text's.
- Every tool that rewrites a text file refuses one that looks binary (NUL bytes) with `TEXT-008`, as `delphi_read` and `delphi_edit old/new` already did: `adduses` and `removeuses` edited a `.pas` with NUL bytes (measured). A binary form keeps its own way (`to-text`).
- `delphi_edit adduses` adds to a uses clause that carries comments without rewriting it: the last unit's `;` becomes `,` (its comment stays with it) and the new units go on new lines with the clause's indentation. The clause was rewritten one unit per line, so five units on one line became five lines for one added (measured).
- `delphi_references` and `delphi_rename_symbol` read every unit the project lists, also one in a folder named like a build artefact (`debug`, `release`, `win32`...): a use there was not found, and a rename left it with the old name (measured). A folder of that name that the project does not list is still skipped. A unit the `.dpr` writes with other capitals than the disk is read once: its uses came twice.
- `delphi_changeset`: an `atline` on a file the same batch creates counts the lines of what it creates (a `delete-line atline=2` went to line 5, the whole batch was undone, and the preview had said clean - measured), and an `atline` staged on the destination of a `move` follows the edits made to the file before it moved. The path a `move` leaves free is another file from then on: a `create` there in the same batch, and what is staged on it, are judged against what the batch creates - the preview judged them against the file that moved away and refused a batch that the commit would apply.
- `delphi_test` counts a console program as a test project when its name has the WORD test, tests, testing, spec or specs (`MyAppTests`, `unit_tests`, `Tests.Core`), or starts with test or spec, or ends with tests or specs (`mormot2tests`, the runner of mORMot2, `Testrunner`): any name with those letters inside passed, so `Latest` and `Inspector` were taken for suites and run. Word boundaries are the ones the designer already used to tell a component's events (`Ok` is not in `OkayClick`), now one rule for both.
- `delphi_search` with `wholeword`, `delphi_references` and `delphi_rename_symbol` take a time in proportion to a long line: in a line of 300,000 characters where the text appears many times inside other words, a regular-expression search took 111 seconds and a plain one about a minute, because each rejected match copied or folded the whole line again (measured); now about a second.
- `delphi_desktop key` on a Windows target takes a single digit or a key name (letters and digits, starting with a letter), and the node reads a number only when it is digits: `+5`, `$1B` or `-1` reached the node, which read them as a virtual key code (5 is a mouse button). A single digit was refused although the node presses it. `type` of only blanks types them (it was refused as empty).
- `delphi_desktop` and `delphi_paserver remote-run` without `exe=` run the binary the project builds for the target - its `OutputExt` included - instead of the project's bare name.
- `delphi_build` names the binary of a library or a package as the compiler leaves it, and returns it as `output`: a Linux64 library (`libX.so`), a package with a suffix (`{$LIBSUFFIX AUTO}` gives `X370.bpl`, a literal one its text) and a Linux64 package (`bplX370.so`) came back without `output` (measured). The kind comes from the main source's header, the prefix, suffix and version from its naming directives (the `.dproj`'s `DllSuffix` is not what the compiler uses), and each platform's extensions and prefixes from the installed `CodeGear.Common.Targets`, which were written by hand. The deployment manifests and `remote-run` take the same name.
- `delphi_api` no longer hides a default port it did not write: an `https` address without a port turned a `Content-Length: 443` into the API's name.
- The symbols the compiler always defines, which the reader of the installed sources uses to choose their `{$IFDEF}` branches, are the ones the compiler defines: `CPU386` on Win32 and `WEAKREF` and `WEAKINTFREF` on both were missing (measured by asking the compiler, one `{$IFDEF}` per symbol). A battery now asks the compiler and compares.
- A wildcard (`*` or `?`) in something a build reads - a `<DCCReference Include="sub\*.pas"/>` - is refused with its own reason, `BUILD-071`: msbuild would expand it into files nobody named, and a build's reads are judged file by file. It was refused as `BUILD-050`, "outside what a build may read", also for a folder inside the project.
- `delphi_styles build` keeps every piece of its answer when reading, writing or placing a style fails halfway (a style another program holds open): the list of converted styles was attached to the answer only at the end.
- `delphi_search` and `delphi_list` without `pattern` also look at the IDE's deployment manifest (`.deployproj`), the project's other file: a search for a `RemoteDir` scanned two of a project's three files and did not find it.
- `delphi_config set-property` without `platform` and `config` writes the base group, as the IDE does for "All configurations - All platforms", and now says which other groups set the same property and still win for their own builds: it answered "for all platforms" while a new VCL project's Win64 Release kept reading `PerMonitorV2` from its own group (measured).
- The note of every `delphi_db rows` page (`DB-019`) says the same in half the text.
- `delphi_styles` reads the style converter's messages in UTF-8: an accented name in a `.style` came out broken in `lint` and `set`.
- `delphi_config add-project` names a project's targets in a group as the IDE does, a dot as `_` (`MakerAi.UI.dproj` gives `MakerAi_UI`): msbuild refuses a dot in a target's name and the group stopped loading.
- `delphi_report` without `agent` files the report in the folder of the name the client declared at the handshake, as `delphi_messages` reads the mailbox and as both descriptions promised ("`agent=` wins over the handshake"): it went to the root of the reports folder. A session that declared no name still goes to the root.
- `delphi_paserver get-sdk sdk=` refuses a name with anything but letters and digits (`PAS-076`, with the name it would take), before connecting: `Ubuntu_24.04` became `ubuntu2404` in silence, and a build with the name the agent wrote did not find it.
- `delphi_build`'s `missingUnits` and its note about units implicitly imported into a package (`W1033`) read the unit from the line by its compiler code, as the rest of the build does: a folder named like a code in the path of an error (`F2613Demo`) gave a unit that was not missing, and the note's unit could be taken from the next line. Whether a project is a package is judged by the header of its source, as the compiler does.
- `delphi_test` refuses a `.dpr` that starts with `package` (`TEST-018`): it went by the extension, built the package and launched it.
- `delphi_search`, `delphi_list`, `delphi_references` and the walkers of a move or `fix-references` treat the output folder of every platform as build output, as they did with `Win32` and `Win64`: `Linux64\Prod` (a configuration of its own) was walked as source.
- The cache of a project's location is kept for a folder synced by OneDrive: its reparse attribute was taken for a link, so it never had a stamp.
- The server's own temporary folder is emptied at startup also of a read-only file at its root (one a folder below already went).
- `delphi_paserver add-profile` warns about a profile that already points to the same host and port also when that profile does not say its port (the default 64211): it compared the text. `test-connection` of a profile that does not connect says how long the probe took (`elapsedMs`), as the probe without a profile does.
- `delphi_desktop key` on a Windows target lists the digits among the key names it takes (`DESK-010`); it pressed them already.
- `Out` can name a form, a component, a unit or the new name of a rename, and `delphi_references` finds the uses of a variable called `Out`: the reserved-word list had it, and dcc takes it as a name (it is a directive, like `operator`). The list was measured against dcc one word at a time; the other 64 are refused by the compiler.
- `delphi_changeset kind=` takes the names its description lists: an undocumented `deleteline` is refused (`CHSET-010`, which names `delete-line`).
- `delphi_edit` judges an anchor with a lone CR the same alone and in a batch (`edits`), which looked only for LF and refused it again and again; a file in the trash called like a stamp (`lote-123456789`) comes back with its name; moving something out of an old `__delphi-temp` leaves no trash inside it; the language tools of a folder with one project that the session cannot read go on without its settings instead of refusing; the note about the version `.res` looks at the `.res` of THIS build; `adduses` in a `.dpr` judges whether a unit is the project's as dcc resolves it, as `removeuses` did; `delphi_config fix-references` re-points the macOS icon, the UWP logos and the Android keystore of a `.dproj`, which it said it had re-pointed.

## Earlier versions

Each earlier line is kept whole, entry by entry, in `docs/changelog/`:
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
