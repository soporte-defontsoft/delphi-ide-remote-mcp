unit Bat.Round12;

{ E2E battery for v0.69.0-beta - round 8 of adversarial agent probing.

  Three agents attacked the live server at once. What they found, and what this
  battery pins down so it cannot come back:

    sec8 (security)
      S1  purging a trash FOLDER took every agent's copies inside it, no
          question asked. The check looked for "<folder>.by", which never
          exists, read that as "nobody's", and deleted the tree. Real damage:
          another agent's whole backup folder, gone.
      S2  the ".by" owner marker was writable: edit it to your own name and the
          copy is yours to purge.
      S3  another agent's recoverable copy was writable at all - you did not
          even need the purge to destroy what the trash exists to preserve.
          delphi_edit refused the trash; delphi_textedit had never heard of it.
      S4  editing inside the trash made a trash-of-the-trash, recursively.

    docs8 (documentation vs reality)
      D1  delphi_upload was the one writer with no designer rule: it replaced a
          LIVE text .dfm of a compiling project with a TPF0 stream, after which
          no tool here could read the file it had just written.
      D2  delphi_test called a red suite "ha terminado bien": exit code 1 with a
          format it could not count came back as no-tests, because the zero-test
          branch overwrote the verdict the exit code had already given.

    forms8 (VCL forms)
      F1  check-binding accepted a handler declared private/public. That is the
          exact runtime failure it promises to catch: the form loader only sees
          PUBLISHED methods.
      F2  "unit" never went through the jail - a file oracle over the whole
          machine, and it parsed whatever it found.
      F3  a second class in the same unit vouched for components that did not
          exist in the form's own class.
      F4  "A, B: TButton;" and "X: Vcl.StdCtrls.TButton;" made the whole
          declaration unreadable, so every name on it was reported missing.
      F5  inline frames: the frame's own children were reported as missing from
          the form.
      F6  a form inheriting from another UNIT reported every inherited member as
          missing. Now it says what it cannot see instead of lying.
      F7  duplicate component names (EComponentError at load) went unnoticed.
      F8  an empty "OnClick =" is an invalid .dfm; the build dies in RLINK32
          without naming the line, and check-binding said it was fine.
      F9  a .pas passed as "path" produced a report full of invented orphans.

  De tests\python\test_round12.py. }

interface

implementation

uses
  System.SysUtils, Lsp.Papelera, Bat.Ide, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  DFM_OK = 'object Form1: TForm1'#13#10'  Caption = ''x'''#13#10'  object Btn: TButton'#13#10'    Caption = ' +
      '''b'''#13#10'  end'#13#10'end'#13#10;
  PAS_HEAD = 'unit UMain;'#13#10#13#10'interface'#13#10#13#10'uses Vcl.Forms, Vcl.StdCtrls;'#13#10#13#10'type'#13#10;

type
  TRound12 = class(TPrueba)
  strict private
    function W(const Rel: string; const Text: string): string;
    function TrashCopies(const Stem: string): TArray<string>;
    function Binding(const Dfm: string; const Pas: string; const Unidad: string = ''; const Name: string = 'UMain'): string;
    function J(const R: string): TJson;
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function TRound12.SitioDelExe: string;
begin
  Result := '';
end;

function TRound12.W(const Rel: string; const Text: string): string;
begin
  var P := Base + '\' + Rel;
  CreaCarpeta(ExtractFileDir(P));
  Escribe(P, Text);
  Result := P;
end;

function TRound12.TrashCopies(const Stem: string): TArray<string>;
begin
  Result := Copias(Base, Stem, CAJON_BORRADOS);
end;

function TRound12.Binding(const Dfm: string; const Pas: string; const Unidad: string = ''; const Name: string = 'UMain'): string;
begin
  var D := W(Format('bind/%s.dfm', [Name]), Dfm);
  W(Format('bind/%s.pas', [Name]), Pas);
  var Args := Obj(['command', 'check-binding', 'path', D]);
  if Unidad <> '' then
    Anade(Args, ['unit', Unidad]);
  Result := Llama('delphi_designer', Args);
end;

function TRound12.J(const R: string): TJson;
begin
  try
    Exit(TJson.Cargado(R));
  except
    Exit(TJson.De('{}'));
  end;
end;

procedure TRound12.Mide;
begin
  Arranca(['DELPHI_MCP_ROOTS=' + Base]);
  // trash safety
  var Victim := W('victima.txt', 'de otro agente'#13#10);
  Llama('delphi_delete', ['path', Victim]);
  var Copy_ := TrashCopies('victima.txt')[0];
  // simulate another owner
  EscribeDos(MarcaDe(Copy_), 'otroagente');
  // ...\__delphi-patch\<date>
  var Datefolder := ExtractFileDir(ExtractFileDir(Copy_));
  // S1 - the one that destroyed real work
  var R := Llama('delphi_delete', ['path', Datefolder, 'purge', True]);
  Check('S1 purgar una CARPETA con copias ajenas: RECHAZADO', Rechazado(R) and Es(R, SR_FILE_PURGE_FOLDER_NOT_YOURS_FMT) and
    R.Contains('otroagente') and Existe(Copy_), Copy(R, 1, 220));
  R := Llama('delphi_delete', ['path', ExtractFileDir(Copy_), 'purge', True]);
  Check('S1 tampoco por la subcarpeta "deleted"', Rechazado(R) and Es(R, SR_FILE_PURGE_FOLDER_NOT_YOURS_FMT) and Existe(Copy_),
    Copy(R, 1, 200));
  // S2 - the owner marker is not a text file you can rewrite
  R := Llama('delphi_textedit', ['path', MarcaDe(Copy_), 'old',
    'otroagente', 'new', 'round12']);
  Check('S2 el marcador .by no se edita', Rechazado(R) and Es(R, SR_GUARD_OWNER_MARKER) and
    (Texto(MarcaDe(Copy_)).Trim = 'otroagente'), Copy(R, 1, 200));
  R := Llama('delphi_delete', ['path', MarcaDe(Copy_), 'purge', True]);
  Check('S2 el marcador .by no se purga suelto', Rechazado(R) and Es(R, SR_FILE_PURGE_NOT_YOURS_FMT) and
    Existe(MarcaDe(Copy_)), Copy(R, 1, 200));
  // S3/S4 - the trash is not a scratchpad
  var Before := TextoUtf8(Copy_);
  R := Llama('delphi_textedit', ['path', Copy_, 'old', 'de otro agente', 'new', 'pisado']);
  Check('S3 no se escribe dentro de la papelera', Rechazado(R) and Es(R, SR_GUARD_DEAD_TRASH) and (TextoUtf8(Copy_) = Before),
    Copy(R, 1, 200));
  Check('S4 y por tanto no hay papelera dentro de la papelera', not Existe(ExtractFileDir(Copy_) + '\' + PAPELERA));
  R := Llama('delphi_textedit', ['path', Base + '\__history\x.txt', 'create', True, 'content', 'x']);
  Check('S3 __history tampoco es escribible', Rechazado(R) and Es(R, SR_GUARD_DEAD_IDE), Copy(R, 1, 160));
  // you can still purge what is yours
  var Mine := W('mio.txt', 'mio'#13#10);
  Llama('delphi_delete', ['path', Mine]);
  var Mycopy := TrashCopies('mio.txt')[0];
  R := Llama('delphi_delete', ['path', Mycopy, 'purge', True]);
  Check('S1 lo tuyo se sigue purgando', Abre(R, SN_FILE_PURGED_FMT) and not Existe(Mycopy), Copy(R, 1, 160));
  // upload
  var Live := W('proj/UMain.dfm', DFM_OK);
  var Tpf0 := DeUtf8(EnBase64('TPF0'#6'TForm1'#5'Form1'#0#0));
  R := Llama('delphi_upload', ['path', Live, 'chunkbase64', Tpf0, 'offset', 0]);
  Check('D1 upload NO pisa un .dfm de texto con un binario TPF0', Rechazado(R) and Es(R, SR_UPLOAD_BINARY_DESIGNER) and
    (DeUtf8(Crudo(Live)) = DFM_OK), Copy(R, 1, 220));
  var Resw := DeUtf8(EnBase64('ÿ'#10#0'FORM1'#0'TPF0'));
  R := Llama('delphi_upload', ['path', Base + '\proj\Nuevo.dfm', 'chunkbase64', Resw, 'offset', 0]);
  Check('D1 tampoco crea uno nuevo envuelto en recurso ($FF)', Rechazado(R) and Es(R, SR_UPLOAD_BINARY_DESIGNER) and
    not Existe(Base + '\proj\Nuevo.dfm'), Copy(R, 1, 200));
  R := Llama('delphi_upload', ['path', MarcaDe(Live), 'chunkbase64',
    Tpf0]);
  Check('S2 upload tampoco escribe marcadores .by', Rechazado(R) and Es(R, SR_GUARD_OWNER_MARKER), Copy(R, 1, 160));
  // check-binding
  // F1 - the worst false negative: handler not published
  var Dfm := 'object FormMain: TFormMain'#13#10'  object BtnDel: TButton'#13#10'    OnClick = BtnDelClick'#13#10'  ' +
      'end'#13#10'end'#13#10;
  var Pas := PAS_HEAD + '  TFormMain = class(TForm)'#13#10'    BtnDel: TButton;'#13#10'  private'#13#10'    procedure ' +
      'BtnDelClick(Sender: TObject);'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10;
  var O := J(Binding(Dfm, Pas));
  Check('F1 manejador declarado en private: NO cuadra', O['clean'].No and
    (Length(O['eventsWithMethodNotPublished'].Lista) = 1), O.Txt);
  // ...and published is still fine
  var PasOk := PAS_HEAD + '  TFormMain = class(TForm)'#13#10'    BtnDel: TButton;'#13#10'    procedure ' +
      'BtnDelClick(Sender: TObject);'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10;
  O := J(Binding(Dfm, PasOk));
  Check('F1 y publicado sigue dando ok', O['clean'].Si, O.Txt);
  // F2 - the jail
  R := Binding(Dfm, PasOk, 'C:\Windows\win.ini');
  Check('F2 "unit" pasa por la carcel', Rechazado(R) and Es(R, SR_JAIL_FMT), Copy(R, 1, 200));
  R := Binding(Dfm, PasOk, 'C:\Windows\no-existe-esto-jamas.pas');
  Check('F2 y no delata si un fichero de fuera existe o no', Rechazado(R) and Es(R, SR_JAIL_FMT), Copy(R, 1, 200));
  R := Binding(Dfm, PasOk, Base + '\victima.txt');
  Check('F2 "unit" tiene que ser un .pas', Rechazado(R) and Es(R, SR_DESIGNER_BINDING_UNIT_EXT), Copy(R, 1, 180));
  // F3 - a second class must not vouch for anything
  var Dfm3 := 'object FormMain: TFormMain'#13#10'  object BtnFantasma: TButton'#13#10'    OnClick = OtroClick'#13#10'  ' +
      'end'#13#10'end'#13#10;
  var Pas3 := PAS_HEAD + '  TFormMain = class(TForm)'#13#10'  end;'#13#10#13#10'  TOtro = class(TForm)'#13#10'    ' +
      'BtnFantasma: TButton;'#13#10'    procedure OtroClick(Sender: TObject);'#13#10'  ' +
      'end;'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10;
  O := J(Binding(Dfm3, Pas3));
  Check('F3 otra clase de la misma unit no avala nada', O['clean'].No and
    (Length(O['componentsWithoutField'].Lista) = 1) and (Length(O['eventsWithoutMethod'].Lista) = 1), O.Txt);
  // F4 - multiple declaration and qualified type
  var Dfm4 := 'object FormMain: TFormMain'#13#10'  object BtnA: TButton'#13#10'  end'#13#10'  object BtnB: ' +
      'TButton'#13#10'  end'#13#10'  object BtnQ: TButton'#13#10'  end'#13#10'end'#13#10;
  var Pas4 := PAS_HEAD + '  TFormMain = class(TForm)'#13#10'    BtnA, BtnB: TButton;'#13#10'    BtnQ: ' +
      'Vcl.StdCtrls.TButton;'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10;
  O := J(Binding(Dfm4, Pas4));
  Check('F4 "A, B: TButton;" y tipo cualificado se entienden', O['clean'].Si, O.Txt);
  // F5 - inline frames belong to the frame
  var Dfm5 := 'object FormMain: TFormMain'#13#10'  inline Barra: TBarra'#13#10'    inherited BtnFrame: TButton'#13#10'  ' +
      '  end'#13#10'  end'#13#10'end'#13#10;
  var Pas5 := PAS_HEAD + '  TFormMain = class(TForm)'#13#10'    Barra: TBarra;'#13#10'  ' +
      'end;'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10;
  O := J(Binding(Dfm5, Pas5));
  Check('F5 los hijos de un frame inline no son del form', O['clean'].Si, O.Txt);
  // F6 - inheritance leaving the unit: honesty, not invention
  var Dfm6 := 'inherited Child: TChild'#13#10'  inherited PanelTop: TPanel'#13#10'  end'#13#10'end'#13#10;
  var Pas6 := 'unit UChild;'#13#10#13#10'interface'#13#10#13#10'uses UMain;'#13#10#13#10'type'#13#10'  TChild = ' +
      'class(TFormMain)'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10;
  O := J(Binding(Dfm6, Pas6, '', 'UChild'));
  Check('F6 herencia de otra unit: lo dice, no inventa que falta', O['componentsWithoutField'].Vacia and
    O.Trae('partialNote'), O.Txt);
  // F7 - duplicate names
  var Dfm7 := 'object FormMain: TFormMain'#13#10'  object Btn: TButton'#13#10'  end'#13#10'  object Btn: ' +
      'TButton'#13#10'  end'#13#10'end'#13#10;
  var Pas7 := PAS_HEAD + '  TFormMain = class(TForm)'#13#10'    Btn: TButton;'#13#10'  ' +
      'end;'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10;
  O := J(Binding(Dfm7, Pas7));
  Check('F7 nombre de componente repetido (EComponentError)', O['clean'].No and (Length(O['duplicateNames'].Lista) = 1),
    O.Txt);
  // F8 - un campo dentro de un comentario no avala el componente (1.10.0: la clase se leia en lineas crudas; ahora en la vista
  // del codigo, el lexico de la casa)
  var Dfm8 := 'object FormMain: TFormMain'#13#10'  object BtnViejo: TButton'#13#10'  end'#13#10'end'#13#10;
  var Pas8 := PAS_HEAD + '  TFormMain = class(TForm)'#13#10'  {'#13#10'    BtnViejo: TButton;'#13#10'  }'#13#10'  ' +
      'end;'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10;
  O := J(Binding(Dfm8, Pas8));
  Check('F8 un campo dentro de un comentario no avala el componente', O['clean'].No and
    (Length(O['componentsWithoutField'].Lista) = 1), O.Txt);
  // F8 - an event with no value is an invalid .dfm
  Dfm8 := 'object FormMain: TFormMain'#13#10'  object Btn: TButton'#13#10'    OnClick = '#13#10'  end'#13#10'end'#13#10;
  O := J(Binding(Dfm8, Pas7));
  Check('F8 "OnClick =" vacio: .dfm invalido, avisado', O['clean'].No and (Length(O['eventsWithNoHandler'].Lista) = 1),
    O.Txt);
  // F9 - a .pas is not a form
  R := Llama('delphi_designer', ['command', 'check-binding', 'path', Base + '\bind\UMain.pas']);
  Check('F9 un .pas como "path" se rechaza', Rechazado(R) and Es(R, SR_DESIGNER_BINDING_NOT_FORM), Copy(R, 1, 180));
  // root class not declared in the unit
  var Dfm10 := 'object X: TNoExiste'#13#10'  object Btn: TButton'#13#10'  end'#13#10'end'#13#10;
  O := J(Binding(Dfm10, Pas7));
  Check('la clase raiz del .dfm tiene que existir en la unit', O['clean'].No and O.Txt.Contains('TNoExiste'), O.Txt);
  // and the tool is discoverable at all ruta de relleno ABSOLUTA y dentro: la relativa la niega la puerta (GUARD-021)
  R := Llama('delphi_designer', ['command', 'volar', 'path', Base + '\x.dfm']);
  // (revisor de baterias de la 1.27) con su id (DSGN-001): 'check-binding' lo traia cualquier otra negativa que citara la
  // descripcion de la tool
  Check('el error de comando nombra check-binding', Abre(R, SR_DESIGNER_CMD_FMT) and R.Contains('check-binding'),
    Copy(R, 1, 200));
  Cierra(Srv);
end;

initialization
  Apunta('round12', 'round-12 battery', TRound12);

end.
