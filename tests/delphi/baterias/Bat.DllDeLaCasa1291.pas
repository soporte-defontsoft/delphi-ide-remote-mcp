unit Bat.DllDeLaCasa1291;

{ Las DLL que carga el SERVIDOR salen de su casa, nunca del PATH (P4 y P5 de la 1.29.1).

  Medido el 9-nov-2026 (sonda_sin_libpq.py del scratchpad): con libpq.dll sola en drivers\PG\lib, sus
  cinco dependencias (libssl, libcrypto, libintl, libiconv, libwinpthread) se cargaban de las carpetas del
  PATH (las de Git for Windows y un pgsql\bin): FireDAC pone su carpeta con SetDllDirectory y carga por la
  ruta, y Windows busca lo que falta tambien en el PATH. Lo que carga el servidor es codigo que ejecuta con
  la cuenta del servicio: desde la 1.29.1 el proceso del servidor busca sus DLL solo en la carpeta de su exe,
  en System32 y en las carpetas que se le ANADEN (SetDefaultDllDirectories); sus hijos no lo heredan.
  Y sin la libreria, DB-009 llevaba la pista de FireDAC ("check it is in the PATH or application EXE
  directories"), falsa aqui: ahora DB-030 dice donde va.

  La base es 192.0.2.1 (TEST-NET, no existe): la libreria se carga ANTES de conectar, asi que no hace
  falta ninguna base de verdad. Las DLL se copian de las de produccion (C:\Delphi-mcp-Server\drivers\PG\lib);
  sin ellas, la bateria termina sin checks y lo dice.

    D1 con libpq.dll sola en la casa y sus dependencias en una carpeta del PATH: ninguna DLL sale de esa
       carpeta, y la respuesta es DB-030 (no se conecta con DLL ajenas)
    D2 con las seis en la casa y la carpeta del PATH tambien: las seis de la casa y ninguna del PATH; la
       respuesta no es DB-030 (llega a intentar conectar)
    D3 sin drivers\PG: DB-030, nombra el fichero que FireDAC busco (drivers\PG\lib\libpq.dll: el lib lo pone
       FireDAC; hasta el hallazgo 3 del revisor decia drivers\PG, una carpeta por encima), sin la pista del PATH
       de FireDAC y sin la ruta real
    D4 lo que ya funcionaba, con la busqueda nueva (regla 7): la ayuda por COM (delphi_docs) y el XML de un
       .dproj (delphi_create + delphi_read) siguen igual

  De tests\python\test_dll_de_la_casa_1291.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  PROD_LIB = 'C:\Delphi-mcp-Server\drivers\PG\lib';
  TITULO = 'las DLL del servidor, de su casa y no del PATH (1.29.1)';

type
  TDllDeLaCasa1291 = class(TPrueba)
  strict private
    ENPath: string;
    LIB: string;
    SRV_: string;
    function Modulos(Pid: Integer): TArray<string>;
    function Bajo(const Mods: TArray<string>; const Dir: string): TArray<string>;
    function Servidor: TCliente;
    procedure PreparaLib(const LosNombres: TArray<string>);
  public
    procedure Mide; override;
  end;

function TDllDeLaCasa1291.Modulos(Pid: Integer): TArray<string>;
begin
  var Ps := Format('(Get-Process -Id %d).Modules | ForEach-Object FileName', [Pid]);
  var Salida := Ejecuta(['powershell', '-NoProfile', '-Command', Ps]).Texto;
  Result := Cada(LosQue(Salida.Split([#10]), function(const M: string): Boolean
begin
  Result := (M.Trim <> '');
end), function(M: string): string
begin
  Result := M.Trim;
end);
end;

function TDllDeLaCasa1291.Bajo(const Mods: TArray<string>; const Dir: string): TArray<string>;
begin
  var C := Larga(Dir).ToLower + '\';
  Result := Ordena(Cada(LosQue(Mods, function(const M: string): Boolean
begin
  Result := Larga(M).ToLower.StartsWith(C);
end), function(M: string): string
begin
  Result := ExtractFileName(M);
end));
end;

function TDllDeLaCasa1291.Servidor: TCliente;
begin
  Result := Arranca(['DELPHI_MCP_DB_PROJECTS=p', 'PATH=' + ENPath + ';' + GetEnvironmentVariable('PATH')], 90);
end;

procedure TDllDeLaCasa1291.PreparaLib(const LosNombres: TArray<string>);
begin
  Borra(SRV_ + '\drivers');
  if LosNombres = nil then
    Exit;
  CreaCarpeta(LIB);
  for var F in LosNombres do
    CopiaFichero(PROD_LIB + '\' + F, LIB);
end;

procedure TDllDeLaCasa1291.Mide;
begin
  if not TFile.Exists(PROD_LIB + '\libpq.dll') then
  begin
    Writeln(Format('NOTA: sin %s no se mide nada', [PROD_LIB]));
    NoMide('sin las DLL de PostgreSQL de produccion en esta maquina');
    Exit;
  end;
  SRV_ := Base + '\srv';
  LIB := SRV_ + '\drivers\PG\lib';
  ENPath := Base + '\en-el-path';
  CreaCarpeta(ENPath);
  var Todas_ := Nombres(PROD_LIB);
  var Companeras := LosQue(Todas_, function(const F: string): Boolean
begin
  Result := (F.ToLower <> 'libpq.dll');
end);
  for var F in Companeras do
    CopiaFichero(PROD_LIB + '\' + F, ENPath);
  var D := SRV_ + '\connections\databases';
  CreaCarpeta(D);
  Escribe(D + '\db-connections.json', Crlf(EnJson(Obj(['db-connections',
    Obj(['projects', Obj(['p', Obj(['databases', Obj(['pg',
    Obj(['server', '192.0.2.1', 'database', 'inventada', 'user', 'nadie', 'password', 'x1', 'engine', 'PG', 'provider',
    'FIREDAC', 'access', 'read'])])])])])]))));
  // D1: libpq sola en la casa, sus dependencias en una carpeta del PATH
  PreparaLib(['libpq.dll']);
  var Srv_Leido: TCliente := Servidor;
  var R := Srv_Leido.Call('delphi_db', ['command', 'tables', 'db', 'p/pg']);
  var Mods := Modulos(TStdio(Srv_Leido).Pid);
  Check('D1 con libpq sola en la casa, ninguna DLL sale de la carpeta del PATH', Bajo(Mods, ENPath) = nil,
    Junta(Bajo(Mods, ENPath)));
  Check('D1 ...y la respuesta es DB-030 (no conecta con DLL ajenas)', Es(R, SR_DB_SIN_LIBRERIA_FMT), Copy(R, 1, 400));
  // D2: las seis en la casa, y la carpeta del PATH sigue ahi
  Cierra(Srv_Leido); // con ella viva, sus DLL no se dejan quitar
  PreparaLib(Todas_);
  Srv_Leido := Servidor;
  R := Srv_Leido.Call('delphi_db', ['command', 'tables', 'db', 'p/pg']);
  Mods := Modulos(TStdio(Srv_Leido).Pid);
  Check('D2 con las seis en la casa, las seis salen de la casa', Iguales(Bajo(Mods, LIB), Todas_),
    Dice([Junta(Bajo(Mods, LIB)), Junta(Todas_)]));
  Check('D2 ...y ninguna de la carpeta del PATH', Bajo(Mods, ENPath) = nil, Junta(Bajo(Mods, ENPath)));
  Check('D2 ...y no es DB-030 (llega a intentar conectar)', not Es(R, SR_DB_SIN_LIBRERIA_FMT), Copy(R, 1, 400));
  // D3: sin drivers\PG
  Cierra(Srv_Leido);
  PreparaLib(nil);
  Srv_Leido := Servidor;
  R := Srv_Leido.Call('delphi_db', ['command', 'tables', 'db', 'p/pg']);
  // D4: lo que ya cargaba el proceso, con la busqueda nueva
  var RDocs := Srv_Leido.Call('delphi_docs', ['command', 'search', 'query', 'FormatDateTime']);
  var RCrea := Srv_Leido.Call('delphi_create', ['kind', 'project-console', 'name', 'P1', 'dir', Jaula + '\P1']);
  var RLee := Srv_Leido.Call('delphi_read', ['path', Jaula + '\P1\P1.dproj', 'toline', 3]);
  Check('D3 sin drivers\PG: DB-030 y nombra drivers\PG\lib\libpq.dll, el fichero que FireDAC busco',
    Es(R, SR_DB_SIN_LIBRERIA_FMT) and R.Contains('drivers\PG\lib\libpq.dll'), Copy(R, 1, 400));
  Check('D3 ...sin la pista del PATH de FireDAC ni la ruta real del servidor', not R.Contains('PATH or application EXE') and
    not R.ToLower.Contains(Larga(SRV_).ToLower) and not R.ToLower.Contains(SRV_.ToLower), Copy(R, 1, 400));
  Check('D4 la ayuda por COM sigue (delphi_docs search)', RDocs.Contains('FormatDateTime') and RDocs.Contains('"id"'),
    Copy(RDocs, 1, 300));
  Check('D4 ...y el XML de un .dproj (delphi_create + delphi_read)', Es(RCrea, SK_CREATE_CREADO_PROYECTO_FMT) and
    RLee.Contains('<Project'), Dice([Copy(RCrea, 1, 300), Copy(RLee, 1, 300)]));
end;

initialization
  Apunta('dll_de_la_casa_1291', 'las DLL del servidor, de su casa y no del PATH (1.29.1)', TDllDeLaCasa1291);

end.
