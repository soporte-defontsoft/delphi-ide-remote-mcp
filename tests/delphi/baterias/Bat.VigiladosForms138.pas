unit Bat.VigiladosForms138;

{ 1.38, la lista de cierre (LC5): las respuestas falsas en vigilancia que son del disenador y de los estilos (las demas,
  en test_vigilados_138).

    R1 set RadiusX en un TRectangle: la sugerencia es XRadius (ROJO: ninguna, empataba con YRadius)
    E1 un StyleLookup a una PARTE de un estilo, por su nombre y por 'padre.hijo': FMX los encuentra (TStyleIndexer), y ni
       delphi_designer lint styles= ni delphi_styles lint los dan por no definidos (ROJO: DSGN-192 y lookupsWithoutStyle)
    E2 control: uno que no existe, y 'abuelo.nieto' (el indice solo lleva el padre), si
    L1 un vecino con una propiedad repetida a mano, que un set mueve: la copia que vale, la ultima, es la que se cambia
       (ROJO: la primera, y el form cargaba la vieja)

  De tests\python\test_vigilados_forms_138.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TVigiladosForms138 = class(TPrueba)
  strict private
    function D(const Kw: array of const): string;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TVigiladosForms138.Ayudantes: TArray<string>;
begin
  Result := [CONVERSOR] + RENDERIZADORES;
end;

function TVigiladosForms138.D(const Kw: array of const): string;
begin
  Result := Llama('delphi_designer', Kw, 300);
end;

procedure TVigiladosForms138.Mide;
begin
  Arranca([], 300);
  var R := EsperaInfo(Srv, ['command', 'info', 'classname', 'TLabel', 'framework', 'fmx'], '');
  Check('fixture: la tabla del disenador FMX', TablaLista(R), Copy(R, 1, 200));
  var App := Jaula + '\App';
  R := Llama('delphi_create', ['kind', 'project-fmx', 'name', 'App', 'dir', App]);
  Check('fixture: un proyecto FMX', not Fallo(R), Copy(R, 1, 300));
  var F := App + '\UMain.fmx';
  R := D(['command', 'insert', 'path', F, 'items',
    Lista([Obj(['classname', 'TRectangle', 'component', 'Arriba', 'props', 'Align=Top;Size.Height=40']),
    Obj(['classname', 'TRectangle', 'component', 'Resto', 'props', 'Align=Client']),
    Obj(['classname', 'TButton', 'component', 'Bot', 'parent', 'Resto'])])]);
  Check('fixture: dos rectangulos y un boton', not Fallo(R), Copy(R, 1, 300));
  // R1
  R := D(['command', 'set', 'path', F, 'component', 'Arriba', 'prop', 'RadiusX', 'value', '4']);
  Check('R1 RadiusX: la sugerencia es XRadius (ROJO: ninguna)', Fallo(R) and R.Contains('XRadius') and
    not R.Contains('YRadius'), Copy(R, 1, 500));
  R := D(['command', 'set', 'path', F, 'component', 'Arriba', 'prop', 'Radius', 'value', '4']);
  Check('R1 control: Radius a secas empata de verdad, sin elegir una', Abre(R, SR_DESIGNER_SET_INVALIDO_FMT) and
    not TRegEx.Match(R, 'mean .?[XY]Radius').Success, Copy(R, 1, 500));
  // E1, E2
  var Estilos := Jaula + '\Styles';
  CreaCarpeta(Estilos);
  var St := Estilos + '\Mio.style';
  EscribeCrudo(St, AUtf8(string.Join(#13#10, ['object TStyleContainer', '  object TLayout', '    StyleName = ''tarjeta''',
    '    object TRectangle', '      StyleName = ''Fondo''', '      object TText', '        StyleName = ''Letra''', '      end',
    '    end', '  end', 'end', ''])));
  var Limpio := Crudo(F);
  var Cabecera := TRegEx.Match(Limpio, 'object Bot: TButton[^\r\n]*\r\n( *)');
  var LosNombre1: TArray<string> := ['fondo', 'tarjeta.fondo', 'fondo.letra', 'TARJETA', 'tarjeta.letra', 'fondito'];
  var LosHay1: TArray<Boolean> := [True, True, True, True, False, False];
  for var N1 := 0 to 5 do
  begin
    var Nombre := LosNombre1[N1];
    var Hay := LosHay1[N1];
    EscribeCrudo(F, Copy(Limpio, 1, Cabecera.Groups[1].Index - 1) + Cabecera.Groups[1].Value +
      AUtf8(Format('StyleLookup = ''%s'''#13#10, [Nombre])) + Limpio.Substring(Cabecera.Groups[1].Index - 1));
    R := D(['command', 'lint', 'path', F, 'styles', St]);
    var R2 := Llama('delphi_styles', ['command', 'lint', 'path', Estilos, 'project', App + '\App.dproj'], 300);
    var Faltan := Todas(R2, '"lookup": ?"([^"]*)"');
    Check(Format('%s lookup %s: designer lint lo da por %s',
      [IfThen(Hay, 'E1', 'E2'), Nombre, IfThen(Hay, 'bueno (ROJO: DSGN-192)', 'no definido')]), not Fallo(R) and
      (R.Contains(Format('StyleLookup = ''%s''', [Nombre])) <> Hay), Copy(R, 1, 600));
    Check(Format('%s ...y delphi_styles lint, igual', [IfThen(Hay, 'E1', 'E2')]), not Fallo(R2) and
      (MatchStr(Nombre, Faltan) <> Hay), Dice([Junta(Faltan), Copy(R2, 1, 600)]));
  end;
  EscribeCrudo(F, Limpio);
  // L1
  var ElTexto := SinMarca(DeUtf8(Limpio));
  var Bloque := TRegEx.Match(ElTexto, 'object Resto: TRectangle.*?object Bot', [roSingleLine]).Value;
  var Y := TRegEx.Match(Bloque, '( *Size\.Height = [^\r\n]*\r\n)');
  Check('fixture: Resto lleva su Size.Height', Y.Success, Bloque);
  var Doble := StringReplace(Bloque, Y.Groups[1].Value, Y.Groups[1].Value + Y.Groups[1].Value, []);
  EscribeCrudo(F, IfThen(Limpio.StartsWith('ï»¿'), 'ï»¿', '') + AUtf8(StringReplace(ElTexto, Bloque, Doble, [])));
  R := D(['command', 'set', 'path', F, 'component', 'Arriba', 'prop', 'Size.Height', 'value', '70']);
  var Despues := TRegEx.Match(TextoUtf8(F), 'object Resto: TRectangle.*?object Bot', [roSingleLine]).Value;
  var Ys := Todas(Despues, 'Size\.Height = ([^\r\n]*)');
  Check('L1 el vecino movido: la copia que carga el form (la ultima) lleva el valor nuevo (ROJO: la vieja)', not Fallo(R) and
    (Ys <> nil) and (Flotante(Ys[High(Ys)]) = 410) and
    Alguno(TJson.De(R)['othersWritten'].Textos, function(const X: string): Boolean
begin
  Result := X.Contains('Size.Height');
end), Dice([Junta(Ys), Copy(R, 1, 600)]));
end;

initialization
  Apunta('vigilados_forms_138', '1.38: respuestas falsas en vigilancia, las del disenador', TVigiladosForms138);

end.
