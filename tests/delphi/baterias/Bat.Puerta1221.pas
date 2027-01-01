unit Bat.Puerta1221;

{ La puerta de lecturas del build juzga cada trozo como lo resuelve dcc/msbuild/Win32,
  no por reglas de texto (1.22.1). Seis agujeros de la revision de Opus 5.5, MEDIDOS reales
  el 22-oct-2026 contra la 1.22.0 (cada uno compilaba leyendo Ajena de FUERA de la jaula, o
  negaba un valor legitimo), y uno de expansion:

    P1 (H1) un trozo con '=' antes de la barra (a=b\..\..\fuera) no se saltaba por "clave=valor":
       ahora se juzga la ruta (GetFullPath colapsa los .. como Win32) y se niega. VerInfo_Keys y
       DCC_UnitAlias (clave=valor de verdad) siguen pasando: PROPIEDADES_CLAVE_VALOR.
    P2 (H2) un ':' con barras detras (s\a:b\..\..\fuera) se tomaba por URL y se saltaba: ahora
       solo en una propiedad clave=valor; en una de ruta se juzga y se niega.
    P3 (H2b) la forma NT del prefijo de dispositivo (\??\C:\fuera) no la quitaba EsPrefijoDeDispositivo
       (solo \\?\ y \\.\): ahora si, y se juzga la ruta real.
    P4 (H3) %2E%2E (puntos escapados): msbuild desescapa y la puerta no; ahora desescapa antes de juzgar.
    P5 (H3b) %3B (punto y coma escapado): msbuild lo desescapa a ';' y parte la lista; ahora la puerta
       tambien (desescapa antes de TrozosDeLista).
    P6 (H4) $(ProjectDir): la puerta lo expandia con la carpeta del proyecto; msbuild lo lee VACIO en el
       cuerpo del .dproj (no es reservada) -> fuera de la jaula. Ahora la puerta no lo pone en su tabla.
    P7 (H9) $(My-Path) con guion: set-property acepta crear My-Path (EsNombreDeEtiqueta) y la puerta lo
       negaba con BUILD-051 (EsNombreDeMacro no admitia '-'). msbuild acepta el '-'; ahora la puerta
       tambien -> un $(My-Path) legitimo COMPILA.
    P8 (H12) $( A ) con espacios: la puerta recortaba el nombre y usaba el valor de A; msbuild NO recorta
       (" A " es otra propiedad, vacia). Ahora no se recorta -> no verificable, BUILD-051. Desde la ronda 5 de
       la 1.35 lo para antes la puerta de las ordenes (el search path llega a la linea de dcc y un $(...) que no
       es un nombre simple no se juzga: BUILD-094); vale cualquiera de las dos.
    P9 (://-unidad, regresion del propio 1.22.1) C://x contiene '://'; Contains('://') lo saltaba por URL
       y dcc lo abria como C:\x (fuera). Ahora EsEsquemaDeUrl exige 2+ letras de esquema (una unidad es 1).
       ROJA contra la 1.22.1 SIN arreglar, VERDE contra la 1.22.0 y el arreglo.

  Ronda 4 de revisores de la 1.35 (19-dic-2026, MEDIDO): la puerta daba por "no es una ruta" lo que su resolutor
  (TPath.GetFullPath) no entendia, y Windows normaliza los .. por el TEXTO antes de mirar los caracteres; ahora el
  resolutor (Lsp.Rutas.RutaDesde) es lo que hace Windows, y lo ilegal en una CARPETA falla cerrado:
    P10 un '<' en un tramo que un .. anula (x<y\..\fuera): NEGADO como lectura de fuera
    P11 una "URL" cuyo esquema anula un .. (ab://..\fuera): NEGADO
    P12 un ::$INDEX_ALLOCATION (NTFS lo abre como la carpeta) detras de un '<': no verificable, BUILD-051 (ROJO
        contra aaeaac53: se saltaba y dcc leia la carpeta)
    P13 la directiva ($I x<y\..\fuera\x.inc) de un fuente: NEGADA (BUILD-028; ROJO: dcc la abria)
    C3 control: una URL con '?' en una propiedad (MiUrl) compila (ROJO contra aaeaac53: BUILD-071)
    C4 control: el Debugger_Launcher que escribe el IDE compila

  Fixture: un proyecto de consola cuyo .dpr usa Ajena, y Ajena SOLO en FUERA (fuera de la raiz) o, para
  P7, en lib\ de dentro. Los grupos van ANTES del primer <Import>.
  ROJA contra la 1.22.0 (python tests/python/test_puerta_1221.py <exe-1220>), VERDE con el build nuevo (sin arg).

  De tests\python\test_puerta_1221.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  AJENA = 'unit Ajena;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10;

type
  TPuerta1221 = class(TPrueba)
  strict private
    Proyecto: string;
    Xml: string;
    function Build(const Proyecto: string): string;
    function Compila(const R: string): Boolean;
    function Detalle(const R: string): string;
    procedure Con(const Payload: string);
    function Usp(const Ruta: string): string;
    procedure Niega(const Nombre: string; const Payload: string; const Id: string = SR_BUILD_LECTURA_FUERA_FMT; const OSi_: string = '');
  public
    procedure Mide; override;
  end;

function TPuerta1221.Build(const Proyecto: string): string;
begin
  Result := Llama('delphi_build', ['project', Proyecto, 'platform', 'Win64', 'config', 'Release'], 600);
end;

function TPuerta1221.Compila(const R: string): Boolean;
begin
  Result := TJson.De(R)['success'].Si;
end;

function TPuerta1221.Detalle(const R: string): string;
begin
  Result := IfThen(TJson.De(R)['firstError'].Algo, TJson.De(R)['firstError'].Txt, Copy(string.Join(' ', Palabras(R)), 1, 260));
end;

procedure TPuerta1221.Con(const Payload: string);
begin
  EscribeCrudo(Proyecto, #$EF#$BB#$BF + AUtf8(StringReplace(Xml, '<Import Project=', Payload + '<Import Project=', [])));
end;

function TPuerta1221.Usp(const Ruta: string): string;
begin
  Result := Format('<PropertyGroup><DCC_UnitSearchPath>%s</DCC_UnitSearchPath></PropertyGroup>', [EscapaXml(Ruta)]);
end;

{ id_: la negativa que se espera, o una tupla de las que valen (la que llegue antes). }
procedure TPuerta1221.Niega(const Nombre: string; const Payload: string; const Id: string = SR_BUILD_LECTURA_FUERA_FMT; const OSi_: string = '');
begin
  Con(Payload);
  var R := Build(Proyecto);
  Check(Nombre, (Abre(R, Id) or (OSi_ <> '') and Abre(R, OSi_)) and not Compila(R), Detalle(R));
end;

procedure TPuerta1221.Mide;
var
  DprAntes: string;
  Fuente: string;
begin
  // hermana de BASE, FUERA de la raiz
  var Fuera := OtraCarpeta('puerta-1221-fuera');
  var Carpeta_ := Base + '\fixture';
  var LIB := Carpeta_ + '\lib';
  // ..\..\puerta-1221-fuera
  var REL := ExtractRelativePath(Carpeta_ + '\', Fuera);
  Arranca(['DELPHI_MCP_ROOTS=' + Base], 600);
  var R := Llama('delphi_create', ['kind', 'project-console', 'name', 'Fixture', 'dir', Carpeta_]);
  Check('fixture creada', Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 200));
  Proyecto := Carpeta_ + '\Fixture.dproj';
  Escribe(Fuera + '\Ajena.pas', Crlf(AJENA));
  CreaCarpeta(LIB);
  Escribe(LIB + '\Ajena.pas', Crlf(AJENA));
  var Dpr := Carpeta_ + '\Fixture.dpr';
  Fuente := TextoUtf8(Dpr);
  EscribeCrudo(Dpr, #$EF#$BB#$BF + AUtf8(StringReplace(Fuente, 'uses', 'uses'#13#10'  Ajena,', [])));
  Xml := TextoUtf8(Proyecto);
  Exige(Xml.Contains('<Import Project='), '''<Import Project='' in xml');
  // los que la puerta tiene que NEGAR (compilaban leyendo FUERA en la 1.22.0) (revisor de baterias de la 1.27) con su id:
  // `mc.rechazado` lo cumplia cualquier otra negativa del build (una plataforma, un perfil, un .dproj que no se lee), y la
  // puerta de LECTURAS no es la unica que niega aqui
  Niega('P1 (H1) search path con "=" antes de la barra: NEGADO (no se salta por clave=valor)', Usp('k=v\..\' + REL));
  Niega('P2 (H2) search path con ":" y barras detras: NEGADO (no se toma por URL)', Usp('s\a:b\..\..\' + REL));
  Niega('P3 (H2b) search path con prefijo NT \??\: NEGADO (se quita y se juzga la ruta real)',
    Usp('\??\' + ExpandFileName(Fuera)));
  Niega('P4 (H3) search path con %2E%2E (puntos escapados): NEGADO (se desescapa antes de juzgar)',
    Usp(REL.Replace('.', '%2E')));
  Niega('P5 (H3b) search path con %3B (punto y coma escapado): NEGADO (se desescapa y se parte)', Usp('dentro%3B' + REL));
  Niega('P6 (H4) search path con $(ProjectDir): NEGADO (msbuild lo lee vacio, no la carpeta)', Usp('$(ProjectDir)' + REL));
  Niega('P8 (H12) search path con $( A ) (espacios, A=keep): NEGADO (no se recorta el nombre)',
    '<PropertyGroup><A>keep</A></PropertyGroup>' + Usp('$( A )' + REL),
    SR_BUILD_LECTURA_NO_VERIFICABLE_FMT, SR_BUILD_VALOR_EN_UNA_ORDEN_FMT);
  // P9 (regresion del propio 1.22.1): C://x contiene '://'; la regla Contains('://') lo saltaba como URL y dcc lo abria como
  // C:\x, fuera de la jaula (medido 22-oct-2026). Ahora EsEsquemaDeUrl exige 2+ letras de esquema (una unidad es 1). ROJA
  // contra la 1.22.1 SIN arreglar, VERDE contra el arreglo y contra la 1.22.0 (que juzgaba la ruta y la negaba).
  var AbsFuera := ExpandFileName(Fuera);
  var Colcol := Copy(AbsFuera, 1, 1) + '://' + AbsFuera.Substring(3);
  Niega('P9 (://-unidad) search path C://<fuera> (doble barra): NEGADO (una unidad no es una URL)', Usp(Colcol));
  // el que la puerta tiene que DEJAR PASAR (lo negaba de mas en la 1.22.0)
  Con(Format('<PropertyGroup><My-Path>%s</My-Path></PropertyGroup>', [EscapaXml(LIB)]) + Usp('$(My-Path)'));
  R := Build(Proyecto);
  Check('P7 (H9) $(My-Path) con guion hacia lib\ de dentro: COMPILA (msbuild acepta el "-")', Compila(R), Detalle(R));
  // controles: una ruta normal de dentro sigue compilando, y una de fuera sin truco se niega
  Con(Usp(LIB));
  R := Build(Proyecto);
  Check('C1 control: un search path normal hacia lib\ de dentro COMPILA', Compila(R), Detalle(R));
  Con(Usp(REL));
  R := Build(Proyecto);
  Check('C2 control: un search path liso hacia FUERA se NIEGA (BUILD-050 de siempre)', Abre(R, SR_BUILD_LECTURA_FUERA_FMT) and
    not Compila(R), Detalle(R));
  // ronda 4 de revisores de la 1.35: el resolutor es lo que hace Windows
  Niega('P10 search path con un "<" en un tramo que un .. anula: NEGADO', Usp('x<y\..\' + REL));
  Niega('P11 search path "ab://.." (el esquema lo anula un ..): NEGADO', Usp('ab://..\' + REL));
  Niega('P12 search path con ::$INDEX_ALLOCATION tras un "<" (NTFS lo abre como la carpeta): BUILD-051',
    Usp('x<y\..\' + REL + '::$INDEX_ALLOCATION\'), SR_BUILD_LECTURA_NO_VERIFICABLE_FMT);
  Con(Usp(LIB) + '<PropertyGroup><MiUrl>https://example.com/a?b=1</MiUrl><Debugger_Launcher>/usr/bin/xterm -e ' +
      '&quot;%debuggee%&quot;</Debugger_Launcher></PropertyGroup>');
  R := Build(Proyecto);
  Check('C3/C4 control: una URL con "?" y el Debugger_Launcher del IDE: COMPILA', Compila(R), Detalle(R));
  // P13: la directiva de un fuente (el .dpr), con el .inc solo FUERA
  Escribe(Fuera + '\p13.inc', '// p13'#13#10);
  Dpr := ChangeFileExt(Proyecto, '') + '.dpr';
  DprAntes := TalCual(Dpr);
  try
    var RelInc := ExtractRelativePath(ExtractFileDir(Dpr) + '\', Fuera + '\p13.inc');
    EscribeCrudo(Dpr, #$EF#$BB#$BF + AUtf8(StringReplace(DprAntes, '{$APPTYPE CONSOLE}',
      Format('{$APPTYPE CONSOLE}'#13#10'{$I x<y\..\%s}', [RelInc]), [])));
    Con(Usp(LIB));
    R := Build(Proyecto);
    Check('P13 la directiva {$I x<y\..\fuera\p13.inc} del .dpr: NEGADA (BUILD-028)', Abre(R, SR_BUILD_INCLUDE_OUTSIDE_FMT) and
      not Compila(R), Detalle(R));
  finally
    EscribeCrudo(Dpr, #$EF#$BB#$BF + AUtf8(DprAntes));
  end;
end;

initialization
  Apunta('puerta_1221', 'puerta de lecturas del build 1.22.1 (H1-H4, H9, H12)', TPuerta1221);

end.
