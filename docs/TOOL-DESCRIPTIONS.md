# Tool descriptions: what they cost and how they are trimmed

The descriptions of the tools and of their parameters are the contract an agent
reads. They are also the most expensive text this server ships: an MCP client
puts the whole `tools/list` in the model's context at the start of a session,
and the model gets it again on every round of the agent (a model has no memory
between requests). Prompt caching makes the repeats cheaper, but the block keeps
its room in the context window for the whole session - room the agent needs for
code, tool answers and the conversation, and the reason a small local model
fills its window early.

## The budget

`tests/python/test_docs_tokens.py` (T1) keeps `tools/list` under **110,000
characters**, measured on everything a client can be served: every destination
declared (so `delphi_adb`, `delphi_desktop`, `delphi_db` and `delphi_api` are in
it) and a vault (the five `vault_*` tools). Not every client loads its tools on
demand, and one that does not pays for all of them. It was 105,000 until 1.29, which raised it to 110,000
for the new database and API tools, and 1.29.3 raised it again for three small
capabilities agents kept asking for, and 1.32.0 to 120,000 for the commands the
field asked of the designer and the styles: the details of the descriptions are what a
small model needs to get a call right the first time, so a capability that does
not fit raises the budget rather than cutting them. 1.33.0 brought it down to
100,000 once the fourth pass (below) left the list at 96,514: the budget is a
watch, set close to what is served, so that growth is seen. Until 1.38 it was
measured without the vault, whose tools came on top of it unseen (99,995 without
them, 105,217 with them): 110,000 is the first figure that counts them.
Going over it is a decision, not an accident: the battery fails and names the
size. The same battery watches the answers too (one audit line in a clean edit,
the backup path once a day...), because what accumulates round after round is
the conversation, not the fixed block.

## Where the texts live

Every description is a constant in `src/Server/Lsp.Texts.pas`: `SD_...` for a
tool, `SP_...` for a parameter (attached with `[SchemaDescription(SP_...)]`).
`delphi_help command=tool` answers with the same text `tools/list` serves.

One concept, one text. When two tools explain the same thing (the twins
`delphi_edit` / `delphi_textedit` / `delphi_changeset`, the capture tools
`delphi_desktop` / `delphi_adb`), they share the constant, or compose it from a
shared piece (`SP_CAPTURE_OUT_RULE`): two texts of one concept drift, and an
agent reads two different contracts.

## How a description is trimmed (October 2026)

Shorter is only better if the agent still makes the right call. So nothing is
cut by judgement alone: every change is measured against a small model, the
consumer that suffers most from a long list.

1. **The judge.** A small local model behind an OpenAI-compatible API (Qwen3.8
   27B on llama.cpp for the first pass, Qwen3.8 Flash Next for the second, both
   validators of this project's field agent), spoken to the
   way its usual client speaks to it: the same reasoning effort, the same output
   limit, streaming (without streaming, a request the client abandons keeps
   generating and blocks the next ones), and one request at a time when the
   server has one slot.
2. **No MCP in between.** The tool definition comes from this server's own
   `tools/list` and goes in the `tools` field of a chat request, as a client
   would pass it; the model answers with the call it would make, and nobody
   executes it.
3. **One task per concept.** For each tool, short tasks written the way a user
   would ask ("rename UMain.pas to UPrincipal.pas", "the anchor line appears
   twice - change only the second one"), each with a checker of the call:
   the right command, the right parameters, the right values.
4. **Current text against the trimmed one,** the same tasks, three
   repetitions each. A variant goes in only if it does not lose a task the
   current text wins. When the two differ by a single miss, that task is
   repeated five more times on both texts before deciding: one miss in three
   is noise for a model that samples, and a concept that does not get through
   fails again. When the current text fails too, the description is fixed,
   not trimmed: the failure is a concept that does not reach the model.
5. **What a description promises is checked against the engine.** When the
   model's call looks wrong, the real tool is called with it before deciding:
   the measure, not the reading of the description, says whether it was wrong.
6. **The checker is measured too.** Three times a "failure" was the checker's:
   a method's `end;` counted on the wrong line, a valid `fragment` entry, a
   `push -u origin main`. A failing task is read before it is counted.
7. **Applied as measured.** The texts that won go into `Lsp.Texts.pas`
   unchanged, the server is rebuilt, and a script compares what `tools/list`
   now announces with the measured texts, character by character. Then the
   WHOLE suite before the server is deployed (some batteries check that a
   description still says a given thing), `docs/TOOLS.md`
   (`scripts/tools_md.py`), and the server is used for real.

What usually goes: the same idea explained in the description and again in a
parameter, examples beyond the first, history ("measured on..."), error codes
the agent will read in the refusal anyway. What stays: every rule, every
default, every limit, and any sentence a measured task needed.

What the measures taught:

- **A second model before believing the first.** A compact text that one model
  preferred made another one worse at the same task; the longer text stayed
  for that parameter.
- **Saying the concept beats hinting at it.** "Leading indentation may be
  omitted" did not make the model see that two lines differing only in their
  indentation are the same anchor; "it must be UNIQUE in the whole file, and
  indentation does not count" did.
- **Descriptions lie quietly.** Measuring found a description promising a key
  combination the desktop node could not press on Windows (the node has
  learned the letters since), and three commands of `delphi_paserver` that
  required the project's full .dproj path without saying so.
- **The suite guards concepts the bench did not ask about.** Several
  batteries check that a description still says a given thing. One of them
  caught a concept the trimmed text had dropped and no task measured (`type`
  with x,y costs one start of the desktop node, `tap` + `type` two); it went
  back in. The others had only lost their exact words, and their checks now
  look for the concept as it is written today.
- **The words that carry a concept are measured too, not only cut.**
  `delphi_edit`'s `old` says "indentation does not count", which was not
  exact until 1.18.0 (a line matched when it ENDED with the anchor, so an
  anchor with MORE indentation than the line was refused). Three truer
  phrasings were measured against it, eight times each on the three
  hardest tasks, and every one lost a task: with the plain words the model
  sees that two lines differing only in indentation are one anchor and adds
  `occurrence`; with the careful ones it stops doing so. The plain words
  stayed, and in 1.18.0 the engine was made to do what they say - the old
  rule made `occurrence` count other lines than the model did and a batch
  wrote the wrong one (measured).
- **"The answer brings it" is not always redundant.** Naming a field the
  answer carries usually goes (above), but a sentence that tells the model
  what the answer will SAY is what lets it act without looking first:
  without "the answer lists them with their line", asked to delete a
  component, it read the form's tree before deleting (third pass, below).

## The first pass (October 2026)

| `tools/list`, 37 tools, no vault | 1.13.1 | after |
| --- | --- | --- |
| characters | 99,879 | 89,016 (-10.9%) |
| Qwen3.8 tokens of the same JSON | 24,574 | 22,226 (-9.6%) |

Twenty-four tools were trimmed. The largest cuts: `delphi_desktop` -25%,
`delphi_projects` -23%, `delphi_config` -21%, `delphi_symbols` -17%,
`delphi_create` -17%, `delphi_edit` -15%, `delphi_paserver` -15%. No measured
task was lost, and two tools got better: `delphi_config` (33 of 36 calls right
with its old text, 36 of 36 with the new one) and `delphi_paserver` (the
.dproj path above).

Left as they were, and why:

- `delphi_styles`: the trimmed text lost two tasks (a colour, removing a
  property), confirmed with five more repetitions. The current text stays.
- `delphi_edit`'s `edits` parameter keeps its long text (the second model,
  above).
- The LSP tools (`delphi_definition`, `delphi_hover`, `delphi_completion`,
  `delphi_signature`, `delphi_references`), `delphi_read`, `delphi_help`,
  `delphi_package`, `delphi_diagnostics` and `delphi_installs`: each is under
  1,600 characters, little to win for the cost of measuring them.
  `delphi_textedit` only took the texts it shares with its twins (27
  characters more: one concept, one text).

## The second pass (November 2026)

| `tools/list`, 37 tools, no vault | 1.25.1 | after |
| --- | --- | --- |
| characters | 104,840 | 103,949 (-891) |
| margin under the 105,000 budget | 160 | 1,051 |

Seven tools: `delphi_config` (its description and `version`), the `new` that
`delphi_edit`, `delphi_textedit` and `delphi_changeset` share, and the
descriptions of `delphi_changeset`, `delphi_move`, `delphi_test` and
`delphi_build`. What went: the same idea said twice ("Same rule for one-line
and block anchors" after the rule itself), where an IDE dialog lives, a
field the answer names by itself, checks the agent cannot act on. No rule,
limit or default.

Measured with Qwen3.8 Flash Next, the model Hermes ran then, on the one slot it
has: 25 tasks, three times each, with the current text and the trimmed one.
After correcting the checker, 66 of 75 against 63 of 75: three tasks one
miss apart, all against the trim, and two where the checker had lost an
answer. Those five, five more times each: 16 of 25 against 20 of 25, none
lost by the trim. Over the eight runs, `delphi_edit` and `delphi_changeset`
end one call apart (8 against 7, 7 against 6), the single miss of the first
three runs (a call with only the path; `status` before `preview`); the trim
is ahead on the other three.

The checker, measured again, failed twice: a boolean the model sent as
`"True"`, and two calls in one answer, whose arguments were joined into
something that is not JSON. Both texts failed the same two tasks every time:
to set Linux64's SDK the model calls `add-platform` with `sdk`, and to ship
a `.so` it looks first with `view`.

Measured apart, both were the checker again, and one hid a loss. The `.so`
task did not say where the file was, so looking first was sensible: with its
path, 4 of 5 ship it at once. And `add-platform` with `sdk` leaves the SDK set
even on a platform already enabled (measured: `CFG-076` and then `CFG-010`),
so it does the job; with a checker that takes it, the trim had dropped that
task from 3 of 5 to 2 of 18. What it had dropped was "enable or disable a
platform in the .dproj" from `add-platform`: with that phrase back, 9 of 18,
and the other ten tasks of `delphi_config` stay where they were (28 and 29 of
33).

## The third pass (November 2026)

Three actions of the review of the tool surface: does the whole list make a
small model choose worse, trim the `command` of `delphi_designer` and of
`delphi_paserver`, and take `createunit` out of `delphi_edit`. Qwen3.8 Flash
Next on its one slot, the definitions as this server's `tools/list` gives
them, the first call judged and nobody executing it.

**The whole list does not make the choice worse.** 22 tasks as a user would
ask them (11 reading, 11 writing), three times each, with the `tools/list`
of each profile:

| Profile | Tools | Prompt tokens | Reading, right at the first call | Writing, right at the first call | A wrong tool |
| --- | --- | --- | --- | --- | --- |
| full | 37 | ~25,600 | 32/33 | 19/33 | 0 |
| coder | 34 | ~23,000 | 30/33 | 18/33 | 0 |
| reader | 19 | ~6,500 | 30/33 | - | 0 |

Every first call that was not the task's tool was a look first:
`delphi_read` before an edit (its `old` is copied from a read),
`delphi_workspace` (its description says to call it first), a search for
the text to change. A smaller profile buys room in the context, not a
better choice.

**Both trims lost.** `delphi_designer.command`, 3,024 characters to 2,131:
40 of 45 tasks right with the current text, 31 with the trim (it looked at
the tree first, and two inserts came without `component`).
`delphi_paserver.command`, 2,075 to 1,552: 36 of 39 against 33. A gentle
trim that only took out the names of fields the answer brings and a rule
its parameter already states (365 and 276 characters) lost too, over three
runs and five more: a delete 2 of 8 against 6, a rename 6 against 8, a
`remove-profile` 6 against 8. No miss was a wrong action - every one was a
look first (`tree`, `get`, `platforms`, `profiles`) - and what had let the
model act without looking were the sentences that say what the answer will
bring ("the answer lists them with their line", "the answer says where").
Both texts stay as they were.

**`createunit` went.** Offered `delphi_edit` and `delphi_create` together
and asked to create a unit, the model chose `delphi_create` 12 times out of
12 with `createunit` there, and 12 out of 12 without it; Hermes had called
`createunit` 38 times against 257 `delphi_create kind=unit`. Its one thing
of its own, `eol`, moved to `delphi_create`, and so did saying the encoding
a unit is born in.

## The fourth pass (December 2026)

`tools/list` from 116,321 characters to 96,514 on the bench (39 tools, no
vault): 17% less; 97,384 once a review gave back what the trim had lost
(below). The bench changed: the first call alone said which tool a model picks,
not whether it gets the job done. Now each attempt runs: the tool list as
functions and the server's instructions as the system prompt, sent raw to a
local model (no agent harness), every call it makes executed by a test server
on a fresh copy of a fixture, up to four turns. What has no real target here
(a device, a PAServer, a database, an API) is answered by a simulator in the
shape the server answers. Each call is judged twice: by the server (was it
valid?) and by the task (was it the call that does the job?). 149 tasks over
the 39 tools.

The criterion: right, with the least reasoning. `tools/list` comes from the
prompt cache (24,054 of 24,113 prompt tokens in a measured request), so what
a shorter list buys is paid back if the model thinks longer: hits first, then
output tokens per hit, then turns per hit. And not uniform: short where a
simple tool holds, more words where a model got lost.

A first round of trims by six reviewers kept what held and gave back ten
that lost. A second, in telegram style, kept by a guard every parameter name;
tested tool by tool, five attempts per task, it
held everywhere but `delphi_workspace`, whose short text made the model look
before acting in 54 more attempts: it keeps its fuller text. Where tasks
still failed, eight descriptions say more (+909 characters): what the server
does so the model need not look first, and the step the model missed. On the
23 tasks that failed most, 71 of 115 attempts became 85, with no loss on the
17 that already passed.

The whole bench, old list against new, each task twice, on two models:

| Model | Hits | Output tokens per hit | Turns per hit | Seconds per attempt | Invented in calls |
| --- | --- | --- | --- | --- | --- |
| `qwen4-35b-a3b-nvfp4` | 88.9% -> 89.6% | 1,321 -> 1,370 | 2.50 -> 2.57 | 8.8 -> 8.9 | 6 of 870 -> 0 of 901 |
| `qwen3.8-flash-next-unsloth-ud-q4_k_xl` | 89.9% -> 92.3% | 441 -> 354 | 2.28 -> 2.13 | 7.9 -> 6.7 | 2 of 683 -> 0 of 629 |

The first model's extra tokens sit in six long answers (over 8,000 tokens;
without the five longest attempts it spends 1% fewer). "Invented" is every
call checked against the schema it was given: a tool, a parameter or a
command that does not exist, a null value, a call with dozens of parameters,
arguments that are not JSON. The old list's were parameters
`delphi_workspace` does not take and `delphi_designer command=view`.

The guard was meant to keep every message code, number and negation too, and
it did not: measured afterwards, 24 codes left 12 descriptions (their refusals
still carry them) and 7 numbers went. The bench could not see it - those are
the rarer calls - so every changed text was read against the code: 13 facts
an agent needs had gone (the project listed in `RemoteRunProjects` for a
Deploy, `AdbAllowedDevices`, what `set-property` refuses, who converts with
`frame`, the shape of `repos`, where a build's binary is...). They are back,
in as few words as keep them exact. Reading missed one: the directed test of
1.33.0 found a model that did not know what `requested` was in the answer of
`delphi_installs` - the trim had taken it and `requestedUpdate` out. Measured
afterwards, mechanically: every name and code each description had in 1.32.0
and lacks now. The rest are codes and numbers the answers carry, fields that
name themselves, or facts another text of the same tool says.

Tried and given back: saying more about `add-deployfile` (+85 characters),
for the one task worse with the new list on the first model alone (ship
`config.ini` with the executable: 5 of 6 against 2 of 10; even on the second
model). Over every `delphi_config` task it went from 33 of 44 to 27 of 44.

Seven tasks still fail on both models. Two run out of the four turns while
the model looks first (with six turns, 0 of 5 became 5 of 5 and 3 of 5 became
5 of 5); one is the bench's checker (the model reads the file and answers
right, which is cheaper than the tool the task named); editing a file and
committing it took four calls with no turn to spare, and since 1.33.0
`delphi_git commit` takes `paths`. What the bench does not say: the
requests reached the model with a median context of 51K tokens and never
above 93K, so it measures nothing about long contexts.
