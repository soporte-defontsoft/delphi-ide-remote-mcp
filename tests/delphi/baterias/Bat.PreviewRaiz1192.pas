unit Bat.PreviewRaiz1192;

{ H9 de la 1.19.2 (Hermes sobre la 1.19.1, informe 111720; medido el 15-oct en
  hermes1191\lintmodal): una propiedad que el cargador rechaza en la RAIZ del form
  salia en "ignored" de preview con el nombre de NUESTRA clase de dentro
  ("component": "TFormOculta", la del renderizador VCL) y sin "line", aunque la nota
  DSGN-114 dice que line dice donde esta cada una. Un hijo salia bien (Button1, su
  linea). La causa: el renderizador lee la raiz en modo diseno, donde TReader lee su
  nombre y lo descarta (ReadRootComponent), y le ponia el nombre DESPUES de leer;
  el error de una propiedad de un componente sin nombre lleva su ClassName.

    P1 VCL, raiz de un form con ModalResult = mrOK: "component" = el nombre de la
       raiz (FormMain), con su "line", y nada de TFormOculta (ROJO en produccion)
    P2 FMX, raiz de un form con una propiedad que no existe: lo mismo (ROJO)
    P3 VCL, raiz de un FRAME con una propiedad que no existe: el nombre del frame
       y su linea (ROJO)
    C1 control: un hijo (Button1) con una propiedad que no existe: su nombre y su
       linea, como ya salia

  De tests\python\test_preview_raiz_1192.py. }

interface

implementation

uses
  System.SysUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba;

type
  TPreviewRaiz1192 = class(TPrueba)
  strict private
    function D(const Kw: array of const): string;
    function Raiz(const Fichero: string): string;
    function LineaDe(const Fichero: string; const ElTexto: string): Integer;
    function Ignoradas(const P: string): TJson;
    procedure Mete(const Fichero: string; const Ancla: string; const Nueva: string);
    function LaDe(const Ign: TJson; const Prop: string): TJson;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TPreviewRaiz1192.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TPreviewRaiz1192.D(const Kw: array of const): string;
begin
  Result := Llama('delphi_designer', Kw, 300);
end;

{ El nombre de la raiz, de la cabecera del fichero (object/inherited X: TX). }
function TPreviewRaiz1192.Raiz(const Fichero: string): string;
begin
  var M := TRegEx.Match(TalCual(Fichero), '^\s*(?:object|inherited|inline)\s+(\w+)\s*:', [roMultiLine]);
  if M.Success then
    Result := M.Groups[1].Value
  else
    Result := '';
end;

function TPreviewRaiz1192.LineaDe(const Fichero: string; const ElTexto: string): Integer;
begin
  Result := IndiceDe(Cada(Lineas(TalCual(Fichero)), function(L: string): string
    begin
      Result := L.Trim;
    end), function(const L: string): Boolean
    begin
      Result := L = ElTexto;
    end) + 1;
end;

function TPreviewRaiz1192.Ignoradas(const P: string): TJson;
begin
  try
    Exit(TJson.Cargado(P)['ignored']);
  except
    Exit(TJson.De(''));
  end;
end;

{ Una linea debajo de ancla (la primera), con delphi_edit como un agente. }
procedure TPreviewRaiz1192.Mete(const Fichero: string; const Ancla: string; const Nueva: string);
begin
  Llama('delphi_edit', ['path', Fichero, 'old', Ancla, 'new', Ancla + #10 + Nueva]);
end;

function TPreviewRaiz1192.LaDe(const Ign: TJson; const Prop: string): TJson;
begin
  Result := Primero(Ign.Lista, function(const I: TJson): Boolean
begin
  Result := (I['property'].Txt = Prop);
end);
end;

procedure TPreviewRaiz1192.Mide;
begin
  Arranca([], 300);
  var Listas := Tablas(Srv);
  Check('fixture: las tablas del disenador estan listas', Todos(Listas, TablaLista), Copy(Junta(Listas), 1, 300));
  // P1 + C1: VCL
  var Vcl := Jaula + '\vcl';
  Llama('delphi_create', ['kind', 'project-vcl', 'name', 'RaizVcl', 'dir', Vcl]);
  var DFM := Vcl + '\UMain.dfm';
  D(['command', 'insert', 'path', DFM, 'classname', 'TButton', 'component', 'Button1']);
  Mete(DFM, '  TextHeight = 15', '  ModalResult = mrOK');
  Mete(DFM, '    TabOrder = 0', '    Frobnica = 1');
  var P := D(['command', 'preview', 'path', DFM, 'maxwidth', 100]);
  var Ign := Ignoradas(P);
  var Uno := LaDe(Ign, 'ModalResult');
  Check('P1 VCL: la raiz en ignored con SU nombre y su linea, sin TFormOculta', (Uno['component'].Txt = Raiz(DFM)) and
    (Uno['line'].Num = LineaDe(DFM, 'ModalResult = mrOK')) and not P.Contains('TFormOculta'),
    Dice([Raiz(DFM), Uno.Txt, Copy(P, 1, 200)]));
  var Hijo := LaDe(Ign, 'Frobnica');
  Check('C1 control: un hijo con su nombre y su linea', (Hijo['component'].Txt = 'Button1') and
    (Hijo['line'].Num = LineaDe(DFM, 'Frobnica = 1')), Hijo.Txt);
  // P2: FMX
  var Fmx := Jaula + '\fmx';
  Llama('delphi_create', ['kind', 'project-fmx', 'name', 'RaizFmx', 'dir', Fmx]);
  var FMX_2 := Fmx + '\UMain.fmx';
  var Primera := ElPrimero(Copy(Lineas(TalCual(FMX_2)), 1, MaxInt), function(const L: string): Boolean
begin
  Result := L.Contains('=');
end);
  Mete(FMX_2, Primera, '  Frobnica = 1');
  P := D(['command', 'preview', 'path', FMX_2, 'maxwidth', 100]);
  Uno := LaDe(Ignoradas(P), 'Frobnica');
  Check('P2 FMX: la raiz en ignored con SU nombre y su linea', (Uno['component'].Txt = Raiz(FMX_2)) and
    (Uno['line'].Num = LineaDe(FMX_2, 'Frobnica = 1')), Dice([Raiz(FMX_2), Uno.Txt, Copy(P, 1, 300)]));
  // P3: un frame VCL
  Llama('delphi_create', ['kind', 'frame-vcl', 'name', 'UMarco', 'project', Vcl + '\RaizVcl.dproj']);
  var Marco := Vcl + '\UMarco.dfm';
  Primera := ElPrimero(Copy(Lineas(TalCual(Marco)), 1, MaxInt), function(const L: string): Boolean
begin
  Result := L.Contains('=');
end);
  Mete(Marco, Primera, '  Frobnica = 1');
  P := D(['command', 'preview', 'path', Marco, 'maxwidth', 100]);
  Uno := LaDe(Ignoradas(P), 'Frobnica');
  Check('P3 frame VCL: la raiz en ignored con el nombre del frame y su linea', (Uno['component'].Txt = Raiz(Marco)) and
    (Uno['line'].Num = LineaDe(Marco, 'Frobnica = 1')), Dice([Raiz(Marco), Uno.Txt, Copy(P, 1, 300)]));
end;

initialization
  Apunta('preview_raiz_1192', 'preview: la raiz en ignored 1.19.2 (H9)', TPreviewRaiz1192);

end.
