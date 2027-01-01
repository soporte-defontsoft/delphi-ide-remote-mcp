unit Bat.StylesSetIgnorado1213;

{ delphi_styles set sobre una propiedad que FMX YA ignoraba (1.21.3). El juez
  de set (STYLE-050) es un diff de lo que FMX ignora antes y despues del cambio:
  una propiedad que la clase no publica y que YA estaba en el objeto se reescribia
  con CHANGED, y el valor nunca llegaba a la app ni al .bin.style (deep-test de
  Hermes sobre la 1.21.2, 21-oct-2026: Fill.Color en un TButton puesto el dia
  antes). Ahora lo ignorado que nombra la propiedad que ESTE set escribe se niega
  aunque ya estuviera.

    S1 set Fill.Color sobre un TLayout que ya la tenia (FMX la ignora): STYLE-050,
       nada escrito (el fichero sigue con el valor viejo)
    S2 control: en ese mismo objeto, una propiedad que si publica (Visible): CHANGED
       (lo ignorado que ya estaba y no es de este set no estorba)
    S3 control: Fill.Color en un TRectangle (la publica) con el TLayout al lado:
       CHANGED (guardado como el escritor de FMX: xFF00FF00 es claLime, V141 de la 1.23.1)
    S4 lint ve el Fill.Color del TLayout en ignoredByFmx (el juez es el mismo)

  S1 es ROJA contra 1.21.2 (pasar su exe como argumento). Necesita
  DelphiStyleConvert.exe junto al exe bajo prueba (con_conversor).

  De tests\python\test_styles_set_ignorado_1213.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  LA_TEXTO = 'object TStyleContainer'#13#10'  object TLayout'#13#10'    StyleName = ''boton'''#13#10'    Visible = ' +
      'True'#13#10'    Fill.Color = xFF0000FF'#13#10'  end'#13#10'  object TRectangle'#13#10'    StyleName = ' +
      '''caja'''#13#10'    Fill.Color = xFFFF0000'#13#10'  end'#13#10'end'#13#10;

type
  TStylesSetIgnorado1213 = class(TPrueba)
  strict private
    Fichero: string;
    function Leido: string;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TStylesSetIgnorado1213.Ayudantes: TArray<string>;
begin
  Result := [CONVERSOR];
end;

function TStylesSetIgnorado1213.Leido: string;
begin
  // newline='': los CRLF tal cual, para comparar byte a byte con lo escrito
  Exit(DeUtf8(Crudo(Fichero)));
end;

procedure TStylesSetIgnorado1213.Mide;
begin
  var STY := Base + '\Styles';
  CreaCarpeta(STY);
  Fichero := STY + '\Ignorado.style';
  Escribe(Fichero, LA_TEXTO);
  Arranca(['DELPHI_MCP_ROOTS=' + Base], 120);
  var R := Llama('delphi_styles', ['command', 'set', 'path', Fichero, 'style', 'boton', 'prop', 'Fill.Color', 'value',
    'xFF00FF00']);
  Check('S1 set de una propiedad que FMX ya ignoraba (Fill.Color en TLayout): STYLE-050', Rechazado(R) and
    Es(R, SR_STYLES_FMX_LO_IGNORARIA_FMT) and R.Contains('Fill.Color'), Copy(R, 1, 400));
  Check('S1 ...y nada escrito: el fichero sigue con el valor viejo', Leido = LA_TEXTO, Copy(Leido, 1, 200));
  R := Llama('delphi_styles', ['command', 'set', 'path', Fichero, 'style', 'boton', 'prop', 'Visible', 'value', 'False']);
  Check('S2 control: en el mismo objeto, una propiedad que si publica (Visible) se escribe',
    Abre(R, SN_STYLES_PROP_SET_FMT) and Leido.Contains('Visible = False'), Copy(R, 1, 300));
  R := Llama('delphi_styles', ['command', 'set', 'path', Fichero, 'style', 'caja', 'prop', 'Fill.Color', 'value', 'xFF00FF00']);
  Check('S3 control: Fill.Color en un TRectangle (la publica), con el TLayout ignorado al lado, se escribe',
    Abre(R, SN_STYLES_PROP_SET_FMT) and Leido.Contains('Fill.Color = claLime'), Copy(R, 1, 300));
  R := Llama('delphi_styles', ['command', 'lint', 'path', STY]);
  var D := TJson.De(R);
  var Ign := D.Hondo(['ignoredByFmx', 'ignored']);
  Check('S4 lint ve el Fill.Color del TLayout en ignoredByFmx (el mismo juez)', Alguno(Ign, function(const I: TJson): Boolean
begin
  Result := I.Trae('TLayout.Fill.Color');
end), UnoUOtro(Juntos(Ign), Copy(R, 1, 300)));
end;

initialization
  Apunta('styles_set_ignorado_1213', 'styles set sobre lo que FMX ya ignoraba 1213', TStylesSetIgnorado1213);

end.
