unit Bat.LintAgrupado135;

{ 1.35, el lint de un form con el MISMO aviso en muchas lineas (plan de la 1.35, visto en vivo en el cierre de la
  1.34: ~28 avisos iguales - una propiedad que la clase no publica en esta maquina, en cada componente de esa clase -
  en CADA respuesta de un set, ~12 KB). El mismo aviso en varias lineas es UNA entrada con cuantas y cuales
  (SF_DSGN_LINEAS_AVISO_FMT); uno solo sigue con su linea citada (SF_DSGN_LINEA_AVISO_FMT).

    G1 lint: los tres ExecuteKey, una entrada "3 lines (a, b, c)", y ninguna linea suelta de ExecuteKey
    G2 lint: el Captoin, distinto, con su linea como siempre
    G3 un set en ese form: el lint de su respuesta, agrupado igual
    G4 el control: un form con UN ExecuteKey, su linea como siempre (sin "lines")
    G5 el titular (DSGN-038) cuenta ENTRADAS: la agrupada y la suelta son 2
    G6 el MISMO form, lint 8 veces a la vez por HTTP: las 8 respuestas iguales a la de en serie

  De tests\python\test_lint_agrupado_135.py. }

interface

implementation

uses
  System.SysUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  TECLA = '    ExecuteKey = 13'#10;

type
  TLintAgrupado135 = class(TPrueba)
  strict private
    function Guarda(const Nombre: string; const ElTexto: string): string;
    function Boton(N: Integer; const Extra: string): string;
    function Par(const Unidad: string; const Botones: TArray<string>): string;
    function LineasCon(const Ruta: string; const ElTexto: string): TArray<string>;
    function SueltasCon(R: string; const ElTexto: string): TArray<string>;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TLintAgrupado135.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TLintAgrupado135.Guarda(const Nombre: string; const ElTexto: string): string;
begin
  var P := Jaula + '\' + Nombre;
  EscribeDos(P, ElTexto);
  Result := P;
end;

function TLintAgrupado135.Boton(N: Integer; const Extra: string): string;
begin
  Result := Format('  object Button%d: TButton'#10'    Left = 8'#10'    Top = %d'#10'    Width = 75'#10'    Height = ' +
      '25'#10'    Caption = ''B%d'''#10'%s    TabOrder = %d'#10'  end'#10, [N, 8 + 30 * N, N, Extra, N]);
end;

function TLintAgrupado135.Par(const Unidad: string; const Botones: TArray<string>): string;
begin
  var Campos := string.Join('', Cada(Botones, function(B: string): string
begin
  Result := Format('    Button%s: TButton;'#10, [EnDos(B, '|')[0]]);
end));
  Guarda(Unidad + '.pas', Format('unit %s;'#10#10'interface'#10#10'uses'#10'  System.Classes, Vcl.Controls, Vcl.Forms, ' +
      'Vcl.StdCtrls;'#10#10'type'#10'  TForm%s = class(TForm)'#10'%s  end;'#10#10'var'#10'  Form%s: ' +
      'TForm%s;'#10#10'implementation'#10#10'{$R *.dfm}'#10#10'end.'#10, [Unidad, Unidad, Campos, Unidad, Unidad]));
  var Dfm := Format('object Form%s: TForm%s'#10'  Left = 0'#10'  Top = 0'#10'  Caption = ''Form%s'''#10'  ClientHeight ' +
      '= 200'#10'  ClientWidth = 300'#10'%send'#10,
    [Unidad, Unidad, Unidad, string.Join('', Cada(Botones, function(B: string): string
begin
  Result := Boton(StrToInt(EnDos(B, '|')[0]), EnDos(B, '|')[1]);
end))]);
  Result := Guarda(Unidad + '.dfm', Dfm);
end;

{ Las lineas (1-based) del fichero que llevan el texto. }
function TLintAgrupado135.LineasCon(const Ruta: string; const ElTexto: string): TArray<string>;
begin
  Result := nil;
  var Todas_ := TalCual(Ruta).Split([#13#10]);
  for var I := 0 to High(Todas_) do
    if Todas_[I].Contains(ElTexto) then
      Result := Result + [IntToStr(I + 1)];
end;

{ Las entradas del lint con una sola linea citada (' line N: ...') que llevan el texto. De un set, las de su campo lint: su respuesta es un JSON de una linea, y de el no salia ninguna (revisor de baterias de la 1.38). }
function TLintAgrupado135.SueltasCon(R: string; const ElTexto: string): TArray<string>;
begin
  if R.TrimLeft.StartsWith('{') then
    R := string.Join(#10, Cada(TJson.De(R).Debe('lint').Textos, function(L: string): string
begin
  Result := L;
end));
  Result := LosQue(R.Replace(#13#10, #10).Split([#10]), function(const L: string): Boolean
begin
  Result := L.TrimLeft.StartsWith('line ') and L.Contains(ElTexto);
end);
end;

procedure TLintAgrupado135.Mide;
begin
  var Muchos := Par('Muchos', ['1|' + TECLA, '2|' + TECLA, '3|' + TECLA,
    '4|' + '    Captoin = ''x'''#10]);
  var UNO := Par('Uno', ['1|' + TECLA]);
  Arranca([], 300);
  for var Fw in ['vcl', 'fmx'] do
  begin
    var Rt := EsperaTabla(Srv, Fw);
    Exige(TablaLista(Rt), Dice([Fw, Copy(Rt, 1, 300)]));
  end;
  var Teclas := LineasCon(Muchos, 'ExecuteKey');
  // la entrada agrupada, por su formato del catalogo (SF_DSGN_LINEAS_AVISO_FMT): a mano, una redaccion nueva dejaba vacia la
  // negativa de G4 (revisor de la 1.35) (desde la cuenta: la sangria del principio no la lleva el JSON de la respuesta de un
  // set)
  var Grupo := '3' + TrozoDeFormato(SF_DSGN_LINEAS_AVISO_FMT, 1, [string.Join(', ', Teclas)]);
  var R := Llama('delphi_designer', ['command', 'lint', 'path', Muchos]);
  var Entrada := Primero(R.Replace(#13#10, #10).Split([#10]), function(const L: string): Boolean
begin
  Result := L.Contains(Grupo);
end);
  Check('G1 lint: los tres ExecuteKey en UNA entrada con sus lineas (la de ExecuteKey), ninguna suelta',
    (Length(Teclas) = 3) and (Veces(Grupo, R) = 1) and Entrada.Contains('ExecuteKey') and (SueltasCon(R, 'ExecuteKey') = nil),
    Dice([Junta(Teclas), Copy(R, 1, 900)]));
  var Captoin := LineasCon(Muchos, 'Captoin');
  Check('G2 lint: el aviso distinto (Captoin), con su linea como siempre', (Length(Captoin) = 1) and
    (Length(SueltasCon(R, 'Captoin')) = 1) and R.Contains(Format('line %d:', [StrToInt(Captoin[0])])), Copy(R, 1, 900));
  // el titular (DSGN-038) cuenta ENTRADAS: la agrupada y la suelta son 2, no 4 (revisores de la 1.35: cambio de lo que cuenta,
  // dicho y medido aqui)
  var Cab := TRegEx.Match(R, PatronDeFormato(SN_DESIGNER_LINT_BAD_FMT, '(.+?)'));
  Check('G5 el titular del lint cuenta las ENTRADAS (2: la agrupada y la suelta)', Cab.Success and
    (Cab.Groups[1].Value.Trim = '2'), Dice([(if Cab.Success then Copy(Cab.Value, 1, 120) else ''), Copy(R, 1, 300)]));
  R := Llama('delphi_designer', ['command', 'set', 'path', Muchos, 'component', 'Button4', 'prop', 'Tag', 'value', '7']);
  Check('G3 un set en ese form: el lint de su respuesta, agrupado igual', not Fallo(R) and
    TalCual(Muchos).Contains('Tag = 7') and (Veces(Grupo, R) = 1) and (SueltasCon(R, 'ExecuteKey') = nil), Copy(R, 1, 900));
  var UnoLeido := LineasCon(UNO, 'ExecuteKey');
  R := Llama('delphi_designer', ['command', 'lint', 'path', UNO]);
  Check('G4 el control: UN ExecuteKey, su linea citada como siempre (sin "lines")', (Length(UnoLeido) = 1) and
    R.Contains(Format('line %d:', [StrToInt(UnoLeido[0])])) and not R.Contains(TrozoDeFormato(SF_DSGN_LINEAS_AVISO_FMT, 1)),
    Copy(R, 1, 600));
  // G6 el MISMO form, lint 8 veces A LA VEZ por HTTP: lo de cada pasada (las regex compiladas, la agrupacion, la memoria de la
  // llamada) es suyo, y las 8 respuestas son la de en serie (revisor de baterias de la 1.35)
  Cierra(Srv);
  var Token := 'lint-agrupado';
  EscribeDos(Base + '\srv\settings.ini', Format('[Workspace.Lint]'#10'Token=%s'#10'Roots=%s'#10, [Token, Jaula]));
  var Port := PuertoLibre;
  ArrancaHttp(Port, ['DELPHI_MCP_BIND_IP=127.0.0.1']);
  var Cli: TCliente := Cliente(Port, Token, 300, 'la-serie');
  var Serie := Cli.Call('delphi_designer', ['command', 'lint', 'path', Muchos], 300);
  var Paralelas := EnParalelo(8, Port, Token, function(C: TCliente; I: Integer): string
begin
  Result := C.Call('delphi_designer', ['command', 'lint', 'path', Muchos], 300);
end, 300);
  var Distintas := LosQue(Paralelas, function(const P: string): Boolean
begin
  Result := P <> Serie;
end);
  Check('G6 el mismo form, lint 8 veces a la vez: las 8 respuestas iguales a la de en serie, agrupada',
    (Veces(Grupo, Serie) = 1) and (Length(Paralelas) = 8) and (Distintas = nil),
    Dice([Copy(Serie, 1, 300), Junta(Copy(Distintas, 0, 2))]));
end;

initialization
  Apunta('lint_agrupado_135', 'lint agrupado de la 1.35', TLintAgrupado135);

end.
