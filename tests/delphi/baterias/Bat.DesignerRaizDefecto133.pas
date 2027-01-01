unit Bat.DesignerRaizDefecto133;

{ E2E battery for 1.33 - delphi_designer set on the ROOT form to its property's default stores nothing.

  Field report (an agent on a real FMX project, 1.31.0, reproduced against 1.32.0): `set` of `Quality=SystemDefault`
  on the form - its default (`property Quality ... default TCanvasQuality.SystemDefault`) - left
  `Quality = SystemDefault` in the .fmx; on a component inside the form the same answers `notStored` (DSGN-165)
  and writes nothing, as the IDE stores it. The judge of the IDE's writer was never asked for the root
  (Lsp.DesignerEdit.ConLasPropiedadesDelIde, since 1.22.1: "the root, as is"). Now it is asked, narrowly: only
  whether it stores what was SET; a property it does not store is taken out and answered DSGN-165, the rest of
  the root's block is untouched, and only when what the writer writes of the root is already in ours (one stored
  under another name would bring a new line and be lost).

    R1 FMX root: Quality=HighQuality is written; Quality=SystemDefault takes the line out, notStored DSGN-165
    R2 FMX root: Transparency=True is written; Transparency=False takes it out, notStored
    R3 control: a root value that is not the default (Caption) is written as before, no notStored
    R4 control: a component inside (Enabled back to True): notStored as before
    R5 VCL root: AlphaBlend=True is written; AlphaBlend=False takes it out, notStored
    R6 control: the rest of the root block is byte for byte as before the round trip (FMX and VCL)
    R7 VCL root: set OnCreate=FormCreate (a published method) keeps its line, no notStored - the judge cannot apply
       an event (no code there) and the root's first version took it out (D1 of the 1.33 reviewers; RED against the
       build of 10-dec 14:12, which had the root judge without LaConservaDelFichero)
    R8 VCL root with ClientWidth written: set Width=800 is not a false DSGN-165 - the judge reads what was set LAST
       (D4; RED against that build) - and it is what the IDE stores for it: ClientWidth, changed, with no Width line, said
       in storedIn (1.38; RED against 1.37: "ok" with Width = 800 in front of a ClientWidth = 620, the one the form loads)
    R9 the same with Width and Height in one call, and with an anchored child that moves
    R10 FMX root: Width and Height too
    R11 a data module (VCL project and FMX project): Height and Width are written as such - the judge reads a data module
       inside a hidden form, whose ClientHeight a data module does not have (RED against c21d17a7, the first cut of R8)
    R12 ...and a key of an item of the root (TWebModule.Actions) that changes, changes (RED against c21d17a7: the line was
       taken out, and the answer did not say so)
    R13 a form with a component whose class is not installed changes its Width too (RED against c21d17a7: ok and nothing
       done, in 10 of the 138 VCL forms of the samples)
    R14 ...and when the judge of the root is not valid (a component whose code fails while loading: a jump nobody owns),
       the answer says so, DSGN-164, as for any component (it was silent). With a TIBDatabase that connects, without its DLL
    R15 two properties of the root that undo each other in one call: the one that lost says so (DSGN-278), with what it holds
       if the file has it (RED against c21d17a7: Width was "the value its class already gives", ClientWidth said nothing)

  De tests\python\test_designer_raiz_defecto_133.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TDesignerRaizDefecto133 = class(TPrueba)
  strict private
    Raiz: string;
    function FormDe(const Kind: string; const Nombre: string; const Ext: string): string;
    function RaizDe(const Path: string): TJson;
    function Pon_(const Path: string; const Comp: string; const Prop: string; const Valor: string): TJson;
    function BloqueRaiz(const Path: string): TArray<string>;
    function Linea(const Path: string; const Prop: string): Boolean;
    function Medida(const F: string; const Prop: string): Integer;
    function FormVcl(const Nombre: string; const Dentro: string): string;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TDesignerRaizDefecto133.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TDesignerRaizDefecto133.FormDe(const Kind: string; const Nombre: string; const Ext: string): string;
begin
  var D := Raiz + '\' + Nombre;
  var R := Llama('delphi_create', ['kind', Kind, 'name', Nombre, 'dir', D], 300);
  Check(Format('preparacion: %s %s', [Kind, Nombre]), not Fallo(R), Copy(R, 1, 200));
  Result := Ficheros(D, '*.' + Ext)[0];
end;

function TDesignerRaizDefecto133.RaizDe(const Path: string): TJson;
begin
  var J := TJson.De(Llama('delphi_designer', ['command', 'tree', 'path', Path, 'maxdepth', 1]));
  Result := J['root']['name'];
end;

function TDesignerRaizDefecto133.Pon_(const Path: string; const Comp: string; const Prop: string; const Valor: string): TJson;
begin
  var R := Llama('delphi_designer', ['command', 'set', 'path', Path, 'component', Comp, 'prop', Prop, 'value', Valor], 300);
  // la negativa, para el detalle: salia {}
  Result := TJson.De(R);
end;

function TDesignerRaizDefecto133.BloqueRaiz(const Path: string): TArray<string>;
begin
  // las lineas de propiedades de la raiz (hasta el primer hijo o su end)
  var LasLineas := Lineas(TextoUtf8(Path));
  var Sale: TArray<string> := nil;
  for var L in Copy(LasLineas, 1, MaxInt) do
  begin
    if L.StartsWith('  object ') or L.StartsWith('  inherited ') or (L = 'end') then
      Break;
    Sale := Sale + [L];
  end;
  Result := Sale;
end;

function TDesignerRaizDefecto133.Linea(const Path: string; const Prop: string): Boolean;
begin
  Result := Alguno(BloqueRaiz(Path), function(const L: string): Boolean
begin
  Result := L.Trim.StartsWith(Prop + ' = ');
end);
end;

function TDesignerRaizDefecto133.Medida(const F: string; const Prop: string): Integer;
begin
  // -1 si no la lleva; en FMX va con decimales
  Result := Round(StrToFloatDef(EnDos(Primero(BloqueRaiz(F), function(const L: string): Boolean
    begin
      Result := L.Trim.StartsWith(Prop + ' = ');
    end) + '=', '=')[1].TrimRight(['=']).Trim, -1, TFormatSettings.Invariant));
end;

function TDesignerRaizDefecto133.FormVcl(const Nombre: string; const Dentro: string): string;
begin
  var P := Raiz + '\' + Nombre + '.dfm';
  EscribeCrudo(Raiz + '\' + Nombre + '.pas', AUtf8(Format('unit %s;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  ' +
      'Vcl.Forms;'#13#10#13#10'type'#13#10'  T%s = class(TForm)'#13#10'  ' +
      'end;'#13#10#13#10'implementation'#13#10#13#10'{$R *.dfm}'#13#10#13#10'end.'#13#10, [Nombre, Nombre])));
  EscribeCrudo(P, AUtf8(Format('object %s: T%s'#13#10'  Left = 0'#13#10'  Top = 0'#13#10'  Caption = ''x'''#13#10'  ' +
      'ClientHeight = 200'#13#10'  ClientWidth = 300'#13#10'%send'#13#10, [Nombre, Nombre, Dentro])));
  Result := P;
end;

procedure TDesignerRaizDefecto133.Mide;
var
  R: string;
begin
  Raiz := Base + '\raiz';
  CreaCarpeta(Raiz);
  Arranca(['DELPHI_MCP_ROOTS=' + Raiz], 300);
  // set valida contra las tablas del disenador y la cache de las baterias empieza vacia: sin esperarlas, R1 caia en DSGN-051
  // cuando ninguna bateria anterior las habia dejado hechas (medido el 11-dic-2026 con la cache vacia: el primer set espero 30
  // s y contesto DSGN-051)
  for var Fw in ['vcl', 'fmx'] do
  begin
    R := EsperaTabla(Srv, Fw);
    Check(Format('fixture: la tabla %s del disenador, lista', [Fw.ToUpper]), TablaLista(R), Copy(R, 1, 200));
  end;
  var Fmx := FormDe('project-fmx', 'PFmx', 'fmx');
  var Rf := RaizDe(Fmx);
  var AntesFmx := BloqueRaiz(Fmx);
  var J := Pon_(Fmx, Rf.Txt, 'Quality', 'HighQuality');
  Check('R1 FMX raiz: Quality=HighQuality se escribe', J['ok'].Algo and Linea(Fmx, 'Quality'), Copy(J.Txt, 1, 300));
  J := Pon_(Fmx, Rf.Txt, 'Quality', 'SystemDefault');
  Check('R1 ...y Quality=SystemDefault, su valor por defecto, quita la linea y dice notStored (DSGN-165)', J['ok'].Algo and
    not Linea(Fmx, 'Quality') and Es(J['notStored'].Txt, SN_DESIGNER_IDE_NO_GUARDA_FMT), Copy(J.Txt, 1, 400) + ' | ' +
    Junta(BloqueRaiz(Fmx)));
  J := Pon_(Fmx, Rf.Txt, 'Transparency', 'True');
  Check('R2 FMX raiz: Transparency=True se escribe', J['ok'].Algo and Linea(Fmx, 'Transparency'), Copy(J.Txt, 1, 300));
  J := Pon_(Fmx, Rf.Txt, 'Transparency', 'False');
  Check('R2 ...y Transparency=False la quita, notStored', J['ok'].Algo and not Linea(Fmx, 'Transparency') and
    J.Trae('notStored'), Copy(J.Txt, 1, 400));
  Check('R6 FMX: el resto del bloque de la raiz queda como estaba', Iguales(BloqueRaiz(Fmx), AntesFmx),
    Format('%s'#10'%s', [Junta(AntesFmx), Junta(BloqueRaiz(Fmx))]));
  J := Pon_(Fmx, Rf.Txt, 'Caption', '''Hola''');
  Check('R3 control: un valor de la raiz que no es el de la clase (Caption) se escribe, sin notStored', J['ok'].Algo and
    Linea(Fmx, 'Caption') and string.Join(' ', BloqueRaiz(Fmx)).Contains('''Hola''') and not J.Trae('notStored'),
    Copy(J.Txt, 1, 300));
  J := TJson.De(Llama('delphi_designer', ['command', 'insert', 'path', Fmx, 'classname', 'TButton', 'component', 'Boton1'],
    300));
  Pon_(Fmx, 'Boton1', 'Enabled', 'False');
  J := Pon_(Fmx, 'Boton1', 'Enabled', 'True');
  Check('R4 control: un componente de dentro, Enabled de vuelta a True: notStored como antes', J['ok'].Algo and
    J.Trae('notStored'), Copy(J.Txt, 1, 300));
  var Vcl := FormDe('project-vcl', 'PVcl', 'dfm');
  var Rv := RaizDe(Vcl);
  var AntesVcl := BloqueRaiz(Vcl);
  J := Pon_(Vcl, Rv.Txt, 'AlphaBlend', 'True');
  Check('R5 VCL raiz: AlphaBlend=True se escribe', J['ok'].Algo and Linea(Vcl, 'AlphaBlend'), Copy(J.Txt, 1, 300));
  J := Pon_(Vcl, Rv.Txt, 'AlphaBlend', 'False');
  Check('R5 ...y AlphaBlend=False la quita, notStored', J['ok'].Algo and not Linea(Vcl, 'AlphaBlend') and J.Trae('notStored'),
    Copy(J.Txt, 1, 400) + ' | ' + Junta(BloqueRaiz(Vcl)));
  Check('R6 VCL: el resto del bloque de la raiz queda como estaba', Iguales(BloqueRaiz(Vcl), AntesVcl),
    Format('%s'#10'%s', [Junta(AntesVcl), Junta(BloqueRaiz(Vcl))]));
  var Vcl2 := FormDe('project-vcl', 'PVcl2', 'dfm');
  var T2 := TJson.De(Llama('delphi_designer', ['command', 'tree', 'path', Vcl2, 'maxdepth', 1]));
  var Rv2 := T2['root']['name'];
  var Clase2 := T2['root']['class'];
  R := Llama('delphi_edit', ['path', Vcl2.Substring(0, Length(Vcl2) - 4) + '.pas', 'insert', 'metodo', 'inclass', Clase2.Txt,
    'visibility', 'published', 'code', 'procedure FormCreate(Sender: TObject);'#10'begin'#10'end;']);
  Check(Format('R7 preparacion: FormCreate publicado en %s', [Clase2.Txt]), not Fallo(R), Copy(R, 1, 200));
  J := Pon_(Vcl2, Rv2.Txt, 'OnCreate', 'FormCreate');
  Check('R7 VCL raiz: OnCreate=FormCreate se queda escrito y sin notStored (ROJO contra el build de las 14:12)',
    J['ok'].Algo and Linea(Vcl2, 'OnCreate') and not J.Trae('notStored'), Copy(J.Txt, 1, 400) + ' | ' +
    Junta(BloqueRaiz(Vcl2)));
  Check('R8 preparacion: la raiz VCL trae ClientWidth escrito', Linea(Vcl2, 'ClientWidth'), Junta(BloqueRaiz(Vcl2)));
  var Ancho := LosQue(BloqueRaiz(Vcl2), function(const L: string): Boolean
begin
  Result := L.Contains('ClientWidth');
end);
  J := Pon_(Vcl2, Rv2.Txt, 'Width', '800');
  Check('R8 VCL raiz: Width=800 con ClientWidth escrito no es un DSGN-165 falso (ROJO contra el build de las 14:12)',
    J['ok'].Algo and not J.Trae('notStored') and not Iguales(LosQue(BloqueRaiz(Vcl2), function(const L: string): Boolean
begin
  Result := L.Contains('ClientWidth');
end), Ancho), Copy(J.Txt, 1, 400) + ' | ' + Junta(BloqueRaiz(Vcl2)));
  var Cw := Medida(Vcl2, 'ClientWidth');
  Check('R8 ...en su ClientWidth (800 menos el marco), sin linea Width, y storedIn lo dice (ROJO contra la 1.37)',
    (Cw <> -1) and (760 <= Cw) and (Cw < 800) and (Medida(Vcl2, 'Width') = -1) and
    (J['storedIn'].Txt.Trim = Format('ClientWidth = %d', [Cw])), Copy(J.Txt, 1, 500) + ' | ' + Junta(BloqueRaiz(Vcl2)));
  R := Llama('delphi_designer', ['command', 'insert', 'path', Vcl2, 'classname', 'TButton', 'component', 'Der', 'props',
    'Left=500;Top=8;Anchors=[akTop, akRight]']);
  Check('R9 preparacion: un boton anclado a la derecha', not Fallo(R), Copy(R, 1, 200));
  R := Llama('delphi_designer', ['command', 'set', 'path', Vcl2, 'component', Rv2.Txt, 'props', 'Width=900;Height=600']);
  var Cw2 := Medida(Vcl2, 'ClientWidth');
  var Ch2 := Medida(Vcl2, 'ClientHeight');
  Check('R9 VCL raiz: Width y Height en la misma llamada, en ClientWidth y ClientHeight, y el anclado se mueve con ella',
    not Fallo(R) and (Cw2 = Cw + 100) and (540 <= Ch2) and (Ch2 < 600) and (Medida(Vcl2, 'Width') = -1) and
    (Medida(Vcl2, 'Height') = -1) and TalCual(Vcl2).Contains(Format('Left = %d', [500 + 100])),
    Dice([Cw, Cw2, Ch2, Copy(R, 1, 600)]));
  var Fmx2 := FormDe('project-fmx', 'PFmx2', 'fmx');
  var T3 := TJson.De(Llama('delphi_designer', ['command', 'tree', 'path', Fmx2, 'maxdepth', 1]));
  var Rf2 := T3['root']['name'];
  var AntesFmx2: TArray<Integer> := [Medida(Fmx2, 'ClientWidth'), Medida(Fmx2, 'ClientHeight')];
  R := Llama('delphi_designer', ['command', 'set', 'path', Fmx2, 'component', Rf2.Txt, 'props', 'Width=900;Height=600']);
  Check('R10 FMX raiz: Width y Height, en lo que guarda el IDE, y dicho', not Fallo(R) and
    (Medida(Fmx2, 'ClientWidth') <> AntesFmx2[0]) and (Medida(Fmx2, 'Width') = -1),
    Dice([AntesFmx2[0], Copy(R, 1, 500), Junta(BloqueRaiz(Fmx2))]));
  // R11: un modulo de datos en cada marco (el .dfm es .dfm en los dos)
  var Filas1: TArray<TArray<string>> := [
    ['VCL', Vcl],
    ['FMX', Fmx2]];
  for var Fila in Filas1 do
  begin
    var Marco := Fila[0];
    var Form := Fila[1];
    var D := ExtractFileDir(Form);
    R := Llama('delphi_create', ['kind', 'datamodule', 'name', 'UDatos' + Marco, 'project', Ficheros(D, '*.dproj')[0]], 300);
    var Dm := D + '\' + Format('UDatos%s.dfm', [Marco]);
    Check(Format('preparacion: un modulo de datos %s', [Marco]), not Fallo(R) and TFile.Exists(Dm), Copy(R, 1, 300));
    R := Llama('delphi_designer', ['command', 'set', 'path', Dm, 'component', RaizDe(Dm).Txt, 'props', 'Height=333;Width=444']);
    var B := BloqueRaiz(Dm);
    Check(Format('R11 un modulo de datos %s guarda su Height y su Width por su nombre', [Marco]), not Fallo(R) and
      (Medida(Dm, 'Height') = 333) and (Medida(Dm, 'Width') = 444) and not Alguno(B, function(const L: string): Boolean
begin
  Result := L.Contains('Client');
end) and not R.Contains('storedIn'), Dice([Copy(R, 1, 500), Junta(B)]));
  end;
  // R12: un item de una coleccion de la raiz
  var Web := Raiz + '\UWeb.dfm';
  EscribeCrudo(Raiz + '\UWeb.pas', 'unit UWeb;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  System.SysUtils, ' +
      'System.Classes, Web.HTTPApp;'#13#10#13#10'type'#13#10'  TWebModule1 = class(TWebModule)'#13#10'  ' +
      'end;'#13#10#13#10'implementation'#13#10#13#10'{$R *.dfm}'#13#10#13#10'end.'#13#10);
  EscribeCrudo(Web, 'object WebModule1: TWebModule1'#13#10'  Actions = <'#13#10'    item'#13#10'      Name = ' +
      '''A0'''#13#10'      PathInfo = ''/b'''#13#10'    end'#13#10'    item'#13#10'      Name = ''A1'''#13#10'      ' +
      'PathInfo = ''/a'''#13#10'    end>'#13#10'  Height = 230'#13#10'  Width = 415'#13#10'end'#13#10);
  J := Pon_(Web, 'WebModule1', 'Actions[1].PathInfo', '''/c''');
  Check('R12 la clave de un item de la raiz cambia, y la respuesta da su linea', J['ok'].Algo and (J['line'].Num = 9) and
    TalCual(Web).Contains('PathInfo = ''/c''') and not TalCual(Web).Contains('PathInfo = ''/a'''), Dice([J.Txt, TalCual(Web)]));
  // R13: un hijo de una clase sin instalar; R14: uno cuyo codigo falla al cargar
  var F13 := FormVcl('FrmSinInstalar', '  object Raro1: TNoInstaladaR13'#13#10'    Left = 8'#13#10'    Top = 8'#13#10'  ' +
      '  Algo = 3'#13#10'  end'#13#10);
  J := Pon_(F13, 'FrmSinInstalar', 'Width', '800');
  Cw := Medida(F13, 'ClientWidth');
  Check('R13 un form con un componente sin instalar: su Width, en ClientWidth, y el componente como estaba', J['ok'].Algo and
    (Cw <> -1) and (760 <= Cw) and (Cw < 800) and (Medida(F13, 'Width') = -1) and TalCual(F13).Contains('Algo = 3') and
    not Es(J.Txt, SN_DESIGNER_PROPIEDADES_SIN_JUEZ_FMT), Dice([Copy(J.Txt, 1, 500), TalCual(F13)]));
  // R15: la ultima gana, y la otra lo dice
  var F15 := FormVcl('FrmDosTamanos', '');
  R := Llama('delphi_designer', ['command', 'set', 'path', F15, 'component', 'FrmDosTamanos', 'props',
    'Width=800;ClientWidth=700']);
  var Ps := PorClave(TJson.De(R)['props'].Lista, 'prop');
  Check('R15 Width=800;ClientWidth=700: queda 700 y Width dice que otra la cambio (DSGN-278)',
    (Medida(F15, 'ClientWidth') = 700) and (Medida(F15, 'Width') = -1) and
    Es(Ps['Width']['notStored'].Txt, SN_DESIGNER_IDE_LO_CAMBIO_OTRA_FMT), Copy(R, 1, 900));
  R := Llama('delphi_designer', ['command', 'set', 'path', F15, 'component', 'FrmDosTamanos', 'props',
    'ClientWidth=600;Width=800']);
  Ps := PorClave(TJson.De(R)['props'].Lista, 'prop');
  Cw := Medida(F15, 'ClientWidth');
  Check('R15 ...y al reves, manda Width y ClientWidth dice como queda (storedAs y DSGN-278)', (Cw <> -1) and (760 <= Cw) and
    (Cw < 800) and (Ps['ClientWidth']['storedAs'].Txt = Format('%d', [Cw])) and
    Es(Ps['ClientWidth']['storedNote'].Txt, SN_DESIGNER_IDE_LO_CAMBIO_OTRA_FMT) and
    (Format('ClientWidth = %d', [Cw]) = Ps['Width']['storedIn'].Txt), Copy(R, 1, 900));
  // el de InterBase, conectado al abrir, en una maquina sin su DLL (era el TitlebarPanel de los ejemplos, que desde la 1.41
  // se lee entero)
  var F14 := FormVcl('FrmIb', '  object Base: TIBDatabase'#13#10'    Connected = True'#13#10'    DatabaseName = ''x:y.gdb'''#13#10 +
    '    Params.Strings = ('#13#10'      ''user_name=SYSDBA'')'#13#10'    LoginPrompt = False'#13#10'    Left = 8'#13#10 +
    '    Top = 8'#13#10'  end'#13#10);
  J := Pon_(F14, 'FrmIb', 'Width', '777');
  Check('R14 un salto sin dueno al cargar: escrito como se dio y dicho (DSGN-164)', J['ok'].Algo and
    Es(J.Txt, SN_DESIGNER_PROPIEDADES_SIN_JUEZ_FMT), Copy(J.Txt, 1, 600));
end;

initialization
  Apunta('designer_raiz_defecto_133', 'designer set on the root form to its default stores nothing 1.33',
    TDesignerRaizDefecto133);

end.
