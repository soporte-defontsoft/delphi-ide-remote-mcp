# This repository is worked THROUGH its own MCP server

**Hard rule (David, 2026-09-20).** When working on this repo, an agent reads,
searches, edits, configures, builds and versions **through the `delphi_*` MCP
tools** — not through the generic file/shell tools — even when it happens to be
running on the very Windows machine that hosts Delphi and the server.

**Why.** The only real test of this product is being used as a client. On
2026-09-20 v1.0.0-beta shipped with `delphi_read` (the most used tool here),
`delphi_help` (the first call the manual tells an agent to make) and
`delphi_git status` answering `{"ok": true}` and **not one line of content** to
any MCP client that understands `structuredContent`. The suite was green: 51
batteries, 1293 checks, 0 failures — they speak the raw protocol and read
`content`, so not one of them could see it. Using the server as an agent found
it in the first call.

## Survey the landscape first (David, 2026-09-20)

One act, four questions - and a fifth, a sixth and a seventh before any of it turns into
code, and an eighth that asks whether it is worth writing at all. You
look at the landscape once - the one there is today AND the one this code
will have tomorrow - and while you are there you ask the four:

**1. Landscape before TOUCHING** — where else does this live? You do not fix
where you happen to be looking; you fix where the rule lives. If there is a
single central point, patching an edge *hides* the bug: the symptom goes and
the cause stays, now with nobody looking for it.

**2. Landscape to see if it ALREADY EXISTS** — is there something similar,
usable or adaptable? Often the answer is a *parameter* on what exists, not a
sibling. That reduces code and centralises the problems.

**3. Landscape to COUNT** - how many times is this already written? Twice
is a helper with parameters: reusable, extendable, central, and a bug fixed
there is fixed in every caller at once. For configuration and jail
decisions, ONE reader from the very first copy: several readers of the same
setting are several doors. Measured 2026-09-25: 18 hand-written copies of
"the active workspace's field, else the global" - a new key with its
workspace half forgotten would have fallen back to the global SILENTLY.

**4. The FUTURE landscape** - who will need this next? Design it so the
next caller is one line, not a copy: the next tool that captures, the next
key of a workspace, the next format. Measured 2026-09-25, three times in one
afternoon: the inline screenshot first went into `delphi_desktop`'s own
`Execute` while `delphi_adb` also captures; base64 was validated inside
`delphi_upload` while `delphi_fetch` encoded on its own; the capture
recognizer knew `desktop` and Android captures kept piling up. Each became
one helper (`DeliverCapture` / `AttachImage`, `Lsp.Base64`,
`CAPTURE_SUB_*` shared by namer and reader), and the next tool that
captures now calls it.

**5. Theories are measured first** (David, 2026-09-29) - a diagnosis is a
theory until it is measured. Reproducing the failure says it exists; a fix
that makes it go away says something the fix touches matters; neither says
WHY. Before code changes for a cause, measure the cause itself and rule out
the other suspects by name. Measured that day: `delphi_delete` of a project's
folder answered FILE-036 after one hover. The theory - "the engine holds the
project root open" - went into four units before anybody had looked at what
the engine held. David asked whether the diagnosis was certain, and whether
it was not one of OUR tools. Three probes, forty minutes: launched by hand,
the engine does NOT hold the root it is given; it changes its own current
directory to the folder of the project's main source when it loads the
project settings, and Windows will not rename the current directory of a
live process; of ten of our tools, the seven that do not start the engine
leave the folder free. The idea of the fix stood - by luck, not by method -
and its first version did not: three reviewers before the tag, and a probe
for each of their theories, showed that it hung the server when two engines
started together, stopped the engines behind a junction that was not
moving, and released by the wrong folder. And the probe is measured too:
the first matrix showed an empty column because it compared a short path
with a long one, and a check that claimed to measure a cleanup passed with
the cleanup taken out.

**6. What can be measured is not hard-coded** (David, 2026-10-09) - what a
real judge can answer is asked of that judge, never imitated with a list, a
regex or a grammar of our own. What the SOURCE says comes from the table
generated from the source; what an installed class DOES comes from the class
loaded; what the IDE, the compiler, git or Windows say comes from them -
their parser, their output, their API, their registry. Only where there is
no judge (where to insert in a .pas, a house policy) is a grammar of our own
right, and then it is ONE, named, declared as such and watched by
`test_paisaje`. A list that imitates the judge is debt: it is declared and
it can only shrink. It is point 5's sibling: that one says code does not
change for a cause nobody measured; this one, that no code is written to
stand in for a measurement that can be made. Measured twice in two days:

- 2026-10-08: a small model put a `//` comment in a `.fmx`. `delphi_edit`
  wrote it, `delphi_designer lint` answered CLEAN - its checks were text and
  tables of our own - and only the IDE's parser, which `preview` runs,
  refused the form ("Identifier expected on line 2", DSGN-061). The server
  already called that parser to read a form; nobody asked it before writing
  one.
- 2026-10-09: the server read and wrote "ANSI" as CP1252, hard-coded, while
  the compiler and the IDE read a source without a BOM in the machine's ANSI
  code page (or the project's `DCC_CodePage`) - and two other places in the
  server already used the machine's page. On this machine both are 1252, so
  nothing failed; on a Russian, Greek or Polish Windows the accents of every
  such source would be read and written in the wrong page, the very thing
  this server exists to prevent.

So, before writing a rule of our own: name the judge that would make it
unnecessary, or say there is none.

**7. What already worked is measured too** (David, 2026-11-07) - a fix
comes with its red (the failure) and its green (the fix), and neither says
anything about what worked before it. When a rule is added to or tightened
in a shared helper, list EVERY caller and tell apart what the agent names
from what the server does on its own; every path that already existed
needs a battery that walks it; and nothing reaches production on the
batteries of the point alone - the whole regression goes first. Measured
that morning: the reserved name of the desktop node (PAS-074) went into
the judge every door to paclient asks, and the server's own node was one
of those doors. Deployed after three batteries, it took the remote desktop
away from another agent within minutes; no battery ran `delphi_desktop`
through a profile. Point 5's sibling: that one measures the cause of a
failure, this one measures what the change did to everything else.

**8. Is it worth it?** (David, 2026-12-21) - the seven above say HOW to fix
well; this one asks WHETHER to fix, and how far. A deterministic reproduction
proves that a problem exists; it does not decide its priority. Before any new
defensive mechanism, weigh it out loud: how likely it is in normal use, how
bad the consequence, whose responsibility it is to avoid it, how much
complexity the fix adds, how many existing paths it changes, what regression
risk it brings, whether documenting the limit is enough, and whether it is a
protection to fix a problem that another protection created. If closing a
very unlikely race means redesigning a large part of the server, the balance
of benefit, complexity and risk goes to David first.

Whose job is what. The server owns its roots and permissions, the
coordination of its own agents and operations, the integrity of ITS writes,
recovery from ITS failures, the truth of its diagnostics and guarantees, and
a REASONABLE detection of outside changes. The operator, an engineer in
charge of his own environment, owns the coordination of independent outside
processes, deliberate simultaneous edits, the configuration of the
environment, backups and version control, and the consequences of using
internal test mechanisms in production. No absolute transactional isolation
against every outside process is pursued. An operator can open two Delphis
on the same machine and touch the same file: that is his responsibility, not
the server's. The product exists to help the agents - to let them work on
Delphi autonomously, effectively and safely, protecting the code above all
from the agents' own mistakes - and that is where the effort goes, not into
protecting the server from the operator. In David's words: *"we have to
focus more on helping the agents than on protecting ourselves from the
operator"*. And the other half of the line: just as Delphi's own Save never
writes something other than what you see, nor says it saved when it did not,
an operation of the server never destroys what it did not write, nor answers
something that is not true.

A finding is properly handled by any justified decision: FIX, WHEN SEEN,
DOC, ACCEPTED RISK or BY DESIGN - the last two are legitimate engineering
decisions, closed unless new evidence changes them. And simplicity is
quality too: redundant protections, needless abstractions, internal states
that are hard to reason about, defensive code growing out of proportion,
batteries that cost more to keep than what they check, and fixes that touch
many callers for purely theoretical cases are engineering defects. The rigour
of the batteries, the regression and the release ritual does not change.

**What a reviewer finds by reading becomes code only if it breaks a project,
gives an untrue answer, or has happened to somebody** (David, 2026-12-22). The
rest is written down (WHEN SEEN) and left there. And it is reproduced first: a
reviewer's cause is a theory too (point 5). A hole in the jail is always ours,
however unlikely. Measured the night before: a reading of the whole source gave
about 50 findings and 25 became code, none from a real case; several needed a
second fix, one of our own protections refused to create files on a network
drive, and what agents do meet - a method that could not be renamed because a
button carries that text - had stayed on the list. The same day a finding that
blocked the release turned out false when the compiler was asked, and asking it
found a real hole in the build gate.

This is NOT a lower bar for quality. Inside the server's responsibilities -
the jail, the integrity of its writes, its recovery, the truth of what it
says - the bar stays exactly where it was, and a finding there is fixed;
weighing it decides HOW, and a fix that would need a large redesign goes to
David as a balance, never quietly to ACCEPTED RISK. What this point draws is
the LINE: where the server's responsibilities end and the operator's begin.
In David's words: *"we are not talking about lowering the quality of the
product, simply about where the limit of our responsibilities and the
operator's is"*.

Kept in full, always: the rigour of code reviews; measuring before fixing;
the regression and the release controls; the integrity of the server's own
operations; security, permissions and the isolation of the workspaces; docs,
code and behaviour agreeing; truthful diagnostics; architectural quality and
maintenance discipline. Proportion decides WHICH responsibilities the
product takes on and what the mechanisms that cover them may cost; once a
responsibility is the server's, the bar for meeting it is untouched. This
point NEVER justifies the server's own defects, known regressions,
insufficient tests, misleading diagnostics, architectural shortcuts, a broken
documented guarantee, or moving onto the operator a problem the server
caused. Overengineering is a quality problem too and is weighed as one: the
aim is the highest standard inside a correctly drawn scope of
responsibility. A session that reads this point as permission to do less has
read it wrong (David's clarification, verbatim, leads
`decisions/directriz-proporcionalidad.md` in the vault).

Measured from 1.36.0 to 1.36.2: four audit rounds (D02/D03, E01, H1,
K01-K04) were variants of ONE fact - another process saving the same file
within the milliseconds of an operation - and each got its own seam, its own
special case and its own battery: six test pause points in the shipped
binary and 25 `Anota`/`Vigila`/`Restaura` calls across six units, while
each audit found the next variant. In two of them (H1, K03) what destroyed
the human's work was our own undo, a protection. No incident from real use
was ever recorded. Point 1 already pointed at one place, the writer, instead
of one mechanism per variant; this point is what would have asked, at the
second round, whether the third was worth it. In David's words: *"we do not
want developing the MCP to become an endless search for the most unlikely
race still left"* - it grows in what gives the Delphi developer value: code
intelligence, the designer, editing, building, debugging, tests, deployment
and the autonomy of the agents. When in doubt, judgment and proportion. Full
text: `decisions/directriz-proporcionalidad.md` of this project in the vault.

In David's words: *"knowing how to write code is one thing, and knowing
how to program is another"* - writing code solves today's line; programming leaves
tomorrow's line somewhere to land.

The practical part: **the same search answers the first four.** Search for what the
function DOES, not for what you would call it, and that one pass turns up the
other places the rule lives AND the function you were about to duplicate.
Measured: searching for where paths were canonicalised turned up
`LongCanonical` — exactly what was being rewritten from scratch 800 lines
below it, in the same unit.

They are not style. Measured here on 2026-09-20, all three the same shape:

- A drive-letter leak was patched at ONE emitter instead of at the single
  outbound masker. It stayed alive in eight other tools and an auditor found
  it hours later.
- A jail fix changed how roots are canonicalised without checking the other
  sites that canonicalise. Two forms then coexisted, the "is this the root?"
  comparison stopped matching, and the workspace root became **deletable**.
- The `occurrence` bug lived in two twins (`delphi_edit` / `delphi_textedit`)
  and a third door (block anchors). Fixing one left two.

And the counterpart, which is what the rules buy: of the 32 sites of one
directory-creation race, only ONE had ever shown up in a battery. The other 31
were waiting for two agents to coincide. Asking "where else does this live?"
is how you fix the bugs that have not happened yet.

The corollary: **a shared helper is also where the NEXT feature of the same
family lands.** `AplicaTanda` is the example — the two things still pending
for batches now have one place to be written instead of two.

## Nothing outside the workspace is ever written (David, 2026-09-25)

**Hard rule.** No tool creates, modifies, moves, renames, overwrites or
deletes anything outside the session's write roots - not directly, not
through a junction or a symlink, not as a side effect of an RTL call.
`ReadOnlyRoots` and everything outside `Roots` are read-only, full stop.
To bring something in from outside there is ONE way: `copy`, which copies
only what the session can read. `move` only moves inside the workspace.

**The proof that it needs a hard rule.** From v0.16 to 2026-09-25,
`delphi_move` of a folder called `TDirectory.Move`. The gate checked the two
paths it was given; the RTL then walked every junction inside the folder,
copied the files behind it into the jail and deleted the originals.
Reproduced live: a victim folder outside every root came out EMPTY. A gate
on the argument plus an operation on the tree is a hole: the gate has to
hold for every path the operation TOUCHES, not the one it was GIVEN.

**How it is kept.**
- One question, one helper: "may this session write HERE?" is answered by
  `EscrituraDenegada` in `Lsp.Guard` (the write gate on the REAL path plus
  the read-only mode). No tool decides read-only-ness on its own and no
  tool rebuilds the answer. The WRITERS ask it themselves (`AtomicWrite`,
  `BackupFile`): a caller that forgets - or writes a file it found inside
  a .dpr instead of one it was given - cannot open anything (audit,
  2026-09-25: a unit rename rewrote a file outside the roots).
- Trees are walked only by the guard's walkers, which never cross a link
  (`BorraArbol` deletes, `CopiaArbol` copies). A folder moves only by a
  rename of the folder itself, where a link travels as a link and what is
  behind it is never touched.
- The RTL tree functions (`TDirectory.Move`, `TDirectory.Copy`, recursive
  `TDirectory.Delete`) do not belong in the server. A raw primitive
  (`TFile.Move/Copy/Delete`, `MoveFile`, `DeleteFile`, `RemoveDir`) runs
  only on a path the gate has just approved. Measured 2026-09-25: about 35
  raw write calls spread across the units - every one is a door until it is
  audited behind the gate.
- Every tool that writes a folder gets a battery that plants a junction to
  a victim outside the roots; the victim must come out untouched.

## What the agent attempts is not what the server does inside (David, 2026-10-11)

In his words: *"what the agent attempts has to be kept apart from our own
internal process"*. The jail judges what the AGENT names - a `path`, a
`dest`, an `out=`. What the server does on its own to serve the call - a
capture on its way to the answer, a temporary, a cache, a download folder -
is the server's work: it lives in the server's own house (`ServerTempDir`,
the home folders) and is judged by its namer, never by the jail and never
inside the workspace. The agent does not care which folders we use inside -
and it must not even see them (David, 2026-10-12: *"our internal processes
and our temp: the agents must not even smell them or know they exist"*). No
answer names the server's house; what we hand back travels in the answer or
through an opaque link, and `delphi_fetch` is for the agent's own files.

**The proof that it needs saying.** Since 1.0.12 (2026-09-21, when
`delphi_fetch` could only read through the jail) the captures an agent did
not ask to keep lived in `<root>\__delphi-temp\<agent>`, inside the jail.
Since 2026-09-25 they travel inline and are consumed, so the agent never
needed that folder - and it kept costing fixes: links planted in it (2b of
1.18.2), `DESK-019` for a confined agent or with no writable root (2i), a
PNG drawn INSIDE a read-only root because that folder had its own reader of
`ReadOnlyPaths` (2i, measured), entries declared inside `__delphi-temp`.
Patches to protect with the jail a folder that never belonged in it.

The question, before leaving anything of ours in a root or asking the jail
about it: did the agent NAME it, or is it our process? The trash
(`__delphi-patch`) is the agent's - it restores from it - and stays where
it is.

## An agent asks for an operation; it never runs anything (David, 2026-10-13)

**Hard rule, key to this project.** In his words: *"we control the server;
there is no reason at all for an agent to execute ANYTHING directly"* and
*"whatever an agent wants to run, it has to ask us for it - that way we can
measure and filter what it asks"*. An agent asks for an OPERATION ("build
this project, Release, Win64"), never a command line. The server names the
program and composes every argument by CHOOSING among what it knows - the
platforms, the configurations the .dproj declares, the IDE's profiles and
SDKs, the branches git reports. What the agent types only chooses; it never
travels as text to a program. And "names the program" means its FULL PATH,
found where the agent cannot write - never a bare name that something
searches for in a folder the agent writes.

The rule is about the AGENT, not about what the server may run. In his
words: *"internally we can run whatever suits us; it is the agent that must
not be able to, directly"*. The server's own work runs what it needs - a
shell included - as long as nothing the agent controls (its text, its files,
its folders, the environment it could reach) decides what runs or how. A
shell is where that is hardest to guarantee (it searches its current folder,
expands variables, reads metacharacters), so a launch of one in the server
has a declared house in `test_paisaje`, with its reason.

**Why.** An operation can be judged by its own rule, measured and logged by
its intent, and its "how" can change without touching the contract. A command
line can only be guessed at. Free text on a command line is where the jail
keeps losing, measured on 2026-10-13: `delphi_git` takes free `args` behind a
block list, and the new judge of 2x (1.18.2) was bypassed by `switch -`,
`switch --detach <b>`, `switch -f <b>` and `switch -c <n> <start>`; and the
build ran `cmd.exe /c "rsvars.bat && msbuild ..."` with the agent's
configuration, profile and device on that line, inheriting the server's whole
environment - and since that line ran in the project's folder, cmd looked for
`msbuild` THERE first: a `msbuild.bat` the agent left in its project ran with
the service's account, outside any container (measured against production the
same night, with an inert probe; the first probe came out negative only
because the Claude harness sets `NoDefaultCurrentDirectoryInExePath`, which
the service does not have). The tool's contract named "build"; the shell
underneath chose the program.

**The one declared exception.** `delphi_test` runs, on this server, code the
agent compiled - jailed in the AppContainer (no capabilities, a Job Object,
fail-closed). That is what the tool is for, and the container is what makes
it acceptable.

**How it is kept.** Every new tool is born with operation parameters, never
free arguments. What does not comply yet is declared debt that can only
shrink (measured 2026-10-13): msbuild through cmd.exe (removed by 2an of
1.18.2: msbuild.exe by its path, the environment of rsvars.bat read by the
server), `delphi_git`'s free `args` (removed in 1.19.0: each command takes
its own fields - paths, ref, branch, remote, action... - and the server
composes the line choosing from what git reports), the app name in adb's
`shell am start` (removed in 1.23: chosen among the packages the device
lists, `pm list packages`), the profile on paclient's line (removed in 1.23:
chosen among the profiles the IDE lists, and only a listed one's `.profile`
is ever opened). The judges that exist today
stay, as a second barrier; where a judge lost its input (the option deny list
of git, with `args` gone), the new shape keeps one of its own (no value of
`delphi_git` that goes alone on the line may start with `-`).

## One namer (David, 2026-09-20)

The strong form of the rule, and his own words: *"if they always go through
the same namer, your problems are over"*. When something has a FORMAT —
a file name, a path, a key, an id, a wire format — there is **one function
that composes it and one that reads it, and the reader is the inverse of the
writer**. Nobody builds one by hand, anywhere.

Why it is not the same as the two questions above: you can pass both of them
and still fail here. v1.0.8 unified the READER of the trash file names and
left the three WRITERS alone — so the copy taken before a `restore`, named by
hand in a third shape, was invisible to the listing and could not be
restored. The edge was fixed and the point was left. **It took David one
question to find it**, the day it shipped.

The test is mechanical: grep for the format, not for the function name. If
two places build the same kind of string, one of them will drift, and the
reader will only understand one of them. A repeated *constant* is the same
smell one size down.

And the design cue that falls out of it: when two copies need to be told
apart, put the difference in the **folder, the prefix, the field** — never in
a variant of the name itself. The name stays one shape, so the reader keeps
working for all of them.

Full version, with the criteria for when a boolean is *not* the right answer:
`conventions/paisaje-antes-de-tocar.md` in the vault.

## What it means in practice

| Job | Tool |
| --- | --- |
| Read a source, its symbols, find text, list a folder | `delphi_read`, `delphi_symbols`, `delphi_search`, `delphi_list` |
| Edit Pascal / other text / several files at once | `delphi_edit`, `delphi_textedit`, `delphi_changeset` |
| Create a unit, form, project | `delphi_create` |
| Project settings, platforms, SDK, PAServer profile | `delphi_config` |
| Compile, run the tests of a project | `delphi_build`, `delphi_test` |
| Branches, diff, commit, tag, push | `delphi_git` |
| Linux / Android targets | `delphi_paserver`, `delphi_adb` |

If a tool makes a job harder than the shell would, **that is the bug to fix**,
not a reason to go around it: write it down or send it with `delphi_report`.

## The exceptions, and they are few

- **The whole project group** (`BuildGroup.bat`) and the **python batteries**
  (`tests/run_all.py`, `tests/release_check.py`) — the server builds projects,
  not its own group, and the batteries are the harness, not a client.
- **The release ritual** — it reads a credential file, and a credential never
  travels through a tool.
- **What is not Delphi work**: the knowledge vault and the server's own
  `settings.ini` (which lives outside the workspace roots). Neither belongs to
  these tools and neither counts as a gap.
- **Deploying a Release build** to `C:\Delphi-mcp-Server\`: the content of
  `DistribuirEjecutables/` (the four `.exe` and `node/`, which `BuildGroup.bat`
  assembles), copied over it with the service stopped. Since 2026-09-20 the
  agent does the whole thing: production is a **Windows Service**, and
  `sc.exe stop` / `sc.exe start DelphiLspMcp` work unelevated because that one
  account was granted start/stop rights on that one service (see docs/CONFIGURATION.md).
  The MSIX constraint that used to make this David's job no longer applies -
  the SCM launches the service, so it never inherits the package's private
  registry hive.

  **But the service has to log on as the user who owns RAD Studio.** Not
  LocalSystem, not a fresh admin account: the IDE keeps its Library Search
  Path, its registered packages, its SDKs and its profiles in `HKCU`, and a
  server without them starts, answers, says `activeDelphi: 37.0` and then
  fails with `F2613 unit not found` the first time a project touches an
  installed component. Measured: 11 library roots as the IDE's user, 1 as
  LocalSystem, 2 as a new admin.
- **A wall.** If a tool genuinely cannot do the job, fix it the conventional
  way as a last resort and go straight back to the MCP — but **the wall IS the
  finding**: write down what you were doing, which tool you expected to do it,
  and what you did instead. That list is the roadmap.
- **Production being down.** The agent talks to production over HTTP
  (127.0.0.1:3131), so with nothing listening there are no tools — getting it
  back is then the only job. Normally that is `sc.exe start DelphiLspMcp` and
  the agent does it alone. The tray (`-gui`) is the fallback and reads the
  same port from `settings.ini`, so the two can never run at once: it is the
  service or the tray, never both.
