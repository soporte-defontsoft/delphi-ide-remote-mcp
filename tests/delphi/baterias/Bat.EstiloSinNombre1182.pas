unit Bat.EstiloSinNombre1182;

{ Punto 9 de la 1.18.2 (Hermes): delphi_styles view y lint callaban ante un
  estilo sin StyleName. FMX encuentra un estilo SOLO por su StyleName (el
  StyleLookup de un control lo nombra), asi que uno sin el no se usa nunca: lint
  se lo saltaba en silencio (if StyleName = '' then Continue) y view lo ensenaba
  con style vacio. Medido antes de escribir: los 50 .style de texto de RAD
  Studio 37.0 no tienen ninguno, asi que el aviso no salta en un estilo sano.

    S1 lint de un .style con un objeto sin StyleName: lo lista en
       withoutStyleName (fichero, clase, lineas) y clean=false (ROJO en
       produccion: clean=true y nada)
    S2 view: esa entrada lleva styleNote (ROJO en produccion)
    S3 el control: el mismo .style sin ese objeto sale clean y sin styleNote

  Y lo que queda del informe de Hermes (213123: entradas 'inherited cardstyle:
  TLayout' sin StyleName). MEDIDO en el fuente de FMX: el lector de estilos
  (TStyleReader.SetName) tira el nombre del objeto y el indice (TStyleIndexer)
  solo mira StyleName - nadie encuentra 'cardstyle':
    S4 get style=cardstyle: STYLE-047 dice que es el nombre de un objeto sin
       StyleName, con sus lineas (ROJO en produccion: STYLE-036 seco)
    S5 delete style=cardstyle: el mismo STYLE-047 (ROJO: tenia su propio "no
       hay", STYLE-027, gemelo del de get)
    S6 view de un contenedor vacio: STYLE-048, no "resuelve a uno de estos" con
       la lista vacia (ROJO en produccion)
    S7 control: get de un estilo que no existe sigue siendo STYLE-036

  De tests\python\test_estilo_sin_nombre_1182.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TEstiloSinNombre1182 = class(TPrueba)
  strict private
    function Estilo(const Nombre: string; const Contenido: string): string;
    function J(const T: string): TJson;
  public
    procedure Mide; override;
  end;

function TEstiloSinNombre1182.Estilo(const Nombre: string; const Contenido: string): string;
begin
  var D := Jaula + '\' + Nombre;
  CreaCarpeta(D);
  var P := D + '\E.style';
  EscribeCrudo(P, Contenido);
  Result := P;
end;

function TEstiloSinNombre1182.J(const T: string): TJson;
begin
  try
    Exit(TJson.Cargado(T));
  except
    Exit(TJson.De('{}'));
  end;
end;

procedure TEstiloSinNombre1182.Mide;
begin
  var CON_ := 'object TStyleContainer'#13#10'  object TLayout'#13#10'    StyleName = ''cardstyle'''#13#10'    Hint = ' +
      '''x'''#13#10'  end'#13#10'  object TRectangle'#13#10'    Fill.Color = claRed'#13#10'  end'#13#10'end'#13#10;
  var SIN := 'object TStyleContainer'#13#10'  object TLayout'#13#10'    StyleName = ''cardstyle'''#13#10'    Hint = ' +
      '''x'''#13#10'  end'#13#10'end'#13#10;
  Arranca;
  var P := Estilo('s1', CON_);
  var R := J(Llama('delphi_styles', ['path', P, 'command', 'lint'])).Txt;
  var SinLeido := TJson.De(R)['withoutStyleName'];
  Check('S1 lint lista el objeto sin StyleName (TRectangle, sus lineas) y clean=false', (Length(SinLeido.Lista) = 1) and
    (SinLeido.Debe('[0]')['class'].Txt = 'TRectangle') and (SinLeido.Debe('[0]')['lines'].Txt = '6-8') and
    TJson.De(R)['clean'].No, Dice([SinLeido.Txt, TJson.De(R)['clean'].Txt]));
  R := J(Llama('delphi_styles', ['path', P, 'command', 'view'])).Txt;
  var Notas := LosQue(TJson.De(R)['styles'].Lista, function(const E: TJson): Boolean
begin
  Result := E.Trae('style') and (E['style'].Txt = '') and E['styleNote'].Algo;
end);
  Check('S2 view: la entrada sin StyleName lleva styleNote', Length(Notas) = 1, TJson.De(R)['styles'].Txt);
  P := Estilo('s3', SIN);
  R := J(Llama('delphi_styles', ['path', P, 'command', 'lint'])).Txt;
  var V := J(Llama('delphi_styles', ['path', P, 'command', 'view']));
  // (revisor de baterias, 18-oct-2026) con view en error v es {} y "sin styleNote" pasaba: que liste sus estilos; y los ids
  // por su constante
  Check('S3 control: sin ese objeto, clean y sin styleNote', TJson.De(R)['clean'].Si and
    not (TJson.De(R)['withoutStyleName'].Algo or (nil <> nil)) and V['styles'].Algo and
    not Alguno(V['styles'].Lista, function(const E: TJson): Boolean
begin
  Result := E['styleNote'].Algo;
end), Dice([TJson.De(R)['clean'].Txt, V['styles'].Txt]));
  P := Estilo('s4', 'object TStyleContainer'#13#10'  inherited cardstyle: TLayout'#13#10'    Hint = ''x'''#13#10'  ' +
      'end'#13#10'end'#13#10);
  R := Llama('delphi_styles', ['path', P, 'command', 'get', 'style', 'cardstyle']);
  Check('S4 get de un nombre que es el de un objeto sin StyleName: STYLE-047, con sus lineas',
    Abre(R, SR_STYLE_SOLO_NOMBRE_FMT) and R.Contains('2-4'), Copy(R, 1, 300));
  R := Llama('delphi_styles', ['path', P, 'command', 'delete', 'style', 'cardstyle']);
  Check('S5 delete del mismo: STYLE-047 (un solo "no hay")', Abre(R, SR_STYLE_SOLO_NOMBRE_FMT), Copy(R, 1, 300));
  P := Estilo('s6', 'object TStyleContainer'#13#10'end'#13#10);
  R := Llama('delphi_styles', ['path', P, 'command', 'view']);
  Check('S6 view de un contenedor vacio: STYLE-048', Es(R, SN_STYLES_VIEW_VACIO) and not Es(R, SN_STYLES_VIEW_NOTE),
    Copy(R, 1, 300));
  R := Llama('delphi_styles', ['path', Estilo('s7', SIN), 'command', 'get', 'style', 'nada']);
  Check('S7 control: get de uno que no existe, STYLE-036', Abre(R, SR_STYLE_NINGUN_ESTILO_STYLENAME_FMT), Copy(R, 1, 300));
end;

initialization
  Apunta('estilo_sin_nombre_1182', 'delphi_styles: estilo sin StyleName 1182 (punto 9)', TEstiloSinNombre1182);

end.
