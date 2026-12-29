# `node/` — the compiled desktop nodes, ready to travel

> **These binaries do not work on their own.** Both of them require a key that
> the MCP server passes when it calls them; run one by hand and it prints what
> it is and exits without capturing or pressing anything. They are the server's
> arms, not a standalone screenshot tool. (It is a latch, not a lock: the node
> runs as the same user who could execute it and the key ships inside the
> binary — it stops accidents and stray scripts, not a determined local user.)

`McpDesktopNode` is the **compiled Linux64 binary** of the desktop node and `McpDesktopNode.exe` the Win64 one - the target gets the one that fits its PAServer profile
(sources, in the source repository: [`src/DesktopNode/`](https://github.com/soporte-defontsoft/delphi-ide-remote-mcp/tree/main/src/DesktopNode)). `McpRunJob` and `McpRunJob.exe` are the **native launcher** for Linux and Windows targets (one source, in the source repository: [`src/RunJob/`](https://github.com/soporte-defontsoft/delphi-ide-remote-mcp/tree/main/src/RunJob)): PAServer starts an uploaded file only without arguments and waits for it, so for every remote execution - `remote-run` and every desktop gesture - the server sends this program as `run-<job>` next to a job file (binary, output, how long to wait, then one argument per line); it completes the graphical environment when missing, checks the binary is native, starts it unattended with the arguments as argv (on Windows, quoted as Delphi's `ParamStr` reads them: `RUN-025`), leaves a watcher that writes the exit code, and returns when the program ends or that time is over. On Linux it stays in the node's folder, and a fixed line of shell that carries nothing of the call starts it there. It ships in
every release zip and next to the server exe in a deployment, and you never
touch it by hand:

- With `delphi_desktop` and `project` empty (the normal case), the server
  **pushes the right binary to each target on first use** and stamps
  `node.ver` (its SHA-256, and on Linux the launcher's too) next to it.
- On every later session the stamp is compared **once per profile**; when this
  file changes (a server upgrade), the target heals itself on its next
  gesture — measured: 3.0 s for a gesture that also updated the node, 1.4 s
  warm.

On Linux, GNOME and KDE Plasma targets; on Windows the PAServer must run inside the
user's session. Rebuilding belongs to whoever edits the sources — `BuildGroup.bat
quiet build Release` compiles the four (two projects, each for Linux and for Windows) and copies them here.
None of the four is versioned (since 2026-09-24): they are build output, and
`tests/python/release_check.py` refuses to package one that is missing or older than
its sources, so a release always carries binaries of the code it publishes. It
also refuses one that carries the Windows user name of the machine that built
it: the Linux linker records the path of its temporary file, so `BuildGroup.bat`
builds with a temporary folder of its own (`tmp\` of the repository).
