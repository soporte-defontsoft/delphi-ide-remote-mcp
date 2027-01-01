unit Bat.RaizTamano138;

{ 1.38: el tamano y las demas propiedades de la RAIZ de un form VCL, lo que encontro el revisor de la 1.38 (23-dic-2026).
  Mide el .dfm que queda, no lo que dice la respuesta. Rojos contra el commit 80950d42.

    T1 un form mas ancho o mas alto que el escritorio de la sesion guarda lo pedido (ROJO: recortado al escritorio; en el
       servicio, la sesion 0, es de 1024 x 768: medido en produccion, un form de 1600 dejaba 1028 en sus alineados)
    T2 ...y con un ClientWidth asi, su panel alineado arriba mide lo mismo que el form
    T3 Width y un evento en la misma llamada: los dos (ROJO: el Width se perdia, "el valor que ya da su clase")
    T4 un form HEREDADO: set Width escribe el ClientWidth que le toca, y el suyo de antes cambia (ROJO: un Width que no hace
       nada, con ok); el anclado a su derecha se mueve
    T5 ...y un valor que es el de la clase pero tapa el del ancestro (Color = clBtnFace sobre uno rojo) se queda
    T6 repetir un tamano: nada se escribe, y no se dice que se guarde en otra linea

  De tests\python\test_raiz_tamano_138.py. }

interface

implementation

uses
  System.SysUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TRaizTamano138 = class(TPrueba)
  strict private
    A: string;
    function F(const N: string): string;
    procedure Pon_(out ASale1: TJson; out ASale2: string; const Form: string; const Kw: array of const);
    function De(const Form: string; const Prop: string; const Sangria_: string = '  '): string;
    function Tambien(const JLeido: TJson): TArray<string>;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TRaizTamano138.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TRaizTamano138.F(const N: string): string;
begin
  Result := A + '\' + N + '.dfm';
end;

{ (respuesta JSON o {), texto de la respuesta) de un set en la raiz de ese form. }
procedure TRaizTamano138.Pon_(out ASale1: TJson; out ASale2: string; const Form: string; const Kw: array of const);
begin
  var R := Llama('delphi_designer', Une(Kw, ['command', 'set', 'path', F(Form), 'component', 'Form' + Form.Substring(1)]), 300);
  ASale1 := (if not Fallo(R) then TJson.De(R) else TJson.De('{}'));
  ASale2 := R;
end;

{ El valor de una propiedad con esa sangria (dos = la raiz); None si no la escribe. }
function TRaizTamano138.De(const Form: string; const Prop: string; const Sangria_: string = '  '): string;
begin
  var M := TRegEx.Match(TalCual(F(Form)), Format('^%s%s = (.*?)\r?$', [Sangria_, Prop]), [roMultiLine]);
  if M.Success then
    Result := M.Groups[1].Value
  else
    Result := '';
end;

{ Todo lo que una respuesta da por escrito "ademas" (alsoWritten), este donde este. }
function TRaizTamano138.Tambien(const JLeido: TJson): TArray<string>;
begin
  Result := nil;
  if JLeido.EsObjeto then
    for var K in JLeido.Textos do
      if (K = 'alsoWritten') and JLeido[K].EsLista then
        Result := Result + JLeido[K].Textos
      else
        Result := Result + Tambien(JLeido[K])
  else if JLeido.EsLista then
    for var V in JLeido.Lista do
      Result := Result + Tambien(V);
end;

procedure TRaizTamano138.Mide;
var
  R: string;
begin
  var J := Base + '\jail';
  CreaCarpeta(J);
  Arranca(['DELPHI_MCP_ROOTS=' + J], 300);
  A := J + '\App';
  var P := A + '\App.dproj';
  Llama('delphi_create', ['kind', 'project-vcl', 'name', 'App', 'dir', A], 180);
  for var N in ['A', 'B', 'C', 'Rojo'] do
  begin
    R := Llama('delphi_create', ['kind', 'form-vcl', 'name', 'U' + N, 'project', P, 'formname', 'Form' + N], 180);
    Check(Format('fixture: el form %s', [N]), not Fallo(R), Copy(R, 1, 200));
  end;
  R := EsperaInfo(Srv, ['command', 'info', 'classname', 'TPanel'], '');
  Check('fixture: la tabla VCL del disenador', TablaLista(R), Copy(R, 1, 200));
  // T1, T2
  var JLeido: TJson;
  Pon_(JLeido, R, 'UA', ['props', 'Width=8000;Height=6000']);
  var Ancho := StrToInt(De('UA', 'ClientWidth'));
  var Alto := StrToInt(De('UA', 'ClientHeight'));
  Check('T1 un form mas grande que el escritorio guarda lo pedido, menos su marco (ROJO: el del escritorio)',
    (7900 < Ancho) and (Ancho < 8000) and (5900 < Alto) and (Alto < 6000) and (De('UA', 'Width') = ''),
    Dice([Ancho, Alto, Copy(R, 1, 400)]));
  Check('T1 ...y lo que storedIn ya dice no sale otra vez como escrito "ademas" (ROJO en la r14: alsoWritten traia ' +
      'ClientWidth y no ClientHeight)', R.Contains('storedIn') and (LosQue(Tambien(JLeido), function(const X: string): Boolean
begin
  Result := X.StartsWith('Client');
end) = nil), Dice([Junta(Tambien(JLeido)), Copy(R, 1, 500)]));
  R := Llama('delphi_designer', ['command', 'insert', 'path', F('UA'), 'classname', 'TPanel', 'component', 'Banda', 'props',
    'Align=alTop;Height=30'], 300);
  Check('T2 un panel alineado arriba, insertado, mide lo que el form (ROJO: el escritorio)',
    De('UA', 'Width', '    ') = IntToStr(Ancho), Dice([De('UA', 'Width', '    '), Copy(R, 1, 300)]));
  Pon_(JLeido, R, 'UA', ['prop', 'ClientWidth', 'value', '9000']);
  Check('T2 ...y al ensanchar el form, tambien (ROJO)', (De('UA', 'ClientWidth') = '9000') and
    (De('UA', 'Width', '    ') = '9000'), Dice([De('UA', 'Width', '    '), Copy(R, 1, 300)]));
  // T3
  Llama('delphi_edit', ['path', A + '\UC.pas', 'insert', 'metodo', 'inclass', 'TFormC', 'visibility', 'published', 'code',
    'procedure FormCreate(Sender: TObject);'#10'begin'#10'end;'], 60);
  Pon_(JLeido, R, 'UC', ['props', 'Width=800;OnCreate=FormCreate']);
  Check('T3 Width y un evento en la misma llamada: los dos (ROJO: el Width se perdia)',
    (De('UC', 'OnCreate') = 'FormCreate') and (760 < StrToInt(De('UC', 'ClientWidth'))) and
    (StrToInt(De('UC', 'ClientWidth')) < 800) and R.Contains('storedIn') and NoEs(R, SN_DESIGNER_IDE_NO_GUARDA_FMT),
    Dice([De('UC', 'ClientWidth'), Copy(R, 1, 600)]));
  var Ancho800 := De('UC', 'ClientWidth');
  // T4, T5
  var Sobra9: TJson;
  var Sobra10: string;
  Pon_(Sobra9, Sobra10, 'URojo', ['prop', 'Color', 'value', 'clRed']);
  R := Llama('delphi_create', ['kind', 'form-vcl', 'name', 'UHijo', 'project', P, 'formname', 'FormHijo', 'ancestor',
    'TFormRojo'], 180);
  Check('fixture: un form que hereda', not Fallo(R) and TalCual(F('UHijo')).StartsWith('inherited '), Copy(R, 1, 300));
  R := Llama('delphi_designer', ['command', 'insert', 'path', F('UHijo'), 'classname', 'TButton', 'component', 'BDer', 'props',
    'Left=500;Top=20;Anchors=[akTop,akRight]'], 300);
  Check('fixture: un boton anclado a la derecha', De('UHijo', 'Left', '    ') = '500', Copy(R, 1, 300));
  Pon_(JLeido, R, 'UHijo', ['prop', 'Width', 'value', '800']);
  Check('T4 heredado: set Width escribe su ClientWidth, y ningun Width (ROJO: Width = 800, que no hace nada)',
    (De('UHijo', 'ClientWidth') = Ancho800) and (De('UHijo', 'Width') = '') and R.Contains('storedIn'),
    Dice([Copy(TalCual(F('UHijo')), 1, 300), Copy(R, 1, 500)]));
  Check('T4 ...y el anclado a la derecha se mueve lo mismo',
    StrToIntDef(De('UHijo', 'Left', '    '), 0) = (500 + StrToInt(Ancho800)) - 620, De('UHijo', 'Left', '    '));
  Pon_(JLeido, R, 'UHijo', ['props', 'Color=clBtnFace;Width=900']);
  Check('T5 heredado: el color de la clase, que tapa el rojo del ancestro, se queda; y el ancho cambia',
    (De('UHijo', 'Color') = 'clBtnFace') and (StrToIntDef(De('UHijo', 'ClientWidth'), 0) = StrToInt(Ancho800) + 100),
    Dice([Copy(TalCual(F('UHijo')), 1, 300), Copy(R, 1, 500)]));
  // T6
  var Sobra11: TJson;
  var Sobra12: string;
  Pon_(Sobra11, Sobra12, 'UB', ['prop', 'Width', 'value', '800']);
  var Antes := TalCual(F('UB'));
  Pon_(JLeido, R, 'UB', ['prop', 'Width', 'value', '800']);
  Check('T6 el mismo ancho otra vez: nada se escribe y se dice', (TalCual(F('UB')) = Antes) and
    Es(R, SN_DESIGNER_NADA_CAMBIA_FMT) and not JLeido.Trae('storedIn'), Copy(R, 1, 600));
end;

initialization
  Apunta('raiz_tamano_138', '1.38: el tamano de la raiz de un form VCL', TRaizTamano138);

end.
