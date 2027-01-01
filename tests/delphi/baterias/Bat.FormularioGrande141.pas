unit Bat.FormularioGrande141;

{ 1.41: un formulario grande se trabaja sin esperas.

  Medido con un formulario de verdad (900 KB, sus iconos) y uno fabricado con una imagen de 2,5 MB, un fondo cualquiera:

    1. El servidor lee la salida de sus hijos mirando el tubo cada poco. El tubo era el de Windows por defecto (4 KB): el
       hijo lo llenaba y se quedaba parado hasta que el servidor volvia a mirar, 50 ms despues. El ayudante del IDE
       devuelve el form entero en CADA carga: de 1,2 a 4,5 s mas por carga, y un insert hace cuatro.
    2. Al recoger lo que escribio el IDE se comparaba cada linea suya con todas las nuestras: con 39.000 lineas, 58 s, y
       el set se negaba por tiempo (DSGN-185). Un form con una imagen asi no se podia retocar.
    3. Cada linea de una respuesta se buscaba en UN texto con todas las citadas, copiandolo entero: un get, 58 s.
    4. Un texto partido en trozos ('a' + 'b', un SVG o un HTML en un Caption) se juntaba copiando lo que ya llevaba en
       cada trozo: el lint de un form de los ejemplos de Skia, 104 s.

    G1 set de una propiedad en el form de 2,5 MB, tres veces: escrito, y el mas rapido en menos de TOPE_S. El mas rapido
       y no la media: una maquina ocupada los retrasa, y ninguna los adelanta.
    G2 ...y en el form, solo lo pedido.
    G3 ...y las cargas del ayudante desde que esta la imagen (la del lint y las de los set), JUNTAS, en menos de CARGAS_S,
       segun el registro del servidor (lo del tubo). La mas rapida no vale: con el tubo viejo una tardaba 1,5 s y otra 8,
       y con la maquina ocupada alguna bajaba del segundo (salio verde contra la 1.40.0, el 30-dic-2026)
    G4 set del Width de un form con un icono de 0,5 MB (Icon.Data): el camino de la raiz, que compara lo del PROPIO form:
       escrito, en menos de TOPE_S
    G5 get de la imagen, en menos de TOPE_S: sin el hexadecimal, que eran 39.000 lineas; en su sitio, DSGN-287 con cuales
       son y cuantos bytes, y las demas con el numero que tienen en el fichero (V25)
    G5b get de un texto de 16.000 lineas: entero, en menos de TOPE_S (lo de 3)
    G6 lint de un form con un texto de 1 MB en trozos: limpio, en menos de TOPE_S
    G7 un programa de una vez (RunCore): delphi_git show de un commit de 6 MB, en menos de TOPE_S

  Rojo contra la 1.40.0: G1, G3, G4, G5, G6.

  De tests\python\test_formulario_grande_141.py. }

interface

implementation

uses
  System.SysUtils, System.Classes, System.Math, System.RegularExpressions, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  TOPE_S = 5.0;
  CARGAS_S = 3.0;

type
  TFormularioGrande141 = class(TPrueba)
  strict private
    FRepo: string;
    FTardo: Double; // lo que tardo la ultima Cronometra
    function EnLineas(ADatos: TBytesStream): TArray<string>;
    function Imagen(ALado: Integer): TArray<string>;
    function Icono(ACuantas: Integer): TArray<string>;
    function Cargas: TArray<Integer>;
    procedure Git(const AOrden: TArray<string>);
    function Cronometra(const ATool: string; const AArgs: array of const): string;
    procedure LaImagen;
    procedure ElIcono;
    procedure ElTexto;
    procedure UnPrograma;
  protected
    function SitioDelExe: string; override;
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TFormularioGrande141.SitioDelExe: string;
begin
  Result := 'srv';
end;

function TFormularioGrande141.Ayudantes: TArray<string>;
begin
  Result := [CONVERSOR] + RENDERIZADORES;
end;

{ Unos bytes como los escribe el IDE en un .dfm: en hexadecimal, 32 por linea. }
function TFormularioGrande141.EnLineas(ADatos: TBytesStream): TArray<string>;
begin
  var Hexa: string;
  SetLength(Hexa, ADatos.Size * 2);
  BinToHex(PByte(ADatos.Memory), PChar(Hexa), ADatos.Size);
  Result := nil;
  var P := 1;
  while P <= Length(Hexa) do
  begin
    Result := Result + ['      ' + Copy(Hexa, P, 64)];
    Inc(P, 64);
  end;
end;

{ Un texto en crudo, un byte por letra, detras de lo que lleva. }
procedure Pon(ADonde: TBytesStream; const ACrudo: string);
begin
  for var C in ACrudo do
  begin
    var B := Byte(Ord(C));
    ADonde.WriteBuffer(B, 1);
  end;
end;

{ El Picture.Data de un TImage con un mapa de bits de ALado x ALado, en lineas como las del IDE. }
function TFormularioGrande141.Imagen(ALado: Integer): TArray<string>;
begin
  var Ancho := (ALado * 3 + 3) div 4 * 4;
  var Fila := '';
  for var I := 0 to Ancho - 1 do
    Fila := Fila + Char(I * 7 mod 256);
  var Bmp := TBytesStream.Create;
  try
    Pon(Bmp, #7'TBitmap' + Empaqueta('<I', [54 + Ancho * ALado]) + 'BM' + Empaqueta('<IHHI', [54 + Ancho * ALado, 0, 0, 54]) +
      Empaqueta('<IiiHHIIiiII', [40, ALado, ALado, 1, 24, 0, Ancho * ALado, 0, 0, 0, 0]));
    for var I := 1 to ALado do
      Pon(Bmp, Fila);
    Result := EnLineas(Bmp);
  finally
    Bmp.Free;
  end;
end;

{ Un .ico con esas imagenes de 256 x 256 a 32 bits (265 KB cada una), en lineas como las del IDE. }
function TFormularioGrande141.Icono(ACuantas: Integer): TArray<string>;
const
  UNA = 40 + 256 * 256 * 4 + 256 * 256 div 8;
begin
  var Fila := '';
  for var I := 0 to 255 do
    Fila := Fila + Char(I);
  var Ico := TBytesStream.Create;
  try
    Pon(Ico, Empaqueta('<HHH', [0, 1, ACuantas]));
    for var I := 0 to ACuantas - 1 do
      Pon(Ico, Empaqueta('<BBBBHHII', [0, 0, 0, 0, 1, 32, UNA, 6 + 16 * ACuantas + I * UNA]));
    for var I := 1 to ACuantas do
    begin
      Pon(Ico, Empaqueta('<IiiHHIIiiII', [40, 256, 512, 1, 32, 0, 0, 0, 0, 0, 0]));
      for var K := 1 to 1024 do
        Pon(Ico, Fila);
      Pon(Ico, StringOfChar(#0, 256 * 256 div 8));
    end;
    Result := EnLineas(Ico);
  finally
    Ico.Free;
  end;
end;

{ Lo que tardo el ayudante en cada carga, segun el registro del servidor, cuando ya no crece. }
function TFormularioGrande141.Cargas: TArray<Integer>;
begin
  PasadasDelAyudante(Base + '\srv');
  Result := nil;
  for var M in TRegEx.Matches(RegistroDelServidor(Base + '\srv'), 'helper (\d+) ms') do
    Result := Result + [StrToInt(M.Groups[1].Value)];
end;

procedure TFormularioGrande141.Git(const AOrden: TArray<string>);
begin
  Ejecuta(['git', '-c', 'user.name=bateria', '-c', 'user.email=bateria@example.invalid', '-c', 'commit.gpgsign=false'] + AOrden, FRepo);
end;

function TFormularioGrande141.Cronometra(const ATool: string; const AArgs: array of const): string;
begin
  var T0 := Segundos;
  Result := Llama(ATool, AArgs);
  FTardo := Segundos - T0;
end;

procedure TFormularioGrande141.LaImagen;
begin
  for var Fw in ['vcl', 'fmx'] do
  begin
    var T := EsperaTabla(Srv, Fw);
    Check(Format('fixture: tabla del disenador %s lista', [Fw]), TablaLista(T), Copy(T, 1, 200));
  end;
  var F := Jaula + '\grande\UMain.dfm';
  var R := Llama('delphi_create', ['kind', 'project-vcl', 'name', 'App', 'dir', Jaula + '\grande']);
  Check('fixture: el proyecto nace', not Fallo(R) and FileExists(F), Copy(R, 1, 200));
  R := Llama('delphi_designer', ['command', 'insert', 'path', F, 'classname', 'TImage', 'component', 'Foto']);
  Check('fixture: la imagen, puesta', not Fallo(R), Copy(R, 1, 300));
  var Datos := Imagen(620);
  Datos[High(Datos)] := Datos[High(Datos)] + '}';
  var Texto := Crudo(F);
  var Fin := Texto.IndexOf(#13#10'  end'#13#10, Texto.IndexOf('  object Foto'));
  EscribeCrudo(F, Texto.Insert(Fin, #13#10'    Picture.Data = {'#13#10 + string.Join(#13#10, Datos)));
  var Antes := Crudo(F);
  Check('fixture: un form de mas de 2 MB', Length(Antes) > 2000000, IntToStr(Length(Antes)));

  var Ya := Length(Cargas);
  R := Llama('delphi_designer', ['command', 'lint', 'path', F]);
  Check('fixture: el lector del IDE lo carga', Es(R, SN_DESIGNER_LINT_OK_FMT), Copy(R, 1, 300));
  var Escritos := 0;
  var Mejor: Double := MaxDouble;
  var Dichas := '';
  for var I := 0 to 2 do
  begin
    R := Cronometra('delphi_designer', ['command', 'set', 'path', F, 'component', 'Foto', 'prop', 'Hint', 'value', Format('v%d', [I])]);
    if not Fallo(R) then
      Inc(Escritos);
    Mejor := Min(Mejor, FTardo);
    Dichas := Dichas + Format('%.1f s ', [FTardo]);
  end;
  Check(Format('G1 set en un form de 2,5 MB: escrito, y el mas rapido de tres en menos de %.0f s', [TOPE_S]),
    (Escritos = 3) and (Mejor < TOPE_S), Dichas + Copy(R, 1, 300));
  var Ahora := Crudo(F);
  Check('G2 ...y en el form, solo el Hint pedido', Ahora.Replace('    Hint = ''v2'''#13#10, '') = Antes,
    Format('%d %d', [Length(Antes), Length(Ahora)]));
  var Ms := Copy(Cargas, Ya, MaxInt);
  Dichas := '';
  for var M in Ms do
    Dichas := Dichas + M.ToString + ' ';
  Check(Format('G3 ...y las cargas del ayudante, juntas, en menos de %.0f s', [CARGAS_S]),
    (Length(Ms) >= 4) and (SumInt(Ms) < CARGAS_S * 1000), Dichas);
  R := Cronometra('delphi_designer', ['command', 'get', 'path', F, 'component', 'Foto']);
  // las lineas del hexadecimal, desde 1, y la del end de la imagen
  var Lineas := Crudo(F).Replace(#13, '').Split([#10]);
  var Desde := IndexStr('    Picture.Data = {', Lineas) + 2;
  var Hasta := IndexStr(Datos[High(Datos)], Lineas) + 1;
  var Final := Hasta;
  while Lineas[Final] <> '  end' do
    Inc(Final);
  var Cifras := -1; // la '}' del final
  for var S in Datos do
    Inc(Cifras, Length(S.Trim));
  Check(Format('G5 get de la imagen: DSGN-287 en lugar del hexadecimal, con sus lineas y sus bytes, y las demas con su ' +
      'numero, en menos de %.0f s', [TOPE_S]),
    R.Contains('object Foto: TImage') and (Length(R) < 3000) and not R.Contains(Datos[High(Datos)].Trim) and
    R.Contains(Format('%d|    Picture.Data = {'#10, [Desde - 1])) and
    R.Contains(Format(SN_DSGN_BINARIO_SIN_ENSENAR_FMT, [Desde, Hasta, Cifras div 2])) and
    R.TrimRight.EndsWith(Format('%d|  end', [Final + 1])) and (FTardo < TOPE_S),
    Format('%.1f s %d-%d %s ... %s', [FTardo, Desde, Hasta, Copy(R, 1, 300), R.Substring(Max(0, Length(R) - 300))]));
end;

procedure TFormularioGrande141.ElIcono;
begin
  var F := Jaula + '\icono\UMain.dfm';
  Llama('delphi_create', ['kind', 'project-vcl', 'name', 'App', 'dir', Jaula + '\icono']);
  var Dibujo := Icono(2);
  Dibujo[High(Dibujo)] := Dibujo[High(Dibujo)] + '}';
  var Texto := Crudo(F);
  EscribeCrudo(F, Texto.Insert(Texto.IndexOf(#13#10'end'), #13#10'  Icon.Data = {'#13#10 + string.Join(#13#10, Dibujo)));
  var R := Llama('delphi_designer', ['command', 'lint', 'path', F]);
  Check('fixture: el lector del IDE carga el form del icono', Es(R, SN_DESIGNER_LINT_OK_FMT) and (Length(Crudo(F)) > 1000000),
    Format('%d %s', [Length(Crudo(F)), Copy(R, 1, 300)]));
  R := Cronometra('delphi_designer', ['command', 'set', 'path', F, 'component', 'FormMain', 'prop', 'Width', 'value', '700']);
  Check(Format('G4 set del Width de un form con un icono grande: escrito, en menos de %.0f s', [TOPE_S]),
    Es(R, SN_DESIGNER_IDE_GUARDA_EN_OTRAS_FMT) and (FTardo < TOPE_S), Format('%.1f s %s', [FTardo, Copy(R, 1, 300)]));
end;

procedure TFormularioGrande141.ElTexto;
begin
  var T := Jaula + '\texto\UMain.dfm';
  Llama('delphi_create', ['kind', 'project-vcl', 'name', 'App', 'dir', Jaula + '\texto']);
  var R := Llama('delphi_designer', ['command', 'insert', 'path', T, 'classname', 'TLabel', 'component', 'Largo']);
  Check('fixture: la etiqueta, puesta', not Fallo(R), Copy(R, 1, 300));
  var Trozos: TArray<string>;
  SetLength(Trozos, 16000);
  for var I := 0 to High(Trozos) do
    Trozos[I] := '      ''' + IntToStr(I).PadLeft(64, '0') + '''';
  // el Caption que le puso el IDE, por el largo; sin el, al final del bloque
  var Texto := Crudo(T);
  var Ini := Texto.IndexOf('  object Largo');
  var Fin := Texto.IndexOf(#13#10'  end'#13#10, Ini);
  var Bloque := TRegEx.Replace(Texto.Substring(Ini, Fin - Ini), '\r\n    Caption = [^\r\n]*', '');
  EscribeCrudo(T, Texto.Substring(0, Ini) + Bloque + #13#10'    Caption = '#13#10 + string.Join(' +'#13#10, Trozos) + Texto.Substring(Fin));
  Check('fixture: un form con un texto de 1 MB', Length(Crudo(T)) > 1000000, IntToStr(Length(Crudo(T))));
  R := Cronometra('delphi_designer', ['command', 'lint', 'path', T]);
  Check(Format('G6 lint de un form con un texto de 1 MB en trozos: limpio, en menos de %.0f s', [TOPE_S]),
    Es(R, SN_DESIGNER_LINT_OK_FMT) and (FTardo < TOPE_S), Format('%.1f s %s', [FTardo, Copy(R, 1, 300)]));
  R := Cronometra('delphi_designer', ['command', 'get', 'path', T, 'component', 'Largo']);
  Check(Format('G5b get de un texto de 16.000 lineas: entero, en menos de %.0f s', [TOPE_S]),
    R.Contains(Trozos[0].Trim) and R.Contains(Trozos[High(Trozos)].Trim) and (FTardo < TOPE_S),
    Format('%.1f s %s', [FTardo, Copy(R, 1, 200)]));
end;

procedure TFormularioGrande141.UnPrograma;
begin
  FRepo := Jaula + '\repo';
  CreaCarpeta(FRepo);
  Git(['init', '-q']);
  var L := TStringBuilder.Create;
  try
    for var I := 0 to 99999 do
      L.Append(Format('linea %.6d de un fichero grande, con su texto de relleno detras'#10, [I]));
    EscribeCrudo(FRepo + '\grande.txt', L.ToString);
  finally
    L.Free;
  end;
  Git(['add', '.']);
  Git(['commit', '-q', '-m', 'uno']);
  var Mejor: Double := MaxDouble;
  var Dichas := '';
  var Contestan := 0;
  for var I := 1 to 3 do
  begin
    var R := Cronometra('delphi_git', ['repo', FRepo, 'command', 'show', 'ref', 'HEAD', 'patch', True]);
    if R.Contains('+linea 000000') then
      Inc(Contestan);
    Mejor := Min(Mejor, FTardo);
    Dichas := Dichas + Format('%.1f s ', [FTardo]);
  end;
  Check(Format('G7 git show de un commit de 6 MB: contesta con el fichero, y el mas rapido de tres en menos de %.0f s', [TOPE_S]),
    (Contestan = 3) and (Mejor < TOPE_S), Dichas);
end;

procedure TFormularioGrande141.Mide;
begin
  Arranca([], 300);
  LaImagen;
  ElIcono;
  ElTexto;
  UnPrograma;
end;

initialization
  Apunta('formulario_grande_141', 'formulario grande 1.41', TFormularioGrande141);

end.
