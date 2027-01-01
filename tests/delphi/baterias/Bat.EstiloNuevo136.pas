unit Bat.EstiloNuevo136;

{ A24 de la 1.36 (informe de campo de fable, VM 13.2, 19-dic-2026): crear un style de primer nivel desde cero en
  delphi_styles. insert metia siempre una PARTE dentro de un style; fable lo rodeo con clone de uno parecido y borrando
  sus partes. Ahora insert SIN style crea un style nuevo dentro del TStyleContainer, por el mismo escritor y el mismo
  juez de FMX que una parte.

    N1 insert sin style (TLayout, name=miboton, props): STYLE-086, un objeto de primer nivel nuevo dentro del
       contenedor, al final, y view lo lista (ROJO contra la 1.35.0: STYLE-031 "Missing style")
    N2 ...y se le anaden partes con insert style=miboton: STYLE-079
    N3 el nombre de otro style del fichero: STYLE-007 y nada escrito
    N4 child sin style: STYLE-031 y nada escrito
    N5 un fichero que no empieza por TStyleContainer (la forma de dos Samples de C++): STYLE-085 y nada escrito
    N6 una propiedad que la clase no tiene: negada como set (FMX la ignoraria) y nada escrito
    N7 lint del fichero como queda: limpio, y el style nuevo, contado

  De tests\python\test_estilo_nuevo_136.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TEstiloNuevo136 = class(TPrueba)
  strict private
    function Capa(const Nombre: string): string;
    function Fichero(const Dir: string; const ElTexto: string): string;
    function BytesDe(const P: string): string;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TEstiloNuevo136.Ayudantes: TArray<string>;
begin
  Result := [CONVERSOR];
end;

function TEstiloNuevo136.Capa(const Nombre: string): string;
begin
  Result := Format('  object TLayout'#13#10'    StyleName = ''%s'''#13#10'    Size.Width = ' +
      '20.000000000000000000'#13#10'    Size.Height = 20.000000000000000000'#13#10'    Size.PlatformDefault = ' +
      'False'#13#10'  end'#13#10, [Nombre]);
end;

function TEstiloNuevo136.Fichero(const Dir: string; const ElTexto: string): string;
begin
  var D := Jaula + '\' + Dir;
  CreaCarpeta(D);
  var P := D + '\Prueba.style';
  Escribe(P, ElTexto);
  Result := P;
end;

function TEstiloNuevo136.BytesDe(const P: string): string;
begin
  Result := Crudo(P);
end;

procedure TEstiloNuevo136.Mide;
begin
  // con_conversor: el juez de FMX (DelphiStyleConvert) al lado, como en produccion
  var Nuevo := Fichero('Nuevo', 'object TStyleContainer'#13#10 + Capa('uno') + Capa('dos') + 'end'#13#10);
  var SINContenedor := Fichero('SinContenedor', 'object _1: TLayout'#13#10'  StyleName = ''suelto'''#13#10'end'#13#10);
  Arranca([], 300);
  var R := Llama('delphi_styles', ['command', 'insert', 'path', Nuevo, 'classname', 'TLayout', 'name', 'miboton', 'props',
    'Size.Width=120;Size.Height=40'], 300);
  // sin newline='' Python cambia CRLF por LF
  var ElTexto := DeUtf8(Crudo(Nuevo));
  Check('N1 insert sin style: un style NUEVO de primer nivel (ROJO contra la 1.35.0: STYLE-031)',
    Abre(R, SN_STYLES_ESTILO_INSERTADO_FMT) and ElTexto.Contains(#13#10'  object TLayout'#13#10'    StyleName = ' +
        '''miboton''') and (ElTexto.IndexOf('StyleName = ''dos''') < ElTexto.IndexOf('StyleName = ''miboton''')) and
    ElTexto.TrimRight.EndsWith('end'), Dice([Copy(R, 1, 400), Cola(ElTexto, 400)]));
  R := Llama('delphi_styles', ['command', 'view', 'path', Nuevo], 120);
  Check('N1b ...y view lo lista entre los styles', R.Contains('"miboton"') and (TJson.De(R)['count'].Num = 3), Copy(R, 1, 400));
  R := Llama('delphi_styles', ['command', 'insert', 'path', Nuevo, 'style', 'miboton', 'classname', 'TRectangle', 'name',
    'background'], 300);
  Check('N2 ...y se le anaden partes con insert style=miboton (STYLE-079)', Abre(R, SN_STYLES_PARTE_INSERTADA_FMT) and
    TalCual(Nuevo).Contains('StyleName = ''background'''), Copy(R, 1, 400));
  var Antes := BytesDe(Nuevo);
  R := Llama('delphi_styles', ['command', 'insert', 'path', Nuevo, 'classname', 'TLayout', 'name', 'uno'], 300);
  Check('N3 el nombre de otro style del fichero: STYLE-007 y nada escrito', Abre(R, SR_STYLES_NAME_TAKEN_FMT) and
    (BytesDe(Nuevo) = Antes), Copy(R, 1, 300));
  R := Llama('delphi_styles', ['command', 'insert', 'path', Nuevo, 'child', 'background', 'classname', 'TText', 'name',
    'texto'], 300);
  Check('N4 child sin style: STYLE-031 y nada escrito', Abre(R, SR_STYLES_NEED_STYLE) and (BytesDe(Nuevo) = Antes),
    Copy(R, 1, 300));
  var AntesSc := BytesDe(SINContenedor);
  R := Llama('delphi_styles', ['command', 'insert', 'path', SINContenedor, 'classname', 'TLayout', 'name', 'otro'], 300);
  Check('N5 un fichero que no empieza por TStyleContainer: STYLE-085 y nada escrito',
    Abre(R, SR_STYLES_SIN_CONTENEDOR_FMT) and (BytesDe(SINContenedor) = AntesSc), Copy(R, 1, 300));
  R := Llama('delphi_styles', ['command', 'insert', 'path', Nuevo, 'classname', 'TLayout', 'name', 'malo', 'props',
    'NoExisteEstaProp=1'], 300);
  Check('N6 una propiedad que la clase no tiene: negada como set y nada escrito', Abre(R, SR_STYLES_FMX_LO_IGNORARIA_FMT) and
    (BytesDe(Nuevo) = Antes), Copy(R, 1, 400));
  R := Llama('delphi_styles', ['command', 'lint', 'path', Nuevo], 300);
  var J := TJson.De(R);
  Check('N7 lint del fichero como queda: limpio, y el style nuevo contado', J['clean'].Si and (J['styleNames'].Num = 3),
    Copy(R, 1, 500));
end;

initialization
  Apunta('estilo_nuevo_136', 'un style nuevo de primer nivel con insert sin style (A24 de la 1.36)', TEstiloNuevo136);

end.
