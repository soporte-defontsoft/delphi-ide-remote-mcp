unit Bat.StylesPartes132;

{ 1.32.0 (C9 del cierre): delphi_styles quita y anade una parte DENTRO de un estilo.

  Un informe de campo (7-dic-2026): pasar una pieza de un .style del relieve al plano pedia QUITAR partes anidadas
  y ANADIR otra, y delphi_styles solo tenia set (una propiedad), clone y delete de un estilo entero: se reescribia el
  bloque a mano con delphi_textedit. Ahora delete con child quita esa parte (y lo de dentro) e insert anade una
  (classname, su StyleName en name, props) la ultima de la parte de child o del estilo; los dos, juzgados por el lector
  de FMX antes de escribir, como set.

    E1 delete con child: la parte y lo de dentro fuera; el resto del estilo igual (ROJO contra la 1.31: child no va
       con delete)
    E2 insert de una parte con sus propiedades bajo otra: escrita como la escribe el IDE, y get la ve (ROJO contra la
       1.31: no hay insert)
    E3 insert de una clase que FMX no tiene: la negativa (FMX no cargaria el estilo) y nada escrito
    E4 insert con una propiedad que la clase no publica: la negativa (FMX la ignoraria) y nada escrito
    E5 insert con un nombre que ya tiene otra parte de ese sitio: STYLE-076
    E6 (guarda, regla 7) delete sin child: el estilo entero, como antes
    E7 insert sin name: STYLE-034 habla de la PARTE nueva, y clone sin name, del ESTILO nuevo (el texto decia
       "new style" tambien en insert: Hermes con qwen4-35b-a3b-nvfp4, completo de la 1.32.0, 8-dic-2026; ROJO
       contra la candidata r4)

  De tests\python\test_styles_partes_132.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  LA_TEXTO = '''
    object TStyleContainer
      object TLayout
        StyleName = 'botonaccion'
        object TRectangle
          StyleName = 'fondo'
          Align = Client
          object TRectangle
            StyleName = 'canto'
            Align = Bottom
          end
          object TFloatAnimation
            StyleName = 'baja'
            Duration = 0.200000002980232200
            PropertyName = 'Opacity'
            StartValue = 1.000000000000000000
            StopValue = 0.500000000000000000
          end
        end
        object TText
          StyleName = 'text'
        end
      end
      object TLayout
        StyleName = 'otroestilo'
      end
    end

    ''';

type
  TStylesPartes132 = class(TPrueba)
  strict private
    F: string;
    function St(const Kw: array of const): string;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TStylesPartes132.Ayudantes: TArray<string>;
begin
  Result := [CONVERSOR] + RENDERIZADORES;
end;

function TStylesPartes132.St(const Kw: array of const): string;
begin
  Result := Llama('delphi_styles', Une(['path', F], Kw), 300);
end;

procedure TStylesPartes132.Mide;
begin
  var ST2 := Jaula + '\Styles';
  CreaCarpeta(ST2);
  Arranca([], 300);
  F := ST2 + '\Pieza.style';
  Escribe(F, Crlf(LA_TEXTO));
  // E1
  var R := St(['command', 'delete', 'style', 'botonaccion', 'child', 'fondo/baja']);
  var T := TalCual(F);
  Check('E1 delete con child: la animacion fuera con lo suyo, el resto del estilo igual (ROJO contra la 1.31: child no ' +
      'va con delete)', not Fallo(R) and not T.Contains('''baja''') and not T.Contains('TFloatAnimation') and
    T.Contains('''canto''') and T.Contains('''text''') and Es(R, SN_STYLES_PARTE_BORRADA_FMT), Dice([Copy(R, 1, 300), T]));
  // E2
  R := St(['command', 'insert', 'style', 'botonaccion', 'child', 'fondo', 'classname', 'TRectangle', 'name', 'borde', 'props',
    'Fill.Color=xFF112233;Align=Top']);
  var G := St(['command', 'get', 'style', 'botonaccion', 'child', 'fondo/borde']);
  T := TalCual(F);
  Check('E2 insert de una parte bajo otra, con sus propiedades: escrita como el IDE, la ultima de su padre, y get la ve ' +
      '(ROJO contra la 1.31: no hay insert)', not Fallo(R) and Es(R, SN_STYLES_PARTE_INSERTADA_FMT) and
    T.Contains('StyleName = ''borde''') and T.Contains('Fill.Color = xFF112233') and not Fallo(G) and
    G.Contains('TRectangle') and (T.IndexOf('''canto''') < T.IndexOf('''borde''')) and
    (T.IndexOf('''borde''') < T.IndexOf('''text''')), Dice([Copy(R, 1, 300), Copy(G, 1, 300), T]));
  // E3
  var Antes := Crudo(F);
  R := St(['command', 'insert', 'style', 'botonaccion', 'classname', 'TRectanguloQueNoExiste', 'name', 'raro']);
  Check('E3 insert de una clase que FMX no tiene: la negativa del lector de FMX, que la nombra, y nada escrito',
    (Abre(R, SR_STYLES_FMX_LO_IGNORARIA_FMT) or Abre(R, SR_STYLES_PARTE_NO_CARGARIA_FMT)) and
    R.Contains('TRectanguloQueNoExiste') and (Crudo(F) = Antes), Copy(R, 1, 300));
  // E4
  R := St(['command', 'insert', 'style', 'botonaccion', 'classname', 'TRectangle', 'name', 'malo', 'props', 'Inventada=1']);
  Check('E4 insert con una propiedad que la clase no publica: la negativa de FMX (la ignoraria) y nada escrito',
    (Abre(R, SR_STYLES_FMX_LO_IGNORARIA_FMT) or Abre(R, SR_STYLES_PARTE_NO_CARGARIA_FMT)) and R.Contains('Inventada') and
    (Crudo(F) = Antes), Copy(R, 1, 300));
  // E5
  R := St(['command', 'insert', 'style', 'botonaccion', 'child', 'fondo', 'classname', 'TRectangle', 'name', 'borde']);
  Check('E5 insert con el nombre de otra parte del mismo sitio: STYLE-076 y nada escrito',
    Abre(R, SR_STYLES_PARTE_YA_ESTA_FMT) and (Crudo(F) = Antes), Copy(R, 1, 300));
  // E6
  R := St(['command', 'delete', 'style', 'otroestilo']);
  T := TalCual(F);
  Check('E6 (guarda) delete sin child: el estilo entero, como antes', not Fallo(R) and not T.Contains('''otroestilo''') and
    T.Contains('''botonaccion''') and Es(R, SN_STYLES_DELETED_FMT), Dice([Copy(R, 1, 300), T]));
  // E7
  Antes := Crudo(F);
  R := St(['command', 'insert', 'style', 'botonaccion', 'classname', 'TRectangle']);
  var R2 := St(['command', 'clone', 'style', 'botonaccion']);
  Check('E7 insert sin name: STYLE-034 nombra la parte nueva, y clone sin name el estilo nuevo; nada escrito',
    Abre(R, SR_STYLES_NEED_NAME_FMT) and R.Contains('new part') and not R.Contains('new style') and
    Abre(R2, SR_STYLES_NEED_NAME_FMT) and R2.Contains('new style') and (Crudo(F) = Antes),
    Dice([Copy(R, 1, 300), Copy(R2, 1, 300)]));
end;

initialization
  Apunta('styles_partes_132', '1.32.0: delphi_styles quita y anade partes dentro de un estilo', TStylesPartes132);

end.
