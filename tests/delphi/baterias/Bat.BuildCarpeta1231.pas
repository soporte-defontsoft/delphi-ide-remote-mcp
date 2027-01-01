unit Bat.BuildCarpeta1231;

{ Lo que las herramientas del IDE buscan en la carpeta del proyecto (V218 de la 1.23.1). msbuild pone a sus
  tareas en esa carpeta, que escribe el agente, y un build solo compila. Medido el 30-oct-2026 con Process Monitor:
  cgrc mira PRIMERO ahi su resinator.exe, y dccaarm64 busca ahi un LNKDFM380.DLL que el IDE no trae. Las sondas de
  aqui son inertes: solo dejan un fichero que dice que corrieron.

    C1 control: el proyecto compila sin nada plantado.
    C2 un resinator.exe en la carpeta del proyecto: el build se NIEGA (BUILD-065) y no se ejecuta (ROJA contra
       12c3aa6: se ejecuta con la cuenta del servicio y el build sale verde).
    C3 el mismo programa en una SUBcarpeta no estorba: compila y no se ejecuta.
    C4 quitado de la carpeta, el proyecto compila otra vez.
    C5 un LNKDFM380.DLL en la carpeta de un proyecto FMX, compilado para Android64: no se carga y compila (ROJA
       contra 12c3aa6: dccaarm64 lo carga y el build cae con E2141). Sin SDK de Android, no se mide.

  De tests\python\test_build_carpeta_1231.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  TOKEN = 'build-carpeta-1231-0123456789';
  MARCA = 'SONDA_CORRIO.txt';
  SONDA_2 = '''
    %s %s;
    %s
    uses
      System.SysUtils, System.IOUtils;
    begin
      TFile.WriteAllText(TPath.Combine(GetCurrentDir, '%s'), ParamStr(0));
    end.

    ''';

type
  TBuildCarpeta1231 = class(TPrueba)
  strict private
    procedure Proyecto(out ASale1: string; out ASale2: string; const Cli: TCliente; const Kind: string; const Nombre: string);
    function Sonda(const Cli: TCliente; const Nombre: string; EsDll: Boolean; const Plataforma: string): string;
    function Verde(const R: string): Boolean;
  public
    procedure Mide; override;
  end;

procedure TBuildCarpeta1231.Proyecto(out ASale1: string; out ASale2: string; const Cli: TCliente; const Kind: string; const Nombre: string);
begin
  var D := Jaula + '\' + Nombre;
  Cli.Call('delphi_create', ['kind', Kind, 'name', Nombre, 'dir', D]);
  ASale1 := D;
  ASale2 := D + '\' + Nombre + '.dproj';
end;

function TBuildCarpeta1231.Sonda(const Cli: TCliente; const Nombre: string; EsDll: Boolean; const Plataforma: string): string;
begin
  // un programa o una biblioteca que solo escribe el marcador en su carpeta actual
  var D: string;
  var Dproj: string;
  Proyecto(D, Dproj, Cli, 'project-console', Nombre);
  EscribeDos(D + '\' + Nombre + '.dpr', Format(SONDA_2,
    [IfThen(EsDll, 'library', 'program'), Nombre, IfThen(EsDll, '', '{$APPTYPE CONSOLE}'), MARCA]));
  var R := Cli.Call('delphi_build', ['project', Dproj, 'platform', Plataforma]);
  var Salida := D + '\' + Plataforma + '\Debug\' + Nombre + '.exe';
  Exige(Existe(Salida), Copy(R, 1, 400));
  Result := Salida;
end;

function TBuildCarpeta1231.Verde(const R: string): Boolean;
begin
  Result := R.Replace(' ', '').Contains('"success":true');
end;

procedure TBuildCarpeta1231.Mide;
begin
  var SRV_ := Base + '\srv';
  var Puerto := PuertoLibre;
  EscribeDos(SRV_ + '\settings.ini', Format('[Workspace.S]'#10'Token=%s'#10'Roots=%s'#10, [TOKEN, Jaula]));
  ArrancaHttp(Puerto, ['DELPHI_MCP_BIND_IP=127.0.0.1']);
  var Cli: TCliente := Cliente(Puerto, TOKEN, 600);
  var Prog := Sonda(Cli, 'SondaExe', False, 'Win64');
  var D: string;
  var Dproj: string;
  Proyecto(D, Dproj, Cli, 'project-console', 'Cons');
  var MarcaLeido := D + '\' + MARCA;
  var R := Cli.Call('delphi_build', ['project', Dproj, 'platform', 'Win64']);
  Check('C1 control: compila sin nada plantado', Verde(R) and not Existe(MarcaLeido), Copy(R, 1, 300));
  var Plantado := D + '\resinator.exe';
  TFile.Copy(Prog, Plantado, True);
  R := Cli.Call('delphi_build', ['project', Dproj, 'platform', 'Win64']);
  Check('C2 un resinator.exe en la carpeta del proyecto NO se ejecuta', not Existe(MarcaLeido), Copy(R, 1, 300));
  Check('C2 ...y el build lo niega y dice por que', Rechazado(R) and Es(R, SR_BUILD_PROGRAMA_EN_SU_CARPETA_FMT),
    Copy(R, 1, 300));
  if Existe(MarcaLeido) then
    Borra(MarcaLeido);
  var Sub := D + '\lib';
  CreaCarpeta(Sub);
  TFile.Move(Plantado, Sub + '\resinator.exe');
  R := Cli.Call('delphi_build', ['project', Dproj, 'platform', 'Win64']);
  Check('C3 en una subcarpeta no estorba: compila y no se ejecuta', Verde(R) and not Existe(MarcaLeido) and
    not Existe(Sub + '\' + MARCA), Copy(R, 1, 300));
  Borra(Sub);
  R := Cli.Call('delphi_build', ['project', Dproj, 'platform', 'Win64']);
  Check('C4 sin el, el proyecto compila otra vez', Verde(R), Copy(R, 1, 300));
  // C5 necesita compilar Android64: con el SDK que el IDE tiene por defecto para Android64, que se le pregunta al servidor
  // (delphi_paserver profiles). Se decidia por la palabra 'SDK' en la respuesta
  if SdkPorDefecto(Srv, 'Android64') = '' then
    Writeln('NOTA C5 no se mide: el IDE de esta maquina no tiene SDK por defecto para Android64')
  else
  begin
    var Biblio := Sonda(Cli, 'LNKDFM380', True, 'Win32');
    var F: string;
    var Fdproj: string;
    Proyecto(F, Fdproj, Cli, 'project-fmx', 'Fmx');
    var Fmarca := F + '\' + MARCA;
    TFile.Copy(Biblio, F + '\LNKDFM380.DLL', True);
    Cli.Call('delphi_config', ['project', Fdproj, 'command', 'add-platform', 'platform', 'Android64']);
    R := Cli.Call('delphi_build', ['project', Fdproj, 'platform', 'Android64']);
    Check('C5 un LNKDFM380.DLL en la carpeta del proyecto no se carga', not Existe(Fmarca), Copy(R, 1, 300));
    Check('C5 ...y Android64 compila', Verde(R), Copy(R, 1, 300));
  end;
end;

initialization
  Apunta('build_carpeta_1231', 'lo que el IDE busca en la carpeta del proyecto 1231 (V218)', TBuildCarpeta1231);

end.
