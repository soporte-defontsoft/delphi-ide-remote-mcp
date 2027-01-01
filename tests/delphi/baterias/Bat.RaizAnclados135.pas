unit Bat.RaizAnclados135;

{ 1.35 (Z3a#1 de la revision entera): set del tamano de la RAIZ y sus hijos anclados y alineados.

  En el IDE, cambiar el ClientWidth de un form mueve un boton anclado a la derecha y ensancha un alTop, y lo
  guarda asi. El juez es el escritor del IDE con el valor puesto en el form YA cargado (el ayudante, --set):
  medido a mano, ClientWidth 900 -> 1000 deja un akRight de Left 500 en 600 y un alTop de Width 900 en 1000.
  set de la raiz se quedaba solo con lo de la raiz y los hijos seguian como estaban; ahora lo que el cambio
  hizo en OTROS se aplica como en el set de un hijo (LoQueHizoEnOtros, el de los anclados de un panel, 1.31).

    R1 ClientWidth 620 -> 900: el akRight de Left 500 a 780, el alTop y el alBottom a Width 900, y los tres en
       othersWritten (ROJO contra el build anterior: Left 500 y Width 620)
    R2 ClientHeight 420 -> 500: el alBottom de Top 320 a 400
    R3 (guarda, regla 7) set del Caption de la raiz: solo esa linea cambia, los hijos byte a byte
    R4 (D3 de la revision 3) el MISMO Caption otra vez: nada escrito y menos pasadas del ayudante que el cambio de R3
       (un set de la raiz que no cambia nada no paga el juicio SIN)

  De tests\python\test_raiz_anclados_135.py. }

interface

implementation

uses
  System.SysUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba;

type
  TRaizAnclados135 = class(TPrueba)
  strict private
    function D(const Kw: array of const): string;
    function Valor(const ElTexto: string; const Componente: string; const Prop: string): string;
    function Hijos(const ElTexto: string): string;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TRaizAnclados135.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TRaizAnclados135.D(const Kw: array of const): string;
begin
  Result := Llama('delphi_designer', Kw, 300);
end;

{ El valor de prop en el bloque de componente (su nivel propio), o None. }
function TRaizAnclados135.Valor(const ElTexto: string; const Componente: string; const Prop: string): string;
begin
  var M := TRegEx.Match(ElTexto, Format('object %s: \w+\r?\n(.*?)\r?\n\s*end', [Componente]), [roSingleLine]);
  if not M.Success then
    Exit('');
  var V := TRegEx.Match(M.Groups[1].Value, Format('^\s*%s = (.*)$', [Prop]), [roMultiLine]);
  if V.Success then
    Result := V.Groups[1].Value.Trim
  else
    Result := '';
end;

{ Lo de debajo de la cabecera de la raiz y sus propiedades: los bloques de los hijos. }
function TRaizAnclados135.Hijos(const ElTexto: string): string;
begin
  var I := ElTexto.IndexOf('  object ');
  if I >= 0 then
    Result := ElTexto.Substring(I)
  else
    Result := '';
end;

procedure TRaizAnclados135.Mide;
begin
  var VCL := Jaula + '\vcl';
  CreaCarpeta(VCL);
  var SRV_ := Base + '\srv';
  Arranca([], 300);
  for var Fw in ['vcl', 'fmx'] do
  begin
    var RLeido := EsperaTabla(Srv, Fw);
    Check(Format('fixture: tabla del disenador %s lista', [Fw]), TablaLista(RLeido), Copy(RLeido, 1, 200));
  end;
  Llama('delphi_create', ['kind', 'project-vcl', 'name', 'Ra', 'dir', VCL]);
  var F := Ficheros(VCL, '*.dfm')[0];
  var Raiz := (Palabras(Lineas(TalCual(F))[0])[1]).TrimRight([':']);
  var R := D(['command', 'insert', 'path', F, 'items',
    Lista([Obj(['classname', 'TPanel', 'component', 'Arriba', 'props', 'Align=alTop;Height=41']),
    Obj(['classname', 'TButton', 'component', 'Derecha', 'props', 'Left=500;Top=60;Anchors=[akTop,akRight]']),
    Obj(['classname', 'TMemo', 'component', 'Cuerpo', 'props', 'Align=alBottom;Height=100'])])]);
  var T := TalCual(F);
  Check('fixture: un alTop, un boton anclado a la derecha en Left 500 y un alBottom en un form de 620 x 420', not Fallo(R) and
    T.Contains('ClientWidth = 620') and (Valor(T, 'Derecha', 'Left') = '500') and (Valor(T, 'Cuerpo', 'Top') = '320'),
    Copy(R, 1, 300));
  // R1
  R := D(['command', 'set', 'path', F, 'component', Raiz, 'prop', 'ClientWidth', 'value', '900']);
  T := TalCual(F);
  var Otros := string.Join(' ', TJson.De(R)['othersWritten'].Textos);
  Check('R1 ClientWidth 620 -> 900: el akRight a Left 780, el alTop y el alBottom a Width 900, y en othersWritten (ROJO ' +
      'contra el build anterior: se quedaban en 500 y 620)', not Fallo(R) and T.Contains('ClientWidth = 900') and
    (Valor(T, 'Derecha', 'Left') = '780') and (Valor(T, 'Arriba', 'Width') = '900') and
    (Valor(T, 'Cuerpo', 'Width') = '900') and TraeTodas(Otros, ['Derecha', 'Arriba', 'Cuerpo']),
    Dice([Copy(R, 1, 600), Valor(T, 'Derecha', 'Left'), Valor(T, 'Arriba', 'Width'), Valor(T, 'Cuerpo', 'Width')]));
  // R2
  R := D(['command', 'set', 'path', F, 'component', Raiz, 'prop', 'ClientHeight', 'value', '500']);
  T := TalCual(F);
  Check('R2 ClientHeight 420 -> 500: el alBottom de Top 320 a 400', not Fallo(R) and T.Contains('ClientHeight = 500') and
    (Valor(T, 'Cuerpo', 'Top') = '400'), Dice([Copy(R, 1, 400), Valor(T, 'Cuerpo', 'Top')]));
  // R3 (guarda, regla 7)
  var Antes := TalCual(F);
  var P0 := PasadasDelAyudante(SRV_);
  R := D(['command', 'set', 'path', F, 'component', Raiz, 'prop', 'Caption', 'value', '''Otro titulo''']);
  var PCambio := PasadasDelAyudante(SRV_) - P0;
  T := TalCual(F);
  Check('R3 (guarda) el Caption de la raiz: solo esa linea, los hijos byte a byte', not Fallo(R) and
    T.Contains('Caption = ''Otro titulo''') and (Hijos(T) = Hijos(Antes)), Copy(R, 1, 400));
  // R4 (D3)
  Antes := Crudo(F);
  P0 := PasadasDelAyudante(SRV_);
  R := D(['command', 'set', 'path', F, 'component', Raiz, 'prop', 'Caption', 'value', '''Otro titulo''']);
  var PNada := PasadasDelAyudante(SRV_) - P0;
  Writeln(Format('NOTA: medido, pasadas del ayudante: el cambio de R3 %d, el mismo valor otra vez %d', [PCambio, PNada]));
  // (absoluto: un cambio que costara mas no la dejaria verde sin D3; ronda 5)
  Check('R4 el mismo Caption otra vez: nada escrito y menos pasadas que el cambio (sin el juicio SIN; D3)', not Fallo(R) and
    (Crudo(F) = Antes) and (0 < PCambio) and (PNada < PCambio) and (PNada <= 1), Dice([Copy(R, 1, 300), PCambio, PNada]));
end;

initialization
  Apunta('raiz_anclados_135', '1.35: set del tamano de la raiz y sus hijos anclados', TRaizAnclados135);

end.
