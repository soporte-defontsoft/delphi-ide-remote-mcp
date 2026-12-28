# `src/RunJob/` — the launcher PAServer starts on a target

`McpRunJob` is the small console program behind every remote execution —
`delphi_paserver remote-run` and every `delphi_desktop` gesture —: the server puts
it on the target machine and PAServer starts it there. One source, two builds:
`McpRunJob` (Linux64, ELF) and `McpRunJob.exe` (Win64), both shipped in
[`node/`](../../node) next to the desktop nodes. `BuildGroup.bat quiet build
Release` compiles and copies both.

## Why it exists

`paclient` has no "execute with arguments" operation. What it has is a flag of
`--put` that makes PAServer **start the uploaded file, without arguments, and
wait for it to end** (measured 2026-09-22: flag 3 starts an ELF on Linux, flag 5
a PE on Windows; on Linux flag 5 is `/bin/sh file`, useless for a binary). So
the server uploads two things: `run-<job>.job` (UTF-8, one item per line: the
binary, the output file, the milliseconds the launcher waits for the program,
then ONE ARGUMENT PER LINE) and this program named
`run-<job>` (Linux) or `run-<job>.exe` (Windows). PAServer starts it, it does
the rest, and it returns when the program ends or that time is over (the program
goes on). PAServer holds that `paclient` meanwhile, so the server knows the end at
once without polling (1.40), and serves everybody else.

In the desktop node's folder of a Linux target the launcher STAYS, uploaded and
stamped with the node (1.40): it was 3 MB in every gesture. What travels there as
`run-<job>` is a fixed line, `exec "$(dirname "$0")/McpRunJob" "$0"`, that PAServer
runs with `/bin/sh`: the same text always, with nothing of the call in it - the job is
in its `.job`, as ever. If the launcher is not there, the server uploads it as always.

Until 1.0.15 Linux went through a `/bin/sh` script composed by the server —
where the 1.0.15 command injection lived — and Windows through this program:
two writers, two readers, two branches. Since 1.0.16 both systems use the
launcher and **no shell sees anything of the call**. On Linux the
arguments go from the job file to the program's argv untouched; on Windows,
where a program gets one command line, the launcher quotes each one as
Delphi's `ParamStr` reads it (no escapes), so the server refuses before
anything runs an argument `ParamStr` cannot receive - one with a double quote,
or an empty one (`RUN-025`) -, and the launcher checks each one again before it
composes the line (`JOB-012`). On both systems an argument with a line break or
a NUL is refused before anything is uploaded (`RUN-026`): the job file carries
one per line.

## What it does, in order

1. Reads and deletes its `.job` (found from its own name).
2. Writes `___ENV=` as the first line of the output. On Linux it completes the
   graphical environment that is MISSING — `XDG_RUNTIME_DIR`, the session D-Bus,
   `WAYLAND_DISPLAY`, `DISPLAY`, the newest `XAUTHORITY` — from the session of
   the user PAServer runs as (a PAServer running as a service is born without
   them). On Windows it reports the session it runs in (0 = a service, no
   desktop). The server turns that line into `graphicalEnv`.
3. Checks the binary's signature (ELF or MZ): only the program that project
   deployed runs, never a script sitting next to it. On Windows `<Project>` is
   accepted for `<Project>.exe`.
4. Starts it unattended, stdout+stderr into `<job>.out`, stdin from nothing. The output and its
   `.pid` live in `<project folder>.jobs`, the sister folder of the project's, which a Deploy does
   not rewrite (1.35).
5. Leaves a watcher that appends `___RC=<exit code>` when the program ends:
   on Linux a forked child (`fork` + `setsid`), on Windows a copy of itself
   (`<job>.wait.<pid>.exe`, because PAServer deletes `run-<job>.exe` the moment the
   launcher returns). The server sweeps finished watchers.

Nothing is installed on the target. Rebuilding belongs to whoever edits this
source; the copies in `node/` are what the server actually sends.
