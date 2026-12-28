# The demo, step by step

The video at the top of the [README](../README.md) is a real run, shortened. This is the whole run: what the agent was
asked, what it said, every call it made with its time, and the code it wrote. Nothing is left out, not even the call the
server refused.

- **The task:** *Add a "Mark as shipped" button to the orders form, run it on the Linux box and check that it works.*
- **The agent:** Claude Sonnet 5.6 in Claude Code, started for this run. It knew nothing about the application.
- **The machines:** Delphi and this server on a Windows PC; the application opens on another computer, with Linux. In
  this run the agent's client was on the Windows PC too. A client on any other machine connects in the same way, over HTTP.
- **The time:** 78 seconds from the request to the answer. The server worked for 25 of them; the rest is the model.
- **What is made up:** the application, its orders and its customers. It was written for this demo.

In the video, the title card, the pointer and the red frames are drawn on top. Three pieces of the run are not in it: the
first two calls, the refused click and the last call.

## What it was told

The agent got the task, where the project was, and how to work and to report. It was not told how to do it, nor what
the form or the code were like.
Word for word, with the paths and the name of the server shortened:

```text
Add a "Mark as shipped" button to the orders form, run it on the Linux box and check that it works.

The project: ...\orders-demo\OrdersDemo.dproj (Delphi, FMX). It lives on the Windows machine behind the MCP server
"delphi". The Linux box is its PAServer profile zorin-desktop.

How to work:
- Use only the mcp__delphi__delphi_* tools (load the ones you need with ToolSearch). No Bash, no PowerShell, no
  Read, Edit or Write on local files.
- Talk to the person who asked while you work: before EVERY tool call, write one or two plain sentences in English
  (15 to 35 words, no Markdown, no lists) saying what you have just seen or found, and what you are going to do
  now and why. One tool call at a time, each with its own words. This is what the person reads, so say what is
  really happening, not generic phrases.
- The button should look like the others of that row and mark the selected order as shipped. Look at the form in
  the designer after changing it.
- "Check that it works" means pressing it yourself on the running application, on an order that is still pending:
  look at the window, choose the order, press the button and compare what you see before and after.
- Write only inside that project's folder. The Linux desktop is somebody's machine: touch only this application's
  window (its title is "Orders (Claude)"); do not open, close or click anything else.
- When you have finished, stop the program you started (delphi_paserver command=kill with its job). Do not delete
  anything and do not commit.

Your last message is the answer to the person: a detailed one, in 4 to 6 lines, each line one short plain sentence
of at most 18 words, no Markdown: what you added to the form, what the code does, where it was built and run, how
you checked it, what changed on the screen, and anything they should know. Under it, after a line with ---, add
for the maintainer of the tools anything that got in your way.
```

## The run

What the agent said is quoted as it said it. `...` stands for the folder of the project.

### 1. It looks at where it is

> I have the Delphi tools loaded now. First I will ask the server which workspace roots I may write to and which Delphi
> version is active, before touching the project.

`delphi_workspace` (under 0.1 s)

> My roots include the [...] sandbox, with read-write access and RAD Studio 13 active. Now I will list the orders-demo
> folder to find the form and unit that make up this project.

`delphi_list root="...\orders-demo" pattern="*.*"` (under 0.1 s)

### 2. It reads the code and the form

> The project is small: one main form, `UMain.fmx` with `UMain.pas`, plus project files. I will read the unit first to
> see how orders, their status and the existing buttons work.

`delphi_read path="...\UMain.pas"` (under 0.1 s)

> The unit keeps status in an `FShipped` array and draws it as a pill, and neither existing button has a click handler
> yet. Now I will read the form file to see how those buttons are built.

`delphi_read path="...\UMain.fmx"` (under 0.1 s)

### 3. It adds the button to the form

> The actions row holds "New order" and "Print" as rounded white rectangles with a centred text, 12 units apart. I will
> add a matching rectangle and text for "Mark as shipped" right after "Print".

`delphi_designer command=insert path="...\UMain.fmx"` (6.7 s), with these two components:

```json
[
  {"classname": "TRectangle", "component": "btnShip", "parent": "lytActions",
   "props": "Cursor=crHandPoint;Fill.Color=claWhite;Position.X=288;Position.Y=16;Size.Width=160;Size.Height=44;Size.PlatformDefault=False;Stroke.Color=xFFB9C6D6;XRadius=8;YRadius=8"},
  {"classname": "TText", "component": "txtShip", "parent": "btnShip",
   "props": "Align=Client;HitTest=False;Text='Mark as shipped';TextSettings.Font.Size=15;TextSettings.FontColor=xFF1F3A5F"}
]
```

One write: the two objects in the form and their two fields in the class.

### 4. It writes the code

`delphi_edit insert=metodo inclass=TFormMain visibility=published path="...\UMain.pas"` (0.1 s), with this code:

```pascal
procedure btnShipClick(Sender: TObject);
var
  Row: Integer;
begin
  Row := grdOrders.Row;
  if (Row < 0) or (Row > High(FShipped)) then
  begin
    lblStatus.Text := 'Select an order first';
    Exit;
  end;
  if FShipped[Row] then
  begin
    lblStatus.Text := 'Order ' + grdOrders.Cells[0, Row] + ' is already shipped';
    Exit;
  end;
  FShipped[Row] := True;
  CountPending;
  grdOrders.Repaint;
  lblStatus.Text := 'Order ' + grdOrders.Cells[0, Row] + ' marked as shipped';
end;
```

The tool writes the declaration in the class and the implementation with its `TFormMain.`

> The handler is in both halves of the class and the implementation. Now I will connect the new button to it by setting
> its OnClick event, so a press actually runs the code.

`delphi_designer command=set component=btnShip prop=OnClick value=btnShipClick` (0.9 s)

### 5. It looks at the form

> The click event is wired. I will now render the form as the IDE designer would show it, to check that the new button
> matches the other two and nothing overlaps.

`delphi_designer command=preview` (0.4 s). The answer brings the image of the form.

### 6. It builds for Linux and starts the application there

> The new button sits in line with the other two and looks the same, with the status text still clear on the right. Next
> I will build for Linux64 and deploy to the zorin-desktop profile.

`delphi_build platform=Linux64 config=Debug target=Deploy profile=zorin-desktop` (4.9 s). No errors.

> The Linux64 build succeeded and was deployed to the Zorin box. Now I will start the program there; it has a window, so I
> expect it to keep running and give me a job id.

`delphi_paserver command=remote-run profile=zorin-desktop timeoutms=5000` (5.9 s, five of them the wait it asked for)

### 7. It looks at the window

> The program is still running on Zorin under a job id. Now I will take a screenshot cropped to the "Orders (Claude)"
> window, to see its starting state before I touch anything.

`delphi_desktop command=screenshot window="Orders (Claude)"` (0.9 s). The answer brings the image of the window and its `frame`.

### 8. It chooses an order

> The window shows 5 pending orders, with 1041 selected and already shipped. I will click the pending order 1043, Maple
> Street Books, to select it before pressing the button.

`delphi_desktop command=tap x=226 y=307 frame="1095x718@1100x721+1170+306/3440x1440" region="1170,306,1100,721"`

Refused, and nothing was sent to the other machine:

```text
[CAPT-018 INVALID_PARAM] region 1170,306,1100,721 does not fit in the image of that frame (1095x718): with frame, region
is measured on THAT image, like x,y. Measure it there, or leave frame out; nothing was sent.
```

> The server refused because region must be measured on the same image as the click, so nothing was sent. I will repeat
> the click on order 1043 with the region given in image pixels.

`delphi_desktop command=tap x=226 y=307 frame="1095x718@1100x721+1170+306/3440x1440" region="0,0,1095,718"` (2.2 s). The
answer brings the window again, after the click.

### 9. It presses the button and compares

> Order 1043 is now highlighted and still reads Pending, with 5 pending in the header. I will press "Mark as shipped" and
> compare the row, the counter and the status text.

`delphi_desktop command=tap x=456 y=671 frame="1095x718@1100x721+1170+306/3440x1440" region="0,0,1095,718"` (2.3 s)

> It works: 1043 now shows Shipped, the header dropped from 5 to 4 pending, and the status line confirms it. I will now
> stop the program I started, using its job id.

`delphi_paserver command=kill` (1.0 s)

## Its answer

> I added a "Mark as shipped" button beside "Print", styled like the other two.
> It marks the selected order as shipped, updates the pending count and shows a confirmation.
> I built it for Linux64, ran it on zorin-desktop and selected pending order 1043.
> After I pressed the button, 1043 changed to Shipped and pending dropped from 5 to 4.
> Shipping is not saved, so restarting the program brings back the original statuses.
> I stopped the program, committed nothing, and did not test the already-shipped or no-selection messages.

Under it, for the maintainers, it told the refused click and asked for gestures to take `window=`, and noted that the
designer shows two scroll bars that the application hides from code.

Every tool, with all its parameters: [TOOLS.md](TOOLS.md). To try it on your own Delphi: [QUICKSTART.md](../QUICKSTART.md).
