unit Bat.DesignerCorpus;

{ El lint del disenador sobre un CORPUS de forms que escribio el IDE y que cargan: los Samples de RAD Studio. Cada aviso ahi es una
  mentira (o un ejemplo que no carga, que conviene saber). Existe porque un revisor corrio el lint de la 1.12.0 sobre forms de
  verdad antes del tag: 230 avisos en los Samples y 2.121 en los de David, ninguno cierto. Las comprobaciones sueltas cazan cada
  regla; esta caza la siguiente, la que nadie penso. De tests\python\test_designer_corpus.py.

  Solo los Samples de Delphi (la carpeta CPP es de C++Builder). Los avisos de una familia cuya clase la registra un paquete sin
  fuente (los aspectos de un ListView) se cuentan aparte: politica pendiente. Con los renderizadores, porque el lint pregunta al
  LECTOR del IDE lo que las tablas no juzgan; y con el conversor, el juez de los StyleLookup de un .fmx.

  Por HTTP y en paralelo: en serie era la mitad de la regresion (medido con 96 forms: 8 hilos, 3,1 veces mas rapido y las mismas
  respuestas). Una muestra rotatoria no: sus avisos saldrian rojos o verdes segun el dia. }

interface

implementation

uses
  System.SysUtils, System.Classes, System.IOUtils, System.StrUtils, System.RegularExpressions, System.Generics.Collections,
  Bat.Arnes, Bat.Escritorio, Lsp.Texts, FormRender.Textos;

const
  FICHA = 'designer-corpus';
  SU_CARPETA = 'd_designer_corpus';
  { Los avisos VERDADEROS, medidos: un ejemplo que de verdad falla, y lo que tiene que decir su aviso. FireDAC InterBase Admin
    (2015): un TStringGrid y ninguna unidad del proyecto usa FMX.Grid.Style. Compilado tal cual, el exe no lleva TStyledGrid y con
    la unidad si: FMX pinta su aviso en lugar del grid }
  VERDADERO = 'Object Pascal\Database\FireDAC\Samples\DBMS Specific\InterBase\Admin\AdminUtility.fmx';
  LO_QUE_DICE = 'FMX.Grid.Style';

type
  TNoSeLee = record
    Form, Motivo: string;
  end;

const
  AGENDA = 'Object Pascal\Multi-Device Samples\Device Sensors and Services\Address Book\Contacts\';
  { Los que el lector no lee por el propio form, MEDIDO el 4-nov-2026 (y lo mismo en su sitio): un componente que revienta al
    cargarse aqui, o un literal con una ruta fuera de lo que se lee (la jaula). Uno nuevo, o con otro motivo, es rojo; uno que ya
    se lee, tambien: se quita (la lista solo encoge). El ultimo es una VISTA: se lee encima de su maestro, y la niega el literal
    de el }
  NO_SE_LEEN: array[0..2] of TNoSeLee = (
    (Form: 'Object Pascal\VCL\Windows 10 SharingContract\Component\FormShareComponent.dfm'; Motivo: SR_DESIGNER_RENDER_FALLO_FMT),
    (Form: AGENDA + 'main_u.fmx'; Motivo: SR_DESIGNER_LITERAL_FUERA_FMT),
    (Form: AGENDA + 'main_u.iPhone47in.fmx'; Motivo: SR_DESIGNER_LITERAL_FUERA_FMT));

type
  TCorpus = class
  strict private
    FBase, FSamples, FForms: string;
    FPuerto: Integer;
    FSrv: TServidorHttp;
    FCliente: THttp;
    FCopiados: TArray<string>;
    FConPas, FFalsos, FFamilia, FNotas: Integer;
    FEjemplos, FSinLint, FSinRender, FSinConversor, FSinEstilo, FVerdaderos: TArray<string>;
    FContesto, FSinLector: TDictionary<string, TArray<string>>; // el motivo -> sus forms
    FMotivoDe: TDictionary<string, string>;
    FLinea, FLineas: TRegEx;
    FTrozoDeFamilia: string;
    procedure Arranca;
    procedure Copia(const ACarpeta: string);
    procedure Tablas;
    procedure Anota(ALista: TDictionary<string, TArray<string>>; const AMotivo, AForm: string);
    procedure UnaMentira(const ADonde, AQue: string; ACuantas: Integer = 1);
    procedure ElLector(const AForm, AResp: string);
    procedure SusAvisos(const AForm, AResp: string);
    procedure Lee(const AForm, AResp: string);
    procedure DiceNotas(const AComo: string; ALista: TDictionary<string, TArray<string>>);
    procedure Comprueba;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Mide;
  end;

constructor TCorpus.Create;
begin
  inherited Create;
  FContesto := TDictionary<string, TArray<string>>.Create;
  FSinLector := TDictionary<string, TArray<string>>.Create;
  FMotivoDe := TDictionary<string, string>.Create;
  FLinea := TRegEx.Create('^' + PatronDeFormato(SF_DSGN_LINEA_AVISO_FMT) + '$', [roCompiled]);
  // ...y el MISMO aviso en varias lineas, una entrada con cuantas y cuales: se cuenta por cada linea
  FLineas := TRegEx.Create('^' + PatronDeFormato(SF_DSGN_LINEAS_AVISO_FMT) + '$', [roCompiled]);
  FTrozoDeFamilia := TrozoDeFormato(SF_DSGN_NO_EXISTE_EN_LA_FAMILIA_FMT, 2);
end;

destructor TCorpus.Destroy;
begin
  FCliente.Free;
  FSrv.Free;
  FMotivoDe.Free;
  FSinLector.Free;
  FContesto.Free;
  inherited;
end;

procedure TCorpus.Arranca;
begin
  FBase := Carpeta(SU_CARPETA);
  FForms := FBase + '\forms';
  var Exe := CopiaExe(FBase + '\srv', RENDERIZADORES + [CONVERSOR]);
  Escribe(FBase + '\srv\settings.ini', Format('[Workspace.Corpus]'#10'Token=%s'#10'Roots=%s'#10, [FICHA, FBase]), TEncoding.ANSI);
  FPuerto := PuertoLibre;
  FSrv := TServidorHttp.Create(Exe, FPuerto, ['DELPHI_MCP_BIND_IP=127.0.0.1', Format('LOCALAPPDATA=%s\appdata', [FBase])]);
  FCliente := THttp.Create(FPuerto, FICHA, 'dc', 300);
end;

{ Los forms de TEXTO (en un binario se mediria el conversor, no el lint), con su .pas: sin el no corria el form contra su clase ni se
  encontraba el maestro de una vista FMX. Sin los .dpr: con ellos el servidor trae los ancestros de otras carpetas, y cuesta. }
procedure TCorpus.Copia(const ACarpeta: string);

  function EsBinario(const AFichero: string): Boolean;
  begin
    var S := TFileStream.Create(AFichero, fmOpenRead or fmShareDenyNone);
    try
      var B: array[0..2] of Byte;
      Result := (S.Read(B, 3) = 3) and (B[0] = Ord('T')) and (B[1] = Ord('P')) and (B[2] = Ord('F'));
    finally
      S.Free;
    end;
  end;

  procedure Trae(const AFichero: string);
  begin
    var A := FForms + AFichero.Substring(Length(FSamples));
    ForceDirectories(ExtractFilePath(A));
    TFile.Copy(AFichero, A, True);
  end;

begin
  for var F in TDirectory.GetFiles(ACarpeta) do
    if MatchText(ExtractFileExt(F), ['.dfm', '.fmx']) and not EsBinario(F) then
    begin
      Trae(F);
      FCopiados := FCopiados + [F.Substring(Length(FSamples) + 1)];
      if TFile.Exists(ChangeFileExt(F, '.pas')) then
      begin
        Trae(ChangeFileExt(F, '.pas'));
        Inc(FConPas);
      end;
    end;
  for var D in TDirectory.GetDirectories(ACarpeta) do
    if not MatchText(ExtractFileName(D), ['__history', '__recovery', 'win32', 'win64']) and not SameText(D, FSamples + '\CPP') then
      Copia(D);
end;

procedure TCorpus.Tablas;
begin
  var A := EsperaInfo(FCliente, ['command', 'info', 'classname', 'TButton', 'framework', 'vcl', 'filter', 'Caption'], 'Caption', 300);
  var B := EsperaInfo(FCliente, ['command', 'info', 'classname', 'TButton', 'framework', 'fmx', 'filter', 'Text'], '"Text"', 300);
  Check('corpus: las tablas VCL y FMX del Delphi activo estan', A.Contains('Caption') and B.Contains('"Text"'), Copy(A + ' | ' + B, 1, 300));
end;

procedure TCorpus.Anota(ALista: TDictionary<string, TArray<string>>; const AMotivo, AForm: string);
var
  Suyos: TArray<string>;
begin
  ALista.TryGetValue(AMotivo, Suyos);
  ALista.AddOrSetValue(AMotivo, Suyos + [AForm]);
end;

procedure TCorpus.UnaMentira(const ADonde, AQue: string; ACuantas: Integer);
begin
  Inc(FFalsos, ACuantas);
  FEjemplos := FEjemplos + [ADonde + ' -> ' + Copy(AQue.Trim, 1, 160)];
end;

{ DSGN-154: o el lector CONTESTO y lo que salto no se puede cargar a este fichero (un fragmento sin id: el ancestro que falta, la
  raiz que no ve, una excepcion del codigo de un componente, una clase del proyecto), o no se le pudo preguntar, con el id de su
  fallo. }
procedure TCorpus.ElLector(const AForm, AResp: string);
const
  CONTESTO: array[0..3] of array[0..1] of string = (
    ('SF_DSGN_LECTOR_SIN_ANCESTRO_FMT', SF_DSGN_LECTOR_SIN_ANCESTRO_FMT),
    ('SF_DSGN_LECTOR_RAIZ_NO_VISTA_FMT', SF_DSGN_LECTOR_RAIZ_NO_VISTA_FMT),
    ('SF_DSGN_LECTOR_DEL_CODIGO_FMT', SF_DSGN_LECTOR_DEL_CODIGO_FMT),
    ('SF_DSGN_LECTOR_CLASE_DEL_PROYECTO_FMT', SF_DSGN_LECTOR_CLASE_DEL_PROYECTO_FMT));
begin
  if Es(AResp, SR_DESIGNER_SIN_RENDER_FMT) then
  begin
    FSinRender := FSinRender + [AForm];
    Exit;
  end;
  var Cabeza := TrozoDeFormato(SN_DESIGNER_LINT_SIN_LECTOR_FMT, 1);
  var Motivo := AResp;
  if AResp.Contains(Cabeza) then
    Motivo := Tras(AResp, Cabeza);
  for var K := Low(CONTESTO) to High(CONTESTO) do
    if TRegEx.IsMatch(Motivo, '\A' + PatronDeFormato(CONTESTO[K][1], '.*?'), [roSingleLine]) then
    begin
      Anota(FContesto, CONTESTO[K][0], AForm);
      Exit;
    end;
  var M := TRegEx.Match(Motivo, '\A\s*' + MSG_TAG_REGEX);
  if M.Success then
    Anota(FSinLector, M.Groups[1].Value, AForm)
  else
    Anota(FSinLector, 'sin id', AForm);
  FMotivoDe.AddOrSetValue(AForm, Copy(TRegEx.Replace(Motivo, '\s+', ' '), 1, 400));
end;

procedure TCorpus.SusAvisos(const AForm, AResp: string);
begin
  var EnMalos := False;
  for var L in AResp.Split([#13#10, #10]) do
  begin
    var M := FLinea.Match(L);
    var G := FLineas.Match(L);
    if not L.StartsWith(' ') then
      EnMalos := Abre(L, SN_DESIGNER_LINT_BAD_FMT)
    // sin linea de este fichero: los del lector y los del form contra su clase (check-binding)
    else if EnMalos and (L.Trim <> '') and not M.Success and not G.Success then
      if (AForm = VERDADERO) and L.Contains(LO_QUE_DICE) then
        Pon(FVerdaderos, AForm)
      else
        UnaMentira(AForm + ' aviso sin linea', L);
    if not M.Success and not G.Success then
      Continue;
    var Mensaje, Donde: string;
    var Cuantas := 1;
    if M.Success then
    begin
      Mensaje := M.Groups[3].Value;
      Donde := M.Groups[1].Value + ' ' + Copy(M.Groups[2].Value, 1, 60);
    end
    else
    begin
      Mensaje := G.Groups[3].Value;
      Cuantas := StrToInt(G.Groups[1].Value);
      Donde := 'lines ' + Copy(G.Groups[2].Value, 1, 60);
    end;
    if Es(Mensaje, SN_LINT_UNKNOWN_CLASS_FMT) or Es(Mensaje, SN_LINT_CLASE_AMBIGUA_FMT) then
      Inc(FNotas, Cuantas) // una clase sin fuente, o ambigua: no juzga, lo dice
    else if Mensaje.Contains(FTrozoDeFamilia) then
      Inc(FFamilia, Cuantas)
    else
      UnaMentira(AForm + ':' + Donde, Mensaje, Cuantas);
  end;
end;

procedure TCorpus.Lee(const AForm, AResp: string);
const
  LINT: array[0..7] of string = (SN_DESIGNER_LINT_OK_FMT, SN_DESIGNER_LINT_BAD_FMT, SN_DESIGNER_LINT_NOTAS_FMT,
    SN_DESIGNER_LINT_SIN_LECTOR_FMT, SN_DESIGNER_LITERAL_QUE_PREVIEW_NIEGA_FMT, SN_DESIGNER_LOOKUPS_SIN_DEFECTO_FMT,
    SN_DESIGNER_LOOKUPS_SIN_ESTILO_FMT, SN_DESIGNER_LOOKUPS_FUERA_DE_STYLES_FMT);
begin
  var Contesta := False;
  for var C in LINT do
    Contesta := Contesta or Abre(AResp, C);
  // uno que no contesta (un error, un plazo) no trae ninguna linea de aviso, y contaba como limpio
  if not Contesta then
    FSinLint := FSinLint + [AForm + ': ' + Copy(AResp, 1, 100)];
  if Es(AResp, SN_DESIGNER_LOOKUPS_SIN_DEFECTO_FMT) then
    FSinConversor := FSinConversor + [AForm + ': ' + Copy(AResp, 1, 300)];
  if Es(AResp, SN_DESIGNER_LOOKUPS_SIN_ESTILO_FMT) or Es(AResp, SN_DESIGNER_LOOKUPS_FUERA_DE_STYLES_FMT) then
    FSinEstilo := FSinEstilo + [AForm];
  if Es(AResp, SN_DESIGNER_LINT_SIN_LECTOR_FMT) then
    ElLector(AForm, AResp);
  if Es(AResp, SN_DSGN_PARSER_FMT) then
    UnaMentira(AForm + ' parser del IDE', AResp);
  SusAvisos(AForm, AResp);
end;

procedure TCorpus.DiceNotas(const AComo: string; ALista: TDictionary<string, TArray<string>>);
begin
  for var K in Menos(ALista.Keys.ToArray, nil) do
  begin
    Writeln(Format('NOTA: corpus: %d forms %s, %s:', [Length(ALista[K]), AComo, K]));
    for var F in ALista[K] do
      Writeln('    ', F);
  end;
end;

procedure TCorpus.Comprueba;

  procedure Ninguno(const ANombre: string; const AMalos: TArray<string>);
  begin
    Check(ANombre, AMalos = nil, Junta(AMalos, 5));
  end;

begin
  Ninguno('corpus: el lint CONTESTA de cada form (limpio, avisos, notas o sin confirmar)', FSinLint);
  Ninguno('corpus: al lector se le pregunta (el arnes pone los renderizadores)', FSinRender);
  Ninguno('corpus: los StyleLookup se juzgan (el arnes pone el conversor, su juez)', FSinConversor);
  Writeln(Format('NOTA: corpus: %d forms con StyleLookup que ningun estilo que ven define (DSGN-175, una nota)', [Length(FSinEstilo)]));
  DiceNotas('que el lector leyo y no se le pueden cargar', FContesto);
  DiceNotas('sin confirmar: no se le pudo preguntar al lector', FSinLector);

  // un lector al que no se le pudo preguntar por OTRA cosa que su plazo (hay ejemplos que lo agotan) es un rojo
  var Plazos: TArray<string> := [Etiqueta(SR_RENDER_TIEMPO_FMT), Etiqueta(SR_DESIGNER_RENDER_TIEMPO_FMT), Etiqueta(SR_DSGN_JUEZ_SIN_TIEMPO_FMT)];
  var Otros: TArray<string> := nil;
  var YaSeLeen: TArray<string> := nil;
  for var X in NO_SE_LEEN do
    YaSeLeen := YaSeLeen + [X.Form];
  for var K in FSinLector.Keys do
    for var F in FSinLector[K] do
    begin
      YaSeLeen := Menos(YaSeLeen, [F]);
      var Sabido := MatchStr(K, Plazos);
      for var X in NO_SE_LEEN do
        Sabido := Sabido or ((X.Form = F) and (Etiqueta(X.Motivo) = K));
      if not Sabido then
        Otros := Otros + [F + ': ' + FMotivoDe[F]];
    end;
  Ninguno(Format('corpus: al lector se le pregunta de cada form, salvo su plazo y los medidos que no se leen (%d)', [Length(NO_SE_LEEN)]), Otros);
  Ninguno('corpus: los medidos que no se leen siguen sin leerse (si ya se leen, fuera de NO_SE_LEEN)', YaSeLeen);
  for var E in FEjemplos do
    Writeln('AVISO: ', E);
  Check(Format('corpus: ni un aviso sobre los forms que el IDE escribio (%d forms; %d avisos, arriba)', [Length(FCopiados), FFalsos]),
    FFalsos = 0, Junta(FEjemplos, 3));
  Check('corpus: los avisos VERDADEROS medidos siguen saliendo (1)', Mismos(FVerdaderos, [VERDADERO]), Junta(FVerdaderos));
  if FFamilia > 0 then
    Writeln(Format('NOTA: corpus: %d avisos de familia (clases que registra un paquete sin fuente: politica pendiente)', [FFamilia]));
  Writeln(Format('NOTA: corpus: %d notas de clase sin fuente o ambigua (no juzgan)', [FNotas]));
end;

procedure TCorpus.Mide;
begin
  Arranca;
  FSamples := VariableDeRsvars(FCliente, 'BDSCOMMONDIR') + '\Samples';
  if not TDirectory.Exists(FSamples) then
    NoMide('no hay Samples de RAD Studio en ' + FSamples);
  Copia(FSamples);
  Check(Format('corpus: los forms de texto de los Samples (%d)', [Length(FCopiados)]), Length(FCopiados) > 100);
  Check(Format('corpus: con su .pas los que lo tienen (%d)', [FConPas]), FConPas > 100);
  Tablas;
  var V := TVigilante.Create;
  try
    // 300 s: un lint puede preguntar al lector mas de una vez, y el lector tiene 75
    var Respuestas := EnParalelo(Length(FCopiados), FPuerto, FICHA,
      function(ACliente: TCliente; I: Integer): string
      begin
        Result := ACliente.Call('delphi_designer', ['command', 'lint', 'path', FForms + '\' + FCopiados[I]], 300);
      end, 300);
    V.Para;
    Check('corpus: ningun renderizador puso una ventana en la barra ni abrio un cuadro de dialogo',
      (V.Muestras > 10) and (V.Ventanas = 0) and (V.Cuadros = 0), V.Resumen);
    Check('corpus: ningun renderizador robo el foco', (V.Muestras > 10) and (V.Foco = 0), V.Resumen);
    for var I := 0 to High(Respuestas) do
      Lee(FCopiados[I], Respuestas[I]);
  finally
    V.Free;
  end;
  Comprueba;
end;

procedure Bateria;
begin
  var Entera := False;
  var C := TCorpus.Create;
  try
    C.Mide;
    Entera := True;
  finally
    C.Free;
    BorraOAparta(RaizDeLasBaterias + '\' + SU_CARPETA, not Entera);
  end;
end;

initialization
  Apunta('designer_corpus', 'designer-corpus battery', Bateria);

end.
