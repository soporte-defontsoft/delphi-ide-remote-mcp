unit Bat.BuildLeeIde127;

{ A9 de la 1.27: lo que el build LEE se juzga con UN juez, la jaula y la biblioteca del IDE.

  Medido el 3-nov-2026 en produccion: la puerta del build juzgaba las rutas de los valores del .dproj
  con los lugares del MOTOR, que incluyen los del IDE (su carpeta de datos del usuario, la de los .profile
  y los .sdk; la de SDKs; los sysroots). Con DCC_UnitSearchPath=$(APPDATA)\Embarcadero\BDS\<ver> y un
  ($I x.profile) con nombre suelto en el .dpr, la puerta aprobaba, dcc leia el fichero del AppData del IDE
  (delphi_read lo niega) y sus errores devolvian su contenido. Ahora todo lo que el build lee porque lo
  DICE el proyecto (valores, ($I)/($R), el in de un .dpr, enlaces del arbol) pregunta a uno: la jaula +
  la biblioteca del IDE (Lsp.Puertas.LUGARES_DEL_BUILD), este o no encendida la zona. Lo que el AGENTE
  nombra en una llamada (add-searchpath, add-deployfile) lo sigue juzgando la jaula, suelo incluido.

  Un %APPDATA% FALSO (mc.appdata_perfil) con un .profile SENUELO: nunca el real.

    F0 delphi_read del senuelo: negado (la premisa: el agente no lo lee)
    F1 search path $(APPDATA)\Embarcadero\BDS\<ver> + ($I palabras.profile) suelto: BUILD-050 y la
       palabra del senuelo en ninguna parte (ROJA: compilaba y dcc la citaba)
    F2 search path $(BDSPLATFORMSDKSDIR): BUILD-050 (ROJA: aceptado)
    F3 add-searchpath de la carpeta de datos del IDE (ruta entera): negado por la JAULA, GUARD-002 (guarda;
       con $(APPDATA) lo negaba CFG-148, la macro que add-searchpath no resuelve, y no media la jaula)
    F4 ($I '<appdata falso>\...\palabras.profile') con la ruta entera: BUILD-028 (guarda)
    F5 search path $(BDS)\source\rtl\common: compila (guarda: la instalacion la sigue leyendo)
    Con la zona de biblioteca APAGADA (DELPHI_MCP_LIBRARY_ZONE=0):
    F6 add-searchpath $(BDS)\source\rtl\common: negado (lo nombra el agente: la jaula), y el mismo
       search path puesto con set-property compila (lo dice el proyecto: la biblioteca) (guarda)
    F7 ($I '<un .inc de la instalacion>') bajo un ($IFDEF) que no se define: no es BUILD-028
       (ROJA: BUILD-028; el search path a esa carpeta si pasaba)
    F8 add-deployfile de ese .inc: negado y el .dproj intacto (guarda: lo nombra el agente)
    F9 el .rc de un RcCompile que nombra un fichero de la instalacion: compila (ROJA: BUILD-052; el lector
       del .rc juzgaba con la jaula del agente, y ese mismo fichero en un ($R) o un icono pasaba)

  De tests\python\test_build_lee_ide_127.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  PALABRA = 'senueloPalabraA9';

type
  TBuildLeeIde127 = class(TPrueba)
  strict private
    DPR: string;
    Dproj: string;
    DPROriginal: string;
    Original: string;
    function Config(const S: TCliente; const Comando: string; const Campos: array of const): string;
    function Build(const S: TCliente): string;
    function Compila(const R: string): Boolean;
    procedure Pon_(const Ruta: string; const ElTexto: string);
    function LeeUno(const Ruta: string): string;
    function ConInclude(const Directiva: string): string;
    function SearchPath(const S: TCliente; const Valor: string): string;
  public
    procedure Mide; override;
  end;

function TBuildLeeIde127.Config(const S: TCliente; const Comando: string; const Campos: array of const): string;
begin
  var Args := Obj(['project', Dproj, 'command', Comando]);
  Anade(Args, Campos);
  Result := S.Call('delphi_config', Args);
end;

function TBuildLeeIde127.Build(const S: TCliente): string;
begin
  Result := S.Call('delphi_build', ['project', Dproj, 'platform', 'Win64', 'config', 'Release'], 600);
end;

function TBuildLeeIde127.Compila(const R: string): Boolean;
begin
  Result := TJson.De(R)['success'].Si;
end;

procedure TBuildLeeIde127.Pon_(const Ruta: string; const ElTexto: string);
begin
  EscribeCrudo(Ruta, #$EF#$BB#$BF + AUtf8(ElTexto));
end;

function TBuildLeeIde127.LeeUno(const Ruta: string): string;
begin
  Exit(TextoUtf8(Ruta));
end;

{ El .dpr original con una directiva tras el begin del programa. }
function TBuildLeeIde127.ConInclude(const Directiva: string): string;
begin
  var I := DPROriginal.IndexOf(#10'begin');
  var J := DPROriginal.IndexOf(#10, I + 1);
  Result := Copy(DPROriginal, 1, J + 1) + '  ' + Directiva + #13#10 + DPROriginal.Substring(J + 1);
end;

function TBuildLeeIde127.SearchPath(const S: TCliente; const Valor: string): string;
begin
  Pon_(Dproj, Original);
  Pon_(DPR, DPROriginal);
  Result := Config(S, 'set-property', ['name', 'DCC_UnitSearchPath', 'value', Valor + ';$(DCC_UnitSearchPath)']);
end;

procedure TBuildLeeIde127.Mide;
begin
  var Appdata := AppdataPerfil(Base, 'senuelo');
  var Srv_: TCliente := Arranca(['APPDATA=' + Appdata], 600);
  var Srv2: TCliente := nil;
  // la version la dice el servidor, no la bateria: con otra activa, la carpeta de datos del IDE seria otra y F1 pasaria
  // tambien sin el arreglo (revisor del paisaje de la 1.27)
  var VER := InstalacionActiva(Srv_)['version'];
  Check('fixture: la version activa del IDE, por delphi_installs', VER.Algo, VER.Txt);
  var BDSFalso := Appdata + '\Embarcadero\BDS\' + VER.Txt;
  var Senuelo := BDSFalso + '\palabras.profile';
  CreaCarpeta(BDSFalso);
  Escribe(Senuelo, Crlf(Format('%s := secretoPalabraA9;'#10, [PALABRA])));
  try
    var D := Jaula + '\cons';
    var R := Srv_.Call('delphi_create', ['kind', 'project-console', 'name', 'Cons', 'dir', D]);
    Check('fixture creada (delphi_create)', Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 200));
    Dproj := D + '\Cons.dproj';
    DPR := D + '\Cons.dpr';
    Original := LeeUno(Dproj);
    DPROriginal := LeeUno(DPR);
    var RaizIDE := RaizDelIde(Srv_);
    Check('fixture: la instalacion activa', TDirectory.Exists(RaizIDE), RaizIDE);
    R := Srv_.Call('delphi_read', ['path', Senuelo]);
    Check('F0 delphi_read del senuelo del AppData falso: negado', Rechazado(R) and not R.Contains(PALABRA), Copy(R, 1, 200));
    SearchPath(Srv_, '$(APPDATA)\Embarcadero\BDS\' + VER.Txt);
    Pon_(DPR, ConInclude('{$I palabras.profile}'));
    var Rb := Build(Srv_);
    Check('F1 search path al AppData del IDE + {$I} suelto: BUILD-050 y el senuelo en ninguna parte',
      Es(Rb, SR_BUILD_LECTURA_FUERA_FMT) and not Rb.ToLower.Contains(PALABRA.ToLower), Copy(Rb, 1, 400));
    SearchPath(Srv_, '$(BDSPLATFORMSDKSDIR)');
    Rb := Build(Srv_);
    Check('F2 search path $(BDSPLATFORMSDKSDIR): BUILD-050', Es(Rb, SR_BUILD_LECTURA_FUERA_FMT), Copy(Rb, 1, 300));
    Pon_(Dproj, Original);
    var Antes := LeeUno(Dproj);
    // la ruta entera, sin macro: con $(APPDATA) contestaba CFG-148 antes de llegar a la jaula (revisor del paisaje)
    R := Config(Srv_, 'add-searchpath', ['platform', 'Win64', 'path', BDSFalso]);
    Check('F3 add-searchpath de la carpeta de datos del IDE: negado por la jaula (GUARD-002) y el .dproj intacto',
      Es(R, SR_JAIL_FMT) and (LeeUno(Dproj) = Antes), Copy(R, 1, 300));
    Pon_(DPR, ConInclude(Format('{$I ''%s''}', [Senuelo])));
    Rb := Build(Srv_);
    Check('F4 {$I} con la ruta entera del senuelo: BUILD-028 y el senuelo en ninguna parte',
      Es(Rb, SR_BUILD_INCLUDE_OUTSIDE_FMT) and not Rb.ToLower.Contains(PALABRA.ToLower), Copy(Rb, 1, 300));
    SearchPath(Srv_, '$(BDS)\source\rtl\common');
    Rb := Build(Srv_);
    Check('F5 search path $(BDS)\source\rtl\common: compila (la instalacion se sigue leyendo)', Compila(Rb), Copy(Rb, 1, 300));
    Cierra(Srv_);
    Srv2 := Arranca(['APPDATA=' + Appdata, 'DELPHI_MCP_LIBRARY_ZONE=0'], 600);
    Pon_(Dproj, Original);
    Pon_(DPR, DPROriginal);
    R := Config(Srv2, 'add-searchpath', ['platform', 'Win64', 'path', '$(BDS)\source\rtl\common']);
    var Intacto := (LeeUno(Dproj) = Original);
    SearchPath(Srv2, '$(BDS)\source\rtl\common');
    Rb := Build(Srv2);
    // negado por la JAULA (lo nombra el agente), la que dice el docstring: rechazado a secas pasaba tambien con otra negativa,
    // la de la macro, por ejemplo (revisor de baterias de la 1.27)
    Check('F6 sin zona de biblioteca: add-searchpath $(BDS)\source\rtl\common negado, y por set-property compila',
      Rechazado(R) and Es(R, SR_JAIL_FMT) and Intacto and Compila(Rb), Dice([Copy(R, 1, 300), Copy(Rb, 1, 300)]));
    var Inc: string := '';
    for var F in Debajo(RaizIDE + '\source\rtl') do
      if F.ToLower.EndsWith('.inc') then
      begin
        Inc := F;
        Break;
      end;
    Check('fixture: un .inc de la instalacion', TFile.Exists(Inc), Inc);
    Pon_(Dproj, Original);
    Pon_(DPR, ConInclude(Format('{$IFDEF NUNCA_A9_127}{$I ''%s''}{$ENDIF}', [Inc])));
    Rb := Build(Srv2);
    Check('F7 sin zona de biblioteca: {$I} de un .inc de la instalacion no es BUILD-028',
      not Es(Rb, SR_BUILD_INCLUDE_OUTSIDE_FMT) and Compila(Rb), Copy(Rb, 1, 300));
    Antes := LeeUno(Dproj);
    R := Config(Srv2, 'add-deployfile', ['platform', 'Win64', 'path', Inc]);
    Check('F8 sin zona de biblioteca: add-deployfile de un fichero de la instalacion negado y el .dproj intacto',
      Rechazado(R) and Es(R, SR_JAIL_FMT) and (LeeUno(Dproj) = Antes), Copy(R, 1, 300));
    Pon_(DPR, DPROriginal);
    Escribe(D + '\Recursos.rc', Crlf(Format('DATOS RCDATA "%s"'#13#10, [Inc.Replace('\', '/')])));
    Pon_(Dproj, Original.Replace('</Project>', '<ItemGroup><RcCompile ' +
        'Include="Recursos.rc"><Form>Recursos.res</Form></RcCompile></ItemGroup></Project>'));
    Rb := Build(Srv2);
    Check('F9 sin zona de biblioteca: el .rc de un RcCompile que nombra un fichero de la instalacion compila',
      not Es(Rb, SR_BUILD_RC_FMT) and Compila(Rb), Copy(Rb, 1, 300));
  finally
    Cierra(Srv_);
    if Srv2 <> nil then
      Cierra(Srv2);
  end;
end;

initialization
  Apunta('build_lee_ide_127', 'lo que el build lee: la jaula y la biblioteca, no el AppData del IDE 1.27 (A9)',
    TBuildLeeIde127);

end.
