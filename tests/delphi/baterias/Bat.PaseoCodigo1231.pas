unit Bat.PaseoCodigo1231;

{ 1.23.1 (V114) - a tree of CODE is walked by one walker that does not go
  into what is not code below the folder it walks (WalkBajoLaRaiz: WalkFiles
  pruned by SkipBajoLaRaiz - build output, the IDE's history, .git, the trash).
  Nine readers wrote the walk and then the filter by hand, and two forgot it.
  Measured on 28-oct-2026 against the build of V110 (0a35c2a):

    W1 the project of a unit was the day's copy in the trash: a .dpr and its
       .dproj that list U by an ABSOLUTE path, remove-unit (which leaves the
       copy of both, from before the change, in app\__delphi-patch\<day>), and
       delphi_diagnostics linted U with app\__delphi-patch\<day>\App.dproj -
       the walk below a level went into the trash and FindDproj did not filter
       it. Control: before the remove-unit, App itself.
    W2 delphi_test discover under an ancestor named Release found no project
       (SkipIdeArtifacts on the ABSOLUTE path); control: the same under Otra
    W3 delphi_package under an ancestor named dcu packed nothing ('\dcu\' on the
       absolute path); a dcu\ BELOW the folder is still left out (control)
    W4 control of the readers that filtered by hand and now walk pruned:
       delphi_symbols of a folder shows its own unit and not the ones in its
       Win64\ or in its trash

  W1-W3 are RED against the build before (pass its exe as argument); W4 is
  green with both.

  De tests\python\test_paseo_codigo_1231.py. }

interface

implementation

uses
  System.SysUtils, Lsp.Papelera, Bat.Ide, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  UNIDAD = '''
    unit %s;
    interface
    procedure P;
    implementation
    procedure P; begin end;
    end.

    ''';

type
  TPaseoCodigo1231 = class(TPrueba)
  strict private
    procedure EscribeUnidad(const Ruta: string; const Nombre: string);
    procedure Reescribe(const Ruta: string; const Viejo: string; const Nuevo: string);
    function Diag(const Ruta: string): TJson;
    procedure ProyectoDe(out ASale1: string; out ASale2: TJson; const Ruta: string);
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function TPaseoCodigo1231.SitioDelExe: string;
begin
  Result := '';
end;

procedure TPaseoCodigo1231.EscribeUnidad(const Ruta: string; const Nombre: string);
begin
  CreaCarpeta(ExtractFileDir(Ruta));
  EscribeDos(Ruta, Format(UNIDAD, [Nombre]));
end;

{ Cambia viejo por nuevo UNA vez en un fichero de texto, con su BOM si lo tiene (a mano: sin la copia del dia que dejaria una tool). }
procedure TPaseoCodigo1231.Reescribe(const Ruta: string; const Viejo: string; const Nuevo: string);
begin
  var ElCrudo := Crudo(Ruta);
  var Bom := ElCrudo.StartsWith('ï»¿');
  var T := SinMarca(DeUtf8(ElCrudo));
  Exige(T.Contains(Viejo), Dice([Ruta, Copy(T, 1, 300)]));
  T := StringReplace(T, Viejo, Nuevo, []);
  EscribeCrudo(Ruta, IfThen(Bom, 'ï»¿', '') + AUtf8(T));
end;

function TPaseoCodigo1231.Diag(const Ruta: string): TJson;
begin
  var R: string := '';
  for var X := 0 to 7 do
  begin
    R := Llama('delphi_diagnostics', ['path', Ruta], 300);
    if not R.Contains('"in-progress"') then
      Break;
  end;
  Result := TJson.De(R);
  if not Result.Algo then
    Result := Dic(['crudo', R]);
end;

{ El proyecto con el que diagnostics linto esa unidad, en su forma real y larga ('' si no linto: su negativa va en el crudo). }
procedure TPaseoCodigo1231.ProyectoDe(out ASale1: string; out ASale2: TJson; const Ruta: string);
begin
  var D := Diag(Ruta);
  ASale1 := (if D['project'].Algo then Larga(RutaReal(D['project'].Txt)).ToLower else '');
  ASale2 := D;
end;

procedure TPaseoCodigo1231.Mide;
var
  Nombre: string;
begin
  var Appdata := Base + '\appdata';
  CreaCarpeta(Appdata);
  Arranca(['DELPHI_MCP_ROOTS=' + Base, 'LOCALAPPDATA=' + Appdata], 600);
  // W1
  var P := Base + '\w1\P';
  var APP := P + '\app';
  var R := Llama('delphi_create', ['kind', 'project-console', 'name', 'App', 'dir', APP]);
  Check('W1 preparacion: la consola App', not Fallo(R), Copy(R, 1, 200));
  var Dproj := APP + '\App.dproj';
  var U := P + '\shared\U.pas';
  EscribeUnidad(U, 'U');
  // el .dpr y el .dproj la nombran por su ruta ABSOLUTA, escritos a mano: la primera edicion del dia sera el remove-unit, y su
  // copia aun la listara
  Reescribe(APP + '\App.dpr', 'System.SysUtils;', Format('System.SysUtils,'#13#10'  U in ''%s'';', [U]));
  Reescribe(Dproj, '</DelphiCompile>', Format('</DelphiCompile>'#13#10'        <DCCReference Include="%s"/>', [U]));
  var PLeido: string;
  var D: TJson;
  ProyectoDe(PLeido, D, U);
  Check('W1 control: App, que la lista, es su proyecto', PLeido = Larga(Dproj).ToLower, Dice([PLeido, Copy(D.Txt, 1, 200)]));
  R := Llama('delphi_config', ['command', 'remove-unit', 'project', Dproj, 'path', U]);
  Check('W1 preparacion: remove-unit', Abre(R, SN_UNIT_REMOVED_FMT) or not Fallo(R), Copy(R, 1, 200));
  var LasCopias := LosQue(Debajo(APP), function(const C: string): Boolean
begin
  Result := ExtractFileDir(C).ToLower.Contains(PAPELERA.ToLower);
end);
  var LosNombres := Ordena(Cada(LasCopias, function(C: string): string
begin
  Result := ExtractFileName(C).ToLower;
end));
  Check('W1 preparacion: la papelera tiene la copia del dia del .dpr y del .dproj, y la del .dpr aun lista U',
    Iguales(LosNombres, ['app.dpr', 'app.dproj']) and Alguno(LasCopias, function(const C: string): Boolean
begin
  Result := C.ToLower.EndsWith('.dpr') and SinMarca(DeUtf8(Crudo(C))).Contains('U in');
end), Junta(LosNombres));
  ProyectoDe(PLeido, D, U);
  Check('W1 tras el remove-unit, su proyecto no es la copia de la papelera: ninguno la sirve (LSP-035)', (PLeido = '') and
    Abre(D['crudo'].Txt, SR_LSP_LINT_SIN_AJUSTES_FMT), Dice([PLeido, Copy(D.Txt, 1, 200)]));
  // W2
  for Nombre in ['Release', 'Otra'] do
  begin
    var DT := Base + '\w2\' + Nombre + '\t';
    R := Llama('delphi_create', ['kind', 'project-test', 'name', 'PT', 'dir', DT]);
    Check(Format('W2 preparacion: un proyecto de test bajo %s', [Nombre]), not Fallo(R), Copy(R, 1, 200));
    var Pr := LosQue(DeCadaGrupo(TJson.De(Llama('delphi_test', ['command', 'discover', 'path', DT])), 'projects'),
      function(const XLeido: TJson): Boolean
begin
  Result := (ExtractFileName(RutaReal(XLeido['path'].Txt)).ToLower = 'pt.dpr');
end);
    Check(Format('W2 discover bajo un antepasado llamado %s: encuentra su proyecto%s',
      [Nombre, IfThen((Nombre = 'Release'), '', ' (control)')]), Length(Pr) = 1, IntToStr(Length(Pr)));
  end;
  // W3
  for Nombre in ['dcu', 'nodcu'] do
  begin
    var PK := Base + '\w3\' + Nombre + '\pk';
    CreaCarpeta(PK + '\dcu');
    EscribeDos(PK + '\leeme.txt', 'hola'#10);
    EscribeCrudo(PK + '\App.exe', 'MZ' + StringOfChar(#0, 64));
    EscribeDos(PK + '\dcu\dentro.txt', 'no va'#10);
    R := Llama('delphi_package', ['dir', PK]);
    var Z := Base + '\w3\' + Nombre + '\pk-deploy.zip';
    var Dentro_: TArray<string>;
    if TFile.Exists(Z) then
      Dentro_ := Ordena(Cada(NombresDelZip(Z), function(N: string): string
begin
  Result := N.Replace('\', '/').ToLower;
end))
    else
      Dentro_ := nil;
    Check(Format('W3 package bajo un antepasado llamado %s: lo suyo entra y su dcu\ de debajo no%s',
      [Nombre, IfThen((Nombre = 'dcu'), '', ' (control)')]), Iguales(Dentro_, ['app.exe', 'leeme.txt']),
      Dice([Junta(Dentro_), Copy(R, 1, 200)]));
  end;
  // W4
  var F4 := Base + '\w4\f';
  EscribeUnidad(F4 + '\UPropia.pas', 'UPropia');
  EscribeUnidad(F4 + '\Win64\USalida.pas', 'USalida');
  EscribeUnidad(F4 + '\' + PAPELERA + '\dia\UCopia.pas', 'UCopia');
  R := Llama('delphi_symbols', ['path', F4], 300);
  var Vistas := Ordena(Cada(DeCadaGrupo(TJson.De(R), 'units'), function(const ULeido: TJson): string
begin
  Result := ExtractFileName(RutaReal(ULeido.Debe('path').Txt)).ToLower;
end));
  Check('W4 control: symbols de una carpeta ensena su unidad y no las de Win64\ ni las de la papelera',
    Iguales(Vistas, ['upropia.pas']), Dice([Junta(Vistas), Copy(R, 1, 300)]));
  Cierra(Srv);
end;

initialization
  Apunta('paseo_codigo_1231', 'paseo-codigo-1231 battery', TPaseoCodigo1231);

end.
