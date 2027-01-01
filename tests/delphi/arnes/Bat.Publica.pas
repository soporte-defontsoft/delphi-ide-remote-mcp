unit Bat.Publica;

{ La puerta de publicar: lo que tests\python\release_check.py hace con las baterias de Python, con estas. UNA orden que no da por buena una
  version si no coinciden todos los sitios que la dicen, si la pasada entera no es verde, o si el paquete no lleva los bytes que se probaron:

    1 la version: Lsp.Texts, la cabecera del CHANGELOG (sin un [Unreleased] encima), el .dproj, el exe y CAPABILITIES.json
    2 skills\SKILL.md lleva la marca de esta version: lo que ensena el contrato se releyo contra su CHANGELOG
    3 ningun binario es mas viejo que sus fuentes: con un build fallido, el exe de antes sigue ahi (27-sep-2026)
    4 la pasada entera, verde y sin medir menos; con --sin-pasada, la ultima, si probo estos mismos bytes con estas mismas baterias
    5 el arbol de git limpio con --sin-pasada, la que da el zip que se publica: se arma de la carpeta, no del commit que se etiqueta
    6 el zip, con su sha256: los binarios que probo la pasada y ningun otro, nada que nombre al usuario de Windows de quien lo arma, y ningun
      enlace de un .md a algo que no viaja

  Deja en release-out el zip, el registro de la pasada y release-check.json. Trabaja sobre el repositorio de estas baterias (Repo) y los binarios de
  su DistribuirEjecutables. }

interface

uses
  System.SysUtils, System.Generics.Collections;

const
  OPCION_PUBLICA = '--publica'; // Baterias --publica [-j N] [--sin-pasada]
  OPCION_SIN_PASADA = '--sin-pasada';

{ El servidor que se publica: el de DistribuirEjecutables de este repositorio. }
function ElDeDistribuir: string;
{ Cuantas comprobaciones no pasan. }
function Publica(ACarriles: Integer; ASinPasada: Boolean): Integer;

type
  { Lo que lleva un zip: su ruta dentro -> sus bytes. }
  TMiembros = TDictionary<string, TBytes>;

{ Los jueces, que tambien pregunta su bateria (publicar). Lo de un zip que esa pasada no probo: cada binario que falta o que no es el de su linea, y
  cada ejecutable que no esta en la tabla (uno nuevo viajaria sin que nadie lo probara). }
function BinariosSinProbar(AMiembros: TMiembros; const ALog: string): TArray<string>;
{ Si las hizo este mismo programa, con sus mismos bytes: las baterias van dentro. }
function LasMismasBaterias(const ALog: string): Boolean;
{ Lo dice su cabecera, no su extension: los de Linux no tienen ninguna. }
function EsEjecutable(const ADatos: TBytes): Boolean;
{ '<md>:<linea> -> <destino>' de cada enlace relativo de un .md del zip que no lleva a nada del zip. }
function EnlacesQueNoLlegan(AMiembros: TMiembros): TArray<string>;
{ Los binarios que viajan, por su ruta en el zip. }
function LosDelZip: TArray<string>;
{ La version de la primera cabecera de un CHANGELOG, sea cual sea: 'Unreleased' tambien. }
function CabezaDelChangelog(const ATexto: string): string;

implementation

uses
  System.Classes, System.IOUtils, System.StrUtils, System.RegularExpressions, System.Zip, System.JSON, System.DateUtils, Bat.Arnes, Bat.Prueba,
  Bat.Pasada, Bat.Lanzador, Bat.Maquina;

type
  TBinario = record
    Arc: string; // su ruta en el zip, y en DistribuirEjecutables
    Dpr: string; // de donde sale; de el se sacan las unidades que compila de otras carpetas
    Ademas: TArray<string>;
  end;

  TPuerta = class
  strict private
    FLog, FSalida, FVersion, FExe, FResumen, FCommit: string;
    FMal: TArray<string>;
    FSucios: TArray<string>;
    FHuellas: TJSONObject;
    procedure Mira(const AQue: string; AOk: Boolean; const ADetalle: string = '');
    procedure LasVersiones;
    procedure LosBinarios;
    procedure LaPasada(ACarriles: Integer);
    procedure LaDeAntes;
    procedure ElArbol(ASinPasada: Boolean);
    function Arma: string;
    procedure Revisa(const AZip: string);
    procedure Escribe(const AZip: string);
  public
    destructor Destroy; override;
    function Pasa(ACarriles: Integer; ASinPasada: Boolean): Integer;
  end;

const
  EXE = 'DelphiLspMcp.exe';
  DISTRIBUIR = '\DistribuirEjecutables\';
  { Las que leen los documentos que viajan: se escriben DESPUES de la pasada entera (el README lleva su cuenta), y se pasan otra vez. }
  DE_LOS_DOCUMENTOS: TArray<string> = ['docs_static', 'docs_consistency', 'docs_tokens', 'ejemplos_conexiones_129'];
  { Lo demas que viaja; lo de docs y examples\vault, entero. }
  SUELTOS: TArray<string> = ['settings.example.ini', 'connections/databases/db-connections.example.json', 'connections/apis/api-connections.example.json',
    'QUICKSTART.md', 'node/README.md', 'README.md', 'CHANGELOG.md', 'LICENSE', 'skills/SKILL.md', 'scripts/firewall-allow.ps1',
    'scripts/Enviar-Mensaje.ps1'];

function ElDeDistribuir: string;
begin
  Result := Repo + DISTRIBUIR + EXE;
end;

{ LA tabla. Un ejecutable nuevo entra aqui el dia que nace. }
function Tabla: TArray<TBinario>;

  procedure Pon(const AArc, ADpr: string; const AAdemas: TArray<string> = nil);
  begin
    var B: TBinario;
    B.Arc := AArc;
    B.Dpr := ADpr;
    B.Ademas := AAdemas;
    Result := Result + [B];
  end;

begin
  Result := nil;
  // el servidor incluye los .inc de protocolo de sus ayudantes
  Pon(EXE, 'src\Server\DelphiLspMcp.dpr', ['vendor\src', 'src\Render\*.inc', 'src\DesktopNode\*.inc', 'src\StyleConvert\*.inc']);
  Pon(CONVERSOR, 'src\StyleConvert\DelphiStyleConvert.dpr');
  for var R in RENDERIZADORES do
    Pon(R, 'src\Render\' + ChangeFileExt(R, '.dpr'));
  for var Ext in ['', '.exe'] do
  begin
    Pon('node/McpRunJob' + Ext, 'src\RunJob\McpRunJob.dpr');
    Pon('node/McpDesktopNode' + Ext, 'src\DesktopNode\McpDesktopNode.dpr');
  end;
end;

function LosDelZip: TArray<string>;
begin
  Result := nil;
  for var B in Tabla do
    Result := Result + [B.Arc];
end;

function EnDisco(const AArc: string): string;
begin
  Result := AArc.Replace('/', '\');
end;

{ ---- la edad de un binario ---- }

{ La fecha del fuente mas nuevo de una carpeta (sin lo compilado, la papelera, el historial del IDE ni la bateria manual de los renderizadores), o de los
  de una mascara. Fuente es lo que acaba en el binario: tambien un form y un .rc. }
function MasNuevo(const ACarpeta: string): TDateTime;
begin
  Result := 0;
  var Donde := Repo + '\' + ACarpeta;
  var Todos_: TArray<string>;
  if ACarpeta.Contains('*') then
    Todos_ := Ficheros(ExtractFileDir(Donde), ExtractFileName(Donde))
  else
    Todos_ := LosQue(Debajo(Donde), function(const F: string): Boolean
      begin
        Result := MatchText(ExtractFileExt(F), ['.pas', '.dpr', '.inc', '.dproj', '.dfm', '.fmx', '.rc']) and
          not TRegEx.IsMatch(F.Substring(Length(Donde)), '\\(Win32|Win64|Linux64|Compiled|__history|Pruebas|' + PAPELERA + ')\\', [roIgnoreCase]);
      end);
  for var F in Todos_ do
    if CompareDateTime(TFile.GetLastWriteTimeUtc(F), Result) > 0 then
      Result := TFile.GetLastWriteTimeUtc(F);
end;

{ Lo que un .dpr compila de OTRA carpeta, como lo lee dcc: cada unidad que nombra con su ruta, con su form, y los .inc de esas carpetas. }
function DeOtraCarpeta(const ADpr: string): TArray<string>;
begin
  Result := nil;
  var Suya := ExtractFileDir(ADpr);
  for var Ruta in Todas(TextoUtf8(Repo + '\' + ADpr), '\bin\s+''([^'']+)''') do
  begin
    var Entera := TPath.GetFullPath(TPath.Combine(Repo + '\' + Suya, Ruta)).Substring(Length(Repo) + 1);
    if SameText(ExtractFileDir(Entera), Suya) then
      Continue;
    Pon(Result, ChangeFileExt(Entera, '.*'));
    Pon(Result, ExtractFileDir(Entera) + '\*.inc');
  end;
end;

{ '' si el binario existe y no es mas viejo que sus fuentes; si no, por que. }
function Rancio(const AFichero: string; const AFuentes: TArray<string>): string;
begin
  if not TFile.Exists(AFichero) then
    Exit('no existe: ' + AFichero);
  var Suya := TFile.GetLastWriteTimeUtc(AFichero);
  var Nuevas := LosQue(AFuentes, function(const F: string): Boolean
    begin
      Result := CompareDateTime(MasNuevo(F), Suya) > 0;
    end);
  Result := if Nuevas = nil then '' else Format('%s es mas viejo que %s (un build fallido?)', [ExtractFileName(AFichero), Junta(Nuevas)]);
end;

{ ---- los jueces ---- }

function EsEjecutable(const ADatos: TBytes): Boolean;
begin
  Result := (Length(ADatos) > 3) and (((ADatos[0] = Ord('M')) and (ADatos[1] = Ord('Z'))) or
    ((ADatos[0] = $7F) and (ADatos[1] = Ord('E')) and (ADatos[2] = Ord('L')) and (ADatos[3] = Ord('F'))));
end;

function BinariosSinProbar(AMiembros: TMiembros; const ALog: string): TArray<string>;
var
  Datos: TBytes;
begin
  Result := nil;
  var Suyos := LosDelZip;
  for var Arc in Suyos do
    if not AMiembros.TryGetValue(Arc, Datos) or (Sha256De(DeBytes(Datos)) <> HuellaEnElLog(ALog, Arc)) then
      Result := Result + [Arc];
  for var Nombre in Ordena(AMiembros.Keys.ToArray) do
    if not MatchStr(Nombre, Suyos) and EsEjecutable(AMiembros[Nombre]) then
      Result := Result + [Nombre];
end;

function LasMismasBaterias(const ALog: string): Boolean;
begin
  Result := HuellaEnElLog(ALog, ExtractFileName(ParamStr(0))) = HuellaDe(ParamStr(0));
end;

{ La ruta de un enlace, desde la carpeta de su .md: 'docs' + '../node/README.md' -> 'node/README.md'. }
function Resuelve(const ACarpeta, ADestino: string): string;
begin
  var Partes: TArray<string> := nil;
  for var P in (ACarpeta + '/' + ADestino).Split(['/']) do
    if P = '..' then
    begin
      if (Partes = nil) or (Partes[High(Partes)] = '..') then
        Partes := Partes + [P]
      else
        SetLength(Partes, High(Partes));
    end
    else if (P <> '') and (P <> '.') then
      Partes := Partes + [P];
  Result := string.Join('/', Partes);
end;

{ Un enlace relativo de un .md: [texto](destino), sin esquema ni solo ancla, fuera de los bloques de codigo con valla. Gramatica propia: no hay juez a
  mano (el Markdown de GitHub). Lo que no reconoce lo deja pasar. }
function EnlacesQueNoLlegan(AMiembros: TMiembros): TArray<string>;
begin
  Result := nil;
  var Hay := AMiembros.Keys.ToArray;
  for var N in AMiembros.Keys do
  begin
    var Carpeta := N;
    while Carpeta.Contains('/') do
    begin
      Carpeta := Carpeta.Substring(0, Carpeta.LastIndexOf('/'));
      Pon(Hay, Carpeta);
    end;
  end;
  for var N in Ordena(AMiembros.Keys.ToArray) do
  begin
    if not N.ToLower.EndsWith('.md') then
      Continue;
    var EnCodigo := False;
    var Suyas := Lineas(DeUtf8(DeBytes(AMiembros[N])));
    for var I := 0 to High(Suyas) do
    begin
      if TRegEx.IsMatch(Suyas[I], '^\s*(```|~~~)') then
        EnCodigo := not EnCodigo
      else if not EnCodigo then
        for var Enlace in Todas(Suyas[I], '\]\(([^)\s]+)\)') do
        begin
          var Destino := Enlace.Split(['#'])[0];
          if (Destino = '') or TRegEx.IsMatch(Destino, '^[a-z][a-z0-9+.-]*:', [roIgnoreCase]) then
            Continue;
          if not MatchStr(Resuelve((if N.Contains('/') then N.Substring(0, N.LastIndexOf('/')) else ''), Destino), Hay) then
            Result := Result + [Format('%s:%d -> %s', [N, I + 1, Enlace])];
        end;
    end;
  end;
end;

function CabezaDelChangelog(const ATexto: string): string;
begin
  Result := PrimerGrupo(ATexto, '(?m)^## \[([^\]]+)\]');
end;

{ ---- la puerta ---- }

destructor TPuerta.Destroy;
begin
  FHuellas.Free;
  inherited;
end;

procedure TPuerta.Mira(const AQue: string; AOk: Boolean; const ADetalle: string);
begin
  Writeln(IfThen(AOk, 'PASS ', 'FAIL '), AQue, IfThen(AOk, '', ' -- ' + ADetalle));
  if not AOk then
    FMal := FMal + [AQue];
end;

procedure TPuerta.LasVersiones;
begin
  FVersion := PrimerGrupo(TextoUtf8(Repo + '\src\Server\Lsp.Texts.pas'), 'SERVER_VERSION = ''([^'']+)''');
  var Cabeza := CabezaDelChangelog(TextoUtf8(Repo + '\CHANGELOG.md'));
  Mira(Format('SERVER_VERSION == la primera cabecera del CHANGELOG (%s)', [FVersion]), FVersion = Cabeza, Cabeza);
  Mira('SERVER_VERSION no es la de una candidata', TRegEx.IsMatch(FVersion, '^\d+\.\d+\.\d+$'), FVersion);
  var DeWindows := PrimerGrupo(FVersion, '^(\d+\.\d+\.\d+)') + '.0';
  var Dproj := TextoUtf8(Repo + '\src\Server\DelphiLspMcp.dproj');
  Mira('.dproj FileVersion == ' + DeWindows, Dproj.Contains('FileVersion=' + DeWindows + ';') and Dproj.Contains('ProductVersion=' + DeWindows),
    PrimerGrupo(Dproj, 'FileVersion=([\d.]+)'));
  Mira('.dproj mete la VERSIONINFO en Windows', Veces('<VerInfo_IncludeVerInfo>true</VerInfo_IncludeVerInfo>', Dproj) >= 3);
  Mira('el exe la lleva: ' + DeWindows, VersionDelExe(FExe) = DeWindows, UnoUOtro(VersionDelExe(FExe), '(sin VERSIONINFO, o sin exe)'));
  var Cap := TJson.De(TextoUtf8(Repo + '\docs\CAPABILITIES.json'));
  Mira('CAPABILITIES.json cuadra: tantas tools como nombres', (Cap['tools'].Num > 0) and (Cap['tools'].Num = Length(Cap['toolNames'].Textos)),
    Cap['tools'].Txt);
  Mira('CAPABILITIES.json es de la ' + FVersion, Cap['version'].Txt = FVersion, Cap['version'].Txt);
  // lo que ensena el contrato se relee en cada version (David, 6-oct-2026): la marca la pone quien lo ha releido contra su CHANGELOG
  var Marca := PrimerGrupo(TextoUtf8(Repo + '\skills\SKILL.md'), '<!-- contract reviewed: v([^ ]+) -->');
  Mira('skills/SKILL.md releido para la v' + FVersion, Marca = FVersion, Format('dice v%s: releer SKILL.md, las filas de tools del README y ' +
    'QUICKSTART.md contra el CHANGELOG, arreglar lo que ensenen a la antigua, y acabar SKILL.md con <!-- contract reviewed: v%s -->', [Marca, FVersion]));
end;

procedure TPuerta.LosBinarios;
begin
  for var B in Tabla do
  begin
    var Motivo := Rancio(Repo + DISTRIBUIR + EnDisco(B.Arc), [ExtractFileDir(B.Dpr)] + B.Ademas + DeOtraCarpeta(B.Dpr));
    Mira(B.Arc + ' esta y no es mas viejo que sus fuentes', Motivo = '', Motivo + ': BuildGroup.bat quiet build Release');
  end;
  // las baterias llevan dentro los mensajes del servidor
  var Suyo := Rancio(ParamStr(0), ['tests\delphi\arnes', 'tests\delphi\baterias', 'src\Server\Lsp.Texts.pas']);
  Mira('este programa no es mas viejo que sus baterias', Suyo = '', Suyo + ': compilarlo otra vez');
end;

procedure TPuerta.LaPasada(ACarriles: Integer);
begin
  CreaCarpeta(FSalida);
  Registro := TStreamWriter.Create(FLog, False, TEncoding.UTF8);
  try
    Registro.AutoFlush := True;
    LanzaVarias(Elegidas(nil), ACarriles);
  finally
    FreeAndNil(Registro);
  end;
  var Dice := TalCual(FLog);
  FResumen := ResumenDe(Dice);
  Mira(Format('la pasada entera (%s)', [FResumen]), PorQueNoVale(Dice) = '', PorQueNoVale(Dice));
end;

{ La ultima pasada entera vale otra vez si es verde y probo lo mismo: los bytes de los binarios se cotejan con el zip, en Revisa; aqui, las baterias, que
  son este mismo programa. }
procedure TPuerta.LaDeAntes;
begin
  var Dice := TalCual(FLog); // '' si no lo hay
  FResumen := ResumenDe(Dice);
  Mira(Format('sin pasada: la ultima (%s) es verde', [UnoUOtro(FResumen, 'ninguna')]), PorQueNoVale(Dice) = '', PorQueNoVale(Dice) + ': ' + OPCION_PUBLICA +
    ' entero antes');
  Mira('...y la hicieron estas mismas baterias', LasMismasBaterias(Dice), 'este programa no es el de la ' +
    'ultima pasada: ' + OPCION_PUBLICA + ' entero antes');
  for var B in DE_LOS_DOCUMENTOS do
  begin
    var S := Ejecuta([ParamStr(0), FExe, OPCION_UNA, B], '', nil, 600);
    Mira('los documentos: ' + B, S.Codigo = 0, Junta(LosQue(Lineas(S.Texto), function(const L: string): Boolean
      begin
        Result := L.TrimLeft.StartsWith('FAIL');
      end)));
  end;
end;

procedure TPuerta.ElArbol(ASinPasada: Boolean);
begin
  FCommit := Ejecuta(['git', 'rev-parse', 'HEAD'], Repo).Texto.Trim;
  var Estado := Ejecuta(['git', 'status', '--porcelain', '--untracked-files=all'], Repo);
  for var L in Lineas(Estado.Texto) do
    if L.Trim <> '' then
      FSucios := FSucios + [L.Substring(3)];
  if ASinPasada then
    Mira('el arbol de git, limpio: el zip se arma de la carpeta, y nada de fuera del commit que se etiqueta puede ir en el', (Estado.Codigo = 0) and
      (FSucios = nil), UnoUOtro(Junta(FSucios), Estado.Texto))
  else if FSucios <> nil then
    Writeln('NOTA el arbol de git no esta limpio (antes del commit de la version es lo suyo): ', Junta(FSucios));
  // una version con su etiqueta ya se publico: su zip no se rehace, se arma en dev\ solo para mirarlo
  var Etiquetado := Ejecuta(['git', 'rev-list', '-n', '1', 'v' + FVersion], Repo);
  if (Etiquetado.Codigo = 0) and (Etiquetado.Texto.Trim <> FCommit) then
  begin
    Mira(Format('la v%s no se ha publicado aun', [FVersion]), False, 'su etiqueta esta en ' + Etiquetado.Texto.Trim.Substring(0, 10) + ': subir la version');
    FSalida := FSalida + '\dev';
    CreaCarpeta(FSalida);
  end;
end;

function TPuerta.Arma: string;
var
  Zip: TZipFile;

  procedure Mete(const AFichero, AArc: string);
  begin
    if TFile.Exists(AFichero) then
      Zip.Add(AFichero, AArc)
    else
      Mira('esta lo que viaja: ' + AArc, False, AFichero);
  end;

begin
  Result := Format('%s\DelphiLspMcp-v%s-win64.zip', [FSalida, FVersion]);
  if TFile.Exists(Result) then
    TFile.Delete(Result); // el de la vez anterior, por su nombre
  Zip := TZipFile.Create;
  try
    Zip.Open(Result, zmWrite);
    for var Arc in LosDelZip do
      Mete(Repo + DISTRIBUIR + EnDisco(Arc), Arc);
    for var Arc in SUELTOS do
      Mete(Repo + '\' + EnDisco(Arc), Arc);
    // las copias de las tools de edicion y el historial del IDE viven dentro de docs en cuanto alguien toca un fichero de alli
    for var Carpeta in ['docs', 'examples\vault'] do
      for var F in Ordena(Debajo(Repo + '\' + Carpeta)) do
        if not TRegEx.IsMatch(F.Substring(Length(Repo)), '\\(__history|__recovery|' + PAPELERA + '|' + TEMPORALES + ')\\', [roIgnoreCase]) then
          Mete(F, F.Substring(Length(Repo) + 1).Replace('\', '/'));
    Zip.Close;
  finally
    Zip.Free;
  end;
end;

procedure TPuerta.Revisa(const AZip: string);
var
  Zip: TZipFile;
begin
  var Miembros := TMiembros.Create;
  Zip := TZipFile.Create;
  try
    Zip.Open(AZip, zmRead);
    for var I := 0 to Zip.FileCount - 1 do
    begin
      var Datos: TBytes;
      Zip.Read(I, Datos);
      Miembros.Add(Zip.FileNames[I], Datos);
    end;
    // el enlazador de Linux graba en el ELF la ruta de su temporal, y con el del perfil viajaba el usuario (3-nov-2026)
    var Usuario := UsuarioDeWindows;
    var LoNombran := LosQue(Ordena(Miembros.Keys.ToArray), function(const N: string): Boolean
      begin
        Result := NombraAlguno(DeBytes(Miembros[N]), Usuario);
      end);
    Mira('nada del zip nombra al usuario de Windows de quien lo arma', (Usuario <> nil) and (LoNombran = nil), Junta(LoNombran));
    var SinProbar := BinariosSinProbar(Miembros, TalCual(FLog));
    Mira(Format('el zip lleva los bytes que probo la pasada (los %d binarios, y ningun otro ejecutable)', [Length(LosDelZip)]), SinProbar = nil,
      Junta(SinProbar) + ': ' + OPCION_PUBLICA + ' entero');
    var Rotos := EnlacesQueNoLlegan(Miembros);
    Mira('todo enlace relativo de un .md del zip lleva a algo del zip', Rotos = nil, Junta(Rotos) + ': enlazar al repositorio');
    FHuellas := TJSONObject.Create;
    for var Arc in LosDelZip do
      if Miembros.ContainsKey(Arc) then
        FHuellas.AddPair(Arc, Sha256De(DeBytes(Miembros[Arc])));
  finally
    Zip.Free;
    Miembros.Free;
  end;
end;

procedure TPuerta.Escribe(const AZip: string);
begin
  var J := Obj(['version', FVersion, 'tag', 'v' + FVersion, 'commit', FCommit, 'treeClean', FSucios = nil, 'date',
    FormatDateTime('yyyy-mm-dd hh:nn:ss', Now), 'regression', FResumen, 'artifact', ExtractFileName(AZip), 'artifactBytes', Integer(TFile.GetSize(AZip)),
    'sha256', HuellaDe(AZip), 'binaries', FHuellas.Clone as TJSONObject, 'checksFailed', ListaDe(FMal), 'ok', FMal = nil]);
  try
    TFile.WriteAllText(FSalida + '\release-check.json', J.Format(2), TEncoding.UTF8);
    Writeln;
    Writeln(J.Format(2));
  finally
    J.Free;
  end;
end;

function TPuerta.Pasa(ACarriles: Integer; ASinPasada: Boolean): Integer;
begin
  Exige(HayFuentes, 'aqui no esta el repositorio: ' + Repo);
  FSalida := Repo + '\release-out';
  FLog := FSalida + '\regression-delphi.log';
  FExe := ElDeDistribuir;
  LasVersiones;
  LosBinarios;
  if ASinPasada then
    LaDeAntes
  else
  begin
    ExeBajoPrueba := FExe;
    LaPasada(ACarriles);
  end;
  ElArbol(ASinPasada);
  var Zip := Arma;
  Revisa(Zip);
  Escribe(Zip);
  Writeln;
  Writeln(if FMal = nil then '== lista para etiquetar y publicar ==' else Format('== NO SE PUBLICA: %d comprobaciones ==', [Length(FMal)]));
  Result := Length(FMal);
end;

function Publica(ACarriles: Integer; ASinPasada: Boolean): Integer;
begin
  var P := TPuerta.Create;
  try
    Result := P.Pasa(ACarriles, ASinPasada);
  finally
    P.Free;
  end;
end;

end.
