# Changelog

All notable changes to this project are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/) and the project adheres to
[Semantic Versioning](https://semver.org/): MAJOR.MINOR.PATCH, where MINOR
adds tools/capabilities and PATCH fixes. The server reports its version in
the MCP `initialize` response (`serverInfo.version`).

## [Unreleased]

### Changed

- **`delphi_desktop` on a Linux target takes a fraction of the time.** Measured through the whole server, 1.39.0 against
  this one, at 3440x1440: a capture of an application's window, 1.76 s to 0.69 (0.57 when a small image is asked for,
  what agents ask for most); on a slower machine with a photo as wallpaper, a capture 5.6 s to 1.2, and a click 10.2 to
  2.2. Three weeks of real use had put it second among what agents wait for, after the builds. What changed:
  - the launcher of the target waits for the program and `paclient` comes back the moment it ends, where the server
    slept between polls (also for `remote-run`, on Linux and on Windows); the output and the capture come down in one
    trip, and the target is cleaned after the answer;
  - on GNOME, with one monitor, the node reads the screen straight from the compositor (PipeWire, nothing to install)
    where it asked the desktop's portal for a PNG, twice in a gesture. With several monitors, on KDE Plasma or if
    anything fails, the portal, as before; `status` says which (`NODE-060`, `NODE-061`);
  - the node sends only what the agent will see: the piece of `region=` or `window=`, reduced to `maxwidth`. A desktop
    with a photo went whole, 8 MB, to be cropped and shrunk here (one window of it, 2.4 s to 0.8). `out=` still gets
    every pixel;
  - on Linux the launcher stays in the node's folder, stamped with it, instead of travelling (3 MB) in every gesture.
- **A `delphi_adb` screenshot is one trip to the device instead of five**, 2.0 s to 1.2 on a tablet over wifi: the
  picture comes straight through adb, with no file left on the device, while it says what its screen measures. A picture
  cut on the way is now a failure that says so (`ADB-027`).
- **A gesture measured on a window answers with that window**, legible, where it answered with the whole desktop shrunk to
  1280 and the agent asked for another screenshot to see what its click had done. The `frame` already says what it was
  looking at: `delphi_desktop` gives that same part back (or the window it is in), and the whole desktop, saying why, if
  something changed outside it, as a dialog that opens (`DESK-040`, `DESK-041`). `key`, and `type` without `x,y`, take
  the frame too; without it, what is typed answers with the window that has the focus (`DESK-042`). With `region=` or
  `out=`, as before. Measured with two small local models doing the same errand of eight steps in an application, before
  and after: one went from 76 calls to 46 and from 16 minutes to 8, and no longer saved an order it had not been asked to.
- Without `maxwidth`, a capture of `delphi_desktop` is at most 1280 wide **and** 1024x768 pixels of area: the area is what
  a model pays for, and a window that is nearly square cost half again as much as the whole of a wide desktop.
- After a gesture on Linux the node waits a second for the application to answer, and somewhat more if the screen is
  still moving: an application that answers after 0.7 s is in the capture, and one half painted is not.

### Fixed

- **The text of every reduced image was jagged**: a capture of `delphi_desktop` or `delphi_adb` and a `delphi_designer`
  preview wider than `maxwidth`. The VCL puts its own stretch mode over the one the server asked for and dropped whole
  rows and columns of pixels; each pixel is now the mean of those it covers, and small letters can be read.
- **A capture waited for the build of somebody else to end.** `delphi_desktop`, `delphi_adb` and `preview` put the picture
  in the server's own folder under the lock of the project files, which a build holds from beginning to end: the click was
  done at once and its answer came when the other agent's build finished, 49 s later in a measured case and minutes in
  others. What the server leaves in its own house waits for nobody.
- **A click that closed a window could kill the node on Linux** (`DESK-028`, "ended with code 1"): a window gone while the
  list of windows was being read is an error of the X server, and Xlib ends the program on it. The agent got the list of
  before the click; it happened to four real ones, on a dialog and on a tooltip.
- The echo of a gesture (`NODE-014` and its family) names a pixel of the desktop and says so: it said "of the
  screenshot", and measured on a reduced one or on a crop it was another.
- On a GNOME desktop with a scale, `windows` listed one that nobody sees ("mutter guard window").
- A `region=` far wider or taller than the screen answered an internal error (`CAPT-008`); it is cut to the screen, as
  any other that goes past its edge.

## [1.39.0] - 2026-12-27

A minor version, from three weeks of real use and what the agents asked for in their reports. **A long call no longer
keeps its client waiting**: a client with the tasks of MCP 2026-07-28 gets a task after 20 seconds and goes on with
something else, and every other client hears what it always heard; and a long call says where it is, not only the
seconds. `delphi_designer insert` puts a component inside another one that is not a control (a menu item in its menu, a
field in its dataset, an animation in its control). `delphi_git` in a repository on a network drive goes from minutes to
seconds. The lists of `settings.ini` may go on in the next line, and a long one is no longer cut without a word. And the
build gate closes one more way out of the workspace, also in 1.38.0 and earlier: a property set inside a `<Target>`
(`BUILD-017`). Validated before the release through Hermes on a second machine by Mistral 5 Nano Preview (a directed test
of the new behaviour and a full test of every tool); the three faults it found are fixed here.

### Added

- **A long call no longer keeps its client waiting: the tasks of MCP 2026-07-28.** A `tools/call` still running after
  `[Server] TaskSeconds` (20 by default, 0 = never) is answered with a task, to a client that offers the extension
  `io.modelcontextprotocol/tasks` in that very request; the tool goes on and the client collects its result with
  `tasks/get`. Measured with Claude Code 2.1.358: the model goes on with something else and the result reaches it when
  it ends. Why: in three weeks of real use, 8 % of the calls took more than 20 s.
  **Everyone else hears what they always heard**: a client that does not offer them (opencode, Hermes), one with a
  session, one that takes only JSON, and stdio get the whole answer when the call ends. `delphi_desktop` and
  `delphi_adb` always answer in the call. A result nobody collects in 10 minutes, or of a task its client asked to
  cancel, goes to that agent's mailbox (`SYS-041`); an unknown task is `SYS-051`.
- **The lists of `settings.ini` may go on in the next line** (`Roots`, `ReadOnlyPaths`, `ReadOnlyRoots`,
  `RemoteRunProjects`, hosts, devices, databases...), so a workspace with many projects can be read: after a `;`, as many
  entries per line as you like, and a line that begins with `;` is a comment. The `;` is what separates, as always: below
  a line without it nothing is read, the startup log says so, and if that key protects (`ReadOnlyPaths`,
  `ReadOnlyRoots`) the workspace is closed. One line is as valid as before. An older server reads the first line only.
- **A long call says where it is, and not only the seconds** (`SYS-040`), in its progress notifications and in the state
  of its task: `delphi_build` whether it is waiting for another build or what it is compiling, `delphi_test` that the
  tests are already running and when they are cut off, `delphi_references` and `delphi_rename_symbol` by which of the
  appearances they go, and a batch of `delphi_designer` that goes one by one, by which entry.
- **`delphi_designer insert` puts a component inside another one that is not a control**: a `TMenuItem` in its menu or in
  another item, a field in its dataset, an action or a binding link in its list, an FMX animation or effect in its
  control; and `set parent=` moves it. Two agents asked for it: it was refused, and its block, its field and its unit
  went in by hand. It has no `Left`/`Top` of its own, as in the IDE (none of about 1,500 in the 669 forms of the Delphi
  samples), and whether it goes there is said by its own class, read by the IDE's reader where the call puts it: no list
  of ours. Refused as before when it does not stay there (`DSGN-208`, `DSGN-210`, `DSGN-283`).

### Fixed

- **A list of `settings.ini` longer than 2,047 characters was cut without a word** (about 45 folders): the last ones were
  missing, and the one at the cut was left half written or, when the cut fell just after a folder, wider than written
  (`N:\Projects` for `N:\Projects\OnlyThis`). It is read whole now, in one line or in several.
- **A property set inside a `<Target>` of the project could take the reading of a build out of the workspace.** Its value is
  set while the build runs and the gate does not know it: it took it for empty. Two pieces that stay inside each on its
  own and leave together made the compiler read a unit from outside the roots (also in 1.37.0 and earlier), and the
  exception of 1.38.0 for `DCC_DependencyCheckOutputName` had the same way out when the name was written with an XML
  entity. A `<PropertyGroup>` inside a `<Target>` is refused (`BUILD-017`), saying where it goes, and so is the
  `<Output>` of a task, which sets a value in the same moment: none of 5,675 real project files has either. Found by a
  second reader of that exception.
- **`delphi_git` was slow in a repository on a network drive**: before `status`, `diff`, `add`, a `commit` with `paths` and
  the commands that rewrite the tree, the server looks through the whole of it for links that lead outside the workspace,
  and it asked Windows about every file one by one, when the listing of its folder already says it. In a repository of
  4,500 files in 160 folders on a NAS, a `status` took 16 s and takes half a second. Going through a real one of 1,110
  folders, over a link between two sites and turn and turn about: 33 to 173 s before, 2 to 10 s now, as the latency of
  the moment goes; git's own look at the disk comes on top. What it refuses is the same (`GIT-076`).
- A rename in a package that requires another one of its group was refused, or done without asking the compiler, when
  their common `.dcp` folder is written as the IDE writes it, with `$(Platform)` and `$(Config)`: that folder was not
  found and the package "did not compile as it is" (`RENAME-045`).
- Small ones that agents reported. The position `delphi_search` gives for `&Type` (the one of the `&`) works in
  `delphi_definition`, `delphi_references` and `delphi_rename_symbol`, and their answers and `delphi_hover` say that the
  engine resolves a name written with `&` only where it is declared, and never gives its hover. `delphi_build` of a
  package says where its `.dcp`
  is (`dcp`). `delphi_diagnostics` says in its description that a unit no project reaches is refused.
  And a candidate says so in its version (`1.39.0-r2`), in the handshake, `delphi_workspace` and the reports: it said the
  published one, and an agent told its user that what was already installed was still to come.
- **The version of a project that counts its builds went down.** `delphi_config set-property VerInfo_AutoIncVersion=true`
  with `platform` and `config` leaves in that group, next to it, the two keys msbuild counts with (`VerInfo_Build` and
  `VerInfo_Keys`), from the version that build has: it starts at 1 without them, and a 2.1.0.45 was followed by a
  2.1.0.1. It says when the binary of that build carries no version; and without `platform` and `config`, which builds
  would go down, to repeat the call with each. Measured in the version of the binaries.
- `delphi_rename_symbol` of a name written with `&` left the `&`: asking `Clase` for `&Type` wrote `&Clase`.
- `delphi_db summary` by a part of a date (`field:year`) refused a `datetime2`, `date`, `time` or `datetimeoffset` of SQL
  Server on a machine whose only driver is the one Windows brings, which hands them over as text (`DB-018`, "for a date
  field", while `fields` said `datetime2`).
- An `insert` of several with a non-visual component or a frame among them judged ALL of them one by one, two or three
  loads of the form each: eight buttons with a `TTimer` in the middle take 7 loads now, and leave the same form.
- `delphi_rename_symbol` and the skill say that a file a failed rename could not put back is named (`SYS-018`), and that
  `compilerChecked` is false too next to a new error (`RENAME-043`). From the external audit of 1.38.0, as the next two
  and the inventory of the tests, below.
- The entry of 1.38.0 about a unit that no project compiles said that its rename is refused: it is done, in its own
  folder, and says so (`RENAME-040`).
- For clients of 1.37: take `allroots` out of `delphi_rename_symbol`; it is not a parameter since 1.38.0. A project group
  (`.groupproj`) says which projects change together, and `delphi_references allroots=true` who else uses the symbol.

### Tests

- The inventory of a regression covers the Python files in the folders of `tests` too: changing a case of the bank of
  renames left it as it was, and an old log could be reused. And a case of that bank whose program does not run, or a
  rename that says it was applied and changed no file, is no longer taken for a good one.
- `test_por_donde_va_139`: what each of those tools says while it runs, that it never goes back, and that no path is in it.
- `test_fricciones_139`: those of the agents' reports; the one of the version reads it in the binaries of two builds in a
  row, not in the counter of the project, which went up while the binary did not.
- `test_insert_dentro_139`: each of those pairs, VCL and FMX, in a data module and in the menu a form inherits, what is
  refused, that the projects compile, and that one call leaves byte for byte what the calls one by one leave.
- `test_build_lista_blanca_1212` (W16): the two pieces, the entity, the `<Output>` of a task, and their controls.
- `test_capacidades_125` (V42): that a target that does not answer does not hold another one back is measured by an event
  and not by seconds. It came out red once in the regression of 1.38.0, with every program of that minute taking about
  8 seconds to start; the server had answered well.

## Earlier versions

Each earlier line is kept whole, entry by entry, in `docs/changelog/`:
- [1.38](docs/changelog/1.38.md)
- [1.37](docs/changelog/1.37.md)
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
