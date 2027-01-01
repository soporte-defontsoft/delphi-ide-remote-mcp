unit Bat.SetVersion1201;

{ 1.20.1 - set-version on a project the IDE made. The version information
  the IDE writes when "Include version information" is checked is the
  FileVersion key of VerInfo_Keys - the key the build takes the binary's
  version from - and the four VerInfo_MajorVer.. numbers only once the version
  is no longer 1.0.0.0. set-version asked for VerInfo_MajorVer and refused with
  CFG-003 every new project of the IDE and 284 of the 296 .dproj of the 37.0
  samples that include the version (Hermes, targeted test of 1.20.1, measured
  17-oct-2026). The fixtures are the IDE's own templates (ObjRepos), found where
  delphi_installs says the installation is.

    V1  the IDE's VCL template (SDIApp): set-version answers, and says what it
        had (the key: 1.0.0.0)
    V2  ...the four numbers enter in the group that holds the FileVersion key,
        right before its VerInfo_Keys, and the keys say the new version
    V3  ...and nothing else of the file changes
    V4  the judge: the binary built from it carries that version (FILEVERSION)
    V5  the IDE's FMX template (Tabbed): one block per group with the key
        (Base_Win32 and Base_Win64), none elsewhere, nothing else changed
    V6  a project with no version information at all: CFG-003, nothing written
    V7  a console delphi_create makes is born as the IDE makes one (projects
        the 37.0 IDE had just created, 17-oct-2026): the keys and no
        VerInfo_IncludeVerInfo, and ($R *.res) in its .dpr; set-version writes
        it and says the binary does not carry it (SF_CFG_VERSION_NO_INCLUIDA, a
        fragment of its answer) - and the built exe
        indeed carries none
    V8  a VCL, FMX or package project delphi_create makes includes the version
        in Base_Win32 and Base_Win64, and set-version maintains it there
    V9  the judge: the exe of a VCL project just created carries the version
    V10 include=true (the wall of the targeted test: no tool could check
        "Include version information"): on the console, VerInfo_IncludeVerInfo
        =true in Base_Win32 and Base_Win64, right before the numbers as the IDE
        lays it out, the answer says so - and the judge: its exe carries it
    V11 ...again: no second VerInfo_IncludeVerInfo, the file does not change
    V12 include with another command is refused, not ignored
    V13 a .dproj in delphi_edit and delphi_textedit: the SAME answer, and it
        names delphi_config (they sent the agent to each other: EDIT-032 to
        delphi_textedit, TEXT-001 to the IDE / delphi_create)

  V1-V5 and V7-V13 are RED with the binary before this fix, V10-V13 also with
  eb35410, the first fix (run the battery
  with it as argument); V6 is green with both.

  De tests\python\test_set_version_1201.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TSetVersion1201 = class(TPrueba)
  strict private
    NUM: TArray<string>;
    Repos: string;
    function Plantilla(const Sub: string; const Nombre: string): string;
    function Esperado(const Antes: string): string;
    function SetVersion(const Dproj: string): string;
    function Crea(const Kind: string; const Nombre: string): string;
    function GruposCon(const X: string; const Tag: string): TArray<string>;
    function Reescribe(const PLeido: string; const Cambio: TFunc<string, string>): string;
    function EnCdata(const X: string): string;
    function ConNumeros(const X: string): string;
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function TSetVersion1201.SitioDelExe: string;
begin
  Result := '';
end;

{ Una copia de la plantilla ObjRepos\en\<sub> del IDE. }
function TSetVersion1201.Plantilla(const Sub: string; const Nombre: string): string;
begin
  var D := Base + '\' + Nombre;
  TDirectory.Copy(Repos + '\' + Sub, D);
  Result := D;
end;

{ Lo que tiene que quedar: los cuatro numeros delante de cada VerInfo_Keys que lleva FileVersion, con su sangria y el salto del fichero, y las claves con la version nueva. Nada mas. }
function TSetVersion1201.Esperado(const Antes: string): string;
begin
  var Eol := IfThen(Antes.Contains(#13#10), #13#10, #10);
  var X := Sustituye(Antes, '([ \t]*)(<VerInfo_Keys>[^<]*FileVersion=)', function(M: TMatch): string
begin
  Result := string.Join('', Cada(NUM, function(N: string): string
begin
  Result := M.Groups[1].Value + N + Eol;
end)) + M.Groups[1].Value + M.Groups[2].Value;
end);
  Result := TRegEx.Replace(X, '((?:File|Product)Version=)[\d.]+', '${1}2.3.4.5');
end;

function TSetVersion1201.SetVersion(const Dproj: string): string;
begin
  Result := Llama('delphi_config', ['project', Dproj, 'command', 'set-version', 'version', '2.3.4.5']);
end;

function TSetVersion1201.Crea(const Kind: string; const Nombre: string): string;
begin
  var D := Base + '\' + Nombre;
  var R := Llama('delphi_create', ['kind', Kind, 'name', Nombre, 'dir', D]);
  Check(Format('%s creado (%s)', [Nombre, Kind]), Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 200));
  Result := D + '\' + Nombre + '.dproj';
end;

function TSetVersion1201.GruposCon(const X: string; const Tag: string): TArray<string>;
begin
  Result := nil;
  for var M in TRegEx.Matches(X, '<PropertyGroup Condition="([^"]*)">(.*?)</PropertyGroup>', [roSingleLine]) do
    if M.Groups[2].Value.Contains(Tag) then
      Result := Result + [TRegEx.Match(M.Groups[1].Value.Trim, '''\$\((\w+)\)''!=''''$').Groups[1].Value];
  Result := Ordena(Result);
end;

function TSetVersion1201.Reescribe(const PLeido: string; const Cambio: TFunc<string, string>): string;
begin
  var B := Crudo(PLeido);
  var Bom := IfThen(B.StartsWith('ï»¿'), 'ï»¿', '');
  EscribeCrudo(PLeido, Bom + AUtf8(Cambio(DeUtf8(B.Substring(Length(Bom))))));
  Result := Crudo(PLeido);
end;

function TSetVersion1201.EnCdata(const X: string): string;
begin
  Result := TRegEx.Replace(X, '<VerInfo_Keys>([^<]*)</VerInfo_Keys>', '<VerInfo_Keys><![CDATA[$1]]></VerInfo_Keys>');
end;

function TSetVersion1201.ConNumeros(const X: string): string;
begin
  Result := Sustituye(X, '([ \t]*)(<VerInfo_Keys>)', function(M: TMatch): string
begin
  Result := M.Groups[1].Value + '<VerInfo_MajorVer>1</VerInfo_MajorVer>'#13#10 + M.Groups[1].Value + M.Groups[2].Value;
end);
end;

procedure TSetVersion1201.Mide;
var
  P: string;
  Etiqueta_: string;
  Nombre: string;
begin
  Arranca(['DELPHI_MCP_ROOTS=' + Base], 600);
  // un trozo de la respuesta (SF_) no lleva etiqueta: se busca por su frase
  var NOIncluida := Copy(SF_CFG_VERSION_NO_INCLUIDA.Trim, 1, 40);
  var Incluida := TrozoDeFormato(SF_CFG_VERSION_INCLUIDA_FMT, 0);
  // donde esta la instalacion: lo dice el servidor, no se supone
  var Raiz := RaizDelIde(Srv);
  Repos := Raiz + '\ObjRepos\en';
  Check('la instalacion activa trae sus plantillas (ObjRepos)', TDirectory.Exists(Repos), Raiz);
  NUM := ['<VerInfo_MajorVer>2</VerInfo_MajorVer>', '<VerInfo_MinorVer>3</VerInfo_MinorVer>',
    '<VerInfo_Release>4</VerInfo_Release>', '<VerInfo_Build>5</VerInfo_Build>'];
  // V1..V4 la plantilla VCL del IDE
  var SDI := Plantilla('DelphiWin32\SDIApp', 'Sdi');
  var P1 := SDI + '\SDIAPP.dproj';
  var B1 := Crudo(P1);
  var Antes := TalCual(P1);
  Check('V1 la plantilla VCL lleva la clave y no los numeros (lo que mide la bateria)',
    (Veces('FileVersion=1.0.0.0', Antes) = 1) and not Antes.Contains('<VerInfo_MajorVer'), '');
  var R := SetVersion(P1);
  var X := TalCual(P1);
  Check('V1 set-version contesta en la plantilla VCL del IDE', Abre(R, SN_CONFIG_VERSION_OK_FMT), Copy(R, 1, 300));
  Check('V1 ...y dice lo que tenia: la clave, 1.0.0.0', R.Contains('(was 1.0.0.0)'), Copy(R, 1, 200));
  Check('V2 los cuatro numeros, delante de la VerInfo_Keys de su grupo, y las claves en 2.3.4.5',
    TRegEx.Match(X, '<VerInfo_MajorVer>2</VerInfo_MajorVer>\s*<VerInfo_MinorVer>3</VerInfo_MinorVer>\s*<VerInfo_Release>4</VerInfo_Release>\s*<VerInfo_Build>5</VerInfo_Build>\s*<VerInfo_Keys>[^<]*FileVersion=2\.3\.4\.5;[^<]*ProductVersion=2\.3\.4\.5').Success, Junta(Copy(Todas(X, '<VerInfo_\w+>[^<]*'), 0, 8)));
  Check('V3 ...y nada mas cambia (ni la codificacion)', (X = Esperado(Antes)) and (Copy(Crudo(P1), 1, 3) = Copy(B1, 1, 3)), '');
  R := Llama('delphi_build', ['project', P1, 'platform', 'Win32', 'config', 'Debug'], 600);
  var Exe_ := SDI + '\Win32\Debug\SDIAPP.exe';
  Check('V4 el juez: el binario compilado lleva la version 2.3.4.5', TFile.Exists(Exe_) and (VersionDelExe(Exe_) = '2.3.4.5'),
    (if TFile.Exists(Exe_) then VersionDelExe(Exe_) else 'sin exe') + ' ' + Copy(R, 1, 200));
  // V5 la plantilla FMX del IDE: la clave en dos grupos
  var TAB := Plantilla('MobileApps\Tabbed', 'Tab');
  var P5 := TAB + '\TabbedApplication.dproj';
  Antes := TalCual(P5);
  R := SetVersion(P5);
  X := TalCual(P5);
  var Con_: TArray<string> := nil;
  var ConClave: TArray<string> := nil;
  for var M in TRegEx.Matches(X, '<PropertyGroup Condition="([^"]*)">(.*?)</PropertyGroup>', [roSingleLine]) do
  begin
    if M.Groups[2].Value.Contains('<VerInfo_MajorVer>') then
      Con_ := Con_ + [M.Groups[1].Value];
    if TRegEx.IsMatch(M.Groups[2].Value, '<VerInfo_Keys>[^<]*FileVersion=') then
      ConClave := ConClave + [M.Groups[1].Value];
  end;
  Check('V5 set-version contesta en la plantilla FMX del IDE', Abre(R, SN_CONFIG_VERSION_OK_FMT), Copy(R, 1, 300));
  Check('V5 ...un bloque en cada grupo con la clave (Base_Win32 y Base_Win64) y en ninguno mas',
    Iguales(Ordena(Con_), Ordena(ConClave)) and (Length(Con_) = 2) and Todos(Con_, function(const C: string): Boolean
begin
  Result := C.Contains('Win32') or C.Contains('Win64');
end), Junta(Con_));
  Check('V5 ...y nada mas cambia (Android, iOS, macOS intactos)', X = Esperado(Antes), '');
  // V6 un proyecto sin informacion de version
  var P6 := Crea('project-console', 'Sin');
  var B := Crudo(P6);
  var T := TRegEx.Replace(SinMarca(DeUtf8(B)), '[ \t]*<VerInfo_(?:Keys|IncludeVerInfo)>[^<]*</VerInfo_\w+>\r\n', '');
  Exige(not T.Contains('VerInfo_Keys'), 'la fixture no mide');
  EscribeCrudo(P6, IfThen(B.StartsWith('ï»¿'), 'ï»¿', '') + AUtf8(T));
  var B6 := Crudo(P6);
  R := SetVersion(P6);
  Check('V6 sin clave ni numeros: CFG-003', Rechazado(R) and Abre(R, SR_CONFIG_VERSION_SIN_VERINFO), Copy(R, 1, 300));
  Check('V6 ...y no se escribe nada', Crudo(P6) = B6, '');
  // V7 una consola: las claves y no VerInfo_IncludeVerInfo, como la crea el IDE
  var P7 := Crea('project-console', 'Cons');
  X := TalCual(P7);
  Check('V7 la consola nace como la del IDE: las claves en Base_Win32 y Base_Win64, sin IncludeVerInfo',
    Iguales(GruposCon(X, 'FileVersion=1.0.0.0'), ['Base_Win32', 'Base_Win64']) and not X.Contains('VerInfo_IncludeVerInfo'),
    Junta(GruposCon(X, 'VerInfo_')));
  Check('V7 ...y su .dpr enlaza el recurso, como la plantilla del IDE',
    TalCual(P7.Substring(0, Length(P7) - 6) + '.dpr').Contains('{$APPTYPE CONSOLE}'#13#10#13#10'{$R *.res}'#13#10#13#10'uses'),
    '');
  R := SetVersion(P7);
  Check('V7 set-version lo escribe', Abre(R, SN_CONFIG_VERSION_OK_FMT) and (Veces('FileVersion=2.3.4.5;', TalCual(P7)) = 2),
    Copy(R, 1, 300));
  Check('V7 ...y dice que el binario no la lleva', R.Contains(NOIncluida), Cola(R, 400));
  R := Llama('delphi_build', ['project', P7, 'platform', 'Win64', 'config', 'Debug'], 600);
  Exe_ := Base + '\Cons\Win64\Debug\Cons.exe';
  Check('V7 el juez lo confirma: el exe de la consola compila y no lleva version', TFile.Exists(Exe_) and
    (VersionDelExe(Exe_) = ''), Copy(R, 1, 300));
  // V8 VCL, FMX y paquete, recien creados
  var Filas1: TArray<TArray<string>> := [
    ['project-vcl', 'Vcl8'],
    ['project-fmx', 'Fmx8'],
    ['project-package', 'Pkg8']];
  for var Fila in Filas1 do
  begin
    var Kind := Fila[0];
    Nombre := Fila[1];
    P := Crea(Kind, Nombre);
    X := TalCual(P);
    Check(Format('V8 %s nace con la version incluida en Base_Win32 y Base_Win64', [Nombre]),
      Iguales(GruposCon(X, '<VerInfo_IncludeVerInfo>true'), ['Base_Win32', 'Base_Win64']) and
      Iguales(GruposCon(X, 'FileVersion=1.0.0.0'), ['Base_Win32', 'Base_Win64']), Junta(GruposCon(X, 'VerInfo_')));
    R := SetVersion(P);
    X := TalCual(P);
    Check(Format('V8 %s: set-version contesta, sin decir que no la lleva', [Nombre]), Abre(R, SN_CONFIG_VERSION_OK_FMT) and
      not R.Contains(NOIncluida), Copy(R, 1, 300));
    Check(Format('V8 %s: los cuatro numeros en los dos grupos de la clave', [Nombre]),
      Iguales(GruposCon(X, '<VerInfo_MajorVer>2</VerInfo_MajorVer>'), ['Base_Win32', 'Base_Win64']) and
      (Veces('FileVersion=2.3.4.5;', X) = 2), Junta(GruposCon(X, 'VerInfo_')));
  end;
  // V9 el juez sobre lo que crea delphi_create
  var P9 := Base + '\Vcl8\Vcl8.dproj';
  R := Llama('delphi_build', ['project', P9, 'platform', 'Win64', 'config', 'Debug'], 600);
  Exe_ := Base + '\Vcl8\Win64\Debug\Vcl8.exe';
  Check('V9 el exe del proyecto VCL recien creado lleva la version 2.3.4.5', TFile.Exists(Exe_) and
    (VersionDelExe(Exe_) = '2.3.4.5'), (if TFile.Exists(Exe_) then VersionDelExe(Exe_) else 'sin exe') + ' ' + Copy(R, 1, 200));
  // V10..V12 include=true: lo que hace la casilla del IDE
  R := Llama('delphi_config', ['project', P7, 'command', 'set-version', 'version', '3.0.0.1', 'include', True]);
  X := TalCual(P7);
  Check('V10 include=true en la consola: contesta y dice que el binario la lleva', Abre(R, SN_CONFIG_VERSION_OK_FMT) and
    R.Contains(Incluida) and not R.Contains(NOIncluida), Cola(R, 300));
  Check('V10 ...VerInfo_IncludeVerInfo=true en Base_Win32 y Base_Win64, delante de los numeros (como el IDE)',
    Iguales(GruposCon(X, '<VerInfo_IncludeVerInfo>true'), ['Base_Win32', 'Base_Win64']) and
    (Length(Todas(X, '<VerInfo_IncludeVerInfo>true</VerInfo_IncludeVerInfo>\r\n[ \t]*<VerInfo_MajorVer>3<')) = 2),
    Junta(Copy(Todas(X, '<VerInfo_\w+>[^<]*'), 0, 12)));
  R := Llama('delphi_build', ['project', P7, 'platform', 'Win64', 'config', 'Debug'], 600);
  Exe_ := Base + '\Cons\Win64\Debug\Cons.exe';
  Check('V10 el juez: el exe de la consola lleva ahora la version 3.0.0.1', TFile.Exists(Exe_) and
    (VersionDelExe(Exe_) = '3.0.0.1'), (if TFile.Exists(Exe_) then VersionDelExe(Exe_) else 'sin exe') + ' ' + Copy(R, 1, 200));
  var B10 := Crudo(P7);
  R := Llama('delphi_config', ['project', P7, 'command', 'set-version', 'version', '3.0.0.1', 'include', True]);
  Check('V11 otra vez: contesta, sin un segundo IncludeVerInfo y sin cambiar el fichero',
    Abre(R, SN_CONFIG_VERSION_OK_FMT) and (Crudo(P7) = B10) and (Veces('<VerInfo_IncludeVerInfo>', TalCual(P7)) = 2),
    Copy(R, 1, 200));
  R := Llama('delphi_config', ['project', P7, 'command', 'view', 'include', True]);
  Check('V12 include con otro comando: se dice, no se ignora', Rechazado(R) and Abre(R, SR_CONFIG_NO_ES_DEL_COMANDO_FMT) and
    R.Contains('include'), Copy(R, 1, 300));
  // V13 un .dproj en las dos tools de edicion: el mismo texto, que manda a delphi_config
  var R1 := Llama('delphi_edit', ['path', P7, 'old', '<Project', 'new', '<Project']);
  var R2 := Llama('delphi_textedit', ['path', P7, 'old', '<Project', 'new', '<Project']);
  Check('V13 delphi_edit y delphi_textedit con un .dproj: EDIT-128 los dos, que nombra delphi_config',
    Abre(R1, SR_EDIT_FICHERO_DE_PROYECTO_FMT) and Abre(R2, SR_EDIT_FICHERO_DE_PROYECTO_FMT) and
    R1.Contains('delphi_config') and R1.Contains('delphi_create') and (Crudo(P7) = B10),
    Junta([Copy(R1, 1, 160), Copy(R2, 1, 160)]));
  // V13b un .groupproj: EDIT-128 decia "delphi_create writes a new one", y delphi_create no crea grupos (Qwen4 por Hermes,
  // completo de la r8 de la 1.38: ~10 turnos hasta subirlo con delphi_upload). Dice quien lo escribe ----
  var G13 := Base + '\Grupo13.groupproj';
  var R3 := Llama('delphi_textedit', ['path', G13, 'create', True, 'content',
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#10'</Project>']);
  Check('V13b delphi_textedit create de un .groupproj: EDIT-128, sin mandar a delphi_create, con delphi_upload, nada escrito',
    Abre(R3, SR_EDIT_FICHERO_DE_PROYECTO_FMT) and not R3.Contains('delphi_create') and R3.Contains('delphi_upload') and
    R3.Contains('delphi_config') and not Existe(G13), Copy(R3, 1, 300));
  // V14..V16 una clave FileVersion que el build lee y el escritor no reescribe en su sitio (A3 de la 1.27): dentro de un
  // CDATA, o con una entidad en el nombre. El juez (el lector de view, como msbuild) la lee; el escritor trabaja sobre el
  // texto escrito. Decia CFG-003 ("no hay") o escribia los numeros, dejaba la clave y contestaba OK, y el binario salia con la
  // version vieja (la clave manda: V4). Ahora CFG-146 y nada escrito.
  for var Caso in ['V14 la clave en un CDATA, sin numeros', 'V15 la clave en un CDATA, con los numeros',
    'V16 una entidad en el nombre (File&#86;ersion), con los numeros'] do
  begin
    P := Crea('project-console', (if Caso.StartsWith('V16') then 'Ent' else 'Cd') + Copy(Caso, 2, 2));
    B := Reescribe(P, function(X: string): string
begin
  if Caso.StartsWith('V14') then
    Result := EnCdata(X)
  else if Caso.StartsWith('V15') then
    Result := ConNumeros(EnCdata(X))
  else
    Result := ConNumeros(X.Replace('FileVersion=', 'File&#86;ersion='));
end);
    R := SetVersion(P);
    Check(Caso + ': CFG-146, con lo que el build toma de la clave (1.0.0.0)', Rechazado(R) and
      Abre(R, SR_CONFIG_VERSION_CLAVE_NO_REESCRIBIBLE_FMT) and R.Contains('1.0.0.0'), Copy(R, 1, 300));
    Check(Caso + ': ...y no se escribe nada', Crudo(P) = B, '');
  end;
  // V17 la clave que el escritor no reescribe en OTRO build que el de por defecto (revisor del paisaje del parche 1.26.1): la
  // consola lleva la clave en Base_Win32 y en Base_Win64; con la del build que NO es el de por defecto en un CDATA, set-
  // version releia solo el de por defecto, contestaba OK y ese otro build compilaba con la version vieja. Ahora relee CADA
  // build que compila el proyecto: CFG-146 y nada escrito.
  P := Crea('project-console', 'Cd17');
  var Defecto := TJson.De(Llama('delphi_config', ['project', P, 'command', 'view']))['defaultPlatform'];
  var Otro := (if Defecto.Txt = 'Win32' then 'Win64' else if Defecto.Txt = 'Win64' then 'Win32' else '');
  Check('V17 premisa: el de por defecto es Win32 o Win64 y el otro lleva su clave', (Otro <> '') and
    Iguales(GruposCon(TalCual(P), 'FileVersion=1.0.0.0'), ['Base_Win32', 'Base_Win64']), Defecto.Txt);
  B := Reescribe(P, function(X: string): string
begin
  Result := TRegEx.Create(Format('(<PropertyGroup ' +
      'Condition=\"''\$\(Base_%s\)''!=''''\">.*?<VerInfo_Keys>)([^<]*)(</VerInfo_Keys>)', [Otro]), [roSingleLine]).Replace(X,
    '$1<![CDATA[$2]]>$3', 1);
end);
  Check(Format('V17 premisa: solo la clave de Base_%s va en un CDATA', [Otro]), Veces('<![CDATA[', B) = 1, '');
  R := SetVersion(P);
  Check('V17 la clave en un CDATA en el build que no es el de por defecto: CFG-146 con lo que ese build toma (1.0.0.0)',
    Rechazado(R) and Abre(R, SR_CONFIG_VERSION_CLAVE_NO_REESCRIBIBLE_FMT) and R.Contains('1.0.0.0'), Copy(R, 1, 300));
  Check('V17 ...y no se escribe nada', Crudo(P) = B, '');
  // V18 la version comercial (informe de campo del 26-dic-2026): ProductVersion con menos de cuatro numeros la puso alguien, y
  // set-version escribia encima la entera, en todos los grupos, sin vuelta por ninguna tool
  var Filas2: TArray<TArray<string>> := [
    ['iba con la del fichero: sigue con ella, con sus numeros', 'Com18a', '2.2.0.9', '2.2', '2.3', '2.2 -> 2.3'],
    ['...tambien con uno solo', 'Com18b', '2.2.0.9', '2', '2', '2 -> 2'],
    ['decia otra cosa: se queda', 'Com18c', '2.2.0.9', '2025.1', '2025.1', '2025.1 -> 2025.1'],
    ['(guarda) la de cuatro numeros que escribe el IDE, aunque no diga lo mismo', 'Com18d', '2.2.0.9', '1.0.0.0', '2.3.4.5',
      '1.0.0.0 -> 2.3.4.5'],
    ['(guarda) la misma en las dos: como siempre, y sin decir nada', 'Com18e', '2.2.0.9', '2.2.0.9', '2.3.4.5', '']];
  for var Fila in Filas2 do
  begin
    Etiqueta_ := Fila[0];
    Nombre := Fila[1];
    var Fichero := Fila[2];
    var Producto := Fila[3];
    var Queda := Fila[4];
    var Dicho := Fila[5];
    P := Crea('project-console', Nombre);
    Reescribe(P, function(X: string): string
begin
  Result := X.Replace('FileVersion=1.0.0.0', 'FileVersion=' + Fichero).Replace('ProductVersion=1.0.0.0', 'ProductVersion=' +
    Producto);
end);
    R := SetVersion(P);
    X := TalCual(P);
    Check(Format('V18 %s', [Etiqueta_]), Abre(R, SN_CONFIG_VERSION_OK_FMT) and (Veces('FileVersion=2.3.4.5', X) = 2) and
      Mismos(Menos(Todas(X, 'ProductVersion=([^;<]*)'), nil), [Queda]) and
      (if (Dicho <> '') then R.Contains(Dicho) else not R.Contains('ProductVersion did not say')),
      Dice([R, Junta(Todas(X, 'ProductVersion=([^;<]*)'))]));
  end;
  Cierra(Srv);
end;

initialization
  Apunta('set_version_1201', 'set-version 1.20.1', TSetVersion1201);

end.
