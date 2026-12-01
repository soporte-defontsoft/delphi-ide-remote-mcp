program DelphiStyleConvert;

{ Helper of the Delphi Remote MCP server: FMX style files, text <-> binary.
  Kept OUT of the server executable on purpose (FMX must not be linked into a
  Windows service). Invoked by delphi_styles.

    DelphiStyleConvert tobin   <in.style>  <out.bin.style>
    DelphiStyleConvert totext  <in.style>  <out.style>
    DelphiStyleConvert defaults <out.style>   the Windows platform default
                                              style (win10style) as text
    DelphiStyleConvert check   <in.style>    what FMX IGNORES when it loads
                                              that text style: one line
                                              IGNORED<tab>message each (the
                                              RTL's, with class and property),
                                              and one SHADOWED<tab>... for each
                                              top-level style FMX's own index
                                              does not return by its name

  Exit codes: 0 ok, 1 error (message on stderr), 2 usage. The output format
  and the exit codes are StyleConvertProtocolo.inc, shared with the server. }

{$APPTYPE CONSOLE}

uses
  System.SysUtils,
  System.Classes,
  Winapi.Windows,
  FMX.Types,
  FMX.Styles,
  FMX.Consts, // SCannotLoadStyleFromFile: la negativa de TStyleStreaming.LoadFromFile
  FMX.Controls.Win, // links the platform style resources (win10style...)
  Lsp.DesignerForma in '..\Server\Lsp.DesignerForma.pas', // DesignerAFlujo, como los renderizadores
  Lsp.Pascal in '..\Server\Lsp.Pascal.pas', // la usa Lsp.DesignerForma (GrupoDeClasesDe), como en los renderizadores
  FormRender.Partes in '..\Render\FormRender.Partes.pas';

const
  {$I StyleConvertProtocolo.inc}

{ LA lectura del conversor: la entrada que el servidor ya paso por su puerta,
  abierta como la abre TStyleStreaming.LoadFromFile. }
function Entrada(const AIn: string): TStream;
begin
  Result := TFileStream.Create(AIn, fmOpenRead or fmShareDenyWrite);
end;

procedure Convert(const AIn, AOut: string; AFormat: TStyleFormat);
var
  Style: TFmxObject;
  S: TStream;
  FS: TFileStream;
begin
  // lo que hace TStyleStreaming.LoadFromFile, sobre Entrada
  S := Entrada(AIn);
  try
    if not TStyleStreaming.CanLoadFromStream(S) then
      raise EStyleException.CreateResFmt(@SCannotLoadStyleFromFile, [AIn]);
    Style := TStyleStreaming.LoadFromStream(S);
  finally
    S.Free;
  end;
  try
    FS := TFileStream.Create(AOut, fmCreate);
    try
      TStyleStreaming.SaveToStream(Style, FS, AFormat);
    finally
      FS.Free;
    end;
  finally
    Style.Free;
  end;
end;

type
  { El lector de estilos de FMX (TStyleReader, privado en la implementation de
    FMX.Styles) con su MISMA tolerancia - Error devuelve True: lo que no sabe
    leer se salta, una propiedad que la clase no publica, un valor que no lee,
    una clase que no conoce con todo lo de dentro - pero apuntando cada error
    (el mensaje del RTL ya dice clase y propiedad: "Error reading
    TLayout.Fill.Color: Property Fill.Color does not exist"). Solo diagnostica: el binario
    lo sigue haciendo TStyleStreaming (tobin). Lo que se tragaba en silencio
    salia del .bin.style con ok:true (Hermes, completo de la 1.20.1). }
  TLectorQueApunta = class(TReader)
  protected
    procedure SetName(Component: TComponent; var Name: string); override;
    function Error(const Message: string): Boolean; override;
  public
    Ignorado: TStringList;
    constructor Create(Stream: TStream; BufSize: Integer);
    destructor Destroy; override;
  end;

constructor TLectorQueApunta.Create(Stream: TStream; BufSize: Integer);
begin
  inherited Create(Stream, BufSize);
  Ignorado := TStringList.Create;
end;

destructor TLectorQueApunta.Destroy;
begin
  Ignorado.Free;
  inherited;
end;


procedure TLectorQueApunta.SetName(Component: TComponent; var Name: string);
begin
  Name := ''; // como TStyleReader: un estilo no tiene nombres
end;

function TLectorQueApunta.Error(const Message: string): Boolean;
begin
  Ignorado.Add(Message);
  Result := True;
end;

{ La ruta por StyleName de AObj bajo ARaiz (editbuscar.lupa, Paleta.Clasico.rol):
  los nombres de sus padres con nombre, del de arriba al suyo }
function RutaPorNombre(AObj, ARaiz: TFmxObject): string;
var
  P: TFmxObject;
begin
  Result := AObj.StyleName;
  P := AObj.Parent;
  while (P <> nil) and (P <> ARaiz) do
  begin
    if P.StyleName <> '' then
      Result := P.StyleName + '.' + Result;
    P := P.Parent;
  end;
end;

{ Los estilos de primer nivel que FMX NO devuelve por su nombre: se le pregunta
  a el (FindStyleResource, el TStyleIndexer de FMX.Types: indexa TODOS los
  objetos con StyleName, internos y roles, sin mayusculas, y el ultimo gana) y
  si lo que devuelve no es el estilo, otro lo pisa y el control que lo pida
  sale vacio sin error. Tres casos el 17-nov con el lint en clean (D9 de la
  1.29.3): un TPath 'lupa' dentro de editbuscar, el rol carrilPestanas y un
  'separador' dentro de rotulopizarra. }
procedure Pisados(ARaiz: TFmxObject);
var
  I: Integer;
  Hijo, Gana: TFmxObject;
begin
  if ARaiz.Children = nil then
    Exit;
  for I := 0 to ARaiz.Children.Count - 1 do
  begin
    Hijo := ARaiz.Children[I];
    if Hijo.StyleName = '' then
      Continue;
    Gana := ARaiz.FindStyleResource(Hijo.StyleName);
    // otro de PRIMER nivel con el mismo nombre es un duplicado, y el lint ya lo dice
    // (duplicatedStyleNames): salia tambien aqui con "lo pisa uno interno" (revisor
    // del paisaje de la 1.29.3, medido con dos 'boton')
    if (Gana <> nil) and (Gana <> Hijo) and (Gana.Parent <> ARaiz) then
      Writeln(SC_SHADOWED + string.Join(SC_CAMPOS_SEP, [Hijo.StyleName, Gana.ClassName,
        RutaPorNombre(Gana, ARaiz)]));
  end;
end;

{ Lo que FMX ignora al cargar el .style de texto AIn: los mismos pasos que
  TStyleStreaming.LoadFromStream para un texto (el texto a binario con el
  parser del RTL - DesignerAFlujo, la casa de esa conversion - y ese binario
  por el lector), con el lector que apunta. }
procedure Check(const AIn: string);
var
  FS: TStream;
  Bin: TMemoryStream;
  R: TLectorQueApunta;
  Raiz: TComponent;
  L: string;
begin
  FS := Entrada(AIn);
  Bin := TMemoryStream.Create;
  try
    DesignerAFlujo(FS, Bin);
    Bin.Position := 0;
    ActivateClassGroup(TFmxObject);
    R := TLectorQueApunta.Create(Bin, 4096);
    try
      BeginGlobalLoading;
      try
        Raiz := R.ReadRootComponent(nil);
        NotifyGlobalLoading;
      finally
        EndGlobalLoading;
      end;
      // en partes, por EL compositor de los renderizadores (LecturaEnPartes: el
      // formato del RTL de ESTE proceso); el servidor las lee con PartesDeLectura y
      // las reconstruia a mano (DH6 de la 1.29). PRIMERO lo ignorado: un fallo al
      // mirar los pisados, abajo, no se lo puede llevar (H9 de la 1.29.4)
      for L in R.Ignorado do
        Writeln(SC_IGNORED + LecturaEnPartes(L));
      try
        try
          if Raiz is TFmxObject then
            Pisados(TFmxObject(Raiz));
        except
          // el estilo CARGO: si preguntar a FMX por un nombre lanzara, salia por
          // SC_ERROR y el lint decia que no cargaba (un hecho falso, y el agente
          // "arregla" un estilo sano) y perdia lo ignorado (H9 de la 1.29.4; medido
          // con un mutante que lanza en Pisados: antes ERROR y sin el IGNORED, ahora
          // el IGNORED y OK). Se dice por la salida de errores, sin SC_ERROR
          on E: Exception do
            Writeln(ErrOutput, 'SHADOWED check failed: ', E.ClassName, SC_CLASE_SEP, E.Message);
        end;
      finally
        Raiz.Free;
      end;
    finally
      R.Free;
    end;
  finally
    Bin.Free;
    FS.Free;
  end;
end;

procedure Defaults(const AOut: string);
var
  Style: TFmxObject;
  FS: TFileStream;
begin
  // win10style aunque FMX pinte win11style en un Windows 11 (su eleccion es
  // privada: TStyleManager.StyleResourceForContext). Medido el 8-nov-2026 con
  // dcc32 de la 37.0: los mismos 181 nombres de primer nivel (ActiveStyle(nil)
  // da los de win11style) salvo dos de imagen, y de los anidados -que el
  // TStyleIndexer de FMX tambien busca dentro de un SearchInto- solo
  // checkbackground, que win11style no trae: en un Windows 11 el lint daria por
  // bueno ese lookup. VIGILADO, no arreglado: preguntar a ActiveStyle(nil) pide
  // medirlo en la sesion 0 del servicio (WHEN SEEN de F1 de la 1.29)
  Style := TStyleStreaming.LoadFromResource(HInstance, 'win10style', RT_RCDATA);
  try
    FS := TFileStream.Create(AOut, fmCreate);
    try
      TStyleStreaming.SaveToStream(Style, FS, TStyleFormat.Text);
    finally
      FS.Free;
    end;
  finally
    Style.Free;
  end;
end;

var
  Cmd: string;
begin
  // la salida en UTF-8, como el renderizador y el nodo: el servidor la lee como
  // UTF-8 y, si no lo es, en la pagina de la consola, y un nombre acentuado de
  // un .style salia roto en lint y set (DH3 del revisor del paisaje de la 1.29)
  SetTextCodePage(Output, CP_UTF8);
  SetTextCodePage(ErrOutput, CP_UTF8);
  Writeln(SC_PROTOCOL + IntToStr(SC_PROTOCOLO_VERSION));
  try
    Cmd := LowerCase(ParamStr(1));
    if (Cmd = SC_TOBIN) and (ParamCount >= 3) then
      Convert(ParamStr(2), ParamStr(3), TStyleFormat.Binary)
    else if (Cmd = SC_TOTEXT) and (ParamCount >= 3) then
      Convert(ParamStr(2), ParamStr(3), TStyleFormat.Text)
    else if (Cmd = SC_DEFAULTS) and (ParamCount >= 2) then
      Defaults(ParamStr(2))
    else if (Cmd = SC_CHECK) and (ParamCount >= 2) then
      Check(ParamStr(2))
    else
    begin
      Writeln(ErrOutput, 'Usage: DelphiStyleConvert tobin|totext <in> <out> | defaults <out> | check <in>');
      Halt(SC_RC_USO);
    end;
    Writeln(SC_OK);
  except
    on E: Exception do
    begin
      Writeln(ErrOutput, SC_ERROR, E.ClassName, SC_CLASE_SEP, E.Message);
      Halt(SC_RC_ERROR);
    end;
  end;
end.
