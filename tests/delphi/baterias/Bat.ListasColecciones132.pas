unit Bat.ListasColecciones132;

{ 1.32.0 (P4 y C8 del cierre): set de una lista (un TStrings) o de una coleccion, con su valor ENTERO.

  Dos informes de campo (diciembre de 2026): set de la Consulta (un TStrings) de un dataset decia DSGN-091 con el valor
  en varias lineas y DSGN-092 en una, "lists ... with delphi_edit"; y las columnas de una rejilla igual. Ahora el valor
  de una lista ( 'a' 'b' ) o de una coleccion < item ... end > va entero, en varias lineas si hace falta; el conversor
  de forms del IDE (en su ayudante de 32 bits) dice si se lee y lo escribe como el IDE; una lista va en Prop.Strings.

    L1 VCL TMemo: set prop=Lines con una lista: escrita como Lines.Strings, como la escribe el IDE, acentos como #N
       (ROJO contra la 1.31: DSGN-092)
    L2 ...una lista en varias lineas sustituye a la que habia, entera (ROJO contra la 1.31: DSGN-091)
    L3 VCL TStatusBar: set de su coleccion Panels: dos items escritos como el IDE (ROJO contra la 1.31: DSGN-092)
    L4 una lista mal formada: DSGN-227 con lo que dice el parser, y nada escrito
    L5 una lista en Prop.Strings de una propiedad que no es un TStrings: DSGN-225, nada escrito
    L5b (guarda) una cadena sin comillas que empieza por ( o < (Caption=(beta)) sigue siendo una cadena
    L6 FMX TMemo: set de Lines.Strings, y el form se dibuja (preview)

  De tests\python\test_listas_colecciones_132.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TListasColecciones132 = class(TPrueba)
  strict private
    function D(const Kw: array of const): string;
    function Bloque(const Fichero: string; const Nombre: string): TArray<string>;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TListasColecciones132.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TListasColecciones132.D(const Kw: array of const): string;
begin
  Result := Llama('delphi_designer', Kw, 300);
end;

function TListasColecciones132.Bloque(const Fichero: string; const Nombre: string): TArray<string>;
begin
  var LasLineas := Lineas(TalCual(Fichero));
  for var I := 0 to High(LasLineas) do
  begin
    var L := LasLineas[I];
    if L.Trim.StartsWith('object ' + Nombre + ':') then
    begin
      var Sangria := Length(L) - Length(L.TrimLeft);
      var Res: TArray<string> := [L.Trim];
      for var M in Copy(LasLineas, I + 1, MaxInt) do
      begin
        Res := Res + [M.Trim];
        if (M.Trim = 'end') and (Length(M) - Length(M.TrimLeft) = Sangria) then
          Break;
      end;
      Exit(Res);
    end;
  end;
  Result := nil;
end;

procedure TListasColecciones132.Mide;
begin
  var VCL := Jaula + '\vcl';
  var FMX := Jaula + '\fmx';
  for var C in [VCL, FMX] do
    CreaCarpeta(C);
  Arranca([], 300);
  for var Fw in ['vcl', 'fmx'] do
  begin
    var RLeido := EsperaTabla(Srv, Fw);
    Check(Format('fixture: tabla del disenador %s lista', [Fw]), TablaLista(RLeido), Copy(RLeido, 1, 200));
  end;
  Llama('delphi_create', ['kind', 'project-vcl', 'name', 'Lc', 'dir', VCL]);
  var V := Ficheros(VCL, '*.dfm')[0];
  var R := D(['command', 'insert', 'path', V, 'items',
    Lista([Obj(['classname', 'TMemo', 'component', 'Memo1']), Obj(['classname', 'TStatusBar', 'component', 'Barra'])])]);
  Check('fixture VCL: un memo y una barra de estado', not Fallo(R) and (Bloque(V, 'Barra') <> nil), Copy(R, 1, 200));
  // L1
  R := D(['command', 'set', 'path', V, 'component', 'Memo1', 'prop', 'Lines', 'value', '(''uno'' ''Acción'')']);
  var Blo := Bloque(V, 'Memo1');
  Check('L1 VCL TMemo, set prop=Lines con una lista: escrita como Lines.Strings, como la escribe el IDE (el acento como ' +
      '#N) (ROJO contra la 1.31: DSGN-092)', not Fallo(R) and MatchStr('Lines.Strings = (', Blo) and
    MatchStr('''uno''', Blo) and MatchStr('''Acci''#243''n'')', Blo), Dice([Copy(R, 1, 400), Junta(Blo)]));
  // L2
  R := D(['command', 'set', 'path', V, 'component', 'Memo1', 'prop', 'Lines.Strings', 'value', '''
    (
      'a'
      'b'
      'c')
    ''']);
  Blo := Bloque(V, 'Memo1');
  Check('L2 ...una lista en varias lineas sustituye a la que habia, entera (ROJO contra la 1.31: DSGN-091)', not Fallo(R) and
    (Length(LosQue(Blo, function(const X: string): Boolean
begin
  Result := X = 'Lines.Strings = (';
end)) = 1) and not MatchStr('''uno''', Blo) and Iguales(LosQue(Blo, function(const L: string): Boolean
begin
  Result := MatchStr(L, ['''a''', '''b''', '''c'')']);
end), ['''a''', '''b''', '''c'')']), Dice([Copy(R, 1, 400), Junta(Blo)]));
  // L3
  R := D(['command', 'set', 'path', V, 'component', 'Barra', 'prop', 'Panels', 'value',
    '<item Text = ''Listo'' Width = 120 end item Width = 50 end>']);
  Blo := Bloque(V, 'Barra');
  Check('L3 VCL TStatusBar, set de la coleccion Panels: dos items escritos como el IDE (ROJO contra la 1.31: DSGN-092)',
    not Fallo(R) and MatchStr('Panels = <', Blo) and (Length(LosQue(Blo, function(const X: string): Boolean
begin
  Result := X = 'item';
end)) = 2) and MatchStr('Text = ''Listo''', Blo) and MatchStr('Width = 120', Blo), Dice([Copy(R, 1, 400), Junta(Blo)]));
  // L4
  var Antes := Crudo(V);
  R := D(['command', 'set', 'path', V, 'component', 'Memo1', 'prop', 'Lines', 'value', '(''uno''']);
  Check('L4 una lista mal formada: DSGN-227 con lo que dice el parser, y nada escrito',
    Abre(R, SR_DESIGNER_SET_BLOQUE_NO_FMT) and (Crudo(V) = Antes), Copy(R, 1, 300));
  // L5
  R := D(['command', 'set', 'path', V, 'component', 'Memo1', 'prop', 'HelpKeyword.Strings', 'value', '(''a'' ''b'')']);
  Check('L5 una lista en Prop.Strings de una propiedad que no es un TStrings: DSGN-225, nada escrito',
    Abre(R, SR_DESIGNER_SET_BLOQUE_TIPO_FMT) and (Crudo(V) = Antes), Copy(R, 1, 300));
  // L5b (guarda, regla 7): una cadena sin comillas que empieza por ( o < sigue siendo una cadena
  var R1 := D(['command', 'set', 'path', V, 'component', 'Memo1', 'prop', 'HelpKeyword', 'value', '(beta)']);
  var R2 := D(['command', 'set', 'path', V, 'component', 'Memo1', 'prop', 'Hint', 'value', '<ninguno>']);
  Blo := Bloque(V, 'Memo1');
  Check('L5b (guarda) una cadena sin comillas que empieza por ( o por < se escribe como cadena, como en la 1.31',
    not Fallo(R1) and not Fallo(R2) and MatchStr('HelpKeyword = ''(beta)''', Blo) and MatchStr('Hint = ''<ninguno>''', Blo),
    Dice([Copy(R1, 1, 200), Copy(R2, 1, 200), Junta(Blo)]));
  // L6
  Llama('delphi_create', ['kind', 'project-fmx', 'name', 'Lf', 'dir', FMX]);
  var F := Ficheros(FMX, '*.fmx')[0];
  R := D(['command', 'insert', 'path', F, 'classname', 'TMemo', 'component', 'MemoF']);
  R := D(['command', 'set', 'path', F, 'component', 'MemoF', 'prop', 'Lines.Strings', 'value', '(''primera'' ''segunda'')']);
  Blo := Bloque(F, 'MemoF');
  var P := D(['command', 'preview', 'path', F, 'out', F.Substring(0, Length(F) - 4) + '.png']);
  Check('L6 FMX TMemo: set de Lines.Strings, escrita como el IDE, y el form se dibuja', not Fallo(R) and
    MatchStr('Lines.Strings = (', Blo) and MatchStr('''segunda'')', Blo) and not Fallo(P) and
    TFile.Exists(F.Substring(0, Length(F) - 4) + '.png'), Dice([Copy(R, 1, 300), Junta(Blo), Copy(P, 1, 200)]));
end;

initialization
  Apunta('listas_colecciones_132', '1.32.0: set de listas y colecciones con su valor entero', TListasColecciones132);

end.
