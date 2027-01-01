# `src/Render/` — the form renderers

Two small console companions of the server, one per framework, that turn a
`.dfm` / `.fmx` into a PNG of **what the IDE designer shows** — without the
IDE, without running the application and without putting anything on the
server's desktop. `delphi_designer command=preview` runs them; the server
expects the exe **next to its own exe** (like `DelphiStyleConvert.exe`).

| Project | Builds | Renders |
|---|---|---|
| `DelphiFormRenderVcl.dproj` | Win32, runtime packages `rtl;vcl;vclimg;vclx;vclactnband;vclwinx;vclsmp` | a VCL form or frame |
| `DelphiFormRenderFmx.dproj` | Win32, runtime packages `rtl;fmx` | an FMX form or frame, with its style |

**Why two processes and not a unit in the server.** The IDE's design
packages (and every third-party package the user installed) are loaded
*into* the renderer, exactly as the IDE loads them when it opens a form. A
package that crashes on load kills the renderer, never the server; FMX must
not be linked into a Windows service; and the VCL and FMX control classes
share names. Each renderer is launched with a time limit, carries its own
watchdog (`--timeout`, exit code 3) and answers on stdout only.

**Why Win32.** RAD Studio keeps two IDEs; most third-party and GetIt
packages register only in the 32-bit one (`HKCU\...\BDS\<ver>\Known Packages`).
The renderers load that list, so they are 32-bit too — and they belong to
one Delphi version (the `370` BPLs), like the server since 1.14.0.

## What the exe needs

- The BPLs of its runtime packages (`<BDS>\bin`) on the PATH, like any exe
  built with packages. The RAD Studio installer puts that folder on the
  MACHINE PATH, and the server keeps it on the renderer's PATH; without them
  Windows cannot start the renderer and the server answers `DSGN-063`.
- Where the IDE is (`--bdsroot`) and which packages it may load (`--knownfile`,
  one path per line). The server reads them from the IDE's registry and tells
  it: inside its container the renderer cannot read the registry.
- Its manifest, built in as the IDE builds an application's (`default_app.manifest`:
  Common Controls 6, the dependency `bds.exe` has, and no DPI awareness: the machine's
  display scale does not count, and `SCALE=` says how many pixels make a form unit).
  Without it a native FMX control (`ControlType = Platform`)
  cannot be created; with it VCL previews are drawn with the Windows theme, as
  the IDE's designer shows them.
- Nothing else. The standard palette (Standard, Additional, Win32, Dialogs,
  WinX, action bands, samples) is registered from the renderer's own `uses`,
  as the IDE does with the form it creates. Every other class — data
  controls, third parties, the user's own packages — comes from the IDE's
  Known Packages, loaded **at run time and only when the file names a class
  the palette does not know** (`--packages auto`). Installing a package in
  the IDE is all it takes for the renderer to see it.

## Where it runs: its container

The design code of a package reads and writes whatever a form asks it to, so
the server always runs the renderer inside an AppContainer with no
capabilities, one per run - under the first free of the server's 64 slots,
since Windows keeps an entry per container name for the whole logon session
(with every slot taken a run gets a name of its own) -, with its Job Object,
and never outside one: if the
container cannot be prepared nothing is drawn (`DSGN-177`). Measured: from
there it opens nothing of the workspace roots, of the server's folder, of the
user's profile or of a mapped drive, and it has no network. Windows and the two
Program Files folders it can read, as any application package can; that is why
a form literal that names something there is refused by its text (`DSGN-115`),
exists or not. What a literal names anywhere else is not checked at all: the
answer must not say whether a file exists.

What it needs travels to it:

- **The folder of the call**, in the server's home: the form and its unit; the
  other forms of its folder and the forms of the project in other folders, with
  their units, only when a run reports a class missing or cannot load the form
  without them (an ancestor with its whole chain at once, or a frame; until 1.35
  the forms of its own folder went on every pass); what a form literal names below
  the form's folder if the session can read it (up to 64 MiB: a `TAnimate`'s
  `.avi`); and a style file, in a folder of its own. The renderer's answer is
  translated back to the real paths, and
  the folder goes when the call ends. A component that opens a file by its FULL
  path does not reach it, even inside the roots: it fails as with a missing
  file.
- **The package box**, also in the server's home, shared by every call and
  readable, not writable, by every container: the helpers (the two renderers and
  the style converter) and the `.bpl` and `.dll` of the folders that hold a Known
  Package, of the folder where the IDE leaves compiled Win32 packages (its
  `Package DPL Output`; `$(BDSCOMMONDIR)\Bpl` when the IDE gives none) and of the
  PATH folders with packages, except the ones the container reads where they
  are. It is named after what it holds, so a package added or rebuilt makes a
  new box.
- **The COM classes it cannot look up.** Windows keeps a few classes under a
  registry key no container may read, while the DLL itself is readable: of 5181
  32-bit in-process classes measured, 4, the ADO ones (`Command`, `Parameter`,
  `Recordset`, `Error`). Without them a form with a `TADOQuery` loses the
  component. When the box is made the renderer is asked which keys it cannot open
  (`--unreadableclasses`); the server reads those keys and gives the classes
  whose DLL the container reads to the box's copy of the renderers, inside the
  manifest each one already carries, and Windows judges that manifest by starting
  them. If any of this fails the copy keeps only its own manifest and the server
  logs it: those components stay
  out of the form, reported in `ignored`. The code of the class still runs inside
  the container, with what the container reads and nothing else.

The language of the RTL's messages is Windows's: the per-exe override in
`HKCU\Software\Embarcadero\Locales` does not reach the container.

## Command line

The server composes it in ONE place, `Lsp.FormRender.ComponeOrdenDeRender`
(and `ParseaArgumentos` here is its inverse; `tests/python/test_paisaje.py` keeps
anyone else from writing it). Every value travels as one quoted argument, so
a value with a double quote or a control character is refused before
anything is launched (`DSGN-065`): Delphi's argument reader has no escape for
a quote, and what followed it would be another switch.

```
DelphiFormRenderVcl --path <dfm> --out <png> [--state Comp.Prop=Value]* [--component Name]
                    [--style <file.vsf>] [--nonvisual on|off] [--packages auto|none|all]
                    [--root auto|form|frame] [--fidelity auto|window|print]
                    [--bds 37.0] [--bdsroot <dir>] [--bplsuffix 370] [--knownfile <file>]
                    [--scale <percent>] [--timeout ms] [--packagestimeout ms] [--verbose]
DelphiFormRenderFmx --path <fmx> --out <png> [--state ...]* [--component Name]
                    [--style <file.style>|none|windows|win7|win8|win10|win11|mobile|android|ios|ios-dark|osx|linux|gnome]
                    [--nonvisual on|off] [--packages ...] [--root ...] [--bds] [--bdsroot] [--bplsuffix]
                    [--knownfile] [--scale <percent>] [--timeout] [--packagestimeout] [--verbose]
DelphiFormRender*   --unreadableclasses
DelphiFormRender*   --path <form> --boxes [--packages ...] [--bds] [--bdsroot] [--knownfile] [--timeout] [--packagestimeout]
DelphiFormRender*   --serve        (then one JSON array of the usual arguments per input line)
```

- `--state`: a view state applied through RTTI after the form is built and
  shown, never written to the file: `PageControl1.ActivePage=TabSheet2`,
  `Edit1.Text=hello`. A class-typed value names a component, and an integer
  with a name (`clRed`, `crHandPoint`, `claRed`) is read by its type's own
  reader, as the form loader reads it.
- `--writeback on`: the judge of what the IDE saves. No PNG: the form is
  loaded the same way and written by the IDE's own writer (TWriter), each
  line as `WRITTEN=`. Its siblings (frames, ancestors) and its `.pas` are read
  from next to `--path`: the server copies them there, with the proposal in
  the place of the real form.
  `delphi_designer` `insert` and `set` ask it before writing, and `lint` and a
  form written by `delphi_edit`, `delphi_changeset` or `delphi_upload` ask it
  after, each with what is left of what the client waits, counted from the
  start of the call (50 s, or four minutes when the call asked for progress;
  one load never gets more than a preview's 60 s): its watchdog fires when that is up, and with nothing left
  it is not started (`DSGN-185`, `DSGN-188`, `EDIT-131`); `--dropped` names
  the control just dropped, which gets what the designer gives it (alignment,
  tab order).
- `--set Comp.Prop=Value` (repeatable, with `--writeback`): what the agent
  sets, applied on the form ALREADY loaded before it is written, as the IDE
  puts it on the component from the Object Inspector. `--new <Name>`: the
  component its constructor has just created (`insert`, not `set parent=`):
  what the text does not bring, it gave at 96 PPI, and the designer scales it
  when it is dropped. `--removed <path>`: the component the agent deletes,
  freed on the loaded form as the designer removes it, so the others do what
  they do when it goes (a button keeps the Caption its action gave it).
  In an `insert` of several (1.38) `--new` and `--dropped` are repeated:
  `--new` in the order asked, and each one is dropped and gets its `--set`
  before the next. `--unplaced <Name>.place=<axes>` (repeatable) names the
  axes (X, Y) on which the agent asked for no position: aligned to that side,
  the new one goes after those already there.
- `--askeditors on` (with `--writeback` and `--component`, only for
  `insert`): asks the selection editors of its class what they require
  (`REQUIRES=`, `NOTASKED=`), with `--classgroup` as their
  `ActiveClassGroup`. `--textprops <path>,...` (with `--dropped` of a
  non-visual one): the properties the agent set that travel in the form's
  TEXT, copied from what was read onto the component its constructor made.
- `--orders` (with `--writeback`): `ORDER=` of EVERY component, not only of
  `--component` (`flatten`).
- `--serve`, alone: the live judge. The helper prepares its process once and
  answers requests on its input, one per line - a JSON array with the usual
  arguments, `--writeback` judgements only -, each answer ending in
  `END=<exit code>`; the packages it loads stay loaded, and with no more
  input it exits.
- `--convert text|binary`: no load and no paint: the bytes of `--path` converted
  into `--out`, with the IDE's own conversion. `delphi_designer to-text`/`to-binary`
  and every reading of a binary `.dfm` use it.
- `--component`: the renderer answers `RECT=<name>=l,t,w,h` in PNG pixels;
  the server crops with its own cropper (`Lsp.Imagen.RecortaPngBytes`).
- `--nonvisual on` (like the designer's "Show non-visual components"):
  each non-visual component is drawn at the Left/Top the file stores (0,0
  without one), with the icon its package ships (`<CLASS>128_PNG`
  resource) or the class initials, and its name underneath. The default
  is `off`, the same as `delphi_designer`'s: what a model needs is to know
  they exist, and `NONVISUALS=` lists them either way.
- `--style`: VCL takes a `.vsf` and renders **out of design mode** (the VCL
  style engine never styles a designed control, which is why the VCL
  designer paints unstyled). FMX applies the style **as an application
  would**, a `TStyleBook` on the form (the global `TStyleManager` style loses
  glyphs — measured): the form's own StyleBook by default, `none` for the
  Windows default, a `.style` file, or one of the designer's platform
  previews read straight from `fmx<suffix>.bpl` / `fmxdesigner<suffix>.bpl`
  resources (opened as data, nothing of theirs runs; the suffix is the one the
  server measures in the IDE's `bin` and passes as `--bplsuffix`: 370 for
  Delphi 13, 290 for Delphi 12).
- `--scale <percent>` (100 to 500): the form as an application shows it on a
  display at that Windows scale. VCL: `ScaleForPPI` before it is shown (a form
  with `Scaled = False` stays at its size, `RENDER-031`); FMX: the window's
  scale forced to it, so the style picks its bitmaps for that scale.
- `--root auto`: form or frame decided from the sibling `.pas`
  (`TX = class(TFrame)`); a frame is rendered inside a form of its size, as
  the designer shows it.
- `inline` frames are built from their own `.dfm`/`.fmx` found by class name
  among the files of the call, then the form's `inherited` overrides are applied;
  an `inherited` form is read after its ancestors (chain from the `.pas`).
  An FMX view (`<unit>.<View>.fmx`, whose class no `.pas` declares) is read
  on top of its master (`<unit>.fmx`) when the master's `.pas` declares it
  with `{$R *.<View>.fmx ...}`, as the IDE does.

## Output (stdout, `KEY=value` lines; the keys live in `FormRenderProtocolo.inc`)

```
PROTOCOL=<n>                  always first: the version of this protocol
                              (FR_PROTOCOLO_VERSION). A renderer that states
                              another one, or none, is a stale one: the server
                              answers DSGN-184 and reads nothing else of it
DPI=96                        the process is DPI-unaware (the machine's scale
                              does not count)
SCALE=<pixels>/<units>        how many PNG pixels (and RECT= pixels) make how
                              many units of the file. VCL: the PPI the form was
                              painted at over its file's PixelsPerInch (96/96 =
                              one pixel per unit; a 120 form drawn with a .vsf,
                              96/120); FMX: --scale over 100
SESSION=<n>                   0 = a service
STYLE=<what was applied>
ROOT=<Name>:<Class>:<form|frame>
PACKAGES=<loaded>/<known>     0/0 = the palette was enough
PHASE=packages | form         when it starts and ends loading the IDE's design
                              packages: of a renderer the server stops, the
                              last one says which phase it was in
COMPONENTS=<n>
SUBSTITUTED=<classes>         not found in any package: pink box with the name
IGNORED=<who>|<file>|<error>  repeatable; also before a failure: what the
                              reader skipped is usually WHY it failed (a value
                              skipped without being consumed leaves the reader
                              lost, and the failure says only "Stream read error").
                              <file> is the one it was reading: an inline frame's
                              or an ancestor's when it was there, so the server
                              gives the line in that file. <error> travels in
                              parts: <Component>|<Property>|<Reason>|<text>
WARNING=<text>                repeatable
PARTIAL=<ancestor or file>    repeatable: the form was read WITHOUT it (an
                              ancestor with no .pas saying which, or with no
                              form file in the folder)
READ=<sha256>|<path>          repeatable: a file read to load the form (an
                              ancestor, a frame, a .pas of the chain); the
                              server checks it again before writing what was
                              judged
WRITTEN=<line>                repeatable, --writeback on: the form as the
                              IDE's own writer saves it (no CAPTURE)
ORDER=<Name>=<prop>,...       with --writeback and --component (with --orders,
                              one per component): the published properties of
                              its class in TWriter's order
UNSTORED=<Name>=<prop>,...    with --writeback and --component: the published
                              ones its class declares stored False
BYCODE=<Name>=<prop>,...      with UNSTORED=: what its class defines by code
                              (DefineProperties), which TWriter never writes by
                              its name
REQUIRES=<Name>=<unit>,...    with --askeditors: the units its selection
                              editors require; insert adds them to the uses
NOTASKED=<Name>=<editor>:<class>,...
                              with REQUIRES=: the editors that could not be asked
PARENTOF=<Name>=<parent>      with ORDER=, when its class says HasParent: the
                              component it lives inside (empty: none)
ALIGNED=<path>=<Align>[,window|graphic]
                              repeatable, --writeback: each control's Align as
                              its LOADED class has it, its default included;
                              in the VCL, whether that class is a window
                              control (TWinControl) or a graphic one
UNAPPLIED=<value>             repeatable: read and not applied (an event's
                              method, a reference to another module)
NONVISUAL=<n>                 icons drawn (only with --nonvisual on)
NONVISUALS=<Name:Class,...>   the root's non-visual components, drawn or not
RECT=<name>=<l>,<t>,<w>,<h>   with --component
BOX=<path>|<class>|<parent>|<l>,<t>,<w>,<h>|<visible>|<content>|<file>|<path in file>
                              repeatable, --boxes (layout): where each control
                              ends up, and the file that writes it (an inline
                              frame's, an ancestor's) with its path there
UNREADABLECLASS=<clsid>       repeatable, --unreadableclasses: a COM class whose
                              InprocServer32 key the container cannot read
FIDELITY=window|print|canvas  VCL: real painting (needs DWM, an interactive
                              session) or WM_PRINT per control (works from a
                              service; controls that paint their own way come
                              out native-looking). FMX: always its canvas.
SIZE=<w>x<h>
CAPTURE=<png>
MS=<load>,<paint>
LINE=<n>                      with --convert, before NOTLOADED=: the line the
                              parser's error names (0 if it names none)
NOTLOADED=<class>|<file>|<error> before ERROR=: what failed was the form READER
                              while loading (EFilerError or EParserError) - the
                              file, not the renderer; the server answers DSGN-153
                              with the reader's words and the line, not DSGN-061
                              (<error> in parts, as in IGNORED=)
ERROR=<text>                  with exit code 1 (3 = timeout, 2 = usage)
RECYCLE=1                     --serve, before END=: the request ended in a
                              processor exception or out of memory; the helper
                              leaves after it
END=<exit code>               --serve: the end of ONE answer
```

What reaches the agent in `ERROR=` and `WARNING=` lives in
`FormRender.Textos`, the renderers' message catalog (area `RENDER`, English,
the tag first: `tests/python/test_catalogo.py` checks it with the server's and the
node's). A refusal of ours (a `--state` that names nothing, an unknown
platform style) goes out tagged and the server passes it through as it is;
anything else comes out as `<class>: <message>`.

Nothing reaches the desktop: the form is created in design mode (application event
handlers are ignored), FMX's dialog services are removed on start,
`Application.OnException` records instead of showing, and the watchdog kills
a render that waits on anything.

## What a form file can and cannot do to the renderer

The code the renderer loads is fixed by the machine, never by the file: its runtime BPLs,
and - only when the file names a class the standard palette does not know - the design
packages registered in the IDE (HKCU Known Packages, as the server lists them, their
initialization included; the file can trigger that load, it cannot choose or add a package). BPLs opened
for icons and platform styles are opened as data: nothing of theirs runs. TReader creates
registered classes only; an unknown class becomes a labelled substitute. Its input comes from
the server through its read gate, copied to the folder of the call: the form and its .pas, and -
only when the helper reports a class missing - the other .dfm/.fmx of its folder and the ancestors
and frames the project keeps in other folders (links are skipped), a style file.

What a hostile file CAN do is feed bad values and binary blobs (pictures, image lists,
collections) to the loaded classes and crash or stall the renderer. That is why it runs as a
process of its own, with its watchdog and the server's own time limit, and why the server
answers with the error instead of dying with it.

The server checks string literals and requested view-state values before starting the
helper, using the existing form reader and read-path gate, by their text and for what the
container can read (see above). The requested form and its
examined siblings share a 16 MiB input budget; larger input is refused before decoding.
This budget bounds the server's preliminary read, which runs outside the helper's job.

**Cleanup: what is measured and what is not.** The renderer starts no
processes of its own. Measured: its watchdog (exit code 3, in `Pruebas`) and
the server's time limit (`RunCapturedEnContenedor` kills the renderer when it
runs out). It also puts it in a Job Object that kills the tree when it is
closed; without one the renderer does not run. A DUMMY measurement with the inner watchdog disabled
confirmed the outer 75-second deadline, stopped parent and child, a stationary child
counter and a responsive server. Omitting the job assignment left the child alive.
Job creation and assignment failure paths remain unmeasured.

## Outbound network policy (operator installation)

Rendering needs no network access, and its container has none: no firewall rule is
needed for it. The server never installs or modifies firewall policy.

Third-party components remain available. Design mode avoids application event
handlers, but loaded components still run their constructors and property setters,
as the IDE runs them when it opens a form - in the container, which is what bounds
them. A component that waits for something ends at the helper's budget with
`RENDER-007`: 60 s, nothing written, no process left. A connection open at design time
is no longer one of them (1.41): nothing is connected while a form is loaded - only an
in-memory SQLite opens -, and what the form asks for stays in it. Loading the IDE's design packages has a budget of its own, `--packagestimeout`
(from the server, 50 s for a preview - 60 s when the call asked for progress - and 30 s for a VCL form's `layout`, inside what an MCP client waits): a helper still loading them
then answers `RENDER-027` with how many it loaded and the one it was on (a package that
hangs while it loads is named twice in a row). That is how a first load ends:
Microsoft Defender checks each design package it has not seen under its current
signatures, up to about 10 s each (measured 2026-11-01, its own performance report,
`TrustCheck`: 86 to 110 s with 41 third-party packages, 1.6 s for the same bytes
afterwards, and again 92 s with 16 bytes appended to each). What it checked stays
checked even when the helper stops halfway, so the same call repeated goes on from
there (measured 2026-11-02 on the same VM, three times with new bytes: 50 s and then
17 to 20 s, against 69 s in one go). The helper says `PHASE=packages` and
`PHASE=form` around that load, so when the SERVER stops it (its own deadline) the
answer says which one it was in: `DSGN-187` while loading packages, `DSGN-062`
after.

A frame that contains itself, directly or through others, gets `RENDER-026` with the
chain of files, and the rest of the form is drawn without it: the reader takes the
refusal as one more thing it could not load. So the answer is `ignored` with exit code 0,
and `lint` and a form edit ask this same reader about any form holding an inline frame.

## Tests, in three layers

- **`tests/python/test_designer_preview.py`** (every `run_all`): `preview` through the
  server, against hand-made forms written into its jail - inherited forms,
  inline frames, crops, view states, styles, non-visuals, inline delivery,
  the refusals - checked by PIXEL.
- **`LspTests.FormRender`** in `src/UnitTests` (every `run_all`, in the whole
  suite `test_engine_dunitx` runs directly): what launches nothing - the reader as the inverse of
  `FormRenderProtocolo.inc`, the composed command line and its refusals, and
  the non-visual criterion of `FormRender.Comun`.
- **`Pruebas/RenderTests.dproj`**, MANUAL, outside `run_all`: DUnitX that
  launches both exes the way the server does and checks the protocol, the
  exit codes and the pixels - including what neither layer above can: the
  watchdog's exit code 3 (`--timeout 1`), the usage exit code 2 and
  `--fidelity print` forced in a session with a desktop. It cannot run in
  `delphi_test`'s container (no windows can be created there), so it runs
  from the user's session: build it with `delphi_build` and run
  `python tests/python/rendertests_manual.py [passes]`, which runs it without and
  with the guinea pigs of `DUMMY` and keeps the output of a red pass in
  `release-out`. **Run it after touching a renderer and before every
  release.** Its hand-made guinea pigs live in `Pruebas/`
  and must always pass; a second fixture with real-world forms (third-party
  packages, real styles) is registered only when `RENDER_COBAYAS`, or the
  first line of `render_cobayas.txt` next to the runner, names their folder
  - they are not in this public repository - and otherwise the runner says
  `NO MEDIDO` and leaves them out.
