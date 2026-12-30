# Changelog

All notable changes to this project are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/) and the project adheres to
[Semantic Versioning](https://semver.org/): MAJOR.MINOR.PATCH, where MINOR
adds tools/capabilities and PATCH fixes. The server reports its version in
the MCP `initialize` response (`serverInfo.version`).

## [Unreleased]

### Changed

- **A large form is worked on without waiting.** Measured on a real form of 900 KB (its icons): inserting a button, from
  13 s to 3.6; setting a property, from 6.5 to 1.6; `lint`, from 3.4 to 1.8. On a small form, 15 to 29 % less per gesture.
  The IDE's helper hands the whole form back on every load, and it stood waiting for the server to make room.
- **`delphi_projects` over a network drive** no longer goes into the folders whose projects it does not show (backups,
  build output, `.git`): 15,600 of 17,600 on the NAS it was measured on, where an answer took more than 100 s and now takes
  5 to 25. `hidden` counts those folders, not the projects inside them (`PROJ-004`).

### Fixed

- **A form with a large image could not be changed.** With one of 2.5 MB in it, every `delphi_designer set` was refused
  after a minute (`DSGN-185`), and `get` of that component took another one: they take 0.9 s and 0.1.
- **`lint` of a form with a very long text in one property** (an SVG, an HTML page) took time with the square of its
  length: 104 s on a sample of RAD Studio with 2.7 MB of it, now 2.6. So did any other form in the same folder.
- **A batch of edits could write on the line it had just written, and answer OK.** In `delphi_changeset`, and in the
  `edits` of `delphi_edit` and `delphi_textedit`, when a step inserts lines and one of them equals the line that followed,
  the next step (`atline`, `occurrence`, `toline`) took the new one for the old one: `Dos;` replaced by `Dos; / except /
  Otro;` just before an `except`, and "delete that `except`" deleted the one just inserted; with a range, it deleted the
  new code. Where a step wrote is now known, not worked out by comparing the file before and after.
- **`delphi_docs` with the help of Delphi 13.2**: 257 pages of it only lead to another one, and none was followed: reading
  `topics:FormatDateTime.htm` answered the name of the page and not the page. That help links its own pages by their web
  address, where the one of 13.1 names the file. 255 of them now give their page; the other two are in no help installed.
  What the help of 13.1 answers is the same, byte for byte.
- **`delphi_build` for Linux64 or Android64 with Delphi 13.2 had lost `missingUnits`**, the folder where a unit that is not
  found lives: its new compilers say it in other words (`F1027`).
- **A second copy of the server in the tray says so and closes.** With its port taken it stayed there, attending nobody,
  with the reason only in the log and in the hint of its icon: two equal icons and no way to tell which one worked.

## [1.40.0] - 2026-12-28

A minor version about one tool: `delphi_desktop`, an agent's eyes and hands on the desktop of a Linux or a Windows
target. **A gesture takes a fraction of the time on Linux** (a click, on the slower of the two machines measured, from
10.2 s to 2.2) **and answers with the window it was measured on**, legible, where the agent had to ask for another
screenshot: of two small local models doing the same errand in an application, one went from 76 calls to 46 and from 16
minutes to 8. The letters of a reduced image can be read. A capture no longer waits for somebody else's build to end, a
window that closes no longer kills the node on Linux, and a screenshot of an Android device is one trip instead of five.
No parameter is new; without `maxwidth` an image is no larger than what a model pays for. Validated before the release
through Hermes on a second machine by Mistral 5 Nano Preview (a full test of every tool, 801 calls, an errand in a real
application first) and, on an earlier candidate, by Qwen4 35B-A3B NVFP4 (that kind of errand).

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

## Earlier versions

Each earlier line is kept whole, entry by entry, in `docs/changelog/`:
- [1.39](docs/changelog/1.39.md)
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
