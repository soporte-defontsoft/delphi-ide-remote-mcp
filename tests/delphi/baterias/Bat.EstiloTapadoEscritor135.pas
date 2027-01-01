unit Bat.EstiloTapadoEscritor135;

{ W22 de la 1.35 (R13 de vigilar): un estilo que FMX no devuelve por su nombre (otro objeto con el mismo
  StyleName, un interno o un rol, va despues y gana: SC_SHADOWED del check del conversor) solo lo veia el lint
  (shadowedByInnerName, D9 de la 1.29.3). set, insert, delete, clone y delphi_textedit podian crear uno y contestaban
  ok. Ahora lo dicen (STYLE-082) desde la pasada del conversor que ya hacian, del fichero como queda.

    E1 insert de una parte 'lupa' dentro de editbuscar, que va despues del estilo lupa: lo dice (ROJO contra
       b3855afd: ok y nada)
    E2 control: una parte con otro nombre: nada
    E3 delphi_textedit que renombra una parte interna a 'lupa': lo dice (ROJO: nada)
    E4 clone de a como 'nuevo' (clone la pone justo detras de a), y b, que va despues, tiene una parte 'nuevo': la
       copia nace tapada y lo dice (ROJO: nada)
    E5 (ronda 7) renombrar un style (set StyleName) al nombre de una parte de un style posterior: lo dice (ROJO: solo
       STYLE-022)

  De tests\python\test_estilo_tapado_escritor_135.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TEstiloTapadoEscritor135 = class(TPrueba)
  strict private
    function Capa(const Nombre: string; const Dentro: string = ''): string;
    function Interno(const Nombre: string): string;
    function Estilo(const Nombre: string; const Bloques: TArray<string>): string;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TEstiloTapadoEscritor135.Ayudantes: TArray<string>;
begin
  Result := [CONVERSOR];
end;

function TEstiloTapadoEscritor135.Capa(const Nombre: string; const Dentro: string = ''): string;
begin
  Result := Format('  object TLayout'#13#10'    StyleName = ''%s'''#13#10'    Size.Width = ' +
      '20.000000000000000000'#13#10'    Size.Height = 20.000000000000000000'#13#10'    Size.PlatformDefault = ' +
      'False'#13#10'%s  end'#13#10, [Nombre, Dentro]);
end;

function TEstiloTapadoEscritor135.Interno(const Nombre: string): string;
begin
  Result := Format('    object TRectangle'#13#10'      StyleName = ''%s'''#13#10'      Size.Width = ' +
      '10.000000000000000000'#13#10'      Size.Height = 10.000000000000000000'#13#10'      Size.PlatformDefault = ' +
      'False'#13#10'    end'#13#10, [Nombre]);
end;

function TEstiloTapadoEscritor135.Estilo(const Nombre: string; const Bloques: TArray<string>): string;
begin
  var D := Jaula + '\' + Nombre;
  CreaCarpeta(D);
  var P := D + '\Prueba.style';
  Escribe(P, 'object TStyleContainer'#13#10 + string.Join('', Bloques) + 'end'#13#10);
  Result := P;
end;

procedure TEstiloTapadoEscritor135.Mide;
begin
  // con_conversor: sin DelphiStyleConvert al lado no hay a quien preguntar (los controles pasarian sin medir)
  var Inserta := Estilo('Inserta', [Capa('lupa'), Capa('editbuscar', Interno('iconobuscar'))]);
  var Control := Estilo('Control', [Capa('lupa'), Capa('editbuscar', Interno('iconobuscar'))]);
  var Edita := Estilo('Edita', [Capa('lupa'), Capa('editbuscar', Interno('iconobuscar'))]);
  var Clona := Estilo('Clona', [Capa('a'), Capa('b', Interno('nuevo'))]);
  var Renombra := Estilo('Renombra', [Capa('uno'), Capa('dos', Interno('fondo'))]);
  Arranca([], 300);
  var R := Llama('delphi_styles', ['command', 'lint', 'path', ExtractFileDir(Control)], 300);
  Check('(preparacion) el fichero de partida esta limpio: nada tapado', TJson.De(R)['clean'].Si and
    not R.Contains('shadowedByInnerName'), Copy(R, 1, 300));
  R := Llama('delphi_styles', ['command', 'insert', 'path', Inserta, 'style', 'editbuscar', 'classname', 'TRectangle', 'name',
    'lupa'], 300);
  Check('E1 insert de una parte lupa en editbuscar, detras del estilo lupa: lo dice (STYLE-082) (ROJO contra b3855afd: ' +
      'ok y nada)', not Fallo(R) and Es(R, SN_STYLES_PISADOS_AL_ESCRIBIR_FMT) and R.Contains('lupa'), Copy(R, 1, 500));
  R := Llama('delphi_styles', ['command', 'insert', 'path', Control, 'style', 'editbuscar', 'classname', 'TRectangle', 'name',
    'otraparte'], 300);
  Check('E2 control: una parte con otro nombre: nada', not Fallo(R) and not Es(R, SN_STYLES_PISADOS_AL_ESCRIBIR_FMT),
    Copy(R, 1, 400));
  R := Llama('delphi_textedit', ['path', Edita, 'old', '      StyleName = ''iconobuscar''', 'new',
    '      StyleName = ''lupa'''], 300);
  Check('E3 delphi_textedit que renombra la parte a lupa: lo dice (ROJO: nada)', not Fallo(R) and
    Es(R, SN_STYLES_PISADOS_AL_ESCRIBIR_FMT), Copy(R, 1, 500));
  R := Llama('delphi_styles', ['command', 'clone', 'path', Clona, 'style', 'a', 'name', 'nuevo'], 300);
  var ElTexto := TextoUtf8(Clona);
  Check('E4 (preparacion) la copia nuevo esta delante de b (clone la pone detras de su original)',
    (0 < ElTexto.IndexOf('StyleName = ''nuevo''')) and
    (ElTexto.IndexOf('StyleName = ''nuevo''') < ElTexto.IndexOf('StyleName = ''b''')), Copy(ElTexto, 1, 600));
  Check('E4 clone de a como nuevo, con una parte nuevo en b detras: la copia nace tapada y lo dice (ROJO: nada)',
    not Fallo(R) and Es(R, SN_STYLES_PISADOS_AL_ESCRIBIR_FMT) and R.Contains('nuevo'), Copy(R, 1, 500));
  R := Llama('delphi_styles', ['command', 'set', 'path', Renombra, 'style', 'uno', 'prop', 'StyleName', 'value', '''fondo'''],
    300);
  Check('E5 (ronda 7) renombrar el style uno a fondo, con una parte fondo en dos detras: lo dice (ROJO: solo STYLE-022; ' +
      'lint si lo veia)', not Fallo(R) and Es(R, SN_STYLES_PISADOS_AL_ESCRIBIR_FMT) and R.Contains('fondo'), Copy(R, 1, 500));
end;

initialization
  Apunta('estilo_tapado_escritor_135', 'lo que un escritor de .style deja tapado (W22 de la 1.35)', TEstiloTapadoEscritor135);

end.
