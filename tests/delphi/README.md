# `tests/delphi/` — the regression batteries, in Delphi

One console program, `Baterias.exe`, with every battery inside. Each one drives the
**built server binary** as an MCP client does (stdio JSON-RPC or HTTP) and looks at
the disk afterwards; some judge the sources, the docs or the harness itself. They
are the same batteries as the Python ones in `tests/python/`, check by check, under
the same names.

Besides the RAD Studio the server works with, it needs nothing but itself and the
server next to it: no Python, no repository. The
server's messages and the pieces of its sources a battery reads travel inside the
program, so it can be copied to another machine, or deployed there by PAServer, and
run. A battery that does judge the sources says that it does not measure there.

## Why in Delphi

- **This is a Delphi project.** The server, its helpers and its unit tests are written in Delphi, and its regression
  batteries are too: who works in Delphi reads them, debugs them in the IDE and changes them without another language.
- **Who is not at the Delphi machine works through this server**, and has no console there to start a Python script. A
  Delphi project needs none: the server compiles the batteries, deploys them with PAServer, runs them and reads what they
  answer, as it does with any other project.
- **They are an example of what one Delphi program does**: hundreds of batteries that speak MCP over stdio and HTTP,
  with several servers at once, in one executable with nothing to install.
- **Each set watches the other.** Writing them again was a review of the Python ones, and the same check has to give the
  same in both.

Both sets are kept for now: a check added or changed in one goes in the other too, under the same name.

## Layout

| Folder | What is in it |
| --- | --- |
| `Baterias.dpr`, `.dproj` | The program: Win64, `Release`. `Fuentes.rc` embeds the server sources a battery reads |
| `arnes\` | The harness: the MCP clients, the launcher, the folder of each battery and the brake on what may be deleted, a web server, a stub `paclient`, a desktop nobody sees |
| `baterias\` | One unit per battery. The two that need several have their own folder: `Paisaje\` (the rules over the sources) and `BancoRename\` (the 243 renames) |

## Running them

`<server>` is a `DelphiLspMcp.exe` with its helpers beside it, the shape
`DistribuirEjecutables\` has.

```
Baterias                             the list
Baterias <server>                    all of them, each one in a process of its own
Baterias <server> -j 3 git vault     three at a time, the ones with that in the name
Baterias <server> -matriz -banco     all but those
Baterias <server> -q                 only the red ones, what was not measured, and the total
Baterias <server> --una <name>       that one, in this process, with every check
Baterias <server> --red <folder> --disco <folder>
                                     where the ones that need the network, or another disk, may work
Baterias --dejado                    what they left in the temp folder, touching nothing
Baterias --log <name>                the server's log of a red one
Baterias --limpia                    removes what they left
Baterias --documentos [<server>]     writes docs\TOOLS.md and docs\CAPABILITIES.json from the live tools/list
Baterias --rendertests [n]           the tests of the form renderers, n times
Baterias --publica [-j n]            the release gate: a whole run and, if everything agrees, the zip
Baterias --publica --sin-pasada      the same with the last whole run, if it tested these very bytes
```

The exit code is the number of red batteries. The last lines name what was not
measured and what was red.

A whole run compares itself with the one before (`Baterias.pasada.json`, beside the
program): a battery that measures much less, one that did not run, one that takes
much longer. It also writes `Baterias.llamadas.tsv`: how long the server took to
answer each thing each battery asked, to know where its time goes.

The ones that share something of the machine (the adb server, the IDE's profiles and
SDKs, the clock) go last, one at a time.

On another machine, with PAServer: `delphi_build target=Deploy config=Release` (only
Release carries the server and its helpers), then
`delphi_paserver command=remote-run args="DelphiLspMcp.exe -j 3 -q"`; with `out=` the
whole output comes back to a file.

## What they may touch

- They work, and delete, only inside `%TEMP%\delphi-mcp-tests`, and in the two folders
  given with `--red` and `--disco`. Without `--disco`, the ones that need another disk
  use `delphi-mcp-tests` in the root of the first other fixed disk, and remove it if it
  ends up empty. A battery that is green leaves nothing; a red one
  keeps its folder, as `roja_...`.
- None acts on the real desktop, on the adb server other programs use, or on a real
  PAServer.
- The ones of PAServer and the SDKs write in the IDE's own list (the registry), and take
  out what they wrote.
- The database batteries need a connections file with a test project (its path and its
  name are constants of `arnes\Bat.Db.pas`); without it they say so.

## Writing one

- A class that inherits from `TPrueba` (`arnes\Bat.Prueba.pas`) and registers itself in
  its `initialization` with `Apunta`. It is born with its folder, its jail (the
  server's root) and its copy of the server; `Arranca` starts it and `Llama` calls a
  tool.
- Compare messages by their constant (`Es`, `Abre`), never by their text.
- **It does not count until it has been seen red, for its own reason**: against the
  version before the fix, or against a server broken on purpose. `BATERIAS_FINGE=mudo`
  (or `niega`, or `vacio`) runs any of them against a server that says nothing, refuses
  everything or says yes to everything: a check that stays green there is not looking at
  what it promises.
- Something it cannot measure on this machine is said out loud (`NoMide`, or a `NOTA`
  line), never left green.
