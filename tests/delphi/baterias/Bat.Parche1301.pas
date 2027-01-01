unit Bat.Parche1301;

{ 1.30.1: los fallos que la medida del 1-dic-2026 dio por reales (plan-1-30-1), los que se ven por stdio.
  F3 y F4 (el escritorio) van en test_desktop_1301.

    F1 delphi_textedit sobre un enlace duro a un fichero de FUERA de las raices: la negativa de la puerta de leer
       (GUARD-041) sea el fichero binario o de texto. Leia los bytes ANTES de la puerta, y uno binario contestaba
       TEXT-008: un oraculo de "es binario" sobre un fichero que la sesion no lee (medido en vivo)
    F1d/F1e el mismo oraculo en delphi_designer set (un form) y delphi_styles set (un estilo): pasaban solo la puerta
       de ESCRIBIR y miraban la cabecera a pelo, y uno binario contestaba DSGN/STYLE "binario" (revisores de la 1.30.1)
    F2 el log no lleva el valor de una clave secreta, sea del tipo que sea: un numero, un objeto, una lista, por la
       peticion JSON y por el barrido literal de una que no lo es. Solo se tapaba una cadena, y el binder liga un
       numero o un objeto en un parametro de texto
    F5 delphi_create kind=form-frame-vcl / form-datamodule (no estan en la tabla de kinds): CREATE-034 y nada creado.
       Entraban por el prefijo "form-" y se saltaban la regla de los parametros: content y eol, ignorados. Y con un
       blanco dentro ("form- frame-vcl", "project- vcl"), que la primera forma de F5 dejaba: quien crea lo recorta
       (revisores de la 1.30.1)
    F6 "from" de un lote con una clave que no es suya ("toLine") o un entero que no lo es ("2x"): EDIT-141 / EDIT-110
       y nada escrito, en delphi_textedit y en delphi_edit. Tomaba UNA linea en silencio. Y "toline": 0, que la
       primera forma de F6 leia como "no vino" y volvia a tomar una linea (revisores de la 1.30.1): rango al reves
    F2c el barrido literal pregunta al lector de claves del arbol: pass_word, pass_file y una clave en mayusculas
       con un blanco antes de sus dos puntos se tapan (tenia su propia lista literal), y un salto de linea tras los
       dos puntos tambien (un cuerpo HTTP roto; por stdio no viaja un salto)
    F7 -readonly y /readonly arrancan en solo lectura, y -http PUERTO escucha: solo se leia la grafia con "--"
    F7c y en la BANDEJA (/gui -readonly): solo lo leia el modo terminal, y la bandeja y el servicio arrancaban en
       lectura-escritura sin decir nada aunque la cabecera del .dpr dice "any mode" (revisores de la 1.30.1). El
       servicio no se arranca sin el SCM: comparte la misma linea del bloque principal

  De tests\python\test_parche_1301.py. }

interface

implementation

uses
  Bat.Ide, Bat.Maquina, Bat.Handles, System.SysUtils, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  TOK_GUI = 'parche-1301-gui';
  TOK_HTTP = 'parche-1301-http';

type
  TParche1301 = class(TPrueba)
  strict private
    Fuera, Errores: string;
    function LaPuerta(const R: string): Boolean;
    procedure EnlacesDuros;
    procedure LosKinds;
    procedure LasClavesDelFrom;
    procedure LosSecretos;
    procedure LosInterruptores;
    procedure LaBandeja;
    procedure PorHttp;
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function TParche1301.SitioDelExe: string;
begin
  Result := 'srv';
end;

{ La puerta de leer sobre un enlace duro: GUARD-041 (tiene un nombre fuera) o GUARD-042 (Windows no lista sus nombres: medido en
  %TEMP%, donde vive esta bateria). Las dos dicen "Nothing was read". }
function TParche1301.LaPuerta(const R: string): Boolean;
begin
  Result := Es(R, SR_JAIL_ENLACE_DURO_FMT) or Es(R, SR_JAIL_ENLACE_DURO_SIN_NOMBRES_FMT);
end;

procedure TParche1301.EnlacesDuros;
const
  TXT = 'victima de texto'#13#10;
  FTXT = 'object Form1: TForm1'#13#10'end'#13#10;
begin
  // ------------------------------------------------------------------ F1
  var Bin := 'MZ'#$90#0#3#0#0#0#4#0 + StringOfChar(#0, 64);
  EscribeCrudo(Fuera + '\victima.bin', Bin);
  EscribeCrudo(Fuera + '\victima.txt', TXT);
  EnlaceDuro(Jaula + '\enlace-bin.txt', Fuera + '\victima.bin');
  EnlaceDuro(Jaula + '\enlace-txt.txt', Fuera + '\victima.txt');
  var R := Llama('delphi_textedit', ['path', Jaula + '\enlace-bin.txt', 'old', 'x', 'new', 'y']);
  Check('F1 enlace duro a un BINARIO de fuera: la puerta de leer (GUARD-041/042), no "parece binario" (TEXT-008)', LaPuerta(R) and
    not Es(R, SR_TEXT_PARECE_BINARIO_FMT), R);
  R := Llama('delphi_textedit', ['path', Jaula + '\enlace-txt.txt', 'old', 'victima de texto', 'new', 'y']);
  Check('F1b control: enlace duro a un TEXTO de fuera: la misma negativa (GUARD-041/042)', LaPuerta(R), R);
  Check('F1c control: las dos victimas siguen intactas (ninguna de las dos llamadas escribe)', (Crudo(Fuera + '\victima.bin') = Bin) and
    (Crudo(Fuera + '\victima.txt') = TXT));
  // F1d: un form; F1e: un estilo. Binario y de texto, la misma negativa
  var FBin := 'TPF0'#6'TForm1'#5'Form1'#0#0;
  var SBin := 'FMX_STYLE' + StringOfChar(#0, 24);
  EscribeCrudo(Fuera + '\form-bin.fmx', FBin);
  EscribeCrudo(Fuera + '\form-txt.fmx', FTXT);
  EscribeCrudo(Fuera + '\estilo.style', SBin);
  EnlaceDuro(Jaula + '\enlace-bin.fmx', Fuera + '\form-bin.fmx');
  EnlaceDuro(Jaula + '\enlace-txt.fmx', Fuera + '\form-txt.fmx');
  EnlaceDuro(Jaula + '\enlace-bin.style', Fuera + '\estilo.style');
  for var Nombre in ['enlace-bin.fmx', 'enlace-txt.fmx'] do
  begin
    R := Llama('delphi_designer', ['command', 'set', 'path', Jaula + '\' + Nombre, 'component', 'Form1', 'prop', 'Caption', 'value', '''x''']);
    Check(Format('F1d delphi_designer set sobre %s (enlace duro a un form de fuera): la puerta de leer (GUARD-041/042), no "form binario"',
      [Nombre]), LaPuerta(R) and not Es(R, SR_DESIGNER_EDIT_BINARIO_FMT), R);
  end;
  R := Llama('delphi_styles', ['command', 'set', 'path', Jaula + '\enlace-bin.style', 'style', 'x', 'prop', 'Visible', 'value', 'True']);
  Check('F1e delphi_styles set sobre un enlace duro a un estilo BINARIO de fuera: la puerta de leer, no "binary" (STYLE)', LaPuerta(R) and
    not Es(R, SR_STYLES_BINARY_FMT), R);
  Check('F1f control: las victimas de F1d y F1e siguen intactas', (Crudo(Fuera + '\form-bin.fmx') = FBin) and
    (Crudo(Fuera + '\form-txt.fmx') = FTXT) and (Crudo(Fuera + '\estilo.style') = SBin));
end;

procedure TParche1301.LosKinds;
begin
  // ------------------------------------------------------------------ F5
  var PDir := Jaula + '\ppar';
  var Dproj := PDir + '\PPar.dproj';
  var R := Llama('delphi_create', ['kind', 'project-vcl', 'name', 'PPar', 'dir', PDir], 120);
  Check('F5 preparacion: el proyecto', not Fallo(R) and TFile.Exists(Dproj), R);
  var Casos: TArray<TJson> := [Dic(['kind', 'form-frame-vcl', 'content', 'unit x;']), Dic(['kind', 'form-frame-fmx', 'eol', 'lf']),
    Dic(['kind', 'form-datamodule', 'content', 'unit x;', 'eol', 'lf']), Dic(['kind', 'form- frame-vcl', 'content', 'unit x;'])];
  for var C in Casos do
  begin
    var Kind := C['kind'].Txt;
    var Nombre := 'U' + Kind.Replace('-', '').Replace(' ', '');
    R := Llama('delphi_create', Con(C, ['name', Nombre, 'project', Dproj]), 120);
    Check(Format('F5 kind="%s" (no esta en la tabla): CREATE-034 y nada creado', [Kind]), Abre(R, SR_CREATE_KIND_DEBE_SER_ALL_FMT) and
      not Existe(PDir + '\' + Nombre + '.pas'), R);
  end;
  var PVcl := Jaula + '\pvcl';
  R := Llama('delphi_create', ['kind', 'project- vcl', 'name', 'PVcl', 'dir', PVcl, 'content', 'x'], 120);
  Check('F5d kind="project- vcl" (un blanco dentro): CREATE-034 y nada creado (lo creaba, content ignorado)', Abre(R,
    SR_CREATE_KIND_DEBE_SER_ALL_FMT) and not Existe(PVcl), R);
  R := Llama('delphi_create', ['kind', 'frame-xyz', 'name', 'UFrX', 'project', Dproj], 120);
  Check('F5e control: un frame- inventado sigue con la negativa de su familia (CREATE-021)', Abre(R, SR_CREATE_KIND_DEBE_SER_FORM), R);
  R := Llama('delphi_create', ['kind', 'frame-vcl', 'name', 'UFrSi', 'project', Dproj, 'content', 'x'], 120);
  Check('F5b control: frame-vcl con content dice el parametro que no va (CREATE-035)', Abre(R, SR_CREATE_NO_VA_CON_KIND_FMT) and
    R.Contains('content'), R);
  R := Llama('delphi_create', ['kind', 'frame-vcl', 'name', 'UFrSi', 'project', Dproj], 120);
  Check('F5c control: frame-vcl a secas crea el frame', not Fallo(R) and TFile.Exists(PDir + '\UFrSi.pas'), R);
end;

procedure TParche1301.LasClavesDelFrom;
const
  ANTES6 = 'uno'#13#10'dos'#13#10'tres'#13#10'cuatro'#13#10;
  ANTES_PAS = 'unit U6;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10;
var
  F6: string;

  { Un lote de una edicion que toma su texto nuevo de ese trozo del propio fichero. Cada caso, desde el mismo fichero: un rojo que
    escribe no arrastra a los demas. }
  function Toma(const ATrozo: array of const): string;
  begin
    EscribeCrudo(F6, ANTES6);
    Result := Llama('delphi_textedit', ['path', F6, 'edits', Lista([Obj(['old', 'cuatro', 'from', Con(Dic(['path', F6]), ATrozo)])])]);
  end;

begin
  // ------------------------------------------------------------------ F6
  F6 := Jaula + '\f6.txt';
  var R := Toma(['fromline', 1, 'toLine', 2]);
  Check('F6 textedit: "from" con "toLine": EDIT-141 que la nombra, y nada escrito', Abre(R, SR_PATCH_FROM_CLAVE_FMT) and
    R.Contains('"toLine"') and (Crudo(F6) = ANTES6), R);
  R := Toma(['fromline', 1, 'toline', '2x']);
  Check('F6b textedit: "from.toline" = "2x": EDIT-110, la regla de un entero, y nada escrito', Abre(R, SR_PATCH_EDIT_VALOR_FMT) and
    R.Contains('from.toline') and (Crudo(F6) = ANTES6), R);
  // "toLine" y no "fromLine": sin fromline ya se negaba en la 1.30.0 (EDIT-134); el silencioso era toLine
  var Pas := Jaula + '\U6.pas';
  EscribeCrudo(Pas, ANTES_PAS);
  R := Llama('delphi_edit', ['path', Pas, 'edits', Lista([Obj(['old', 'implementation', 'from', Obj(['path', Pas, 'fromline', 3, 'toLine',
    3])])])]);
  Check('F6c delphi_edit: "from" con "toLine": EDIT-141, y nada escrito', Abre(R, SR_PATCH_FROM_CLAVE_FMT) and R.Contains('"toLine"') and
    (Crudo(Pas) = ANTES_PAS), R);
  R := Toma(['fromline', 2, 'toline', 0]);
  Check('F6f textedit: "toline": 0 es un rango al reves (EDIT-135), no "una linea", y nada escrito', Abre(R, SR_PATCH_FROM_RANGO_FMT) and
    (Crudo(F6) = ANTES6), Dice([R, Crudo(F6)]));
  // ...y el motivo es la regla del rango, no el tamano del fichero: decia "lines 2 to 0 do not exist: it has 4" (Hermes, rondas 1 y 2
  // del dirigido de la 1.30.1: "confunde, lo invalido es que 0 no es linea")
  Check('F6f ...y su motivo dice la regla (toline nunca antes de fromline), no "no existen". ROJO contra el texto de antes',
    R.Contains('never before fromline') and not R.Contains('do not exist'), R);
  R := Toma(['fromline', 1, 'toline', 2]);
  Check('F6d control: el "from" bien escrito toma sus dos lineas (EDIT-140)', Es(R, SN_PATCH_FROM_TOMADAS_FMT) and
    (Crudo(F6) = 'uno'#13#10'dos'#13#10'tres'#13#10'uno'#13#10'dos'#13#10), Dice([R, Crudo(F6)]));
  R := Toma(['fromline', 2]);
  Check('F6e control: sin toline, UNA linea, como dice EDIT-134', Es(R, SN_PATCH_FROM_TOMADAS_FMT) and
    (Crudo(F6) = 'uno'#13#10'dos'#13#10'tres'#13#10'dos'#13#10), Dice([R, Crudo(F6)]));
end;

{ Con el servidor ya cerrado: lo que dejo en su salida de errores, que es su log por stdio. }
procedure TParche1301.LosSecretos;
const
  SECRETOS: TArray<string> = ['12345678', 'secretoobjf2', 'secretoarrf2', 'secretocadf2', '87654321', 'secretolitf2', '13572468',
    'secretolitpf2', 'secretoupf2'];
begin
  // ------------------------------------------------------------------ F2
  Llama('delphi_help', ['task', 'marcaf2json', 'password', 12345678, 'token', Obj(['k', 'secretoobjf2']), 'passkey', Lista(['secretoarrf2']),
    'pass_file', 'secretocadf2']);
  // una linea que no es JSON (sin cerrar): el barrido literal. Nadie contesta a ese id: el servidor no llega a leerlo
  (Srv as TStdio).Cruda('{"jsonrpc":"2.0","id":4242,"method":"tools/call","params":{"name":"delphi_help","arguments":' +
    '{"task":"marcaf2lit","password": 87654321, "token": {"a": "secretolitf2"}, "pass_word": 13572468, ' +
    '"pass_file": "secretolitpf2", "PassKey" : "secretoupf2"', 4242, 2);
  Llama('delphi_help', []); // que la linea rota se haya leido antes de cerrar
  Cierra(Srv);
  var Dichas := Lineas(DeUtf8(BytesDe(Errores)));
  var Json_ := LosQue(Dichas, function(const L: string): Boolean begin Result := L.Contains('marcaf2json'); end);
  var Lit := LosQue(Dichas, function(const L: string): Boolean begin Result := L.Contains('marcaf2lit'); end);
  Check('F2 las dos peticiones estan en el log (si no, "no hay fuga" no habria mirado nada)', (Json_ <> nil) and (Lit <> nil),
    Format('%d lineas, %d y %d', [Length(Dichas), Length(Json_), Length(Lit)]));
  var Fugas := LosQue(Dichas, function(const L: string): Boolean begin Result := TraeAlguna(L, SECRETOS); end);
  Check('F2b ningun valor secreto en el log: ni el numero, ni el objeto, ni la lista, ni la cadena, ni los del cuerpo que no es JSON',
    Fugas = nil, Junta(Fugas));
end;

procedure TParche1301.LosInterruptores;
begin
  // ---------------------------------------------------------------------- F7
  for var Interruptor in ['-readonly', '/readonly', '--readonly'] do
  begin
    var Ro: TCliente := Arranca([Interruptor], 120, '', '', 'parche-1301-ro');
    var P := Jaula + '\ro-' + Interruptor.Replace('/', 'b') + '.txt';
    var R := Ro.Call('delphi_textedit', ['path', P, 'create', True, 'content', 'x']);
    Check(Format('F7 %s: solo lectura (READ-002) y nada creado', [Interruptor]), Es(R, SR_READ_ONLY_FMT) and not Existe(P), R);
    Cierra(Ro);
  end;
end;

{ F7c: la bandeja, con su settings.ini (su puerto, su token, la misma jaula), como en Bat.Tray. }
procedure TParche1301.LaBandeja;
begin
  var Suya := Base + '\srvgui';
  var ExeGui := CopiaExe(Suya, []);
  var Puerto := PuertoLibre;
  EscribeDos(Suya + '\settings.ini', Format('[Server]'#10'Port=%d'#10'BindIP=127.0.0.1'#10#10'[Workspace.Parche]'#10'Token=%s'#10'Roots=%s'#10,
    [Puerto, TOK_GUI, Jaula]));
  // en un escritorio aparte, como Bat.Tray: su icono no sale en el de quien corre la bateria
  var Aparte := TEscritorioAparte.Create('mcp-bateria-parche');
  var Gui := TPrograma.Create('"' + ExeGui + '" /gui -readonly', Suya, nil, Aparte.Nombre);
  try
    var Arriba := LevantaElPuerto(Gui, Puerto);
    Check(Format('F7c preparacion: la bandeja con -readonly levanta su puerto (%d)', [Puerto]), Arriba, if Gui.Vivo then 'viva' else 'salio');
    if Arriba then
    begin
      var P := Jaula + '\ro-gui.txt';
      var R := Cliente(Puerto, TOK_GUI, 120, 'parche-1301-gui').Call('delphi_textedit', ['path', P, 'create', True, 'content', 'x']);
      Check('F7c la bandeja con -readonly: solo lectura (READ-002) y nada creado (arrancaba en lectura-escritura)', Es(R, SR_READ_ONLY_FMT) and
        not Existe(P), R);
    end;
  finally
    Gui.Free;
    Aparte.Free;
  end;
end;

procedure TParche1301.PorHttp;
begin
  // F2c necesita que el cuerpo llegue al log: sin token, el servidor HTTP contesta 401 ANTES de leerlo (medido el 2-dic, sonda_f2c). El
  // token sale del settings.ini de su exe (la variable de entorno no vale), con la misma jaula
  var Suya := Base + '\srvhttp';
  var ExeHttp := CopiaExe(Suya, []);
  EscribeDos(Suya + '\settings.ini', Format('[Server]'#10'BindIP=127.0.0.1'#10#10'[Workspace.ParcheHttp]'#10'Token=%s'#10'Roots=%s'#10,
    [TOK_HTTP, Jaula]));
  var Puerto := PuertoLibre;
  var Dicho := '';
  var Http := TPrograma.Create(Format('"%s" -http %d', [ExeHttp, Puerto]), Suya);
  try
    Check(Format('F7b -http %d: escucha en ese puerto (sin "--" arrancaba por stdio y salia)', [Puerto]), LevantaElPuerto(Http, Puerto, 30),
      if Http.Vivo then 'vivo' else 'salio');
    // F2c: un cuerpo roto con un salto de linea tras los dos puntos de una clave secreta
    if Http.Vivo then
      PostSuelto(Format('http://127.0.0.1:%d/mcp', [Puerto]), '{"jsonrpc":"2.0","id":7,"method":"tools/call","params":{"name":"delphi_help",' +
        '"arguments":{"task":"marcaf2nl","token":'#13#10'  "secretonlf2"', TOK_HTTP, '', ACEPTA_STREAMABLE, 30);
    // (el log se vuelca cada medio segundo, y a este servidor no se le para: se le mata)
    var Hasta := Segundos + 10;
    repeat
      Sleep(500);
      Dicho := DeUtf8(BytesDe(Suya + '\logs\actual.log'));
    until Dicho.Contains('marcaf2nl') or (Segundos > Hasta);
    Sleep(1000);
    Dicho := DeUtf8(BytesDe(Suya + '\logs\actual.log'));
  finally
    Http.Free;
  end;
  Check('F2c el cuerpo con el salto de linea esta en el log del servidor HTTP (si no, no se miraria nada)', Dicho.Contains('marcaf2nl'),
    Suya + '\logs\actual.log');
  Check('F2c ...y su valor secreto no (el salto de linea tras los dos puntos lo dejaba en claro)', not Dicho.Contains('secretonlf2'),
    Junta(LosQue(Lineas(Dicho), function(const L: string): Boolean begin Result := L.Contains('secretonlf2'); end)));
end;

procedure TParche1301.Mide;
begin
  Fuera := Base + '\fuera'; // fuera de toda raiz: las victimas de F1
  CreaCarpeta(Fuera);
  Errores := Base + '\errores.txt';
  Arranca([], 300, '', '', 'parche-1301', '', Errores);
  EnlacesDuros;
  LosKinds;
  LasClavesDelFrom;
  LosSecretos;
  LosInterruptores;
  LaBandeja;
  PorHttp;
end;

initialization
  Apunta('parche_1301', '1.30.1: textedit tras la puerta, secretos de cualquier tipo, kinds, from, interruptores', TParche1301);

end.
