unit LspTests.Busqueda;

// La busqueda de ficheros (Lsp.Busqueda, 1.38). Por una unidad de red las carpetas se piden por
// adelantado a unos hilos; en un disco local, no. Las dos formas tienen que dar LO MISMO y en el mismo
// orden (las paginas de delphi_list y delphi_search cuentan con el): se recorre el MISMO arbol con
// ninguno, con uno, con tres y con ocho lectores (LectoresPara). Contra un NAS de verdad, con las tools
// enteras, test_busqueda_en_red_138.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework;

type
  [TestFixture]
  TPaseoPorLaRedTests = class
  private
    FBase: string;
    { AQue con ninguno, 1, 3 y 8 lectores: siempre lo mismo que con ninguno, que devuelve }
    procedure Proyecto(const ANombre, AUses: string; const ABusca: string = '');
    procedure ElDeDetras;
    function ConVarios(const AQue: TFunc<TArray<string>>; const ACual: string): TArray<string>;
  public
    [Setup] procedure Prepara;
    [TearDown] procedure Limpia;
    [Test] procedure DaLoMismoYEnElMismoOrden;
    [Test] procedure UnArbolDeCodigoIgual;
    [Test] procedure LosSellosSonDeCadaCarpetaUnaVez;
    [Test] procedure FicherosBajoIgualYConTope;
    // el proyecto de una unidad compartida, que lista uno de debajo de la carpeta de encima
    // (TLspSession.FindDproj)
    [Test] procedure ElProyectoDeUnaUnidadIgual;
    // ...y uno que va DETRAS del elegido y no se deja leer no impide que la respuesta se guarde
    [Test] procedure ElDeDetrasNoDecideSiSeGuarda;
    // el enlace que git no puede seguir (EnlaceAjenoEn): el mismo veredicto con cualquier numero de lectores
    [Test] procedure ElEnlaceAjenoIgual;
    [Test] procedure UnaCarpetaQueSeVaNoNiega;
  end;

  [TestFixture]
  TVariasALaVezTests = class
  public
    [Test] procedure CadaUnaUnaVezYVariosHilosPorLaRed;
    [Test] procedure EnLocalSeguidasYEnEsteHilo;
    [Test] procedure LosHilosLlevanLaLlamada;
    [Test] procedure UnaQueFallaNoParaALasDemas;
  end;

implementation

uses
  System.IOUtils,
  System.Classes,
  System.SyncObjs,
  System.Generics.Collections,
  Winapi.Windows,
  Lsp.Busqueda,
  Lsp.Casa,       // TrashFolderName, FragmentoUnico
  Lsp.Identidad,
  Lsp.Session,
  Lsp.MemoriaDeLaLlamada,
  LspTests.FormRender; // CreaUnion

const
  // una ruta de red: no se toca, solo dice que los trabajos se reparten
  DE_RED = '\\localhost\no-hace-falta-que-exista';

{ TPaseoPorLaRedTests }

procedure TPaseoPorLaRedTests.Prepara;

  procedure Fichero(const ATrozo: string);
  begin
    var F := TPath.Combine(FBase, ATrozo);
    ForceDirectories(TPath.GetDirectoryName(F));
    TFile.WriteAllText(F, 'x');
  end;

begin
  // (la raiz de este ejecutor: DELPHI_MCP_ROOTS, LspUnitTests.dpr)
  FBase := TPath.Combine(ExtractFileDir(ParamStr(0)), 'busqueda-' + FragmentoUnico);
  // tres niveles, muchas hermanas: mas carpetas que lectores
  for var A := 1 to 6 do
    for var B := 1 to 5 do
      for var C := 1 to 3 do
        Fichero(Format('a%d\b%d\c%d\u%d.pas', [A, B, C, C]));
  Fichero('suelto.pas');
  Fichero('a1\P.dproj');
  Fichero('a2\Win64\Debug\deCompilar.pas');
  // carpetas de compilacion con un .pas dentro: las que FicherosBajo dice que se salto
  Fichero('a1\Win32\x.pas');
  Fichero('a2\b1\Debug\y.pas');
  // (la papelera de HOY: el paseo purga los dias viejos al pasar)
  Fichero('a3\' + TrashFolderName + '\' + FormatDateTime('yyyymmdd', Date) + '\borrada.pas');
  Fichero('a4\vacia\x.txt');
  // un enlace a una hermana, otro al mismo sitio y uno que vuelve a la raiz
  CreaUnion(TPath.Combine(FBase, 'a5\haciaB1'), TPath.Combine(FBase, 'a1\b1'));
  CreaUnion(TPath.Combine(FBase, 'a6\otraVezB1'), TPath.Combine(FBase, 'a1\b1'));
  CreaUnion(TPath.Combine(FBase, 'a6\vuelta'), FBase);
end;

procedure TPaseoPorLaRedTests.Limpia;
begin
  // los enlaces primero: quitarlos no toca lo de detras
  for var E in ['a5\haciaB1', 'a6\otraVezB1', 'a6\vuelta'] do
    RemoveDir(TPath.Combine(FBase, E));
  TDirectory.Delete(FBase, True);
end;

function TPaseoPorLaRedTests.ConVarios(const AQue: TFunc<TArray<string>>; const ACual: string): TArray<string>;
begin
  Result := AQue();
  var Antes: TFunc<string, Integer> := LectoresPara;
  try
    for var N in [1, 3, 8] do
    begin
      var Cuantos := N;
      LectoresPara :=
        function(ALugar: string): Integer
        begin
          Result := Cuantos;
        end;
      for var Vez := 1 to 5 do
      begin
        var Con := AQue();
        for var I := 0 to High(Result) do
          Assert.IsTrue((I <= High(Con)) and (Con[I] = Result[I]), Format('%s con %d lectores: la %d de %d, %s',
            [ACual, N, I, Length(Result), Result[I]]));
        Assert.AreEqual<Integer>(Length(Result), Length(Con), Format('%s con %d lectores: sobran', [ACual, N]));
      end;
    end;
  finally
    LectoresPara := Antes;
  end;
end;

procedure TPaseoPorLaRedTests.DaLoMismoYEnElMismoOrden;
begin
  var Raiz := FBase;
  // 90 de los niveles, los 7 sueltos y los 3 de detras del primer enlace: el segundo es el mismo
  // sitio y el tercero un ciclo
  Assert.AreEqual<Integer>(100, Length(ConVarios(
    function: TArray<string>
    begin
      Result := WalkFiles(Raiz, ['*']);
    end, 'todos')));
  ConVarios(
    function: TArray<string>
    begin
      Result := WalkFiles(Raiz, ['*.dproj', '*.pas'], True);
    end, 'dos mascaras y la papelera');
  Assert.AreEqual<Integer>(1, Length(ConVarios(
    function: TArray<string>
    begin
      Result := WalkFiles(Raiz, ['*'], False, False);
    end, 'solo la raiz')));
end;

procedure TPaseoPorLaRedTests.UnArbolDeCodigoIgual;
begin
  var Raiz := FBase;
  Assert.AreEqual<Integer>(94, Length(ConVarios(
    function: TArray<string>
    begin
      Result := WalkBajoLaRaiz(Raiz, ['*.pas']);
    end, 'codigo')), 'sin la papelera ni las de compilacion');
end;

procedure TPaseoPorLaRedTests.LosSellosSonDeCadaCarpetaUnaVez;
begin
  var Raiz := FBase;
  // lo que se apunta se comprueba FUERA: el paseo se traga lo que lance quien lo recibe, y un Assert
  // de dentro no fallaba nunca (revisor de la 1.38, medido)
  var Todas := ConVarios(
    function: TArray<string>
    begin
      var L := TList<string>.Create;
      try
        WalkBajoLaRaiz(Raiz, ['*.dproj'],
          procedure(const ACarpeta, ASello: string)
          begin
            L.Add(ACarpeta + '|' + ASello);
          end);
        Result := L.ToArray;
      finally
        L.Free;
      end;
    end, 'selladas');
  var Vistas := TDictionary<string, Boolean>.Create;
  try
    for var T in Todas do
    begin
      var Partes := T.Split(['|'], 2);
      Assert.AreNotEqual('', Partes[1], 'sin sello: ' + T);
      Assert.IsFalse(Vistas.ContainsKey(Partes[0]), 'dos veces: ' + T);
      Vistas.Add(Partes[0], True);
    end;
    // la raiz, 6 + 30 + 90, a4\vacia y las 4 de detras del enlace (b1 y sus tres)
    Assert.AreEqual<Integer>(1 + 6 + 30 + 90 + 1 + 4, Vistas.Count);
  finally
    Vistas.Free;
  end;
end;

procedure TPaseoPorLaRedTests.FicherosBajoIgualYConTope;
begin
  var Raiz := FBase;
  for var Enlaces in [ceNoCruza, ceSiSeLee] do
    for var Niveles in [0, 2] do
      for var Tope in [0, 5] do
      begin
        var E := Enlaces;
        var N := Niveles;
        var T := Tope;
        var Cuantos := Length(ConVarios(
          function: TArray<string>
          begin
            var Saltadas: TArray<string> := [];
            Result := FicherosBajo(Raiz,
              function(F: string): Boolean
              begin
                Result := F.EndsWith('.pas');
              end, T, Saltadas, N, E);
            // las que se dicen: las de compilacion con fuentes (con tope no se llega a todas)
            if T = 0 then
              Result := Result + ['--'] + Saltadas;
          end, Format('tope %d, niveles %d, enlaces %d', [T, N, Ord(E)])));
        if T = 5 then
          Assert.IsTrue(Cuantos <= 5, 'el tope')
        else if N = 0 then
          Assert.AreEqual<Integer>((if E = ceNoCruza then 91 else 94) + 1 + 2, Cuantos, 'los .pas, la raya y las dos saltadas');
      end;
end;

{ Un proyecto en <base>\apps\ANombre }
procedure TPaseoPorLaRedTests.Proyecto(const ANombre, AUses: string; const ABusca: string);
begin
    var Dir := TPath.Combine(FBase, 'apps\' + ANombre);
    ForceDirectories(Dir);
    TFile.WriteAllText(TPath.Combine(Dir, ANombre + '.dproj'),
      '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup><MainSource>' +
      ANombre + '.dpr</MainSource><DCC_UnitSearchPath>' + ABusca + '</DCC_UnitSearchPath></PropertyGroup></Project>');
    TFile.WriteAllText(TPath.Combine(Dir, ANombre + '.dpr'),
      'program ' + ANombre + ';'#13#10 + AUses + 'begin'#13#10'end.'#13#10);
end;

procedure TPaseoPorLaRedTests.ElDeDetrasNoDecideSiSeGuarda;
begin
  // en una carpeta aparte: una respuesta con enlaces en el arbol no se guarda nunca (un enlace no tiene
  // sello que lo vigile)
  var DeSiempre := FBase;
  FBase := TPath.Combine(FBase, 'limpio');
  try
    ElDeDetras;
  finally
    FBase := DeSiempre;
  end;
end;

procedure TPaseoPorLaRedTests.ElDeDetras;
begin
  ForceDirectories(TPath.Combine(FBase, 'comun'));
  var Unidad := TPath.Combine(FBase, 'comun\UComun.pas');
  TFile.WriteAllText(Unidad, 'unit UComun; interface implementation end.');
  Proyecto('Ajeno', '');
  Proyecto('Suyo', 'uses UComun in ''..\..\comun\UComun.pas'';'#13#10);
  Proyecto('Zeta', '');
  var Preguntas := 0;
  var Antes: TFunc<string, Integer> := LectoresPara;
  LectoresPara :=
    function(ALugar: string): Integer
    begin
      Inc(Preguntas);
      Result := 8;
    end;
  // otro programa tiene cogido el .dpr del que va detras
  var Cogido := TFileStream.Create(TPath.Combine(FBase, 'apps\Zeta\Zeta.dpr'), fmOpenReadWrite or fmShareExclusive);
  try
    OlvidaLaLlamada;
    Assert.AreEqual(TPath.Combine(FBase, 'apps\Suyo\Suyo.dproj'), TLspSession.Instance.FindDproj(Unidad), True);
    OlvidaLaLlamada;
    Preguntas := 0;
    Assert.AreEqual(TPath.Combine(FBase, 'apps\Suyo\Suyo.dproj'), TLspSession.Instance.FindDproj(Unidad), True);
    Assert.AreEqual(1, Preguntas, 'la segunda sale de lo guardado: solo se piden los sellos');
  finally
    Cogido.Free;
    LectoresPara := Antes;
  end;
end;

procedure TPaseoPorLaRedTests.ElProyectoDeUnaUnidadIgual;
begin
  TDirectory.CreateDirectory(TPath.Combine(FBase, 'comun'));
  var Unidad := TPath.Combine(FBase, 'comun\UComun.pas');
  TFile.WriteAllText(Unidad, 'unit UComun; interface implementation end.');
  Proyecto('Ajeno', '');
  Proyecto('Otro', '');
  Proyecto('Suyo', 'uses UComun in ''..\..\comun\UComun.pas'';'#13#10);
  Proyecto('Tambien', 'uses UComun in ''..\..\comun\UComun.pas'';'#13#10);
  var Suyo := TPath.Combine(FBase, 'apps\Suyo\Suyo.dproj');
  Assert.AreEqual(Suyo, ConVarios(
    function: TArray<string>
    begin
      // ni lo que recuerda la llamada ni lo guardado entre llamadas: una entrada nueva en la carpeta
      // de la unidad mueve su sello, y se busca otra vez
      OlvidaLaLlamada;
      TFile.WriteAllText(TPath.Combine(FBase, 'comun\n' + FragmentoUnico + '.txt'), '');
      Result := [TLspSession.Instance.FindDproj(Unidad)];
    end, 'el proyecto')[0], True);
  // ...y el de una que nadie lista: el primero que la alcanza por su search path
  TDirectory.CreateDirectory(TPath.Combine(FBase, 'suelta'));
  var Suelta := TPath.Combine(FBase, 'suelta\USuelta.pas');
  TFile.WriteAllText(Suelta, 'unit USuelta; interface implementation end.');
  Proyecto('ZAlcanza', '', '..\..\suelta');
  var Hallado := ConVarios(
    function: TArray<string>
    begin
      OlvidaLaLlamada;
      Result := [TLspSession.Instance.FindDproj(Suelta)];
    end, 'el que la alcanza')[0];
  // (uno de una carpeta de encima gana a este: la bateria lanza la suite dentro del repo, con el
  // proyecto de las pruebas encima; alli solo se mide que con varios lectores salga el mismo)
  var Encima := '';
  var Carpeta := TPath.GetDirectoryName(FBase);
  while (Encima = '') and (Carpeta <> '') do
  begin
    for var P in TDirectory.GetFiles(Carpeta, '*.dproj') do
      Encima := P;
    Carpeta := TPath.GetDirectoryName(Carpeta);
  end;
  if Encima = '' then
    Assert.AreEqual(TPath.Combine(FBase, 'apps\ZAlcanza\ZAlcanza.dproj'), Hallado, True)
  else
    Assert.AreNotEqual('', Hallado);
end;

procedure TPaseoPorLaRedTests.ElEnlaceAjenoIgual;
begin
  var Raiz := FBase;
  // (lo de fuera: la carpeta de encima de la raiz de este ejecutor, LspUnitTests.dpr)
  var Fuera := TPath.Combine(FBase, 'a4\b5\c3\fuera');
  for var Escribe in [False, True] do
  begin
    var E := Escribe;
    var Cual := (if E then 'escribir' else 'leer');
    Assert.AreEqual('', ConVarios(
      function: TArray<string>
      begin
        Result := [EnlaceAjenoEn(Raiz, E)];
      end, Cual + ', los de dentro, con su ciclo')[0]);
    CreaUnion(Fuera, ExtractFileDir(GetEnvironmentVariable('DELPHI_MCP_ROOTS').Split([';'])[0]));
    try
      Assert.AreEqual(Fuera, ConVarios(
        function: TArray<string>
        begin
          Result := [EnlaceAjenoEn(Raiz, E)];
        end, Cual + ', el de fuera')[0], True);
      Assert.AreEqual('', ConVarios(
        function: TArray<string>
        begin
          Result := [EnlaceAjenoEn(Raiz, E,
            function(const ARuta: string): Boolean
            begin
              Result := SameText(TPath.GetFileName(ARuta), 'b5');
            end)];
        end, Cual + ', en una carpeta que se omite')[0]);
    finally
      RemoveDir(Fuera);
    end;
  end;
end;

procedure TPaseoPorLaRedTests.UnaCarpetaQueSeVaNoNiega;
begin
  // un build o el IDE borran sus temporales mientras git recorre: la que ya no esta no es una que no se
  // deja listar (revisor de la 1.39). La borra quien omite, que se pregunta con su madre ya listada
  var Raiz := FBase;
  for var Lectores in [0, 8] do
  begin
    var Cuantos := Lectores;
    var Antes: TFunc<string, Integer> := LectoresPara;
    LectoresPara :=
      function(ALugar: string): Integer
      begin
        Result := Cuantos;
      end;
    try
      var SeVa := TPath.Combine(FBase, 'seva');
      ForceDirectories(SeVa);
      Assert.AreEqual('', EnlaceAjenoEn(Raiz, False,
        function(const ARuta: string): Boolean
        begin
          Result := False;
          if SameText(ARuta, SeVa) then
            RemoveDir(PChar(SeVa));
        end), IntToStr(Lectores));
      Assert.IsFalse(TDirectory.Exists(SeVa), 'se fue a mitad');
    finally
      LectoresPara := Antes;
    end;
  end;
end;

{ TVariasALaVezTests }

procedure TVariasALaVezTests.CadaUnaUnaVezYVariosHilosPorLaRed;
const
  CUANTAS = 200;
var
  Veces: array [0 .. CUANTAS - 1] of Integer;
begin
  FillChar(Veces, SizeOf(Veces), 0);
  var PVeces: PInteger := @Veces[0];
  var Hilos := TDictionary<Cardinal, Boolean>.Create;
  try
    VariasALaVez(DE_RED, CUANTAS,
      procedure(I: Integer)
      begin
        TInterlocked.Increment(PInteger(NativeInt(PVeces) + I * SizeOf(Integer))^);
        TMonitor.Enter(Hilos);
        try
          Hilos.AddOrSetValue(GetCurrentThreadId, True);
        finally
          TMonitor.Exit(Hilos);
        end;
        Sleep(1);
      end);
    for var I := 0 to CUANTAS - 1 do
      Assert.AreEqual(1, Veces[I], IntToStr(I));
    Assert.IsTrue(Hilos.Count > 1, 'un solo hilo');
    Assert.IsFalse(Hilos.ContainsKey(GetCurrentThreadId), 'el de quien llama solo espera');
  finally
    Hilos.Free;
  end;
end;

procedure TVariasALaVezTests.EnLocalSeguidasYEnEsteHilo;
begin
  var Orden := '';
  var Yo := GetCurrentThreadId;
  VariasALaVez('C:\lo-que-sea', 5,
    procedure(I: Integer)
    begin
      Assert.AreEqual(Yo, GetCurrentThreadId);
      Orden := Orden + IntToStr(I);
    end);
  Assert.AreEqual('01234', Orden);
end;

procedure TVariasALaVezTests.LosHilosLlevanLaLlamada;
begin
  // la puerta de leer decide por quien llama y su workspace: un hilo que naciera sin eso seria el
  // operador (CH11 de la 1.29)
  var Antes := LlamadaDelHilo;
  var Mia := Antes;
  Mia.Agente := 'el-de-la-prueba';
  Mia.SoloLectura := True;
  PonLlamadaDelHilo(Mia);
  try
    var Bien := 0;
    VariasALaVez(DE_RED, 40,
      procedure(I: Integer)
      begin
        var L := LlamadaDelHilo;
        if (L.Agente = 'el-de-la-prueba') and L.SoloLectura then
          TInterlocked.Increment(Bien);
      end);
    Assert.AreEqual(40, Bien);
  finally
    PonLlamadaDelHilo(Antes);
  end;
end;

procedure TVariasALaVezTests.UnaQueFallaNoParaALasDemas;
begin
  for var Donde in [DE_RED, 'C:\x'] do
  begin
    var Hechas := 0;
    VariasALaVez(Donde, 30,
      procedure(I: Integer)
      begin
        if I = 7 then
          raise Exception.Create('la siete');
        TInterlocked.Increment(Hechas);
      end);
    Assert.AreEqual(29, Hechas, Donde);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TPaseoPorLaRedTests);
  TDUnitX.RegisterTestFixture(TVariasALaVezTests);

end.
