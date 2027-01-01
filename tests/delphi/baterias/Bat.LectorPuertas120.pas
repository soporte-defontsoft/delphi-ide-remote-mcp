unit Bat.LectorPuertas120;

{ DSGN-061 de la 1.20 (Hermes, 12-oct): lo que el LECTOR del IDE no carga de
  un form llegaba mal por dos caminos. Un valor de una propiedad que la clase
  guarda POR CODIGO (FontColor = -65536 en un TEdit FMX: la tabla no sabe su
  tipo) entraba por delphi_edit sin aviso, el lint decia CLEAN y preview
  contestaba DSGN-061 INTERNAL. Y un entero que no cabe en una publicada
  (TextSettings.FontColor = $FF00A152) lo saltaba el Ignore del renderizador sin
  consumirlo, y preview solo decia "Stream read error". Medido en produccion el
  16-oct (1.19.3 + ffa2dd1). Ahora preview dice DSGN-153 con lo que dijo el
  lector y su linea, y cuando la tabla calla se le pregunta al lector en el lint
  (CLEAN solo si carga), tras delphi_edit y el changeset (EDIT-127) y en upload.

    L1 delphi_edit escribe FontColor = -65536: EDIT-127 con su linea y lo que
       dijo el lector (ROJO en produccion: ni una palabra)
    L2 lint de ese form: no CLEAN, el lector con su linea (ROJO: LINT CLEAN)
    L3 preview: DSGN-153, no DSGN-061, con 'Error reading Edit1.FontColor' y su
       linea (ROJO: DSGN-061 INTERNAL)
    L4 TextSettings.FontColor = $FF00A152: preview DSGN-153 con la CAUSA
       (Edit1.TextSettings.FontColor), no solo "Stream read error" (ROJO)
    L5 un changeset que escribe FontColor = -65536: EDIT-127 en sus avisos (ROJO)
    L6 upload de un form entero con FontColor = -65536: "designer" con EDIT-127
       (ROJO: ok y nada mas)
    L7 upload a trozos: el primero (a medias, sin sha256) no se juzga, pero lo
       DICE (designerNote, UPLOAD-013, con lo que dijo el parser); el ultimo,
       con sha256, si
    L8 el control: un form sano con lineas que la clase guarda por codigo
       (DesignerMasterStyle, la raiz juzgada por su .pas): lint CLEAN y
       delphi_edit sin EDIT-127
    L9 una clase de terceros que no esta (el ayudante la sustituye): lo que el
       lector se salta de ELLA no es un aviso del lector (es la nota DSGN-039)
    L10 upload ENTERO sin sha256 de un form con el BOM mal transcrito (Hermes,
       hermes-120 de la 1.20: ok:true y nada mas): designerNote con UPLOAD-013
       y lo que dijo el parser (ROJO en 708ed8b)
    L9b control de L9: en ese mismo form, lo que la edicion trae y el lector no
       carga SI es su aviso (EDIT-127), y lo de X1 no
    L11 con el lector en ALEMAN (el RTL del ayudante habla el idioma de
       Windows; el servidor partia su mensaje con el ingles, medido el
       18-oct-2026). Desde V65 de la 1.24 el idioma de un exe no se elige dentro
       del contenedor: se llama al AYUDANTE a mano y se mide que dice lo que no
       cargo en aleman y PARTIDO (|Edit1|FontColor|), lo que el lint necesita
       para ponerle su linea; que el servidor lo lee en cualquier idioma lo mide
       una unitaria. (El L12 de antes, L9 en aleman, se fue con el: no hay
       check suyo aqui; revisor de baterias de la 1.27)

  De tests\python\test_lector_puertas_120.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  FMX = 'object FormC: TFormC'#13#10'  Left = 0'#13#10'  Top = 0'#13#10'  Caption = ''C'''#13#10'  ClientHeight = ' +
      '480'#13#10'  ClientWidth = 640'#13#10'  FormFactor.Width = 320'#13#10'  FormFactor.Height = 480'#13#10'  ' +
      'FormFactor.Devices = [Desktop]'#13#10'  DesignerMasterStyle = 0'#13#10'{otro}  object Edit1: TEdit'#13#10'    ' +
      'Position.X = 10.000000000000000000'#13#10'    Position.Y = 10.000000000000000000'#13#10'    TabOrder = ' +
      '0'#13#10'{dentro}  end'#13#10'end'#13#10;
  TERCEROS = '  object X1: TComponenteQueNoExiste1201'#13#10'    Foo = 1'#13#10'  end'#13#10;
  PAS = 'unit {u};'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  System.SysUtils, System.Types, System.UITypes, ' +
      'System.Classes, System.Variants,'#13#10'  FMX.Types, FMX.Controls, FMX.Forms, FMX.Graphics, FMX.Dialogs, ' +
      'FMX.Edit;'#13#10#13#10'type'#13#10'  TFormC = class(TForm)'#13#10'    Edit1: TEdit;'#13#10'  ' +
      'end;'#13#10#13#10'var'#13#10'  FormC: TFormC;'#13#10#13#10'implementation'#13#10#13#10'{$R ' +
      '*.fmx}'#13#10#13#10'end.'#13#10;
  MALO = '    FontColor = -65536';

type
  TLectorPuertas120 = class(TPrueba)
  strict private
    Render: string;
    function ElTexto(const Dentro_: string = ''; const Otro: string = ''): string;
    function Form(const Nombre: string; const Dentro_: string = ''; const Otro: string = ''): string;
    function LineaDe(const P: string; const Trozo: string): Integer;
    function DijoElLector(const P: string; const Propiedad: string; const Componente: string = 'Edit1'): string;
    function EnLaLinea(N: Integer): string;
    function LoLleva(const R: string; const Dicho: string): Boolean;
    function Motivo(const T: string): string;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TLectorPuertas120.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TLectorPuertas120.ElTexto(const Dentro_: string = ''; const Otro: string = ''): string;
begin
  Result := FMX.Replace('{otro}', Otro).Replace('{dentro}', Dentro_);
end;

function TLectorPuertas120.Form(const Nombre: string; const Dentro_: string = ''; const Otro: string = ''): string;
begin
  var P := Jaula + '\' + Nombre + '.fmx';
  EscribeCrudo(P, 'ï»¿' + AUtf8(ElTexto(Dentro_, Otro)));
  EscribeCrudo(Jaula + '\' + Nombre + '.pas', AUtf8(PAS.Replace('{u}', Nombre)));
  Result := P;
end;

{ La linea (1-based) del form en disco que contiene trozo. }
function TLectorPuertas120.LineaDe(const P: string; const Trozo: string): Integer;
begin
  var Todos1 := SinMarca(DeUtf8(Crudo(P))).Split([#13#10]);
  for var I := 0 to High(Todos1) do
  begin
    var L := Todos1[I];
    if L.Contains(Trozo) then
      Exit(I + 1);
  end;
  Result := 0;
end;

{ El mensaje entero del lector sobre componente.propiedad al cargar p, segun el juez. }
function TLectorPuertas120.DijoElLector(const P: string; const Propiedad: string; const Componente: string = 'Edit1'): string;
begin
  Result := LoQueDijoElLector(JuezEnIdioma(Render, P), Componente, Propiedad)[1];
end;

{ ' line N: ', como el servidor pone su linea a lo que dijo el lector (SF_DSGN_LINEA_AVISO_FMT). }
function TLectorPuertas120.EnLaLinea(N: Integer): string;
begin
  Result := TrozoDeFormato(SF_DSGN_LINEA_AVISO_FMT, 0, [IntToStr(N)]);
end;

{ r trae lo que dijo el lector; sin nada dicho (el juez no contesto) no pasa en verde. }
function TLectorPuertas120.LoLleva(const R: string; const Dicho: string): Boolean;
begin
  Result := (Dicho <> '') and R.Contains(Dicho);
end;

function TLectorPuertas120.Motivo(const T: string): string;
begin
  Result := LoQueDijoElLector(T, 'Edit1', 'FontColor')[0];
end;

procedure TLectorPuertas120.Mide;
var
  R: string;
begin
  // lo que dice el lector sale en el idioma de SU RTL, el de Windows (en uno aleman, "Fehler beim Lesen von Edit1.FontColor:
  // ..."): no se copia su ingles, se le pregunta al juez - el ayudante que lanza ESTE servidor (copia_exe lo puso a su lado),
  // a mano y sin elegirle idioma (mc.juez_en_idioma)
  Render := ExtractFileDir(Exe) + '\DelphiFormRenderFmx.exe';
  // lo que dice el parser del IDE de un form que no lee (DSGN-123), por su formato: el fichero, la linea y lo que dijo el
  // parser, tambien en el idioma de su RTL
  var Parser := '(?s)' + PatronDeFormato(SN_DSGN_PARSER_FMT);
  Arranca([], 240);
  // la auditoria de una edicion no espera a las tablas: tienen que estar
  for var Fw in ['vcl', 'fmx'] do
  begin
    R := EsperaTabla(Srv, Fw);
    Check(Format('L0 la tabla %s esta lista', [Fw]), TablaLista(R), Copy(R, 1, 200));
  end;
  var P := Form('UL1');
  R := Llama('delphi_edit', ['path', P, 'old', '    TabOrder = 0', 'new', '    TabOrder = 0'#13#10 + MALO], 240);
  var N := LineaDe(P, 'FontColor = -65536');
  var Lector := DijoElLector(P, 'FontColor');
  Check(Format('L1 delphi_edit escribe FontColor = -65536: EDIT-127 con su linea (%d) y lo que dijo el lector', [N]),
    not Fallo(R) and Es(R, SN_EDIT_AVISO_LECTOR_FMT) and R.Contains(EnLaLinea(N)) and LoLleva(R, Lector),
    Dice([Lector, Cola(R, 700)]));
  R := Llama('delphi_designer', ['path', P, 'command', 'lint'], 240);
  Check('L2 lint de ese form: no CLEAN, el lector con su linea', not Es(R, SN_DESIGNER_LINT_OK_FMT) and
    Es(R, SN_DESIGNER_LINT_BAD_FMT) and R.Contains(EnLaLinea(N)) and LoLleva(R, Lector), Copy(R, 1, 600));
  R := Llama('delphi_designer', ['path', P, 'command', 'preview', 'maxwidth', 200], 240);
  Check('L3 preview: DSGN-153 (el fichero), no DSGN-061 INTERNAL, con lo que dijo el lector y su linea',
    Abre(R, SR_DESIGNER_NO_CARGA_FMT) and not Es(R, SR_DESIGNER_RENDER_FALLO_FMT) and LoLleva(R, Lector) and
    R.Contains(EnLaLinea(N)), Copy(R, 1, 600));
  P := Form('UL4', '    TextSettings.FontColor = $FF00A152'#13#10);
  N := LineaDe(P, 'TextSettings.FontColor');
  var Causa := DijoElLector(P, 'TextSettings.FontColor');
  R := Llama('delphi_designer', ['path', P, 'command', 'preview', 'maxwidth', 200], 240);
  Check(Format('L4 un entero que no cabe: preview DSGN-153 con la CAUSA y su linea (%d), no solo Stream read error', [N]),
    Abre(R, SR_DESIGNER_NO_CARGA_FMT) and LoLleva(R, Causa) and R.Contains(EnLaLinea(N)), Dice([Causa, Copy(R, 1, 600)]));
  P := Form('UL5');
  R := Llama('delphi_changeset', ['command', 'begin']);
  var M := TRegEx.Match(R, 'CHANGESET (\S+) opened');
  var Cid: string;
  if M.Success then
    Cid := M.Groups[1].Value
  else
    Cid := '';
  Llama('delphi_changeset', ['command', 'stage', 'id', Cid, 'kind', 'edit', 'path', P, 'old', '    TabOrder = 0', 'new',
    '    TabOrder = 0'#13#10 + MALO]);
  Llama('delphi_changeset', ['command', 'preview', 'id', Cid], 240);
  R := Llama('delphi_changeset', ['command', 'commit', 'id', Cid], 240);
  Check('L5 un changeset que escribe FontColor = -65536: EDIT-127 en sus avisos', (Cid <> '') and not Fallo(R) and
    Es(R, SN_EDIT_AVISO_LECTOR_FMT) and LoLleva(R, Lector), Cola(R, 700));
  var MaloLeido := 'ï»¿' + AUtf8(ElTexto(MALO + #13#10));
  EscribeCrudo(Jaula + '\UL6.pas', AUtf8(PAS.Replace('{u}', 'UL6')));
  P := Jaula + '\UL6.fmx';
  R := Llama('delphi_upload', ['path', P, 'offset', 0, 'chunkbase64', DeUtf8(EnBase64(MaloLeido))], 240);
  var J := TJson.De(R);
  Check('L6 upload de un form entero con FontColor = -65536: "designer" con EDIT-127, sin designerNote', not Fallo(R) and
    Es(string.Join(' ', J['designer'].Textos), SN_EDIT_AVISO_LECTOR_FMT) and not J.Trae('designerNote'), Copy(R, 1, 600));
  EscribeCrudo(Jaula + '\UL7.pas', AUtf8(PAS.Replace('{u}', 'UL7')));
  P := Jaula + '\UL7.fmx';
  var Mitad := Length(MaloLeido) div 2;
  var R1 := Llama('delphi_upload', ['path', P, 'offset', 0, 'chunkbase64', DeUtf8(EnBase64(Copy(MaloLeido, 1, Mitad)))], 240);
  var R2 := Llama('delphi_upload', ['path', P, 'offset', Mitad, 'chunkbase64', DeUtf8(EnBase64(MaloLeido.Substring(Mitad))),
    'sha256', Sha256De(MaloLeido)], 240);
  var J1 := TJson.De(R1);
  var J2 := TJson.De(R2);
  Check('L7 a trozos: el primero (a medias, sin sha256) no se juzga pero lo dice; el ultimo, con sha256, si',
    not Fallo(R1) and not J1.Trae('designer') and
    Es(IfThen(J1['designerNote'].Algo, J1['designerNote'].Txt, ''), SN_UPLOAD_FORM_SIN_JUZGAR) and J2['verified'].Si and
    not J2.Trae('designerNote') and Es(string.Join(' ', J2['designer'].Textos), SN_EDIT_AVISO_LECTOR_FMT),
    Dice([Copy(R1, 1, 300), Copy(R2, 1, 500)]));
  var Roto := 'ïËè' + AUtf8(ElTexto);
  EscribeCrudo(Jaula + '\UL10.pas', AUtf8(PAS.Replace('{u}', 'UL10')));
  P := Jaula + '\UL10.fmx';
  R := Llama('delphi_upload', ['path', P, 'offset', 0, 'chunkbase64', DeUtf8(EnBase64(Roto))], 240);
  J := TJson.De(R);
  var Nota := IfThen(J['designerNote'].Algo, J['designerNote'].Txt, '');
  M := TRegEx.Match(Nota, Parser);
  Check('L10 upload entero sin sha256 con el BOM mal transcrito: designerNote con UPLOAD-013 y el parser', not Fallo(R) and
    Es(Nota, SN_UPLOAD_FORM_SIN_JUZGAR) and M.Success and (M.Groups[2].Value = '1') and (M.Groups[1].Value.Trim <> '') and
    (M.Groups[3].Value.Trim <> ''), Copy(R, 1, 700));
  P := Form('UL8');
  R := Llama('delphi_designer', ['path', P, 'command', 'lint'], 240);
  var E := Llama('delphi_edit', ['path', P, 'old', '    TabOrder = 0', 'new', '    TabOrder = 1'], 240);
  // (revisor de baterias, 18-oct-2026) el edit ESCRIBIO (un INTERNAL no trae EDIT-127 y pasaba), y los ids por su constante
  Check('L8 el control: un form sano con lineas guardadas por codigo: lint CLEAN y delphi_edit sin EDIT-127',
    Es(R, SN_DESIGNER_LINT_OK_FMT) and not Fallo(E) and not Es(E, SN_EDIT_AVISO_LECTOR_FMT) and
    Crudo(P).Contains('TabOrder = 1'), Dice([Copy(R, 1, 300), Cola(E, 400)]));
  P := Form('UL9', '', TERCEROS);
  E := Llama('delphi_edit', ['path', P, 'old', '    TabOrder = 0', 'new', '    TabOrder = 1'], 240);
  Check('L9 una clase de terceros sustituida: lo que el lector se salta de ella no es un aviso del lector', not Fallo(E) and
    not Es(E, SN_EDIT_AVISO_LECTOR_FMT) and not E.Contains('X1.Foo') and Crudo(P).Contains('TabOrder = 1'), Cola(E, 600));
  // el control de L9: con la clase sustituida, el lector SI sigue avisando de lo que la edicion trae de verdad (EDIT-127 de
  // Edit1.FontColor), y de X1 no; sin el, "no es un aviso" pasaba tambien con un lector que no corriera en un form con una
  // clase que no esta (revisor de baterias de la 1.27)
  P := Form('UL9b', '', TERCEROS);
  E := Llama('delphi_edit', ['path', P, 'old', '    TabOrder = 0', 'new', '    TabOrder = 0'#13#10 + MALO], 240);
  Check('L9b control: en ese form, lo que el lector no carga de verdad SI es su aviso (EDIT-127), y lo de X1 no',
    not Fallo(E) and Es(E, SN_EDIT_AVISO_LECTOR_FMT) and LoLleva(E, Lector) and not E.Contains('X1.Foo'), Cola(E, 600));
  // el ayudante que lanza ESTE servidor (copia_exe lo puso a su lado), a mano: el idioma de un exe no se elige dentro del
  // contenedor (V65 de la 1.24). Que el servidor lee sus partes en cualquier idioma lo mide una unitaria
  P := Form('UL11', MALO + #13#10);
  // en aleman = su motivo NO es el de la base (el RTL sin recursos de idioma: 'EN' no tiene rtlNNN.en); sin el rtlNNN.de del
  // IDE junto a su rtlNNN.bpl no hay aleman que medir
  if RtlTieneIdioma('DE') then
  begin
    var D := JuezEnIdioma(Render, P, 'DE');
    var LaBase := JuezEnIdioma(Render, P, 'EN');
    Check('L11 con el lector en aleman: dice lo que no cargo en aleman y partido, para que el lint le ponga su linea',
      (Motivo(D) <> '') and (Motivo(LaBase) <> '') and (Motivo(D) <> Motivo(LaBase)), Dice([Motivo(LaBase), Copy(D, 1, 600)]));
  end
  else
    Writeln('SKIP L11: el RTL del IDE no trae el aleman (rtlNNN.de junto a rtlNNN.bpl)');
  // L12 lo que el lector no carga de la PROPUESTA del juez (un insert en un form que ya no cargaba): su DSGN-153 con la linea,
  // como el preview del mismo texto. La leia por la jaula, que no lee el temporal del servidor, y salia sin ella (B1 del
  // paisaje de la 1.32.0; ROJO contra e109b1cd, medido)
  P := Form('UL12', MALO + #13#10);
  N := LineaDe(P, 'FontColor = -65536');
  R := Llama('delphi_designer', ['command', 'insert', 'path', P, 'classname', 'TButton', 'parent', 'FormC'], 240);
  Check(Format('L12 insert en un form que el lector no carga: su DSGN-153 (orderNote) con la linea (%d), como preview', [N]),
    Es(R, SR_DESIGNER_NO_CARGA_FMT) and R.Contains(EnLaLinea(N)) and LoLleva(R, Lector), Cola(R, 900));
end;

initialization
  Apunta('lector_puertas_120', 'el lector del IDE en todas las puertas 120 (DSGN-061)', TLectorPuertas120);

end.
