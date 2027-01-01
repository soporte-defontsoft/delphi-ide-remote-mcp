unit Bat.Round48;

{ Round 48: la tercera medida que la 1.0.13 dejo a deber - la clave de la
  cache de ajustes entre workspaces SOLAPADOS.

  Un servidor, dos tokens: "ancho" (Roots = el proyecto) y "estrecho" (Roots =
  una subcarpeta suya). El .dproj vive ENCIMA de la jaula del estrecho, asi que
  para el esa unit va sin configurar. Con la clave vieja (solo el directorio) el
  primero que resolvia la carpeta fijaba SU respuesta para todos: tras una
  llamada del ancho, delphi_definition le devolvia al estrecho una ruta de
  FUERA de su jaula (medido contra el exe de la 1.0.12 el 2026-09-21).

  EL INVARIANTE: lo que contesta un token no depende de quien llamo antes.
  Se mide dos veces en servidores recien nacidos - el estrecho solo, y el
  estrecho tras el ancho - y las dos respuestas tienen que ser identicas.

  Si esta release-out/DelphiLspMcp-v1.0.12-beta-win64.zip se pasa ademas el
  CONTROL: ese exe TIENE que fallar el invariante. Una bateria que no ve el
  fallo en el binario que lo tiene no esta midiendo nada.

  De tests\python\test_round48.py. }

interface

implementation

uses
  System.IOUtils, System.Zip, System.Generics.Collections, System.SysUtils, System.JSON, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  BASEPAS = '''
    unit Base;

    interface

    function Doble(X: Integer): Integer;

    implementation

    function Doble(X: Integer): Integer;
    begin
      Result := X * 2;
    end;

    end.

    ''';
  HOJA = '''
    unit Hoja;

    interface

    function Cuatro: Integer;

    implementation

    uses
      Base;

    function Cuatro: Integer;
    begin
      Result := Doble(2);
    end;

    end.

    ''';

type
  { Un servidor con su exe y sus workspaces ('token|raiz'), y un cliente por token. }
  TSrvDe48 = class
  strict private
    FServidor: TServidorHttp;
    FPuerto: Integer;
    FClientes: TDictionary<string, THttp>;
  public
    constructor Create(const AExe, ADonde: string; const AWorkspaces: TArray<string>);
    destructor Destroy; override;
    function Call(const ATok, ATool: string; AArgs: TJSONObject): string;
  end;
  TRound48 = class(TPrueba)
  strict private
    Proy, Sub: string;
    procedure Prepara;
    function Mide_(const AExe, AEtiqueta: string; out ASolo, ATras: TArray<string>): Boolean;
  public
    procedure Mide; override;
  end;

constructor TSrvDe48.Create(const AExe, ADonde: string; const AWorkspaces: TArray<string>);
begin
  inherited Create;
  FClientes := TObjectDictionary<string, THttp>.Create([doOwnsValues]);
  CreaCarpeta(ADonde);
  CopiaFichero(AExe, ADonde + '\DelphiLspMcp.exe');
  FPuerto := PuertoLibre;
  var Ini := '[Server]'#10'BindIP=127.0.0.1'#10#10;
  for var W in AWorkspaces do
    Ini := Ini + Format('[Workspace.%s]'#10'Token=%s'#10'Roots=%s'#10#10, [W.Split(['|'])[0].ToUpper, W.Split(['|'])[0], W.Split(['|'])[1]]);
  EscribeDos(ADonde + '\settings.ini', Ini);
  FServidor := TServidorHttp.Create(ADonde + '\DelphiLspMcp.exe', FPuerto, []);
end;

destructor TSrvDe48.Destroy;
begin
  FClientes.Free;
  FServidor.Free;
  Sleep(1500);
  inherited;
end;

function TSrvDe48.Call(const ATok, ATool: string; AArgs: TJSONObject): string;
var
  C: THttp;
begin
  if not FClientes.TryGetValue(ATok, C) then
  begin
    C := THttp.Create(FPuerto, ATok, ATok, 300);
    FClientes.Add(ATok, C);
  end;
  Result := C.Call(ATool, AArgs);
end;

procedure TRound48.Prepara;
begin
  var S := TSrvDe48.Create(ExeBajoPrueba, Base + '\srv_setup', ['setup|' + Jaula]);
  try
    var C1 := S.Call('setup', 'delphi_create', Obj(['kind', 'project-console', 'name', 'P', 'dir', Proy]));
    var Dpr := Proy + '\P.dpr';
    var C2 := S.Call('setup', 'delphi_create', Obj(['kind', 'unit', 'name', 'Base', 'project', Dpr, 'content', Crlf(BASEPAS)]));
    var C3 := S.Call('setup', 'delphi_create', Obj(['kind', 'unit', 'name', 'Hoja', 'project', Dpr, 'dir', 'sub', 'content', Crlf(HOJA)]));
    Check('M0 el escenario se monta por el propio MCP (proyecto + unit + unit en subcarpeta)', Abre(C1, SK_CREATE_CREADO_PROYECTO_FMT) and
      Abre(C2, SK_CREATE_CREADA_UNIT_LINEAS_FMT) and Abre(C3, SK_CREATE_CREADA_UNIT_LINEAS_FMT) and TFile.Exists(Sub + '\Hoja.pas'),
      Dice([Copy(C1, 1, 120), Copy(C2, 1, 120), Copy(C3, 1, 120)]));
  finally
    S.Free;
  end;
end;

{ Lo que contesta el workspace estrecho (la subcarpeta) sin nadie delante, y despues de que el ancho haya preguntado: definition y
  references. True si es lo mismo. }
function TRound48.Mide_(const AExe, AEtiqueta: string; out ASolo, ATras: TArray<string>): Boolean;

  function Donde: TJSONObject;
  begin
    var Lin := HOJA.Split([#10]);
    var L := IndiceDe(Lin, function(const X: string): Boolean
      begin
        Result := X.Contains('Doble(2)');
      end);
    Result := Obj(['path', Sub + '\Hoja.pas', 'line', L, 'character', Lin[L].IndexOf('Doble') + 1]);
  end;

  function Una(const AOrden: string; ATrasAncho: Boolean): TArray<string>;
  begin
    var S := TSrvDe48.Create(AExe, Base + '\srv_' + AEtiqueta + '_' + AOrden, ['ancho|' + Proy, 'estrecho|' + Sub]);
    try
      if ATrasAncho then
        S.Call('ancho', 'delphi_references', Donde);
      Result := [S.Call('estrecho', 'delphi_definition', Donde), S.Call('estrecho', 'delphi_references', Donde)];
    finally
      S.Free;
    end;
  end;

begin
  ASolo := Una('solo', False);
  ATras := Una('tras-ancho', True);
  Result := Iguales(ASolo, ATras);
end;

procedure TRound48.Mide;
var
  Solo, Tras: TArray<string>;
begin
  Proy := Jaula + '\proy';
  Sub := Proy + '\sub';
  Prepara;
  var Igual := Mide_(ExeBajoPrueba, 'actual', Solo, Tras);
  var D := Tras[0];
  var R := Tras[1];
  Check('K1 lo que contesta el estrecho NO depende de que el ancho llamase antes', Igual, Format('solo=%s | tras-ancho=%s',
    [Copy(Solo[0], 1, 120), Copy(D, 1, 120)]));
  Check('K2 ...y su delphi_definition no nombra nada de fuera de su jaula',
    // Doble solo vive en Base.pas, FUERA de su jaula: la unica respuesta buena es "sin resolver" (null), y sin nombrar Base.pas
    Abre(D, SN_LSP_NULL_NOTE) and not D.ToLower.Contains('base.pas'), Copy(D, 1, 240));
  Check('K3 ...ni delphi_references le habla de una definicion de FUERA', Es(R, SR_REFS_NO_DEFINITION_FMT) and R.Contains('Doble') and
    not Es(R, SR_REFS_TARGET_OUTSIDE_FMT), Copy(R, 1, 240));
  // K3b: esa negativa es del LLAMANTE y viaja como tal. Hasta el 26-sep salia como 'Error executing tool: RECHAZADO...' (se
  // lanzaba como excepcion y el despachador la vestia de fallo interno): lo destapo K3 al endurecerlo.
  Check('K3b ...y esa negativa llega como RECHAZADO, no como fallo interno del servidor', Rechazado(R) and (Resultado(R) <> 'INTERNAL'),
    Copy(R, 1, 240));
  var Zip12 := Repo + '\release-out\DelphiLspMcp-v1.0.12-beta-win64.zip';
  if not TFile.Exists(Zip12) then
  begin
    Writeln('NOTA: sin release-out/...v1.0.12...zip no se pasa el control.');
    Exit;
  end;
  var Suyo := Base + '\v12';
  CreaCarpeta(Suyo);
  TZipFile.ExtractZipFile(Zip12, Suyo);
  var Igual12 := Mide_(Ficheros(Suyo, 'DelphiLspMcp.exe', True)[0], 'v1012', Solo, Tras);
  Check('K0 CONTROL: el exe de la 1.0.12 SI falla el invariante (la bateria ve el fallo)', not Igual12 and
    Tras[0].ToLower.Contains('base.pas'), Copy(Tras[0], 1, 240));
end;

initialization
  Apunta('round48', 'test_round48', TRound48);

end.
