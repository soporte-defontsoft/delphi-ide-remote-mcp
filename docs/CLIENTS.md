# Connecting MCP clients

MCP is a standard: **no client-side code is needed**, only configuration. Any
MCP-capable agent can use this server. Two transports:

- **stdio** — the client spawns `DelphiLspMcp.exe` on the same Windows machine.
  Without a credential such a process may only read; to work in a workspace, give
  it that workspace's token in its environment (`DELPHI_MCP_TOKEN`).
- **Streamable HTTP** — the server runs resident on the Windows machine
  (as a Windows Service, `DelphiLspMcp --http 3000`, or `DelphiLspMcp -gui`) and clients
  connect from anywhere (Linux included) with the Bearer token.

For remote use, configure a `[Workspace.<name>]` section in `settings.ini`
next to the exe (see [CONFIGURATION.md](CONFIGURATION.md)): its `Token=` is the credential and its `Roots=`
the jail - nothing is global since v0.98. The listen
port is `[Server] Port` in the same file (default 3000; a `--http <port>`
argument overrides it for that run) — the `3000` in the examples below is
whatever you configured.

Reviewer agents (read but never modify) can be given the workspace's
`ReadOnlyToken=` instead of its full token — same configuration snippets,
different Bearer value. See [CONFIGURATION.md](CONFIGURATION.md).

## Claude Code

```bash
# local (stdio), on the Windows machine:
claude mcp add delphi -e DELPHI_MCP_TOKEN=YOUR_TOKEN -- C:/path/to/DelphiLspMcp.exe

# remote (HTTP), from any machine:
claude mcp add --transport http delphi http://WINDOWS-HOST:3000/mcp \
  --header "Authorization: Bearer YOUR_TOKEN"
```

## Claude Desktop

`claude_desktop_config.json` (Settings > Developer > Edit Config):

```json
{
  "mcpServers": {
    "delphi": {
      "command": "C:\\path\\to\\DelphiLspMcp.exe",
      "env": { "DELPHI_MCP_TOKEN": "YOUR_TOKEN" }
    }
  }
}
```

For remote HTTP, add the server from Settings > Connectors with the URL
`http://WINDOWS-HOST:3000/mcp` (send the Bearer token as a custom header if
your version supports it, or front the server with a reverse proxy that
injects it).

## OpenCode

`opencode.json` (or the global config):

```json
{
  "mcp": {
    "delphi-local": {
      "type": "local",
      "command": ["C:/path/to/DelphiLspMcp.exe"],
      "enabled": true
    },
    "delphi-remote": {
      "type": "remote",
      "url": "http://WINDOWS-HOST:3000/mcp",
      "headers": { "Authorization": "Bearer YOUR_TOKEN" },
      "enabled": true
    }
  }
}
```

(Exact schema may vary between OpenCode versions — check `opencode mcp` docs.)

### Downloading build output through OpenCode (`delphi_fetch`)

Over HTTP, every `delphi_fetch` answer carries a `download` link (`GET /files?path=...`
on the same host, with the same Bearer token) and the response comes with an
`X-File-SHA256` header to verify the bytes. A big file is one `curl`, however
large. The `download` value is a path on the server (`/files?path=...`): put
the origin of your `/mcp` URL in front of it (its `http://` or `https://`, host
and port, + `download`),
never append it to `/mcp`:

```bash
curl -H "Authorization: Bearer YOUR_TOKEN" -o C:/dest/file.zip "http://WINDOWS-HOST:3000<download>"
```

The base64 chunks inline in the tool result remain for small files, or for
clients that have no shell to run `curl` from. Files over 1 MB answer with the
link only at `offset=0` (at a later offset without it, up to 1 MB inline), unless `maxbytes`
from 1 to 1048576 is passed to force chunks from the start.

Recommended flow for binaries: `delphi_build` (the result names the artifact
in `output`) → `delphi_package` (zip, compressed, dcu excluded) →
`delphi_fetch` the zip → `curl` its `download` link.

## Several Delphi servers: one entry per server

A server works with ONE RAD Studio ([CONFIGURATION.md](CONFIGURATION.md#one-server-one-delphi---several-versions-on-one-machine)). Two
versions on one Windows machine are two servers, each one on its own port with
its own tokens - and the same version can also run on SEVERAL machines (13.1 on
the workstation, 13.2 on a VM, 13.2 again on a second VM). The client gets one
entry per server; name each one after its MACHINE and its version, never after
the version alone:

```bash
claude mcp add --transport http delphi-pc-13.1 http://WORKSTATION:3131/mcp \
  --header "Authorization: Bearer TOKEN_OF_THAT_SERVER"
claude mcp add --transport http delphi-pc-12 http://WORKSTATION:3132/mcp \
  --header "Authorization: Bearer TOKEN_OF_THAT_SERVER"
claude mcp add --transport http delphi-vm1-13.2 http://VM1:3131/mcp \
  --header "Authorization: Bearer TOKEN_OF_THAT_SERVER"
```

The entry name is only your label. What each server IS comes from
`delphi_workspace` on it: `activeDelphiName` ("RAD Studio 13"),
`activeDelphiBuild`, `delphiUpdateRequested` and `server.host` (the machine). RAD
Studio 13.1 and 13.2 are both "RAD Studio 13" and BDS 37.0; `delphiUpdateRequested`
is the update the server's operator declares (`[Server] DelphiUpdate=13.2`),
and the build is the exact one (37.0.59082.x here, 37.0.60952.x on the 13.2
VM).

## Any other MCP client (Hermes, custom agents, SDKs)

- **stdio**: spawn `DelphiLspMcp.exe`; JSON-RPC 2.0, one message per line,
  MCP protocols `2026-07-28` and `2025-06-18`. Logs go to stderr, protocol to stdout.
- **HTTP**: POST JSON-RPC to `http://HOST:PORT/mcp` with
  `Authorization: Bearer <token>` and `Accept: application/json, text/event-stream`;
  a `_meta.progressToken` in a `tools/call` gets a `notifications/progress` every
  `[Server] ProgressSeconds` while it runs, as the first events of its answer's stream.
  `initialize` → `notifications/initialized` → `tools/list` / `tools/call`, with the
  session it gives you. Or, in `2026-07-28`, no handshake: each request carries
  `io.modelcontextprotocol/protocolVersion` and `clientCapabilities` in `_meta`, your
  `clientInfo` too (it is your identity), and the headers `MCP-Protocol-Version`,
  `Mcp-Method` and, on what names a tool or resource, `Mcp-Name`.
- **Tasks** (1.39): a `tools/call` in `2026-07-28` over HTTP, from a client that accepts `text/event-stream`, whose
  `clientCapabilities` declare the extension
  `io.modelcontextprotocol/tasks` is answered with a task when it is still running after `[Server] TaskSeconds`
  (`resultType: "task"`); ask for its result with `tasks/get`. The capabilities of EACH request decide: a client that
  does not declare it, one with a session, or stdio, gets its whole answer when the call ends, as always. Measured:
  Claude Code uses them (2.1.358; its desktop app offers them in every call); opencode 2.6.7 and Hermes do not declare
  them and notice nothing.
  `delphi_desktop` and `delphi_adb` always answer in the call: each gesture depends on what the one before showed.

Three things a client may expect and this server does not do: closing the response
stream of a call, a `notifications/cancelled` or a `tasks/cancel` for it, does not stop the tool - it runs
to its end, and an answer its client did not get goes to that agent's mailbox
(`SYS-041`, read with `delphi_messages`); there are no resource
subscriptions; and the `sessions` that `delphi_workspace` reports count only the clients
that used `initialize` (a `2026-07-28` request has no session).

What this server offers is TOOLS. `prompts/list` has one prompt, `vault`, and only where
a workspace declares a vault; `resources/list` is empty. When a client shows tools called
`get_prompt`, `list_prompts`, `list_resources` or `read_resource`, they are that client's
own bridge to `prompts/*` and `resources/*`, not tools of this server: `delphi_help`
lists the server's.

The test batteries under `tests/python/` are minimal working MCP clients in plain
Python stdlib — use them as reference implementations for both transports.
