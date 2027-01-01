unit Bat.CerrojoMotorV173;

{ V173a y V173c (1.23.1): ni el motor ni el ayudante del IDE corren con el
  cerrojo de escritura del servidor cogido (EnterFileEdit, uno por proceso).

  V173a: tras un delphi_edit de un .fmx, el lint que corre DENTRO del cerrojo
  (Lsp.JuicioDeForms.DesignerLint) juzgaba la clase raiz por su cadena de ancestros y,
  con la base del usuario en otra unidad, arrancaba el motor (Lsp.Herencia):
  un textedit de OTRO fichero esperaba (medido contra 13f78f3: 1,86 s de los 2,60
  del edit, con el motor frio). La regla "con el cerrojo, sin motor" vivia en
  cada llamador (AConMotor) y dos jueces del lint no la pasaban; ahora el lint,
  con el cerrojo cogido, veda el motor entero (Lsp.JuicioDeForms.LintDeForm:
  VedaElMotor). Quien necesita el motor para decidir lo que escribe (add-unit,
  el rename de una unidad) no esta vedado: test_raiz_de_diseno_1202.

  V173c: delphi_designer set simple, props y Name juzgaban con el cerrojo de la
  tool (el ayudante del IDE, el motor de los heredados); ahora cogen el cerrojo
  solo para leer y para escribir (AbreFormParaJuzgar), como insert.

    Q1 (V173a) A edita UMain.fmx (TFormMain = class(TBaseForm), la base en UBase),
       motor FRIO; B, medio segundo despues, escribe un .txt: B no espera a A
    Q2 (V173c) A renombra Button1 (set Name: los heredados los dice el motor),
       motor FRIO; B no espera a A
    Q3 (V173c) A pone Position.X de Button1 (set simple: el ayudante del IDE),
       servidor nuevo; B no espera a A
    Q4 (control) el rename sigue preguntando al motor, ahora FUERA del cerrojo:
       un nombre que la base ya publica (Heredado1) se niega (DSGN-NOMBRE_OCUPADO)
    Q5 (V177) delphi_config add-unit de un data module cuya base esta en OTRA
       unidad (lo que es su raiz lo dice la cadena, por el motor), motor FRIO: B no
       espera a A (medido contra 7d0416d: 1,91 s de 2,33), y se registra como el
       data module que es ((Datos: TDataModule): test_raiz_de_diseno_1202 P1)
    Q6 (V177) fix-references de ese data module, movido a mano, que el .dproj YA
       registra (su DesignClass: el juez contesta por el registro, sin motor),
       motor FRIO: ni A arranca el motor ni B espera (medido contra el primer
       V177, que lo juzgaba antes por la cadena siempre y con el cerrojo de
       ArreglaReferencias cogido: A 2,34 s, B 1,87; 7d0416d: A 0,13, B 0,02)
    Q7 (V177) el mismo fix-references con la unidad SIN registro de designer en el
       .dproj (el juez va a la cadena, el motor), motor FRIO: B no espera a A, y
       se re-apunta como el data module que es
    Q8 (K5 de la 1.31.1) add-unit de una .pas SIN designer bajo una raiz ANCHA
       (8.420 carpetas en la banda de tres niveles bajo el borde): el registro del
       IDE en los otros proyectos (ProjectsUsingUnit, la subida entera) se buscaba
       dos veces, fuera del cerrojo (PrejuzgaRaiz, que lo tiraba) y DENTRO, para una
       unidad que no lo usa. B escribe otro fichero una y otra vez mientras A dura:
       ninguna B espera a A (ROJO contra 1.31.0)

  Cada caso con un servidor recien lanzado (el motor frio es el que tarda), y con
  muchas B seguidas mientras A dura (ConMuchasB): se mira la peor. Con una B sola,
  medio segundo despues, Q2, Q5 y Q7 dejaron de medir el dia que A bajo del segundo.
  Donde lo que tarda es el motor, se comprueba que arranco: sin el no se mide nada.

  De tests\python\test_cerrojo_motor_v173.py. }

interface

implementation

uses
  System.Generics.Collections, System.IOUtils, System.Math, System.StrUtils, Bat.Maquina, System.SysUtils, System.JSON, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  TOKEN = 'cerrojo-motor-v173';
  BASE_PAS = 'unit UBase;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  System.Classes, FMX.Forms, ' +
      'FMX.StdCtrls;'#13#10#13#10'type'#13#10'  TBaseForm = class(TForm)'#13#10'    Heredado1: TButton;'#13#10'  ' +
      'end;'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10;

type
  { A, y muchas B (un .txt suyo) una detras de otra mientras A dura. }
  TMuchasB = record
    Ra: string; // lo que contesto A
    At, Peor: Double; // lo que tardo A, y la peor de las B
    Previas: TArray<Double>; // lo que tarda B sola
    Cuantas: Integer;
    Motores: Integer; // los DelphiLSP que arranco A
    Fallos: TArray<string>; // los de las B
  end;

  TCerrojoMotorV173 = class(TPrueba)
  strict private
    Pas, Fmx, Pv: string;
    function Servidor: TServidorHttp;
    function ConMuchasB(const ATool: string; AArgs: TJSONObject): TMuchasB;
    procedure NoEspera(const AClave, AQue, ATool: string; AArgs: TJSONObject; AEscrito: TMira; AConMotor: Boolean = True);
    procedure Bien(const R: string);
    procedure Mueve(const ADe, AA: string);
    procedure ElFormYSuBase;
    procedure LosDataModules;
    procedure LaRaizAncha;
  protected
    function SitioDelExe: string; override;
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

const
  B_DELAY = 0.5; // Q6: B entra cuando A ya tiene (o tenia) el cerrojo
  RESTO_DE_A = 0.5; // Q6: lo que a A le puede quedar entonces sin que cuente; con el motor dentro del cerrojo le quedaban 1,84 s

function TCerrojoMotorV173.SitioDelExe: string;
begin
  Result := '';
end;

function TCerrojoMotorV173.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES + [CONVERSOR];
end;

{ Un servidor NUEVO con sus tablas hechas, y su sesion en Srv. Lo para quien lo pide. }
function TCerrojoMotorV173.Servidor: TServidorHttp;
begin
  var Puerto := PuertoLibre;
  Result := ArrancaHttp(Puerto, ['DELPHI_MCP_BIND_IP=127.0.0.1']);
  Srv := Cliente(Puerto, TOKEN, 300, 'cerrojo-motor');
  for var R in Tablas(Srv) do
    Exige(TablaLista(R), Copy(R, 1, 200));
end;

procedure TCerrojoMotorV173.Bien(const R: string);
begin
  Exige(not Fallo(R), Copy(R, 1, 300));
end;

{ A por un servidor NUEVO, y mientras dura, escrituras de otro fichero una detras de otra: con algo lento dentro del cerrojo, la que entra
  con el cogido espera casi todo lo que A dura. Antes de A, B sola dos veces: la primera de un servidor nuevo tarda por su cuenta. }
function TCerrojoMotorV173.ConMuchasB(const ATool: string; AArgs: TJSONObject): TMuchasB;
var
  M: TMuchasB;

  function UnaB(const ALetra: string; N: Integer): Double;
  begin
    var T := Segundos;
    var R := Llama('delphi_textedit', ['path', Jaula + '\notas.txt', 'old', ALetra + N.ToString, 'new', ALetra + (N + 1).ToString], 300);
    Result := Segundos - T;
    if Fallo(R) then
      M.Fallos := M.Fallos + [Copy(R, 1, 200)];
  end;

begin
  M := Default(TMuchasB);
  EscribeDos(Jaula + '\notas.txt', 'a0'#10'b0'#10);
  var Proc := Servidor;
  try
    for var N := 0 to 1 do
      M.Previas := M.Previas + [UnaB('a', N)];
    var Antes := Length(HijosDe(Proc.Pid, 'DelphiLSP.exe'));
    var Hilo := EnHilo(procedure
      begin
        var T := Segundos;
        M.Ra := Llama(ATool, AArgs, 300);
        M.At := Segundos - T;
      end);
    Hilo.Start;
    while (M.Cuantas = 0) or Hilo.Vivo do
    begin
      Sleep(20);
      M.Peor := Max(M.Peor, UnaB('b', M.Cuantas));
      Inc(M.Cuantas);
    end;
    Exige(Hilo.Espera(600), ATool + ' no acaba');
    M.Motores := Length(HijosDe(Proc.Pid, 'DelphiLSP.exe')) - Antes;
  finally
    Para(Proc);
  end;
  if not Crudo(Jaula + '\notas.txt').Contains('b' + M.Cuantas.ToString) then
    M.Fallos := M.Fallos + ['la ultima B no esta en el fichero'];
  Result := M;
end;

{ Ninguna B espero a A. AEscrito dice si A hizo lo suyo. }
procedure TCerrojoMotorV173.NoEspera(const AClave, AQue, ATool: string; AArgs: TJSONObject; AEscrito: TMira; AConMotor: Boolean);
begin
  var V := ConMuchasB(ATool, AArgs);
  Writeln(Format('  (%s: A tardo %.2f s y arranco %d motores; B sola %.2f/%.2f s; %d B a la vez, la peor %.2f s)', [AClave, V.At, V.Motores,
    V.Previas[0], V.Previas[1], V.Cuantas, V.Peor]));
  Check(AClave + ' preparacion: A escribio lo suyo' + IfThen(AConMotor, ' con el motor recien arrancado', '') + ', y todas las B tambien',
    AEscrito(V.Ra) and (V.Fallos = nil) and (not AConMotor or (V.Motores > 0)), Dice([V.Motores.ToString, Copy(V.Ra, 1, 300), Junta(V.Fallos)]));
  // con el motor o el ayudante DENTRO del cerrojo, la peor espera casi todo lo que A dura (13f78f3: 1,86 s de 2,60); fuera, nada
  Check(Format('%s %s: ninguna B (otro fichero) espera ni la mitad de lo que A dura', [AClave, AQue]), V.Peor < V.At / 2,
    Format('%.2f %.2f %d', [V.At, V.Peor, V.Cuantas]));
end;

procedure TCerrojoMotorV173.ElFormYSuBase;

  function EnElFmx(const ATrozo: string): TMira;
  begin
    Result := function(const R: string): Boolean
      begin
        Result := not Fallo(R) and Crudo(Fmx).Contains(ATrozo);
      end;
  end;

begin
  // --- preparacion: el proyecto, con un servidor que luego se cierra
  var P := Jaula + '\Ficha';
  Pas := P + '\UMain.pas';
  Fmx := P + '\UMain.fmx';
  var Proc := Servidor;
  try
    Bien(Llama('delphi_create', ['kind', 'project-fmx', 'name', 'Ficha', 'dir', P]));
    Bien(Llama('delphi_create', ['kind', 'unit', 'name', 'UBase', 'project', P + '\Ficha.dproj', 'content', BASE_PAS]));
    Bien(Llama('delphi_edit', ['path', Pas, 'old', '  TFormMain = class(TForm)', 'new', '  TFormMain = class(TBaseForm)']));
    Bien(Llama('delphi_edit', ['path', Pas, 'adduses', 'UBase', 'section', 'interface']));
    Bien(Llama('delphi_designer', ['command', 'insert', 'path', Fmx, 'classname', 'TButton', 'component', 'Button1'], 300));
  finally
    Para(Proc);
  end;
  NoEspera('Q1', 'edit de un .fmx con su base en otra unidad (V173a)', 'delphi_edit', Obj(['path', Fmx, 'old',
    '    Position.X = 10.000000000000000000', 'new', '    Position.X = 11.000000000000000000']), EnElFmx('Position.X = 11.0'));
  NoEspera('Q2', 'designer set Name (V173c)', 'delphi_designer', Obj(['command', 'set', 'path', Fmx, 'component', 'Button1', 'prop', 'Name',
    'value', 'Boton2']), EnElFmx('Boton2: TButton'));
  NoEspera('Q3', 'designer set simple (V173c)', 'delphi_designer', Obj(['command', 'set', 'path', Fmx, 'component', 'Boton2', 'prop',
    'Position.X', 'value', '12']), EnElFmx('Position.X = 12.0'), False);
  // Q4: el rename sigue preguntando al motor por los heredados (fuera del cerrojo)
  var Antes := Crudo(Fmx);
  var R := '';
  Proc := Servidor;
  try
    R := Llama('delphi_designer', ['command', 'set', 'path', Fmx, 'component', 'Boton2', 'prop', 'Name', 'value', 'Heredado1'], 300);
  finally
    Para(Proc);
  end;
  Check('Q4 control: renombrar a un nombre que la base ya publica (Heredado1) se niega y no escribe', Rechazado(R) and
    Es(R, SR_DESIGNER_NOMBRE_OCUPADO_FMT) and (Crudo(Fmx) = Antes), Copy(R, 1, 300));
end;

procedure TCerrojoMotorV173.Mueve(const ADe, AA: string);
begin
  CreaCarpeta(Pv + '\' + AA);
  for var Ext in ['.pas', '.dfm'] do
    TFile.Move(TPath.Combine(TPath.Combine(Pv, ADe), 'UDatos' + Ext), Pv + '\' + AA + '\UDatos' + Ext);
end;

procedure TCerrojoMotorV173.LosDataModules;
begin
  // Q5 (V177): add-unit, con lo que es su raiz por la cadena (el motor), fuera del cerrojo
  Pv := Jaula + '\vcl';
  var Proc := Servidor;
  try
    Bien(Llama('delphi_create', ['kind', 'project-vcl', 'name', 'PRaiz', 'dir', Pv]));
  finally
    Para(Proc);
  end;
  EscribeDos(Pv + '\UBaseDM.pas', 'unit UBaseDM;'#10#10'interface'#10#10'uses'#10'  System.Classes;'#10#10'type'#10 +
    '  TBaseDM = class(TDataModule)'#10'  end;'#10#10'implementation'#10#10'{$R *.dfm}'#10#10'end.'#10);
  EscribeDos(Pv + '\UBaseDM.dfm', 'object BaseDM: TBaseDM'#10'  Height = 150'#10'  Width = 215'#10'end'#10);
  EscribeDos(Pv + '\UDatos.pas', 'unit UDatos;'#10#10'interface'#10#10'uses'#10'  System.Classes, UBaseDM;'#10#10'type'#10 +
    '  TDatos = class(TBaseDM)'#10'  end;'#10#10'var'#10'  Datos: TDatos;'#10#10'implementation'#10#10'{$R *.dfm}'#10#10'end.'#10);
  EscribeDos(Pv + '\UDatos.dfm', 'inherited Datos: TDatos'#10'end'#10);
  var Dpr := Pv + '\PRaiz.dpr';
  var Dproj := Pv + '\PRaiz.dproj';
  var EnElDpr: TFunc<string, TMira> := function(ARuta: string): TMira
    begin
      Result := function(const R: string): Boolean
        begin
          Result := not Fallo(R) and Crudo(Dpr).Contains('UDatos in ''' + ARuta + ''' {Datos: TDataModule}');
        end;
    end;
  NoEspera('Q5', 'add-unit de un data module con su base en otra unidad (V177)', 'delphi_config', Obj(['project', Dproj, 'command', 'add-unit',
    'path', Pv + '\UDatos.pas']), EnElDpr('UDatos.pas'));
  // Q6 (V177): fix-references de UDatos movido a mano; el .dproj lo registra (Q5)
  Mueve('', 'Sub');
  Check('Q6 preparacion: el .dproj registra UDatos con su DesignClass (el juez contesta por el registro)',
    Crudo(Dproj).Contains('<DesignClass>TDataModule</DesignClass>'));
  // los motores del servidor ANTES de A, por su padre: 'sin arrancar el motor' se mide por los procesos, no por lo que tarda A (era A y
  // B por debajo de 1 s)
  var V: TALaVez;
  var Nuevos: TArray<Integer> := nil;
  var Txt := Jaula + '\notas6.txt';
  EscribeDos(Txt, 'seis'#10);
  Proc := Servidor;
  try
    var Antes := HijosDe(Proc.Pid, 'DelphiLSP.exe');
    V := ALaVez(Srv, 'delphi_config', Obj(['project', Dproj, 'command', 'fix-references']), 'delphi_textedit', Obj(['path', Txt, 'old', 'seis',
      'new', 'siete']), B_DELAY);
    for var Pid in HijosDe(Proc.Pid, 'DelphiLSP.exe') do
      if TArray.IndexOf<Integer>(Antes, Pid) < 0 then
        Nuevos := Nuevos + [Pid];
  finally
    Para(Proc);
  end;
  Writeln(Format('  (Q6: A tardo %.2f s; B %.2f s)', [V.Tardo1, V.Tardo2]));
  Check('Q6 fix-references de una unidad registrada: re-apuntada como data module, y B escribio', EnElDpr('Sub\UDatos.pas')(V.R1) and
    not Fallo(V.R2), Dice([Copy(V.R1, 1, 300), Copy(V.R2, 1, 200)]));
  // B no espero a A: o volvio con A aun en curso, o a A no le quedaba nada que hacer esperar cuando B entro (B_DELAY despues). Con
  // 'ya habia acabado' a secas salio roja en la 13.2: A 0,52 s, B 0,36 (30-dic-2026)
  Check('Q6 ...sin arrancar el motor (ningun DelphiLSP nuevo del servidor) y sin que B espere a A', (Nuevos = nil) and (V.Seguia or
    (V.Tardo1 <= B_DELAY + RESTO_DE_A)), Format('%s %.2f %.2f %s', [Pids(Nuevos), V.Tardo1, V.Tardo2, BoolToStr(V.Seguia, True)]));
  // Q7 (V177): el mismo, con la unidad SIN registro de designer en el .dproj
  const REGISTRO = '<DCCReference Include="Sub\UDatos.pas">';
  var X := Crudo(Dproj);
  var Ini := X.IndexOf(REGISTRO);
  Exige(Ini >= 0, 'el .dproj no registra Sub\UDatos.pas');
  var Fin := X.IndexOf('</DCCReference>', Ini) + Length('</DCCReference>');
  EscribeCrudo(Dproj, X.Substring(0, Ini) + '<DCCReference Include="Sub\UDatos.pas"/>' + X.Substring(Fin));
  Mueve('Sub', 'Sub2');
  NoEspera('Q7', 'fix-references de una unidad sin registro de designer (V177)', 'delphi_config', Obj(['project', Dproj, 'command',
    'fix-references']), EnElDpr('Sub2\UDatos.pas'));
end;

{ Q8 (K5 de la 1.31.1): add-unit de una .pas sin designer bajo una raiz ancha. En la 1.31.0 A recorria la subida FUERA del cerrojo y luego
  DENTRO. }
procedure TCerrojoMotorV173.LaRaizAncha;
begin
  var P8 := Jaula + '\q8';
  var Proc := Servidor;
  try
    Bien(Llama('delphi_create', ['kind', 'project-console', 'name', 'P8', 'dir', P8]));
  finally
    Para(Proc);
  end;
  EscribeDos(P8 + '\USimple.pas', 'unit USimple;'#10#10'interface'#10#10'implementation'#10#10'end.'#10);
  // la raiz ancha: 20 x 20 x 20 carpetas en la banda de tres niveles bajo el borde (NIVELES_BAJO_EL_COMUN)
  var T0 := Segundos;
  for var I := 0 to 19 do
    for var J := 0 to 19 do
      for var K := 0 to 19 do
        CreaCarpeta(Format('%s\w%.2d\x%.2d\y%.2d', [Jaula, I, J, K]));
  Writeln(Format('  (Q8: 8.420 carpetas en %.1f s)', [Segundos - T0]));
  var V := ConMuchasB('delphi_config', Obj(['project', P8 + '\P8.dproj', 'command', 'add-unit', 'path', P8 + '\USimple.pas']));
  Writeln(Format('  (Q8: B sola antes de A %.2f/%.2f s; A tardo %.2f s; %d B a la vez, la peor %.2f s)', [V.Previas[0], V.Previas[1], V.At,
    V.Cuantas, V.Peor]));
  Check('Q8 preparacion: A registro la unidad y todas las B escribieron', not Fallo(V.Ra) and
    Crudo(P8 + '\P8.dpr').Contains('USimple in ''USimple.pas''') and (V.Fallos = nil), Dice([Copy(V.Ra, 1, 300), Junta(V.Fallos)]));
  // con el recorrido DENTRO del cerrojo, la B que entra con el cogido espera casi todo el recorrido (la mitad de A, que recorria dos
  // veces: medido contra 1.31.0, B sola 0,15 y 0,03 s, A 3,47 y la peor de 12 B 1,51); sin el, una escritura de un .txt, centesimas (con
  // el arreglo: A 0,18 s, la peor B 0,09). El medio segundo de margen es la carga de la maquina, no el cerrojo
  Check('Q8 add-unit de una .pas sin designer bajo una raiz ancha: ninguna B (otro fichero) espera a A', V.Peor < Max(0.5, V.At / 4),
    Format('%.2f %.2f %d', [V.At, V.Peor, V.Cuantas]));
end;

procedure TCerrojoMotorV173.Mide;
begin
  EscribeDos(Base + '\settings.ini', Format('[Workspace.Bateria]'#10'Token=%s'#10'Roots=%s'#10, [TOKEN, Jaula]));
  ElFormYSuBase;
  LosDataModules;
  LaRaizAncha;
end;

initialization
  Apunta('cerrojo_motor_v173', 'el motor y el ayudante fuera del cerrojo V173', TCerrojoMotorV173);

end.
