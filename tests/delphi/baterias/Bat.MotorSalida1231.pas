unit Bat.MotorSalida1231;

{ V91 de la 1.23.1: el motor en Win32 no resolvia NADA de un programa que usa
  LockBox (uTPLb_Codec), y el Code Insight del IDE si (David lo vio en el IDE,
  27-oct-2026). Medido ese dia en esta maquina (13.1) con el motor a pelo: con
  los ajustes que escribe el IDE resuelve y con los nuestros no, y de todo lo que
  los diferencia decide UNA opcion, -NU (la carpeta de salida de las unidades),
  que no dabamos. Con -NU apuntando a una carpeta VACIA ya resuelve y el motor
  no escribe nada en ella; sin ella falla aunque no haya ningun .dcu junto a las
  fuentes de LockBox. En Win64 no hace falta. La carpeta es nuestra (la cache
  del servidor, lsp-dcu), nunca la del proyecto: el motor es proceso nuestro.

    N1 los ajustes fabricados llevan -NU, a la cache del servidor y no al
       proyecto (ROJO contra 1.23.x: no habia -NU)
    N2 con uTPLb_Codec en el uses del .dpr, hover de Application resuelve
       (ROJO contra 1.23.x)
    N3 ...y completar tras "Application." da sus miembros (lo que David vio en
       el IDE)
    N4 la carpeta de -NU sigue vacia despues: el motor no escribe en ella (lo
       medido, vigilado aqui)
    C1 control: un VCL sin LockBox resuelve Application (verde con los dos)

  N2 y N3 piden LockBox (GetIt, LockBox-13) en la biblioteca del IDE: sin el,
  se dice y no se miden.

  De tests\python\test_motor_salida_1231.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.IOUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba;

const
  LINEA = '  Application.Initialize;';

type
  TMotorSalida1231 = class(TPrueba)
  strict private
    Appdata: string;
    function Vcl(const Nombre: string): string;
    procedure Posicion(out ASale1: Integer; out ASale2: Integer; const Dpr: string);
    function Hover(const Dpr: string; Tope: Integer = 90): string;
    function Ajustes(const Dpr: string): TJson;
    function Opcion(const Dpr: string; const Letra: string): string;
    function Larga_(const P: string): string;
  public
    procedure Mide; override;
  end;

function TMotorSalida1231.Vcl(const Nombre: string): string;
begin
  // en Win32: un proyecto nuevo nace con Win64 seleccionada, y en Win64 el motor resuelve sin -NU (medido; la primera pasada
  // de esta bateria salio verde en N2 contra 1.23.x por eso)
  var D := Jaula + '\' + Nombre.ToLower;
  var R := Llama('delphi_create', ['kind', 'project-vcl', 'name', Nombre, 'dir', D], 120);
  var A := Llama('delphi_config', ['command', 'set-active', 'project', D + '\' + Nombre + '.dproj', 'platform', 'Win32']);
  Check(Format('preparacion: VCL %s en Win32', [Nombre]), not Fallo(R) and not Fallo(A),
    Dice([Copy(R, 1, 200), Copy(A, 1, 200)]));
  Result := D + '\' + Nombre + '.dpr';
end;

procedure TMotorSalida1231.Posicion(out ASale1: Integer; out ASale2: Integer; const Dpr: string);
begin
  var Todos1 := Lineas(TextoUtf8(Dpr));
  for var I := 0 to High(Todos1) do
  begin
    var L := Todos1[I];
    if L = LINEA then
    begin
      ASale1 := I;
      ASale2 := L.IndexOf('Application');
      Exit;
    end;
  end;
  ASale1 := -1;
  ASale2 := -1;
end;

function TMotorSalida1231.Hover(const Dpr: string; Tope: Integer = 90): string;
begin
  // el motor arranca con la primera pregunta: se repite hasta que contesta o se agota el tope (contra 1.23.x no contesta
  // nunca)
  var L: Integer;
  var C: Integer;
  Posicion(L, C, Dpr);
  var T0 := Segundos;
  while True do
  begin
    var R := Llama('delphi_hover', ['path', Dpr, 'line', L, 'character', C], 120);
    if R.Contains('TApplication') or (Segundos - T0 > Tope) then
      Exit(R);
    Sleep(3000);
  end;
end;

function TMotorSalida1231.Ajustes(const Dpr: string): TJson;
begin
  var Fab := AjustesFabricados(Dpr, Appdata);
  if Fab <> '' then
    Result := TJson.Cargado(SinMarca(TextoUtf8(Fab))).Debe('settings')
  else
    Result := TJson.De('{}');
end;

function TMotorSalida1231.Opcion(const Dpr: string; const Letra: string): string;
begin
  var M := TRegEx.Match(Ajustes(Dpr)['dccOptions'].Txt, Format('-%s"([^"]*)"', [Letra]));
  if M.Success then
    Result := M.Groups[1].Value
  else
    Result := '';
end;

function TMotorSalida1231.Larga_(const P: string): string;
begin
  Result := Larga(P).ToLower;
end;

procedure TMotorSalida1231.Mide;
begin
  Appdata := Base + '\appdata';
  CreaCarpeta(Appdata);
  Arranca(['LOCALAPPDATA=' + Appdata], 300);
  var Salida := Appdata + '\DelphiLspMcp\lsp-dcu';
  var Sin := Vcl('Sin');
  var R := Hover(Sin);
  Check('C1 control: un VCL sin LockBox resuelve Application', R.Contains('TApplication'), Copy(R, 1, 300));
  var Con_ := Vcl('ConLb');
  var B := Crudo(Con_);
  Exige(Veces('  Vcl.Forms,'#13#10, B) = 1, Copy(B, 1, 200));
  EscribeCrudo(Con_, B.Replace('  Vcl.Forms,'#13#10, '  Vcl.Forms,'#13#10'  uTPLb_Codec,'#13#10));
  R := Hover(Con_);
  Check('preparacion: el motor corre con el compilador de Win32', (Ajustes(Con_)['dllname'].Txt).StartsWith('dcc32'),
    Ajustes(Con_)['dllname'].Txt);
  var Nu := Opcion(Con_, 'NU');
  Check('N1 los ajustes llevan -NU, a la cache del servidor y no al proyecto (ROJO contra 1.23.x)', (Nu <> '') and
    (Larga_(Nu) = Larga_(Salida)) and not Larga_(Nu).StartsWith(Larga_(Jaula)), Dice([Nu, Salida]));
  var Lockbox := Alguno(Opcion(Con_, 'U').Split([';']), function(const P: string): Boolean
begin
  Result := TFile.Exists(P + '\uTPLb_Codec.pas');
end);
  if Lockbox then
  begin
    Check('N2 con uTPLb_Codec en el uses, hover de Application resuelve (ROJO contra 1.23.x)', R.Contains('TApplication'),
      Copy(R, 1, 300));
    var L: Integer;
    var C: Integer;
    Posicion(L, C, Con_);
    R := Llama('delphi_completion', ['path', Con_, 'line', L, 'character', C + Length('Application.'), 'trigger', '.'], 120);
    Check('N3 ...y completar tras "Application." da sus miembros', R.Contains('BringToFront'), Copy(R, 1, 300));
  end
  else
  begin
    // SKIP, que run_all lista: con un print suelto salia verde sin su nucleo (revisor de baterias de la 1.27)
    Writeln('SKIP N2/N3: LockBox no esta en la biblioteca del IDE de esta maquina');
  end;
  Check('N4 la carpeta de -NU sigue vacia: el motor no escribe en ella', TDirectory.Exists(Salida) and (Nombres(Salida) = nil),
    (if TDirectory.Exists(Salida) then Junta(Nombres(Salida)) else 'no existe'));
end;

initialization
  Apunta('motor_salida_1231', 'motor: la salida de unidades de sus ajustes 1.23.1 (V91)', TMotorSalida1231);

end.
