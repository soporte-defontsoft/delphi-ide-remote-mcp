unit Lsp.TextoDelNodo;

{ El texto que el servidor manda al nodo de escritorio (lo que escribe type), por
  la linea de su programa. El nodo lo lee con ParamStr de Delphi, que no puede
  recibir una comilla: en un destino Windows el lanzador compone la linea con
  ComillasSinEscape, donde una comilla solo agrupa (revisor del paisaje de la
  1.26, C: 'di "hola"' se tecleaba 'di \hola\', medido con un eco Delphi). EL
  codificador y su inversa, en un sitio: lo escribe el servidor
  (Mcp.Tools.Desktop) y lo lee el nodo (McpDesktopNode, su unico lector de
  texto). Sin dependencias que Linux no tenga: el nodo se compila para los dos.
  Los saltos de linea viajan igual, codificados: el fichero de trabajo lleva un
  argumento por linea y un salto partiria el texto en dos (J10 de la 1.28: type
  negaba el salto con DESK-027; desde la 1.29 el nodo lo teclea como Intro). }

interface

{ ATexto para la linea del nodo: el %, la comilla y los saltos (LF y CR), como
  %25, %22, %0A y %0D }
function TextoParaElNodo(const ATexto: string): string;
{ Su inversa: el texto que el servidor quiso mandar }
function TextoDelServidor(const AArgumento: string): string;
{ El texto tal como lo repite el nodo en SU salida: en una linea, cada salto
  como \n. El servidor lee esa salida por lineas (NodeProtocolo.inc): un salto
  dejaria una linea del texto del agente donde se busca el protocolo
  (CAPTURE=, WINDOW ...). }
function TextoEnUnaLinea(const ATexto: string): string;
{ Una linea de la lista de ventanas que el nodo escribe con cada captura
  ('  WINDOW x y ancho alto <titulo>', NodeProtocolo.inc): EL compositor, el
  de los dos escritorios del nodo, con el titulo en una linea
  (TextoEnUnaLinea), y su lector, el del servidor, sobre lo que sigue a la
  marca (LineaDelNodo); False si no es una (sin titulo, o un numero que no lo
  es). Estaban a mano en los dos nodos y en Mcp.Tools.Desktop (E7 del revisor
  del paisaje de la 1.28). }
function LineaDeVentana(AX, AY, AAncho, AAlto: Integer; const ATitulo: string): string;
function LeeLineaDeVentana(const AValor: string; out AX, AY, AAncho, AAlto: Integer;
  out ATitulo: string): Boolean;
{ La cabecera de esa lista: '  <n> visible windows:' }
function CabeceraDeVentanas(ACuantas: Integer): string;
{ Lo que cambio en la pantalla con un gesto ('  CHANGED=<pixeles> x y ancho alto',
  NodeProtocolo.inc; W23 de la 1.35): EL compositor, el de los dos escritorios
  del nodo, y su lector, el del servidor, sobre lo que sigue a la marca; False si
  no es una. }
function LineaDeCambio(APixeles: Int64; AX, AY, AAncho, AAlto: Integer): string;
function LeeLineaDeCambio(const AValor: string; out APixeles: Int64;
  out AX, AY, AAncho, AAlto: Integer): Boolean;
{ El tamano del escritorio cuando la imagen viaja reducida ('  SCREEN=<ancho> <alto>',
  NodeProtocolo.inc; Q2 de la 1.40): EL compositor, el del nodo, y su lector, el del
  servidor, sobre lo que sigue a la marca; False si no es una. }
function LineaDeTamano(AAncho, AAlto: Integer): string;
function LeeLineaDeTamano(const AValor: string; out AAncho, AAlto: Integer): Boolean;
{ El trozo del escritorio que viaja en vez de entero, 'x y ancho alto' en sus pixeles (Q2
  de la 1.40): el que pide el servidor, detras de NODO_OPCION_TROZO, y el que mando el
  nodo ('  CROP=...'), que es ese ajustado a la pantalla o el de una ventana. }
function TrozoEnTexto(AX, AY, AAncho, AAlto: Integer): string;
function LineaDeTrozo(AX, AY, AAncho, AAlto: Integer): string;
function LeeTrozo(const AValor: string; out AX, AY, AAncho, AAlto: Integer): Boolean;
{ ATitulo es el de una ventana que nombra AParte (window= de delphi_desktop): lo
  contiene, sin mayusculas (SinMayusculas, EL pliegue). EL juez de los dos lados:
  el servidor busca por el la ventana (VentanasDeLaSalida) y el nodo la sube (raise,
  1.30) o la recorta (window=, 1.40); la primera de la lista que casa es la elegida en
  los dos. }
function TituloCasa(const ATitulo, AParte: string): Boolean;

implementation

uses
  System.SysUtils,
  System.Math, // IfThen
  Lsp.Pascal; // SinMayusculas: solo la RTL, compila para Linux

const
  { las palabras del protocolo con el servidor: NODO_VENTANA, NODO_VENTANAS }
  {$I ..\DesktopNode\NodeProtocolo.inc}

function TextoParaElNodo(const ATexto: string): string;
begin
  // primero el %, para que el de un %22 no se confunda con uno escrito
  Result := ATexto.Replace('%', '%25').Replace('"', '%22').Replace(#10, '%0A').Replace(#13, '%0D');
end;

function TextoDelServidor(const AArgumento: string): string;
begin
  // al reves, y el %25 el ULTIMO: tras codificar, todo % escrito va seguido de
  // 25, asi que un %22, %0A o %0D solo puede ser una marca (el % solo abre)
  Result := AArgumento.Replace('%0D', #13).Replace('%0A', #10).Replace('%22', '"').Replace('%25', '%');
end;

function TextoEnUnaLinea(const ATexto: string): string;
begin
  Result := ATexto.Replace(#13#10, '\n').Replace(#10, '\n').Replace(#13, '\n');
end;

function LineaDeVentana(AX, AY, AAncho, AAlto: Integer; const ATitulo: string): string;
begin
  Result := Format('  ' + NODO_VENTANA + '%d %d %d %d %s', [AX, AY, AAncho, AAlto, TextoEnUnaLinea(ATitulo)]);
end;

function LeeLineaDeVentana(const AValor: string; out AX, AY, AAncho, AAlto: Integer;
  out ATitulo: string): Boolean;
var
  Resto: string;
  N: array[0..3] of Integer;
begin
  Result := False;
  AX := 0; AY := 0; AAncho := 0; AAlto := 0;
  ATitulo := '';
  // cuatro numeros y, tras el cuarto espacio, el titulo con sus espacios
  Resto := AValor.TrimLeft;
  for var K := 0 to 3 do
  begin
    var Esp := Resto.IndexOf(' ');
    if (Esp < 0) or not TryStrToInt(Resto.Substring(0, Esp), N[K]) then
      Exit;
    Resto := Resto.Substring(Esp + 1).TrimLeft;
  end;
  ATitulo := Resto.Trim([#13, ' ']);
  if ATitulo = '' then
    Exit;
  AX := N[0]; AY := N[1]; AAncho := N[2]; AAlto := N[3];
  Result := True;
end;

function TituloCasa(const ATitulo, AParte: string): Boolean;
begin
  Result := (AParte <> '') and SinMayusculas(ATitulo).Contains(SinMayusculas(AParte));
end;

function CabeceraDeVentanas(ACuantas: Integer): string;
begin
  Result := Format('  %d ' + NODO_VENTANAS, [ACuantas]);
end;

function LineaDeCambio(APixeles: Int64; AX, AY, AAncho, AAlto: Integer): string;
begin
  Result := Format('  ' + NODO_CAMBIO + '%d %d %d %d %d', [APixeles, AX, AY, AAncho, AAlto]);
end;

function LineaDeTamano(AAncho, AAlto: Integer): string;
begin
  Result := Format('  ' + NODO_TAMANO + '%d %d', [AAncho, AAlto]);
end;

{ Los numeros de una de esas lineas, separados por espacios: tantos como se esperan y
  ninguno negativo, o False y todos a cero. El de TAMANO, el de TROZO y el de CAMBIO }
function LeeNumeros(const AValor: string; out ANumeros: array of Int64): Boolean;
var
  Partes: TArray<string>;
begin
  Partes := AValor.Trim([#13, ' ']).Split([' '], TStringSplitOptions.ExcludeEmpty);
  Result := Length(Partes) = Length(ANumeros);
  for var K := 0 to High(ANumeros) do
  begin
    ANumeros[K] := 0;
    Result := Result and TryStrToInt64(Partes[K], ANumeros[K]) and (ANumeros[K] >= 0) and
      (ANumeros[K] <= MaxInt);
  end;
  if not Result then
    for var K := 0 to High(ANumeros) do
      ANumeros[K] := 0;
end;

function LeeLineaDeTamano(const AValor: string; out AAncho, AAlto: Integer): Boolean;
var
  N: array[0..1] of Int64;
begin
  Result := LeeNumeros(AValor, N) and (N[0] > 0) and (N[1] > 0);
  AAncho := IfThen(Result, N[0]);
  AAlto := IfThen(Result, N[1]);
end;

function TrozoEnTexto(AX, AY, AAncho, AAlto: Integer): string;
begin
  Result := Format('%d %d %d %d', [AX, AY, AAncho, AAlto]);
end;

function LineaDeTrozo(AX, AY, AAncho, AAlto: Integer): string;
begin
  Result := '  ' + NODO_TROZO + TrozoEnTexto(AX, AY, AAncho, AAlto);
end;

function LeeTrozo(const AValor: string; out AX, AY, AAncho, AAlto: Integer): Boolean;
var
  N: array[0..3] of Int64;
begin
  Result := LeeNumeros(AValor, N) and (N[2] > 0) and (N[3] > 0);
  AX := N[0]; AY := N[1]; AAncho := N[2]; AAlto := N[3];
end;

function LeeLineaDeCambio(const AValor: string; out APixeles: Int64;
  out AX, AY, AAncho, AAlto: Integer): Boolean;
var
  N: array[0..4] of Int64;
begin
  Result := LeeNumeros(AValor, N);
  APixeles := N[0];
  AX := N[1]; AY := N[2]; AAncho := N[3]; AAlto := N[4];
end;

end.
