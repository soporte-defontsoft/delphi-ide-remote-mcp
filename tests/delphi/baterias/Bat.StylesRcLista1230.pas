unit Bat.StylesRcLista1230;

{ delphi_styles build: el .rc del agente es una LISTA blanca (V54 de la 1.23).

  brcc32 tiene preprocesador (#define, ##) y compone rutas que el lector del .rc
  (LeeRc, STYLE-052) no sigue: solo las para el contenedor, que SI deja leer lo
  que el SO concede a todos los paquetes de aplicacion (C:/Windows...). Para que al
  preprocesador no le llegue texto del agente, el .rc de delphi_styles pasa a ser
  SOLO una lista NOMBRE TIPO [banderas] "fichero"; cualquier otra cosa (#define,
  #include, RCINCLUDE, bloques, LANGUAGE...) se niega, y el servidor ESCRIBE el .rc
  que compila brcc32 (RcCompuesto, inversa de LeeRc). Un .rc que hoy es una lista
  sigue compilando y el .res lleva el mismo recurso.

    L1 (V54) un .rc con #define (compila hoy): delphi_styles build lo NIEGA (no es
       una lista: STYLE-056), sin convertir ni dejar .res
    L2 (guarda) un .rc de lista pura: compila, y su .res lleva el recurso BAT
    L3 (V54) lint de un .rc con #define: dice que no es una lista (STYLE-056)
    L4 (revisor V54) una lista con DOS recursos: el servidor juzga lo que COMPONE
       (RcLecturasDenegadas sobre RcCompuesto, no una relectura) y el .res lleva
       los dos; guarda de que esa puerta no rompe un build legitimo (el cierre del
       TOCTOU -juzgar lo compuesto- es una barrera redundante: su divergencia con
       la puerta del original es una CARRERA, sin roja determinista)
    L5 (revisor V54) un .rc que nombra un fichero con un caracter fuera de la
       pagina ANSI de la maquina (brcc32 lee el .rc en esa pagina): negativa con
       codigo (EDIT-078) en la respuesta ESTRUCTURADA del build (rcOk:false), como
       cualquier otra negativa suya. MEDIDO: ya era DENIED, nunca INTERNAL
       [ROJO contra el build sin el arreglo: la excepcion sube y sale el mensaje
       suelto, sin la respuesta estructurada del build (rcOk)]
    L6 (R12 de la 1.27) dos .rc en la carpeta: build lo niega (STYLE-067) sin
       convertir; antes compilaba el primero que listaba Windows
    L7 (R12) ...y lint dice lo mismo
    L8 (control) con uno solo vuelve a compilar
    L9 (revisor del paisaje de la 1.27) el brcc32 de una instalacion donde la sesion escribe no se lanza
       (STYLE-068), aunque corra en el contenedor: ProgramaFueraDelAgente, como paclient y DelphiLSP.exe
       [ROJO contra c582da0: compilaba]

  De tests\python\test_styles_rc_lista_1230.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  STYLE = '''
    object TStyleContainer
      object TStyleDescription
        StyleName = 'Description'
        Title = 'Lista'
        Version = '1.0'
      end
      object TLayout
        StyleName = 'cardstyle'
        object TRectangle
          StyleName = 'background'
          Fill.Color = xFFFFFFFF
        end
      end
    end

    ''';

type
  TStylesRcLista1230 = class(TPrueba)
  strict private
    BIN: string;
    RC: string;
    RES: string;
    procedure PonRc(const ElTexto: string);
    procedure Limpia;
    function ResLleva(const Path: string; const Nombre: string): Boolean;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TStylesRcLista1230.Ayudantes: TArray<string>;
begin
  Result := [CONVERSOR];
end;

procedure TStylesRcLista1230.PonRc(const ElTexto: string);
begin
  Escribe(RC, Crlf(ElTexto));
end;

procedure TStylesRcLista1230.Limpia;
begin
  for var P in [RES, BIN] do
  begin
    if Existe(P) then
      Borra(P);
  end;
end;

function TStylesRcLista1230.ResLleva(const Path: string; const Nombre: string): Boolean;
begin
  // el nombre de un recurso va en el directorio del .res en UTF-16LE, mayusculas y TERMINADO EN NULO (asi BAT no casa dentro
  // de BAT2): BAT -> b'B\x00A\x00T\x00\x00\x00'. Su firma minima, no una gramatica del .res
  if not Existe(Path) then
    Exit(False);
  Exit(Crudo(Path).Contains(AUtf16(Nombre.ToUpper + #0)));
end;

procedure TStylesRcLista1230.Mide;
begin
  var STY := Jaula + '\Styles';
  CreaCarpeta(STY);
  RC := STY + '\Bat.Estilos.rc';
  RES := STY + '\Bat.Estilos.res';
  BIN := STY + '\Bat.bin.style';
  Escribe(STY + '\Bat.style', STYLE);
  var Srv_: TCliente := Arranca([], 120);
  // L1: un .rc con #define que HOY compila (el preprocesador corre sobre texto del agente) -> el arreglo lo niega antes de
  // convertir y no deja .res ni .bin
  Limpia;
  PonRc('#define BATRES "Bat.bin.style"'#10'BAT RCDATA BATRES'#10);
  var R := Srv_.Call('delphi_styles', ['path', STY, 'command', 'build']);
  Check('L1 (V54) un .rc con #define: build lo niega (STYLE-056), sin convertir ni dejar .res',
    Abre(R, SR_STYLES_RC_NO_LISTA_FMT) and not Existe(RES) and not Existe(BIN), Copy(R, 1, 400));
  // L2: una lista pura compila y deja su .res (el servidor compone ese mismo .rc)
  Limpia;
  PonRc('BAT RCDATA "Bat.bin.style"'#10);
  R := Srv_.Call('delphi_styles', ['path', STY, 'command', 'build']);
  var J := TJson.De(R);
  Check('L2 (guarda) un .rc de lista pura compila, y el .res lleva el recurso BAT', J['ok'].Si and J['rcOk'].Si and
    ResLleva(RES, 'BAT'), Copy(R, 1, 400));
  // L3: el lint lo dice igual (es, no abre: va entre las incidencias del lint)
  PonRc('#define BATRES "Bat.bin.style"'#10'BAT RCDATA BATRES'#10);
  R := Srv_.Call('delphi_styles', ['path', STY, 'command', 'lint']);
  Check('L3 (V54) lint de un .rc con #define: dice que no es una lista (STYLE-056)', Es(R, SR_STYLES_RC_NO_LISTA_FMT),
    Copy(R, 1, 400));
  // L4 (revisor V54): un .rc de lista pura, con una entrada MAS (dos recursos): el servidor juzga lo que COMPONE (no una
  // relectura del original), asi que el .res lleva los dos. Es la guarda de que la puerta del texto compuesto
  // (RcLecturasDenegadas sobre RcCompuesto) no rompe un build legitimo.
  Limpia;
  EscribeCrudo(STY + '\Bat2.bin.style', 'BAT2'#10);
  PonRc('BAT RCDATA "Bat.bin.style"'#10'BAT2 RCDATA "Bat2.bin.style"'#10);
  R := Srv_.Call('delphi_styles', ['path', STY, 'command', 'build']);
  J := TJson.De(R);
  Check('L4 (revisor V54) lista con dos recursos: compila y el .res lleva BAT y BAT2', J['rcOk'].Si and
    ResLleva(RES, 'BAT') and ResLleva(RES, 'BAT2'), Copy(R, 1, 400));
  // L5 (revisor V54): un fichero con un caracter que la pagina ANSI de la maquina no guarda (brcc32 lee el .rc en esa pagina).
  // El .rc se escribe con BOM para que el servidor lo lea en UTF-8 y el caracter llegue entero a la composicion; al escribir
  // el .rc compuesto en ANSI no cabe. MEDIDO: ya salia DENIED (el marco usa el mensaje de ECaracterNoCabe), nunca INTERNAL; el
  // arreglo lo devuelve en la respuesta ESTRUCTURADA del build (rcOk:false, el EDIT-078 en 'error') en vez de dejar subir la
  // excepcion como mensaje suelto.
  Limpia;
  EscribeCrudo(RC, #$EF#$BB#$BF + AUtf8(Crlf('BAT RCDATA "資.style"'#10)));
  R := Srv_.Call('delphi_styles', ['path', STY, 'command', 'build']);
  // r lleva el caracter
  var Seguro := Copy(R, 1, 400);
  // el EDIT-078 que dice el nombre del check, por su constante: con rechazado a secas pasaba un compositor que pusiera '?' y
  // fallara despues por otra cosa (revisor de baterias de la 1.27)
  Check('L5 (revisor V54) caracter fuera de la ANSI: negativa con codigo (EDIT-078) en la respuesta estructurada (rcOk:false)',
    Rechazado(R) and Es(R, SR_EDIT_CARACTERES_NO_CABEN_FMT) and not Es(R, SR_FALLO_INTERNO_FMT) and
    TJson.De(R)['rcOk'].No and not Existe(RES), Seguro);
  // L6-L8 (R12 de la 1.27): DOS .rc en la carpeta. build compilaba el primero que listaba Windows, sin decirlo, y lint los
  // juzgaba todos: un .rc por carpeta, y con mas, la misma negativa en los dos (RcDeLaCarpeta)
  Limpia;
  PonRc('BAT RCDATA "Bat.bin.style"'#10);
  var Otro := STY + '\Otro.rc';
  Escribe(Otro, Crlf('BAT RCDATA "Bat.bin.style"'#10));
  R := Srv_.Call('delphi_styles', ['path', STY, 'command', 'build']);
  Check('L6 (R12) dos .rc: build lo niega (STYLE-067) nombrando los dos, sin convertir ni dejar .res',
    Abre(R, SR_STYLES_VARIOS_RC_FMT) and R.Contains('Bat.Estilos.rc') and R.Contains('Otro.rc') and not Existe(RES) and
    not Existe(BIN), Copy(R, 1, 400));
  R := Srv_.Call('delphi_styles', ['path', STY, 'command', 'lint']);
  Check('L7 (R12) ...y lint dice lo mismo, entre sus incidencias del .rc', Es(R, SR_STYLES_VARIOS_RC_FMT) and
    Alguno(TJson.De(R)['rcMissingFiles'].Lista, function(const E: TJson): Boolean
begin
  Result := Es(E['refused'].Txt, SR_STYLES_VARIOS_RC_FMT);
end), Copy(R, 1, 400));
  Borra(Otro);
  R := Srv_.Call('delphi_styles', ['path', STY, 'command', 'build']);
  Check('L8 (control) con uno solo vuelve a compilar', TJson.De(R)['rcOk'].Si and ResLleva(RES, 'BAT'), Copy(R, 1, 400));
  // L9: la carpeta del IDE como raiz de ESCRITURA de otro servidor (nada se escribe alli: la negativa es antes de lanzar
  // nada); el mismo build que L8 compilo
  Limpia;
  var S9: TCliente := Arranca(['DELPHI_MCP_ROOTS=' + Jaula + ';' + RaizInstalada], 120);
  R := S9.Call('delphi_styles', ['path', STY, 'command', 'build']);
  Check('L9 un brcc32 donde la sesion escribe no se lanza: STYLE-068, sin convertir ni dejar .res',
    Abre(R, SR_STYLE_BRCC_DONDE_ESCRIBE_FMT) and not Existe(RES) and not Existe(BIN), Copy(R, 1, 400));
end;

initialization
  Apunta('styles_rc_lista_1230', 'el .rc de delphi_styles es una lista blanca, V54 de la 1.23', TStylesRcLista1230);

end.
