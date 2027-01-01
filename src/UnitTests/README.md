# `src/UnitTests/` — the engine's DUnitX suite

`LspUnitTests.dproj` is a DUnitX console runner (born with
`delphi_create kind=project-test` on 2026-09-24) with one fixture per engine
area:

| Fixture | What it pins down |
|---|---|
| `LspTests.Encodings` | The ONE encoding detector of `Lsp.Patch` and its inverses (`Lsp.Codificacion`): UTF-8 with and without BOM, ANSI (the fixture pins page 1252; 1251, 1253 and 932 are measured through `UsaPaginaAnsi`), UTF-16 LE/BE and UTF-32 LE/BE by BOM (a UTF-32 file is never taken for UTF-16), the round trip of every kind, `EncKindOf(EncName(k)) = k`, the BOM lengths, what ANSI refuses, `Measure` on UTF-16, and the "is this text at all" rule (a NUL byte, never for UTF-16). |
| `LspTests.DesignerBin` | The shape of a designer file (text, raw TPF0, resource-wrapped binary), the RTL round trip text -> binary -> text, accents as `#NNN`, what falls outside ANSI, a damaged binary. |
| `LspTests.Dproj` | The build-hazard scan: a clean project, a build event, the same event ignored on request, an empty event, an `Exec` task that stays a hazard whatever is ignored. |
| `LspTests.GitArgs` | The git argument splitter (`TrocearArgs`, the Windows CRT rules) and its inverse (`EnComillas`): what the gate validates is exactly what git receives; and the judge of what a Delphi program receives by `ParamStr` (`LlegaAParamStr`). |
| `LspTests.Images` | The captures: the frame token and its inverse, the inline delivery, the reason a screenshot did not happen (`MotivoSinCaptura`). |
| `LspTests.Mensajes` | The message catalog: every tag, the outcome a message declares, `MsgEnvuelve` (a cause that already declares one passes through) and the readers of the result. |
| `LspTests.Pascal` | The Pascal lexer: directives that are real (never inside a comment or a string), and a brace comment with another brace inside; and the one grammar of a string that names code against one that is prose (`CadenaQueNombra`, what decides whether a rename lists a string for you to look at, `RENAME-051`). |
| `LspTests.Foto` | The undo of every all-or-nothing write (`TFotoDeFicheros`): it puts back what the operation wrote, never overwrites or deletes what someone else changed afterwards, and deletes a file the operation created. The runner gives itself a jail (its own folder) when nobody gives it one, so the undo is measured wherever it runs. |
| `LspTests.Log` | The bounded line buffer shared by the log on disk and the tray window (`TBuzonDeLineas`): it stops at `LOG_BUF_CAP`, counts what did not fit and says it once, last, when collected; lines that could not be written go back in front of the newer ones. |
| `LspTests.Motor` | The DelphiLSP engines: how one stops with another alive, and the settings made from a `.dproj`; the environment a child gets (one value per name); and the containers' slots: one run after another reuses its slot, two alive take two, a stage left behind retires its slot, one another process holds is not taken. |
| `LspTests.Rutas` | The jail's path rules: its readers, the gates for reading and for writing, the form a place was declared in, the sweep of the output masker, the profile asked of the list, a move as an operator does it. |
| `LspTests.RutasOrdinal` | Paths compared as the disk compares them, with NTFS as the judge: two names it treats as different entries are never taken for the same one. |
| `LspTests.LetrasDeRed` | The network drive letters the server connects for itself, on a simulated machine; the final backslash of a root; the cleaning of a temporary folder. |
| `LspTests.Docs` | The installed help (`delphi_docs`): found through the IDE's own list and read in place. |
| `LspTests.DesignerMetaGen` | The generator of the designer tables: its preprocessor, its declarations reader and the reader of classes. |
| `LspTests.DesignerEdit` | `insert`, `set` and `delete` on text alone: the impact analysis, the delete and rename plans and the writers of the format. |
| `LspTests.FormRender` | What launches nothing of the renderers: the reader as the inverse of `FormRenderProtocolo.inc`, the composed command line and the non-visual criterion. |
| `LspTests.Regex` | The agent's regular expressions: an engine that gives up is not "no match". |
| `LspTests.AtomosRtl` | The global atoms a killed VCL/FMX process leaves behind: those are removed, and those of a live process stay. |
| `LspTests.Vigia` | The watcher of a registry key, the judge of "the IDE's configuration changed", on a test key of its own - also one that does not exist yet (its birth is a change) or is deleted and created again. |
| `LspTests.ReclamaArbol` | A folder a test left closed in the server's house: reclaimed only there, as one object, and then deleted. |
| `LspTests.RestauraEnlaceDuro` | The undo of a path too long for a temporary beside it: it refuses a hard link instead of writing in place. |
| `LspTests.Huella` | The disk fingerprint of a file (size and write time), one reader and one composer: a link gives what is behind it, a broken link is not asked, a folder and a missing file; it plants a symbolic link, so it runs in the direct pass only. |
| `LspTests.Teclas` | The keys `delphi_desktop` takes by name, written once in the catalog and judged by the Windows node's own function; and the numbers in the node's messages, with a dot in any regional setting. |
| `LspTests.LoConocido` | The rule of the writer: before it replaces, deletes or moves a file, the disk has to hold the version the call knows; a save by another process between the snapshot and a write, or between two steps, is never written over, the undo leaves it and the answer names it. |
| `LspTests.Procesos` | The programs the server starts: one stopped because its time ran out says so (`SYS-049`), and one that ends on its own does not. |

It links the engine units from `../Server` (search path) and the vendored MCP
plumbing from `../../vendor`. It does **not** ship. It runs in every regression:
`tests/python/test_engine_dunitx.py` runs its logic fixtures through `delphi_test run`
(in the test container) and the whole suite directly, with the whole repo as
jail, so the tool that runs tests is measured on a real suite each release; what
a machine cannot measure says so (`NOTA no se mide`, `LspTests.Comun.NoSeMide`)
and reaches `run_all`'s notes. By hand: `delphi_test command=run project=<this
.dproj>` with `filter` set to the logic fixtures the battery lists (`PURAS`;
needs `AllowTests=1`), or the whole suite from the IDE.

Adding a fixture: `delphi_create kind=unit` with a `[TestFixture]` class and
`TDUnitX.RegisterTestFixture` in its `initialization`; the battery's minimum
test count only grows.
