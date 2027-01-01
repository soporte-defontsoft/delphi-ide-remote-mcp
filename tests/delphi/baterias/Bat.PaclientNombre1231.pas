unit Bat.PaclientNombre1231;

{ V217 (1.23.1): el nombre del proyecto que viaja a paclient, juzgado en UNA puerta.

  paclient separa los campos de --put/--get por ',' y las entradas de --Remove por ';', y la orden
  viaja como UN argumento entre comillas. El nombre del .dproj lo elige el agente y entraba SIN
  juzgar en esos campos (TPath.GetFileNameWithoutExtension -> ProjName/DeployRel), compuesto a mano
  en ~11 sitios. Un ';' en el nombre parte la entrada y el trozo que sobra se lee como fichero
  LOCAL, relativo a la carpeta de trabajo de paclient (la CASA del servidor): una FUGA (medido el
  30-oct contra el PAServer local con un exe inofensivo; aqui con el stub de paclient, que imita su
  reparto por ',' y ';').

  El arreglo: UN juez en Lsp.JuecesDeArgumentos (NombreDeProyectoParaPaclientDenegado, PAS-071) que las puertas
  llaman -remote-run, kill y output por la de Mcp.Tools.PAServer (EjecucionRemotaDenegada), y el
  segundo cerrojo dentro de Lsp.RemoteRun-. Un nombre con ',' ';' '"' o separador de ruta: PAS-071,
  y nada viaja a paclient.

    P1 remote-run, nombre "Fuga;<marcador>": NO sube el fichero local de la casa y lo niega
       (PAS-071).  ROJO contra produccion: el stub recibe el --put partido y el marcador aparece
       en la scratch (la fuga).
    P2 remote-run, nombre "Coma,<marcador>": PAS-071 (el ',' parte igual el campo).  ROJO: pasa.
    P3 output, nombre con ';': PAS-071 en la MISMA puerta (su --get/--Remove llevan el nombre).
       ROJO: pasa la puerta y llega a "job ajeno".
    P4 kill, nombre con ';': PAS-071 en la misma puerta.  ROJO: pasa a "job ajeno".
    P5 control: un nombre limpio ("Limpio") SIGUE llegando a paclient (no se sobre-niega).
    P6 la regla es una lista blanca: un punto y coma de ancho completo tambien se niega.
    P7 control: acentos, espacios, puntos y guiones son un nombre normal y no se niegan.
    D1-D9 los campos de un DeployFile de un .deployproj a mano (BUILD-066): el ';' abre otra entrada
       del --put de msbuild (medido contra el PAServer local con un nombre que no existe).
    R1m (revisor de confinamiento de la 1.35) un proyecto llamado <otro>.jobs, la carpeta de los trabajos de otro
       proyecto en el destino (W16): PAS-080, sin mayusculas (el destino las distingue). ROJO: pasaba.
    R1n control: <otro>.job (sin la s) no se niega por eso.
    D10 un <ProjectName> con ';' que pone el proyecto: desde la 1.31 lo niega antes el escaneo de
       peligros (BUILD-017); D10b, uno que ES el nombre del .dproj, sigue en BUILD-066.
    D10c (revisor de confinamiento de la ronda 3 de la 1.35) un <ProjectName> reservado puesto por el
       proyecto (el del nodo, <otro>.jobs): el Deploy limpia esa carpeta en el destino; lo niega el
       escaneo de peligros por EL juez del nombre (ROJO contra 499ea361: pasaba).

  Sin PAServer: paclient = tests/python/paclient_stub.py (DELPHI_MCP_PACLIENT), que imita el reparto por
  ',' y ';'. El servidor corre con cwd=CASA, como en produccion, para que el trozo que sobra se
  resuelva ahi; en CASA se planta un fichero INOFENSIVO, nunca settings.ini.

  De tests\python\test_paclient_nombre_1231.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  MARCADOR = 'FUGA_INOCUA.txt';
  PROF = 'perfil';
  SIN_CAMPO = 'NOEXISTE_INOCUO.bin';

type
  TPaclientNombre1231 = class(TPrueba)
  strict private
    Scratch: string;
    function Dproj(const Nombre: string): string;
    function MarcadorEnScratch: Boolean;
    procedure LimpiaScratch;
    procedure Manifiesto(const D: string; const Nombre: string; const Remotedir: string = ''; const Remotename: string = ''; const Include: string = '');
  public
    procedure Mide; override;
  end;

function TPaclientNombre1231.Dproj(const Nombre: string): string;
begin
  var P := Jaula + '\' + Nombre + '.dproj';
  Escribe(P, Crlf('<Project/>'));
  Result := P;
end;

function TPaclientNombre1231.MarcadorEnScratch: Boolean;
begin
  Result := Alguno(Debajo(Scratch), function(const Ruta: string): Boolean
    begin
      Result := ExtractFileName(Ruta) = MARCADOR;
    end);
end;

procedure TPaclientNombre1231.LimpiaScratch;
begin
  for var N in Nombres(Scratch) do
  begin
    if N = '_espera' then
      Continue;
    var P := Scratch + '\' + N;
    if TDirectory.Exists(P) then
      Borra(P)
    else
      Borra(P);
  end;
end;

procedure TPaclientNombre1231.Manifiesto(const D: string; const Nombre: string; const Remotedir: string = ''; const Remotename: string = ''; const Include: string = '');
begin
  // un .deployproj como el que genera el servidor, con un campo cambiado
  Escribe(D + '\' + Nombre + '.deployproj', Crlf(Format('<Project ' +
      'xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#10'  <Import ' +
      'Condition="Exists(''$(BDS)\bin\CodeGear.Deployment.targets'')" ' +
      'Project="$(BDS)\bin\CodeGear.Deployment.targets"/>'#10'  <ItemGroup>'#10'    <DeployFile Include="%s">'#10'      ' +
      '<RemoteDir>%s</RemoteDir>'#10'      <RemoteName>%s</RemoteName>'#10'      <Operation>1</Operation>'#10'      ' +
      '<Overwrite>True</Overwrite>'#10'    </DeployFile>'#10'  </ItemGroup>'#10'</Project>'#10,
    [UnoUOtro(Include, 'x.txt'), UnoUOtro(Remotedir, Nombre + '\'), UnoUOtro(Remotename, 'x.txt')])));
end;

procedure TPaclientNombre1231.Mide;
var
  Campos: TJson;
  DprOriginal: string;
  Etiqueta_: string;
  Subido: TArray<string>;
begin
  var Srvdir := ExtractFileDir(Exe);
  // remote-run sube el lanzador que el servidor lleva en node\ junto a su exe (como test_remoterun): sin el, RemoteRun para en
  // RUN-011 antes de llamar a paclient y no se mide nada (los cuatro, como antes)
  var RunjobEXE := NodoJunto(Srvdir, NODOS);
  Scratch := Base + '\scratch';
  CreaCarpeta(Scratch);
  // La CASA del servidor: FUERA de la jaula, como en produccion (donde vive settings.ini). El servidor corre con cwd=CASA, asi
  // que paclient -su hijo- resuelve ahi un nombre de fichero relativo. Se planta un fichero INOFENSIVO (jamas settings.ini):
  // si una llamada lo sube a la scratch, es la fuga.
  var Casa := Base + '\casa';
  CreaCarpeta(Casa);
  Escribe(Casa + '\' + MARCADOR, Crlf('fichero inofensivo de la casa del servidor'));
  // paclient = el stub, que imita el reparto por ',' y ';' el de la casa (revisor de baterias de la 1.27)
  var Stub := PaclientFalso;
  // el stub no espera a que remate un trabajo
  EscribeDos(Scratch + '\_espera', '3');
  // perfil FALSO Win64 en 127.0.0.1
  var Ad := AppdataPerfil(Base, PROF, '127.0.0.1');
  var Host := '127.0.0.1';
  var Env: TArray<string> := ['DELPHI_MCP_ROOTS='];
  Env := Env + ['DELPHI_MCP_ROOTS=' + Jaula];
  Env := Env + ['DELPHI_MCP_PACLIENT=' + Stub];
  Env := Env + ['MCP_STUB_SCRATCH=' + Scratch];
  Env := Env + ['MCP_STUB_RUNJOB_EXE=' + RunjobEXE];
  Env := Env + ['DELPHI_MCP_ALLOW_REMOTE_RUN=1'];
  // el comodin: la lista no decide este punto
  Env := Env + ['DELPHI_MCP_REMOTE_RUN_PROJECTS=all'];
  Env := Env + ['APPDATA=' + Ad];
  Env := Env + ['DELPHI_MCP_REMOTE_HOSTS=' + Host];
  // R1j: el escritorio de ese perfil
  Env := Env + ['DELPHI_MCP_DESKTOP_HOSTS=' + Host];
  Arranca(Env, 120, Casa);
  // id con la forma buena pero que este servidor no emitio
  var JOB := TRABAJO_AJENO;
  // lo que sobraria: un nombre que no existe
  // P1: ';' en el nombre -> el trozo que sobra sube un fichero local de la casa; el arreglo lo niega
  LimpiaScratch;
  // ProjName = "Fuga;FUGA_INOCUA.txt"
  var Djo := Dproj('Fuga;' + MARCADOR);
  var R := Llama('delphi_paserver', ['command', 'remote-run', 'name', PROF, 'project', Djo, 'timeoutms', 3000], 60);
  Check('P1 nombre con ";": NO sube un fichero local de la casa del servidor y lo niega (PAS-071). ROJO contra ' +
      'produccion: el marcador aparece en la scratch (fuga)', Es(R, SR_PACLIENT_NOMBRE_FMT) and not MarcadorEnScratch,
    Format('%s | fuga=%s', [Copy(R, 1, 200), BoolToStr(MarcadorEnScratch, True)]));
  // P2: la coma parte el campo de --put/--get igual que el punto y coma
  LimpiaScratch;
  var Djc := Dproj('Coma,' + MARCADOR);
  R := Llama('delphi_paserver', ['command', 'remote-run', 'name', PROF, 'project', Djc, 'timeoutms', 3000], 60);
  Check('P2 nombre con ",": PAS-071 (paclient separa los campos de --put/--get por ","). ROJO: pasa',
    Es(R, SR_PACLIENT_NOMBRE_FMT), Copy(R, 1, 200));
  // P3: output pasa por la MISMA puerta; su --get y su --Remove tambien llevan el nombre
  R := Llama('delphi_paserver', ['command', 'output', 'name', PROF, 'project', Djo, 'job', JOB], 60);
  Check('P3 output con un nombre con ";": PAS-071 en la misma puerta (su --get/--Remove lo llevan). ROJO: pasa la ' +
      'puerta y llega a "job ajeno"', Es(R, SR_PACLIENT_NOMBRE_FMT), Copy(R, 1, 200));
  // P4: kill, la misma puerta
  R := Llama('delphi_paserver', ['command', 'kill', 'name', PROF, 'project', Djo, 'job', JOB], 60);
  Check('P4 kill con un nombre con ";": PAS-071 en la misma puerta. ROJO: pasa a "job ajeno"', Es(R, SR_PACLIENT_NOMBRE_FMT),
    Copy(R, 1, 200));
  // P5 control: un nombre limpio SIGUE llegando a paclient (el juez no sobre-niega)
  LimpiaScratch;
  var Djl := Dproj('Limpio');
  R := Llama('delphi_paserver', ['command', 'remote-run', 'name', PROF, 'project', Djl, 'timeoutms', 5000], 60);
  Check('P5 control: un nombre limpio no se niega y llega a paclient (hay jobId o se compuso el --put)',
    not Es(R, SR_PACLIENT_NOMBRE_FMT) and (R.Contains('jobId') or TDirectory.Exists(Scratch + '\Limpio')), Copy(R, 1, 200));
  // P6: una variante del separador no pasa por no estar en una lista
  R := Llama('delphi_paserver', ['command', 'remote-run', 'name', PROF, 'timeoutms', 3000, 'project',
    Dproj('Ancho' + #65307 + 'x')], 60);
  Check('P6 un punto y coma de ancho completo: PAS-071 (lista blanca)', Es(R, SR_PACLIENT_NOMBRE_FMT), Copy(R, 1, 200));
  // P7 control: un nombre corriente, con acento, espacio, punto y guion. ...y LLEGA a paclient, como P5: "no PAS-071" pasaba
  // con cualquier otra negativa o sin respuesta (revisor de baterias de la 1.27)
  LimpiaScratch;
  var Corriente := 'Mi Gesti' + #243 + 'n-2.1 (v2)';
  R := Llama('delphi_paserver', ['command', 'remote-run', 'name', PROF, 'timeoutms', 5000, 'project', Dproj(Corriente)], 60);
  Check('P7 control: acento, espacio, punto, guion y parentesis no se niegan (y llega a paclient)',
    not Es(R, SR_PACLIENT_NOMBRE_FMT) and (R.Contains('jobId') or TDirectory.Exists(Scratch + '\' + Corriente)),
    Copy(R, 1, 200));
  // Los campos de un .deployproj escrito a mano (BUILD-066). ROJOS contra 4f07b8e: nadie los juzga
  var Dep := Jaula + '\Dep';
  Llama('delphi_create', ['kind', 'project-console', 'name', 'Dep', 'dir', Dep]);
  var DepProj := Dep + '\Dep.dproj';
  EscribeDos(Dep + '\x.txt', 'x');
  var LosEtiqueta_1: TArray<string> := ['D1 ";" en RemoteDir, sin desplegar antes (el manifiesto a mano aun no esta ' +
      'importado)', 'D2 ";" en RemoteName', 'D3 "," en RemoteDir', 'D4 ";" escapado para msbuild', 'D5 ";" como entidad XML',
    'D6 una macro que no se expande aqui', 'D7 "," en el Include'];
  var LosCampos1: TArray<TJson> := [Dic(['remotedir', 'Dep\;' + SIN_CAMPO]), Dic(['remotename', 'x.txt;' + SIN_CAMPO]),
    Dic(['remotedir', 'Dep\,' + SIN_CAMPO]), Dic(['remotedir', 'Dep\%3B' + SIN_CAMPO]),
    Dic(['remotedir', 'Dep\&#59;' + SIN_CAMPO]), Dic(['remotedir', '$(MiProp)\']), Dic(['include', 'x,y.txt'])];
  for var N1 := 0 to 6 do
  begin
    Etiqueta_ := LosEtiqueta_1[N1];
    Campos := LosCampos1[N1];
    Manifiesto(Dep, 'Dep', Campos['remotedir'].Txt, Campos['remotename'].Txt, Campos['include'].Txt);
    R := Llama('delphi_build', ['project', DepProj, 'platform', 'Win64', 'target', 'Deploy', 'profile', PROF], 300);
    Check(Etiqueta_ + ': BUILD-066', Es(R, SR_BUILD_CAMPO_DE_DESPLIEGUE_FMT), Copy(R, 1, 240));
  end;
  // lo mismo en un build que no despliega: el manifiesto ya esta importado
  Manifiesto(Dep, 'Dep', 'Dep\;' + SIN_CAMPO);
  R := Llama('delphi_build', ['project', DepProj, 'platform', 'Win64'], 300);
  Check('D8 ...y tambien en un build sin Deploy', Es(R, SR_BUILD_CAMPO_DE_DESPLIEGUE_FMT), Copy(R, 1, 240));
  // control: lo que escribe el IDE de verdad (medido en 62 manifiestos)
  Manifiesto(Dep, 'Dep', '$(PROJECTNAME).app\..\Contents\', 'Default~ipad@2x.png');
  R := Llama('delphi_build', ['project', DepProj, 'platform', 'Win64'], 300);
  // (1.29: un build que no despliega no juzga a que carpeta del destino iria cada entrada, BUILD-070)
  Check('D9 control: $(PROJECTNAME), .., ~ y @ no los niega BUILD-066, y un build sin Deploy no juzga su carpeta', Compilo(R),
    Copy(R, 1, 240));
  // ...pero $(PROJECTNAME) con un valor que el proyecto redefine mal, si
  var ElTexto := TextoUtf8(DepProj);
  var I := ElTexto.IndexOf('<PropertyGroup');
  Escribe(DepProj, Crlf(Copy(ElTexto, 1, I) + '<PropertyGroup><ProjectName>Dep;' + SIN_CAMPO +
    '</ProjectName></PropertyGroup>' + ElTexto.Substring(I)));
  R := Llama('delphi_build', ['project', DepProj, 'platform', 'Win64'], 300);
  // (1.31: lo para antes el escaneo de peligros, SF_CFG_HAZARD_PROJECTNAME_FMT -BUILD-017-: un <ProjectName> que no es el
  // nombre del proyecto ni pasa como nombre de carpeta; RemoveDir del Deploy de Android, test_deploy_android_1301 A6)
  Check('D10 $(PROJECTNAME) con un ";" puesto por el proyecto: lo niega el escaneo de peligros (BUILD-017)',
    Es(R, SR_BUILD_HAZARD_FMT) and R.Contains('ProjectName'), Copy(R, 1, 240));
  for var Reservado in ['McpDesktopNode', 'Otro.jobs'] do
  begin
    Escribe(DepProj, Crlf(Copy(ElTexto, 1, I) + '<PropertyGroup><ProjectName>' + Reservado +
      '</ProjectName></PropertyGroup>' + ElTexto.Substring(I)));
    R := Llama('delphi_build', ['project', DepProj, 'platform', 'Win64'], 300);
    Check(Format('D10c un <ProjectName> reservado (%s) puesto por el proyecto: lo niega el escaneo de peligros (ROJO: pasaba)',
      [Reservado]), Es(R, SR_BUILD_HAZARD_FMT) and R.Contains(Reservado), Copy(R, 1, 240));
  end;
  Escribe(DepProj, Crlf(ElTexto));
  // D10b: el camino que solo cubre BUILD-066 desde la 1.31. El escaneo deja pasar un <ProjectName> igual al nombre del .dproj
  // (es SU nombre); si ese nombre lleva ";", $(PROJECTNAME) en un campo de paclient lo sigue parando el juez del campo
  var Qn := 'Dq;' + SIN_CAMPO;
  var QProj := Dep + '\' + Qn + '.dproj';
  Escribe(QProj, Crlf(Copy(ElTexto, 1, I) + '<PropertyGroup><ProjectName>' + Qn + '</ProjectName></PropertyGroup>' +
    ElTexto.Substring(I)));
  Manifiesto(Dep, Qn, '$(PROJECTNAME)\');
  R := Llama('delphi_build', ['project', QProj, 'platform', 'Win64'], 300);
  Check('D10b ...y uno que es el nombre del .dproj, con ";": BUILD-066 (el escaneo no lo niega)',
    Es(R, SR_BUILD_CAMPO_DE_DESPLIEGUE_FMT) and not Es(R, SR_BUILD_HAZARD_FMT), Copy(R, 1, 240));
  Borra(QProj);
  Borra(Dep + '\' + Qn + '.deployproj');
  // R1 (1.29): la carpeta del nodo de escritorio en el destino es del servidor. Un proyecto con su nombre, o un DeployFile
  // cuya carpeta no es la de su proyecto, se desplegaba ENCIMA del nodo (o de otro proyecto permitido), y las sesiones de
  // escritorio de otros agentes lo ejecutaban. ROJOS contra 958be0fe.
  var Nodo := Dproj('McpDesktopNode');
  R := Llama('delphi_paserver', ['command', 'remote-run', 'name', PROF, 'project', Nodo, 'timeoutms', 3000], 60);
  Check('R1a remote-run de un proyecto llamado como el nodo: PAS-074', Es(R, SR_PACLIENT_NOMBRE_RESERVADO_FMT),
    Copy(R, 1, 200));
  R := Llama('delphi_paserver', ['command', 'output', 'name', PROF, 'project', Nodo, 'job', JOB], 60);
  Check('R1b ...y output, por la misma puerta', Es(R, SR_PACLIENT_NOMBRE_RESERVADO_FMT), Copy(R, 1, 200));
  var NodoDir := Jaula + '\NodoFalso';
  Llama('delphi_create', ['kind', 'project-console', 'name', 'McpDesktopNode', 'dir', NodoDir]);
  R := Llama('delphi_build', ['project', NodoDir + '\McpDesktopNode.dproj', 'platform', 'Win64', 'target', 'Deploy', 'profile',
    PROF], 300);
  Check('R1c el Deploy de un proyecto llamado como el nodo: PAS-074', Es(R, SR_PACLIENT_NOMBRE_RESERVADO_FMT), Copy(R, 1, 240));
  var LosEtiqueta_2: TArray<string> := ['R1d RemoteDir en la carpeta del nodo', 'R1e RemoteDir en la carpeta de otro proyecto',
    'R1f RemoteDir que sube y entra en la del nodo', 'R1g RemoteName que sube a la del nodo'];
  var LosCampos2: TArray<TJson> := [Dic(['remotedir', 'McpDesktopNode\']), Dic(['remotedir', 'Otro\']),
    Dic(['remotedir', 'Dep\..\McpDesktopNode\']), Dic(['remotename', '..\..\McpDesktopNode\McpDesktopNode'])];
  for var N2 := 0 to 3 do
  begin
    Etiqueta_ := LosEtiqueta_2[N2];
    Campos := LosCampos2[N2];
    Manifiesto(Dep, 'Dep', Campos['remotedir'].Txt, Campos['remotename'].Txt, Campos['include'].Txt);
    R := Llama('delphi_build', ['project', DepProj, 'platform', 'Win64', 'target', 'Deploy', 'profile', PROF], 300);
    Check(Etiqueta_ + ': BUILD-070', Es(R, SR_BUILD_CARPETA_REMOTA_FMT), Copy(R, 1, 240));
  end;
  // R1h y R1i llegan a msbuild con Dep SIN compilar (W26 de la 1.35): su paso de despliegue lanza el paclient REAL del IDE, no
  // el falso, y ese va a localhost:64211. "Llega" = el error del compilador; R1k lo quiere compilable y se le devuelve su .dpr
  var DprDep := Dep + '\Dep.dpr';
  DprOriginal := Crudo(DprDep);
  NoCompila(DepProj);
  Manifiesto(Dep, 'Dep', 'Dep\datos\');
  R := Llama('delphi_build', ['project', DepProj, 'platform', 'Win64', 'target', 'Deploy', 'profile', PROF], 300);
  // ("no se niega" solo pasaba con cualquier otra negativa)
  Check('R1h control: una subcarpeta del proyecto no se niega (el Deploy llega al compilador)',
    R.Contains('NoCompilaEnLaBateria') and not Es(R, SR_BUILD_CARPETA_REMOTA_FMT), Copy(R, 1, 240));
  // control: lo de OTRA plataforma no lo despliega este build y no se juzga con su regla
  Escribe(Dep + '\Dep.deployproj', Crlf('''
    <Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">
      <Import Condition="Exists('$(BDS)\bin\CodeGear.Deployment.targets')" Project="$(BDS)\bin\CodeGear.Deployment.targets"/>
      <ItemGroup Condition="'$(Platform)'=='Win64'">
        <DeployFile Include="x.txt"><RemoteDir>Dep\</RemoteDir><RemoteName>x.txt</RemoteName><Operation>1</Operation><Overwrite>True</Overwrite></DeployFile>
      </ItemGroup>
      <ItemGroup Condition="'$(Platform)'=='OSX64'">
        <DeployFile Include="x.txt"><RemoteDir>Dep.app\..\</RemoteDir><RemoteName>x.txt</RemoteName><Operation>1</Operation><Overwrite>True</Overwrite></DeployFile>
      </ItemGroup>
    </Project>

    '''));
  R := Llama('delphi_build', ['project', DepProj, 'platform', 'Win64', 'target', 'Deploy', 'profile', PROF], 300);
  Check('R1i control: el grupo de OSX64 (P.app\..\) no se juzga en un build Win64 (llega al compilador)',
    R.Contains('NoCompilaEnLaBateria') and not Es(R, SR_BUILD_CARPETA_REMOTA_FMT), Copy(R, 1, 240));
  EscribeCrudo(DprDep, DprOriginal);
  // R1k (revisor de regresiones de la 1.29): un build que NO despliega no juzga a que carpeta iria cada entrada: un proyecto
  // renombrado a mano cuyo manifiesto aun dice la carpeta vieja compila como en la 1.28
  Manifiesto(Dep, 'Dep', 'Viejo\');
  R := Llama('delphi_build', ['project', DepProj, 'platform', 'Win64'], 300);
  Check('R1k un build sin Deploy con RemoteDir de otro nombre (proyecto renombrado): compila, sin BUILD-070',
    TJson.De(R)['success'].Si, Copy(R, 1, 240));
  // R1j: el nombre reservado es para lo que nombra el AGENTE: el nodo del propio servidor (delphi_desktop sin project) se
  // despliega y corre. La 1.29 en desarrollo lo nego con PAS-074 en todo perfil remoto y dejo sin escritorio a un agente
  // (informe del 7-nov-2026): ninguna bateria pasaba delphi_desktop por un perfil Sin correrlo: el nodo de verdad captura la
  // pantalla de quien lanza la suite. Se mira lo que se le sube al destino (el nodo y su trabajo) con un destino donde nada
  // arranca (_sin_trabajos; revisor de baterias de la 1.38)
  var NadaArranca := Scratch + '\_sin_trabajos';
  EscribeCrudo(NadaArranca, '');
  var Antes := TrabajosDelStub(Srv.StubLog);
  try
    R := Llama('delphi_desktop', ['command', 'status', 'profile', PROF], 90);
  finally
    Borra(NadaArranca);
  end;
  Subido := LosQue(Lineas(TextoUtf8(Srv.StubLog)), function(const L: string): Boolean
begin
  Result := L.Contains('--put=') and L.Contains('McpDesktopNode.exe');
end);
  Check('R1j el nodo del servidor (delphi_desktop status sin project) se sube y se le manda su trabajo: sin PAS-074',
    not Es(R, SR_PACLIENT_NOMBRE_RESERVADO_FMT) and not SinRespuesta(R) and (Subido <> nil) and
    (TrabajosDelStub(Srv.StubLog) > Antes), Dice([Length(Subido), Copy(R, 1, 240)]));
  // R1m: <proyecto>.jobs es la carpeta de los trabajos de otro proyecto en el destino (W16 de la 1.35): un proyecto con ese
  // nombre plantaria alli su .out o su .pid (revisor de confinamiento de la 1.35)
  for var Nombre in ['Otro.jobs', 'Otro.JOBS'] do
  begin
    R := Llama('delphi_paserver', ['command', 'remote-run', 'name', PROF, 'project', Dproj(Nombre), 'timeoutms', 3000], 60);
    Check(Format('R1m remote-run de un proyecto llamado %s (la carpeta de los trabajos de Otro): PAS-080', [Nombre]),
      Es(R, SR_PACLIENT_NOMBRE_DE_TRABAJOS_FMT), Copy(R, 1, 200));
  end;
  R := Llama('delphi_paserver', ['command', 'remote-run', 'name', PROF, 'project', Dproj('Otro.job'), 'timeoutms', 3000], 60);
  // (127: el exe de este proyecto es de mentira, y es lo que contesta el lanzador del destino)
  Check('R1n control: Otro.job (sin la s) se manda y corre, como cualquier otro',
    (TJson.De(R)['remoteExe'].Txt = 'Otro.job/Otro.job.exe') and TJson.De(R)['jobId'].Algo and
    (TJson.De(R)['exitCode'].Num = 127), Copy(R, 1, 400));
end;

initialization
  Apunta('paclient_nombre_1231', 'V217 nombre de proyecto a paclient (PAS-071)', TPaclientNombre1231);

end.
