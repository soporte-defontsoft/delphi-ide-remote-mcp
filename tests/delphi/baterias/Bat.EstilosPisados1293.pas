unit Bat.EstilosPisados1293;

{ D9 de la 1.29.3 (opencode, 17-nov): delphi_styles lint daba clean:true con un estilo que FMX NO devuelve por su
  nombre. FMX indexa TODOS los objetos con StyleName (FMX.Types, TStyleIndexer.Rebuild: los internos y los roles de la
  paleta tambien, sin mayusculas) y el ULTIMO gana; el control con ese StyleLookup recibe el otro o sale vacio, sin
  error. Tres casos reales ese dia (un TPath 'lupa' dentro de editbuscar contra el estilo lupa, 15 botones; el rol
  carrilPestanas contra carrilpestanas; un 'separador' dentro de rotulopizarra, 13 controles). Ahora el conversor le
  pregunta a FMX (FindStyleResource) por cada estilo de primer nivel y el lint lo dice: shadowedByInnerName.

    P1 un interno 'lupa' DENTRO de editbuscar, que va despues del estilo 'lupa': shadowedByInnerName lo dice (style
       lupa, returnedInstead editbuscar.lupa) y clean es false (ROJO: clean true y nada)
    P2 un rol de la paleta 'CarrilX' contra el estilo 'carrilx', sin mayusculas: tambien
    P3 control: los mismos con el interno y el rol renombrados: ni shadowedByInnerName ni su nota, y clean
    P4 control (el juez es FMX, no el nombre): un interno 'cosa' que va ANTES del estilo 'cosa' no lo pisa (gana el
       ultimo, el estilo) y no se dice

  De tests\python\test_estilos_pisados_1293.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TEstilosPisados1293 = class(TPrueba)
  strict private
    function Capa(const Nombre: string; const Dentro: string = ''): string;
    function Interno(const Nombre: string): string;
    function Paleta(const Rol: string): string;
    function CarpetaCon(const Nombre: string; const Bloques: TArray<string>): string;
    function Pisados(const J: TJson): TArray<string>;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TEstilosPisados1293.Ayudantes: TArray<string>;
begin
  Result := [CONVERSOR];
end;

function TEstilosPisados1293.Capa(const Nombre: string; const Dentro: string = ''): string;
begin
  Result := Format('  object TLayout'#13#10'    StyleName = ''%s'''#13#10'    Size.Width = ' +
      '20.000000000000000000'#13#10'    Size.Height = 20.000000000000000000'#13#10'    Size.PlatformDefault = ' +
      'False'#13#10'%s  end'#13#10, [Nombre, Dentro]);
end;

function TEstilosPisados1293.Interno(const Nombre: string): string;
begin
  Result := Format('    object TRectangle'#13#10'      StyleName = ''%s'''#13#10'      Size.Width = ' +
      '10.000000000000000000'#13#10'      Size.Height = 10.000000000000000000'#13#10'      Size.PlatformDefault = ' +
      'False'#13#10'    end'#13#10, [Nombre]);
end;

function TEstilosPisados1293.Paleta(const Rol: string): string;
begin
  Result := Format('  object TLayout'#13#10'    StyleName = ''Paleta'''#13#10'    Size.Width = ' +
      '20.000000000000000000'#13#10'    Size.Height = 20.000000000000000000'#13#10'    Size.PlatformDefault = ' +
      'False'#13#10'    object TColorObject'#13#10'      StyleName = ''%s'''#13#10'      Color = xFF112233'#13#10'    ' +
      'end'#13#10'  end'#13#10, [Rol]);
end;

function TEstilosPisados1293.CarpetaCon(const Nombre: string; const Bloques: TArray<string>): string;
begin
  var D := Jaula + '\' + Nombre;
  CreaCarpeta(D);
  Escribe(D + '\Prueba.style', 'object TStyleContainer'#13#10 + string.Join('', Bloques) + 'end'#13#10);
  Result := D;
end;

function TEstilosPisados1293.Pisados(const J: TJson): TArray<string>;
begin
  Result := Cada(J['shadowedByInnerName'].Lista, function(const P: TJson): string
begin
  Result := Junta([P['style'].Txt, P['returnedInstead'].Txt]);
end);
end;

procedure TEstilosPisados1293.Mide;
begin
  // con_conversor: sin DelphiStyleConvert al lado el lint no le pregunta a FMX y P3/P4 pasaban SIN medir nada (medido al
  // escribirla: la primera version no lo pedia). P1 en verde es la prueba de que el conversor corrio en este servidor
  var MAL := CarpetaCon('Mal', [Capa('lupa'), Capa('editbuscar', Interno('lupa')), Capa('carrilx'), Paleta('CarrilX')]);
  var Bien := CarpetaCon('Bien', [Capa('lupa'), Capa('editbuscar', Interno('iconobuscar')), Capa('carrilx'),
    Paleta('carrilSegmentado')]);
  var Antes := CarpetaCon('Antes', [Capa('host', Interno('cosa')), Capa('cosa')]);
  // revisor del paisaje de la 1.29.3: dos estilos de PRIMER nivel con el mismo nombre son un duplicado (duplicatedStyleNames);
  // salian tambien como pisados "por un interno o un rol", que no hay
  var Doble := CarpetaCon('Doble', [Capa('boton'), Capa('boton')]);
  Arranca([], 300);
  var R := Llama('delphi_styles', ['command', 'lint', 'path', MAL], 300);
  var J := TJson.De(R);
  Check('P1 un interno lupa dentro de editbuscar, despues del estilo lupa: shadowedByInnerName lo dice (returnedInstead ' +
      'editbuscar.lupa) y clean es false (ROJO: clean true)', MatchStr(Junta(['lupa', 'editbuscar.lupa']), Pisados(J)) and
    J['clean'].No and Abre(J['shadowedByInnerNameNote'].Txt, SN_STYLES_PISADOS_FMT), Copy(R, 1, 900));
  Check('P2 ...y el rol de la paleta CarrilX pisa al estilo carrilx, sin mayusculas',
    MatchStr(Junta(['carrilx', 'Paleta.CarrilX']), Pisados(J)), Dice([Junta(Ordena(Pisados(J))), Copy(R, 1, 600)]));
  R := Llama('delphi_styles', ['command', 'lint', 'path', Bien], 300);
  J := TJson.De(R);
  Check('P3 control: con el interno y el rol renombrados, ni shadowedByInnerName ni su nota, y clean',
    not J.Trae('shadowedByInnerName') and not J.Trae('shadowedByInnerNameNote') and J['clean'].Si, Copy(R, 1, 900));
  R := Llama('delphi_styles', ['command', 'lint', 'path', Antes], 300);
  J := TJson.De(R);
  Check('P4 control: un interno cosa que va ANTES del estilo cosa no lo pisa (gana el ultimo): no se dice',
    J.Trae('styleNames') and not J.Trae('shadowedByInnerName'), Copy(R, 1, 900));
  R := Llama('delphi_styles', ['command', 'lint', 'path', Doble], 300);
  J := TJson.De(R);
  Check('P5 dos boton de primer nivel: duplicatedStyleNames, y NO shadowedByInnerName (ROJO sin el arreglo: los dos, ' +
      'con "rename that inner object")', Alguno(J['duplicatedStyleNames'].Lista, function(const D: TJson): Boolean
begin
  Result := (D['style'].Txt = 'boton');
end) and not J.Trae('shadowedByInnerName'), Copy(R, 1, 900));
end;

initialization
  Apunta('estilos_pisados_1293', 'estilos que FMX no devuelve por su nombre 1.29.3 (D9)', TEstilosPisados1293);

end.
