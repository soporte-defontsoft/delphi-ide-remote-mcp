unit Bat.RcLector1202;

{ EL lector del .rc (Lsp.Styles.LeeRc, 3c del censo de jueces de la 1.20.2).
  Lo leian dos regex de linea: la del lint de estilos ('X RCDATA "f"') y la de la
  segunda barrera de build (RcPathsDenied: dos palabras y un fichero). brcc32 lee
  por TOKENS (medido el 18-oct-2026): banderas de memoria delante del fichero, el
  fichero en otra linea, dos recursos en una. Ninguna de las dos lo veia.

    R1 lint: un recurso con DISCARDABLE delante de un fichero que falta, sale en
       rcMissingFiles (ROJO en produccion: no lo veia)
    R2 lint: uno en tres lineas y dos en una, los que faltan, salen; el que esta,
       no (control)
    R3 build: un recurso con banderas que nombra una ruta FUERA de las raices (que
       no existe: nada se lee) -> la segunda barrera lo niega, STYLE-023, antes de
       convertir (ROJO: pasaba al contenedor)
    R4 control: el .rc de siempre compila
    R5 lint: un recurso cuyo fichero es una MACRO (#define F "esta.bin" /
       X RCDATA F, que brcc32 expande) no sale como que falta; el de al lado
       que si falta, si (ROJO desde el 3c: decia que faltaba 'F'; medido en vivo
       el 18-oct-2026)
    R6 lint: un fichero DENTRO de la jaula pero FUERA de la carpeta de estilos
       existe y build lo niega (STYLE-052): el lint lo dice (refused), el MISMO
       juez que build (revisor de la 1.20.2: lo daba por bueno)
    R7 lint y build: '#include "inc.rc" // comentario': el fichero es inc.rc,
       no el texto con el comentario ('missing' en lint). Desde V54 de la 1.23
       el .rc de delphi_styles es una LISTA: build lo niega (STYLE-056) y el lint
       lo dice, sin dar por perdido ningun fichero (antes: brcc32 admitia el
       comentario detras y compilaba)

  De tests\python\test_rc_lector_1202.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  STYLE = '''
    object TStyleContainer
      object TLayout
        StyleName = 'uno'
      end
    end

    ''';

type
  TRcLector1202 = class(TPrueba)
  strict private
    RC: string;
    procedure EscribeRc(const ElTexto: string);
    function Faltan(const R: string): TArray<string>;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TRcLector1202.Ayudantes: TArray<string>;
begin
  Result := [CONVERSOR];
end;

procedure TRcLector1202.EscribeRc(const ElTexto: string);
begin
  Escribe(RC, Crlf(ElTexto));
end;

function TRcLector1202.Faltan(const R: string): TArray<string>;
begin
  Result := Cada(TJson.De(R)['rcMissingFiles'].Lista, function(const E: TJson): string
begin
  Result := Junta([E['resource'].Txt, E['missing'].Txt]);
end);
end;

procedure TRcLector1202.Mide;
begin
  var STY := Jaula + '\Styles';
  CreaCarpeta(STY);
  var Appdata := Base + '\appdata';
  CreaCarpeta(Appdata);
  Arranca(['LOCALAPPDATA=' + Appdata], 300);
  RC := STY + '\Estilos.rc';
  Escribe(STY + '\Uno.style', Crlf(STYLE));
  EscribeCrudo(STY + '\esta.bin', 'x');
  // R1
  EscribeRc('LOGO RCDATA DISCARDABLE "falta1.png"'#10);
  var R := Llama('delphi_styles', ['command', 'lint', 'path', STY], 180);
  Check('R1 lint: LOGO RCDATA DISCARDABLE "falta1.png" sale en rcMissingFiles',
    MatchStr(Junta(['LOGO', 'falta1.png']), Faltan(R)), Copy(R, 1, 300));
  // R2
  EscribeRc('''
    FONDO
    RCDATA
    "falta2.png"
    A RCDATA falta3.bin B RCDATA "esta.bin"

    ''');
  R := Llama('delphi_styles', ['command', 'lint', 'path', STY], 180);
  var F := Faltan(R);
  Check('R2 lint: uno en tres lineas y dos en una: los que faltan, si; el que esta, no',
    MatchStr(Junta(['FONDO', 'falta2.png']), F) and MatchStr(Junta(['A', 'falta3.bin']), F) and
    not MatchStr(Junta(['B', 'esta.bin']), F), Dice([Junta(F), Copy(R, 1, 200)]));
  // R3
  var Fuera := 'Z:\no\existe\fuera.bin';
  EscribeRc(Format('X RCDATA PRELOAD DISCARDABLE "%s"'#10, [Fuera]));
  R := Llama('delphi_styles', ['command', 'build', 'path', STY], 300);
  Check('R3 build: banderas delante de una ruta FUERA de las raices: STYLE-023, y ningun derivado nace',
    Abre(R, SR_STYLES_RC_OUTSIDE_FMT) and not Existe(STY + '\Uno.bin.style'), Copy(R, 1, 300));
  // R4
  EscribeRc('UNO RCDATA "Uno.bin.style"'#10);
  R := Llama('delphi_styles', ['command', 'build', 'path', STY], 300);
  Check('R4 control: el .rc de siempre compila', TJson.De(R)['rcOk'].Si, Copy(R, 1, 300));
  // R5
  EscribeRc('''
    #define F "esta.bin"
    X RCDATA F
    Y RCDATA "falta5.bin"

    ''');
  R := Llama('delphi_styles', ['command', 'lint', 'path', STY], 180);
  F := Faltan(R);
  Check('R5 lint: el fichero que es una macro no falta; el de al lado, si', not MatchStr(Junta(['X', 'F']), F) and
    MatchStr(Junta(['Y', 'falta5.bin']), F), Dice([Junta(F), Copy(R, 1, 200)]));
  // R6
  CreaCarpeta(Jaula + '\otra');
  EscribeCrudo(Jaula + '\otra\a.bin', 'x');
  EscribeRc('X RCDATA "..\otra\a.bin"'#10);
  R := Llama('delphi_styles', ['command', 'lint', 'path', STY], 180);
  var Negados := Cada(LosQue(TJson.De(R)['rcMissingFiles'].Lista, function(const E: TJson): Boolean
begin
  Result := E['refused'].Algo;
end), function(const E: TJson): string
begin
  Result := E['refused'].Txt;
end);
  Check('R6 lint: un fichero de la jaula fuera de la carpeta de estilos: refused con STYLE-052 (el juez de build)',
    Alguno(Negados, function(const N: string): Boolean
begin
  Result := Es(N, SR_STYLES_RC_FUERA_DE_CARPETA_FMT);
end) and TJson.De(R)['clean'].No, Dice([Junta(Negados), Copy(R, 1, 200)]));
  // R7 el incluido en una subcarpeta: dos .rc en la carpeta de estilos son otra negativa, STYLE-067, que build daria antes
  // (R12 de la 1.27)
  CreaCarpeta(STY + '\sub');
  Escribe(STY + '\sub\inc.rc', Crlf('UNO RCDATA "Uno.bin.style"'#10));
  EscribeRc('#include "sub\inc.rc" // el estilo embebido'#10);
  R := Llama('delphi_styles', ['command', 'lint', 'path', STY], 180);
  var RcLeido := TJson.De(R)['rcMissingFiles'];
  Check('R7 lint: #include con un comentario detras: el fichero es inc.rc, nada falta, y no es una lista (STYLE-056)',
    (LosQue(RcLeido.Lista, function(const E: TJson): Boolean
begin
  Result := E['missing'].Algo;
end) = nil) and Alguno(RcLeido.Lista, function(const E: TJson): Boolean
begin
  Result := Es(E['refused'].Txt, SR_STYLES_RC_NO_LISTA_FMT);
end), Copy(R, 1, 300));
  R := Llama('delphi_styles', ['command', 'build', 'path', STY], 300);
  Check('R7 build: un #include no es una entrada de lista: STYLE-056 (V54 de la 1.23; antes compilaba)',
    Abre(R, SR_STYLES_RC_NO_LISTA_FMT) and R.Contains('#include'), Copy(R, 1, 300));
end;

initialization
  Apunta('rc_lector_1202', 'el lector del .rc 1202', TRcLector1202);

end.
