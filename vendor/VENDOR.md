Vendored from https://github.com/gdksoftware/delphi-mcp-server
Upstream commit: 4e98e3b032d5df57cd8f78450f4442e9189e26df
License: MIT (see LICENSE)
Local changes (each marked "[local change]" in the code, most with its date):
- Example .dpr/.dproj removed; example tools not referenced by our server.
- src/Core/MCPServer.Logger.pas: secret values ("password", "passkey",
  "passfile", "token") masked in logged request bodies (MaskSecretValues);
  console output that fails (stderr closed, no console) switches console
  logging off instead of crashing; the log file is flushed after every line.
- src/Core/MCPServer.Registration.pas: an unknown resource URI raises
  ERecursoNoExiste (-32002); messages from the host's catalog (Lsp.Texts).
- src/Core/MCPServer.Settings.pas: MachineName, reported as serverInfo.host.
- src/Managers/MCPServer.CoreManager.pas: hooks for the host's
  "instructions" and "prompts" capability; the session id is local to each
  initialize (a shared field gave two concurrent clients the same id);
  clientInfo read only as an object, its name through the shared text
  reader; the client name bound to the new session and thread
  (Lsp.Identidad); serverInfo.host; server/discover (protocol 2026-07-28),
  with one composer of capabilities, serverInfo and instructions for it and
  initialize.
- src/Managers/MCPServer.ResourcesManager.pas: resources/read reads "uri"
  through the shared text reader and refuses a missing, null or non-text
  one; an unknown URI is -32002, not a success with the error inside.
- src/Managers/MCPServer.ToolsManager.pas: host callbacks around every tool -
  ToolGate (one entry gate before any tool runs; the policy lives host-side,
  Lsp.Guard), ResultFilter (rewrites every textual result and denial:
  virtual drive units), ResultWrapper (the text plus attached images as a
  content array), ListFilter (hides tools from tools/list; they stay
  callable), ToolDecorator (annotations, _meta); one outcome reader (the
  label that opens a message, or a JSON object's "error"); structuredContent
  with {ok, code} (a JSON result becomes it, and its text gets the same
  additions at the end of the object, so the two are equal - the spec's
  backwards-compatible copy, which a client may drop; prose publishes none
  except on failure; jail answers are always DENIED); malformed or non-object
  "arguments" refused naming what arrived; a caller's EArgumentException
  returned as a refusal, other exceptions wrapped keeping their own outcome;
  messages from the catalog; CallEnded, run when every tools/call ends
  whatever happens to it (1.29.1: the host empties its registry of
  operations in course, Lsp.EnCurso).
- src/Protocol/MCPServer.JsonRpcProcessor.pas: error codes chosen by the
  exception's class (EMetodoNoExiste -32601, ERecursoNoExiste -32002), never
  by its text; ErrorParaElCuerpo (the error for a raw body, with its own id)
  and NoSeContesta (one rule for "no reply": notifications and client
  responses), shared by HTTP and stdio; bad requests sorted into -32700 and
  -32600 with their label; a non-integer numeric id no longer raises; a
  request whose method returns nothing gets "result": {}; messages from the
  catalog; protocol 2026-07-28: LeeModerna (one reader of the _meta), version
  and required fields judged for both transports, and AnotaModerno (resultType,
  serverInfo and the cache hints of each result); 1.29.1: every tools/call
  runs through the host's Lsp.Progreso.ConLatido (in flight with its id,
  session and declared agent; a heartbeat when it carries a
  _meta.progressToken), its answer goes to the agent's
  mailbox when its client stopped waiting, and a notifications/cancelled is
  handed to the host (AtiendeCancelaciones).
- src/Protocol/MCPServer.Schema.Generator.pas: GetPropertyJsonName (trailing
  underscores stripped: ClassName_ publishes as classname) and
  IsRequiredProperty public, and a property is required only with
  [Required] (upstream made every parameter mandatory); [SchemaDefault]
  emitted typed; integers published as "integer" with "minimum": 0, as the
  binder takes them; AceptaJsonComoTexto, the one reader of [JsonComoTexto]:
  such a string parameter is published as an array of objects (its text form
  is still accepted); PublicaComoNumero, the one reader of [NumeroComoTexto]:
  a string parameter that is a number by contract (a coordinate, a count of
  lines) is published as "number", and the binder takes the number or its
  text (1.29.1: a client that validates refused 152 for a string).
- src/Protocol/MCPServer.Serializer.pas: NormalizeKey, MotivoEntero and
  MotivoBooleano public (one integer and one boolean rule, also for values
  inside a parameter); an unknown parameter reported with the published
  names, and every unknown parameter of the call named at once (the first
  one as before, the others after it); a missing or null [Required]
  parameter refused by its name; a JSON
  object or array for a string parameter refused unless [JsonComoTexto];
  null means "not provided"; unparsable numbers and booleans refused
  instead of turned into 0/False; a [NumeroComoTexto] text goes through the
  same integer rule (signed for CON_SIGNO) and is stored in its canonical
  form (1.29.3: 10.0 reached a tool as text and was read as -1); messages
  from the catalog.
- src/Protocol/MCPServer.Types.pas: RequiredAttribute (parameters are
  optional by default), SchemaDefaultAttribute, BearerToken, the one
  reader of a Bearer header (scheme case-insensitive), and the version and
  _meta keys of protocol 2026-07-28.
- src/Server/MCPServer.IdHTTPServer.pas: USE_TAURUS_TLS disabled (standard
  Indy SSL, no TaurusTLS dependency; SSL off by default); two-tier Bearer
  auth (AuthToken read-write, ReadOnlyToken, AnonymousReadOnly; with any
  token configured everything else gets 401; OPTIONS exempt; OnAccessLevel
  on every request) or the host's OnAuthorize, which knows the per-workspace
  tokens; the Bearer scheme accepted (HandleParseAuthentication); a JSON 401
  with a hint; BindIP; a port that cannot be bound is named, in an exception
  of its own (EMCPPortTaken); FilesRoute /
  OnFileRequest for direct downloads behind the same gate; session ids
  checked against the host's registry (an unknown, expired or evicted id
  gets 404 -32001 with the request's id, on POST and GET); the handshake
  recognized by its "method"; the client name bound to the new session; one
  helper that announces the session id; body-less responses with
  ContentLength 0; 202 by the processor's NoSeContesta; a GET for an SSE
  stream gets 405; request bodies logged masked; the thread runs as the
  session's identity; a request of protocol 2026-07-28 skips the session
  gate, has its headers judged (Mcp-Name in Base64 too), runs as the name it
  carries and gets a JSON answer with the status the revision names. 1.29.1:
  to a client that accepts text/event-stream, a long call's first heartbeat
  opens its answer as a chunked SSE stream with the answer as its last event
  (TStreamSse, one SSE event composer); an answer it cannot write goes to the
  agent's mailbox, once; a notifications/cancelled is handed to the host in
  the 202 branch. 1.39: a request that offers the tasks extension can be
  answered before its tool ends (TStreamSse.Contesta, from the heartbeat's
  thread), and its stream closes the connection. It uses the host units
  Lsp.Base64, Lsp.Identidad,
  Lsp.Texts, Lsp.Settings and Lsp.Progreso.
- src/Server/MCPServer.StdioTransport.pas: stdin and stdout set to UTF-8
  (accents arrived as mojibake); lines logged masked; error responses with
  the request's id and a labelled message; 1.29.1: a long call's heartbeat
  is one more line of stdout, and stdin is read by a thread of its own - a
  notifications/cancelled is handed to the host as it arrives, everything
  else is queued in order for the transport.
- src/Tools/MCPServer.Tool.Base.pas (marked "LOCAL PATCH"): IMCPToolParams
  (ParamsClass), so the host's gate reads the attributes of a tool's
  parameter class.
