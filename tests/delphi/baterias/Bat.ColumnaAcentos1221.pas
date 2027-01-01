unit Bat.ColumnaAcentos1221;

{ La columna de las tools por posicion en una linea con acentos (1.22.1). DelphiLSP cuenta la columna en
  BYTES UTF-8 de la linea, a la ida y a la vuelta (medido el 22-oct-2026 con el motor solo: una enye +1, un euro
  +2, un emoji +2 sobre UTF-16, en hover, definition, symbols y diagnostics, con el fichero abierto o leido del
  disco, ANSI o UTF-8; no declara positionEncoding con ninguna oferta). El agente, delphi_read y delphi_search
  cuentan en UTF-16: con un acento delante, cada tool por posicion apuntaba al simbolo de al lado (test completo de
  la 1.22.0 en Hermes). Ahora el cliente del motor (Lsp.Client) convierte cada columna que le manda y cada una que le
  llega, con la linea que el motor tiene de ese documento.

  Fixture: un proyecto de consola con UAnsi (ANSI: n~ y euro delante de una llamada y delante de la cabecera de un
  cuerpo), UUtf8 (UTF-8 con BOM: un emoji y un euro), UMalAnsi y UMalU8 (un identificador sin declarar detras de
  acentos) y, en el .dpr, una funcion cuya cabecera lleva un comentario con n~ y euro delante. Cada caso de ida tiene
  su control en una linea sin acentos, que pasa tambien con la version anterior.

    A0/A1 hover en la columna UTF-16 de Doble y Triple (ANSI) y de Cuadruple y Quintuple (emoji): ese simbolo
    D0/D1 definition de Doble desde su llamada: la cabecera de su cuerpo (el motor da character 0 en una unidad)
    D2    definition de Septuple desde una linea SIN acentos: su cabecera del .dpr, con character0 en UTF-16, el del
          nombre (hasta la 1.37, el de la palabra function, que es lo que da el motor)
    D3    definition de Septuple desde una linea CON acentos: lo mismo (la ida y la vuelta)
    S0/S1 signature dentro de Triple(...): la firma de Triple, no la de Doble
    C0/C1 completion con el cursor en Trip|le: Triple entre los primeros. GUARDA, no roja: la 1.22.0 ya lo
          daba (el servidor filtra por el prefijo que lee el en su texto); vigila que la conversion no lo rompa
    G0/G1 diagnostics: el rango del error empieza en su columna UTF-16 (ANSI, y UTF-8 con emoji)
    R0/R1/R2 references de Doble: la llamada sin acentos, la llamada con acentos y la cabecera del cuerpo con
          acentos salen CONFIRMADAS (con la 1.22.0 las dos con acentos quedaban sin verificar)
    N1    rename de Doble a Duplo (apply): las cuatro apariciones, ninguna Doble, y el fichero sigue en ANSI

  De tests\python\test_columna_acentos_1221.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  L_ANSI_PLANA = '  S := ''senor''; N := Doble(Triple(2));';
  CAB_INT = 'function Doble(A: Integer): Integer;';
  L_U8_PLANA = '  S := ''cara''; N := Cuadruple(Quintuple(2));';
  L_MAL_PLANA = '  S := ''x'' + S; N := N + Nadie;';
  L_DPR_PLANA = '    Writeln(''x'', Septuple(2));';

type
  TColumnaAcentos1221 = class(TPrueba)
  strict private
    function Umal(const Nombre: string; const Linea: string): string;
    function U16(const Linea: string; const Ident: string): Integer;
    function Num(const ElTexto: string; const Linea: string): Integer;
    function Diagnostics(const Path: string; Tope: Integer = 240): string;
    function Ubicacion(const R: string): TJson;
  public
    procedure Mide; override;
  end;

function TColumnaAcentos1221.Umal(const Nombre: string; const Linea: string): string;
begin
  Result := Format('unit %s;'#13#10#13#10'interface'#13#10#13#10'procedure ' +
      'Mal;'#13#10#13#10'implementation'#13#10#13#10'procedure Mal;'#13#10'var'#13#10'  S: string;'#13#10'  N: ' +
      'Integer;'#13#10'begin'#13#10'  S := '''';'#13#10'  N := 0;'#13#10'%s'#13#10'%s'#13#10'end;'#13#10#13#10'end.'#13#10,
    [Nombre, Linea, L_MAL_PLANA]);
end;

{ La columna UTF-16 (la del agente, delphi_read y delphi_search) de ident en linea. }
function TColumnaAcentos1221.U16(const Linea: string; const Ident: string): Integer;
begin
  Result := Length(AUtf16(Copy(Linea, 1, Linea.IndexOf(Ident)))) div 2;
end;

{ La linea 0-based de una linea exacta del texto. }
function TColumnaAcentos1221.Num(const ElTexto: string; const Linea: string): Integer;
begin
  Result := IndexStr(Linea, ElTexto.Split([#13#10]));
end;

{ delphi_diagnostics hasta que trae el resultado (un lint lento contesta que sigue en curso). }
function TColumnaAcentos1221.Diagnostics(const Path: string; Tope: Integer = 240): string;
begin
  var T0 := Segundos;
  var R: string := '';
  while Segundos - T0 < Tope do
  begin
    R := Llama('delphi_diagnostics', ['path', Path], 120);
    if R.Contains('"diagnostics"') then
      Exit(R);
    Sleep(2000);
  end;
  Result := R;
end;

{ La primera ubicacion de una respuesta de delphi_definition (objeto suelto, result o lista). }
function TColumnaAcentos1221.Ubicacion(const R: string): TJson;
begin
  var J := TJson.De(R);
  var V := (if J.Trae('result') then J['result'] else J);
  if V.EsLista then
    if V.Algo then
      V := V.Debe('[0]')
    else
      V := TJson.De('{}');
  Result := (if V.EsObjeto then V else TJson.De('{}'));
end;

procedure TColumnaAcentos1221.Mide;
var
  Caso: string;
  Fuente: string;
  Ident: string;
  Linea: string;
  N: string;
begin
  var Enye: string := 'ñ';
  var Euro: string := '€';
  var Cara := #$D83D#$DE00;
  var Carpeta_ := Base + '\p';
  Arranca(['DELPHI_MCP_ROOTS=' + Base], 600);
  var LAnsi := '  S := ''se' + Enye + 'or' + Euro + '''; N := Doble(Triple(1));';
  var CABAnsi := '{ ' + Enye + Euro + ' } function Doble(A: Integer): Integer;';
  var Uansi := 'unit UAnsi;'#13#10#13#10'interface'#13#10#13#10 + CAB_INT +
    #13#10'function Triple(A: Integer): Integer;'#13#10'procedure UsaAnsi;'#13#10#13#10'implementation'#13#10#13#10 +
    CABAnsi + #13#10'begin'#13#10'  Result := A * 2;'#13#10'end;'#13#10#13#10'function Triple(A: Integer): ' +
        'Integer;'#13#10'begin'#13#10'  Result := A * 3;'#13#10'end;'#13#10#13#10'procedure UsaAnsi;'#13#10'var'#13#10' ' +
        ' S: string;'#13#10'  N: Integer;'#13#10'begin'#13#10 + LAnsi + #13#10 + L_ANSI_PLANA +
    #13#10'  Writeln(S, N);'#13#10'end;'#13#10#13#10'end.'#13#10;
  var LU8 := '  S := ''cara' + Cara + Euro + '''; N := Cuadruple(Quintuple(1));';
  var Uutf8 := 'unit UUtf8;'#13#10#13#10'interface'#13#10#13#10'function Cuadruple(A: Integer): ' +
      'Integer;'#13#10'function Quintuple(A: Integer): Integer;'#13#10'procedure ' +
      'UsaUtf8;'#13#10#13#10'implementation'#13#10#13#10'function Cuadruple(A: Integer): Integer;'#13#10'begin'#13#10'  ' +
      'Result := A * 4;'#13#10'end;'#13#10#13#10'function Quintuple(A: Integer): Integer;'#13#10'begin'#13#10'  Result ' +
      ':= A * 5;'#13#10'end;'#13#10#13#10'procedure UsaUtf8;'#13#10'var'#13#10'  S: string;'#13#10'  N: ' +
      'Integer;'#13#10'begin'#13#10 + LU8 + #13#10 + L_U8_PLANA + #13#10'  Writeln(S, N);'#13#10'end;'#13#10#13#10'end.'#13#10;
  var LMALAnsi := '  S := ''' + Enye + Euro + ''' + S; N := N + Nada;';
  var LMALU8 := '  S := ''' + Cara + Euro + Enye + ''' + S; N := N + Nada;';
  var CABDPR := '{ ' + Enye + Euro + ' } function Septuple(A: Integer): Integer;';
  var LDPR := '    Writeln(''' + Enye + Euro + ''', Septuple(1));';
  var R := Llama('delphi_create', ['kind', 'project-console', 'name', 'Acentos', 'dir', Carpeta_]);
  Check('fixture creada (delphi_create)', Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 200));
  var LosFicheros := Dic(['UAnsi', Lista([Uansi, 'cp1252']), 'UUtf8', Lista([Uutf8, 'utf-8-sig']), 'UMalAnsi',
    Lista([Umal('UMalAnsi', LMALAnsi), 'cp1252']), 'UMalU8', Lista([Umal('UMalU8', LMALU8), 'utf-8-sig'])]);
  for var Suyo in LosFicheros.Textos do
    EscribeCrudo(Carpeta_ + '\' + Suyo + '.pas', Codifica(LosFicheros[Suyo].Debe('[0]').Txt, LosFicheros[Suyo].Debe('[1]').Txt));
  var Dpr := Carpeta_ + '\Acentos.dpr';
  Fuente := TalCual(Dpr);
  var Corriendo := '    Writeln(''Acentos running'');';
  Exige(Fuente.Contains('uses') and Fuente.Contains(#13#10'begin'#13#10) and Fuente.Contains(Corriendo), Copy(Fuente, 1, 400));
  Fuente := StringReplace(Fuente, 'uses', 'uses'#13#10 + string.Join('', Cada(LosFicheros.Textos, function(N: string): string
begin
  Result := Format('  %s in ''%s.pas'','#13#10, [N, N]);
end)), []);
  Fuente := StringReplace(Fuente, #13#10'begin'#13#10, #13#10 + CABDPR +
    #13#10'begin'#13#10'  Result := A * 7;'#13#10'end;'#13#10#13#10'begin'#13#10, []);
  Fuente := StringReplace(Fuente, Corriendo, Corriendo + #13#10 + LDPR + #13#10 + L_DPR_PLANA, []);
  EscribeCrudo(Dpr, #$EF#$BB#$BF + AUtf8(Fuente));
  var Pa := Carpeta_ + '\UAnsi.pas';
  var Pu := Carpeta_ + '\UUtf8.pas';
  // A: hover
  var Filas1: TArray<TArray<string>> := [
    ['A0 control ANSI', Pa, Uansi, L_ANSI_PLANA, 'Triple'],
    ['A1 ANSI n~ euro', Pa, Uansi, LAnsi, 'Doble'],
    ['A1 ANSI n~ euro', Pa, Uansi, LAnsi, 'Triple'],
    ['A0 control UTF-8', Pu, Uutf8, L_U8_PLANA, 'Quintuple'],
    ['A1 UTF-8 emoji euro', Pu, Uutf8, LU8, 'Cuadruple'],
    ['A1 UTF-8 emoji euro', Pu, Uutf8, LU8, 'Quintuple']];
  for var Fila in Filas1 do
  begin
    Caso := Fila[0];
    var Path := Fila[1];
    var Txt := Fila[2];
    Linea := Fila[3];
    Ident := Fila[4];
    R := Llama('delphi_hover', ['path', Path, 'line', Num(Txt, Linea), 'character', U16(Linea, Ident) + 1], 240);
    var Otros := LosQue(['Doble', 'Triple', 'Cuadruple', 'Quintuple'], function(const X: string): Boolean
begin
  Result := (X <> Ident) and R.Contains(X);
end);
    Check(Format('%s: hover en la columna de %s dice %s', [Caso, Ident, Ident]), R.Contains(Ident) and (Otros = nil),
      Copy(R, 1, 300));
  end;
  // D: definition
  var Filas2: TArray<TArray<string>> := [
    ['D0 control', L_ANSI_PLANA],
    ['D1 n~ euro', LAnsi]];
  for var Fila in Filas2 do
  begin
    Caso := Fila[0];
    Linea := Fila[1];
    R := Llama('delphi_definition', ['path', Pa, 'line', Num(Uansi, Linea), 'character', U16(Linea, 'Doble') + 1], 240);
    Check(Format('%s: definition de Doble va a la cabecera de su cuerpo (line0 %d)', [Caso, Num(Uansi, CABAnsi)]),
      Ubicacion(R)['line0'].Num = Num(Uansi, CABAnsi), Copy(R, 1, 300));
  end;
  var Filas3: TArray<TArray<string>> := [
    ['D2 llamada sin acentos', L_DPR_PLANA],
    ['D3 llamada con n~ euro', LDPR]];
  for var Fila in Filas3 do
  begin
    Caso := Fila[0];
    Linea := Fila[1];
    R := Llama('delphi_definition', ['path', Dpr, 'line', Num(Fuente, Linea), 'character', U16(Linea, 'Septuple') + 1], 240);
    var U := Ubicacion(R);
    Check(Format('%s: definition de Septuple va a su cabecera del .dpr (line0 %d) con character0 en UTF-16 (%d)',
      [Caso, Num(Fuente, CABDPR), U16(CABDPR, 'Septuple')]), (U['line0'].Num = Num(Fuente, CABDPR)) and
      (U['character0'].Num = U16(CABDPR, 'Septuple')), Copy(R, 1, 300));
  end;
  // S: signature dentro de Triple(...)
  var Filas4: TArray<TArray<string>> := [
    ['S0 control', L_ANSI_PLANA],
    ['S1 n~ euro', LAnsi]];
  for var Fila in Filas4 do
  begin
    Caso := Fila[0];
    Linea := Fila[1];
    R := Llama('delphi_signature', ['path', Pa, 'line', Num(Uansi, Linea), 'character', U16(Linea, 'Triple(') + 7], 240);
    Check(Format('%s: signature dentro de Triple(...) es la de Triple', [Caso]), R.Contains('Triple') and
      not R.Contains('Doble'), Copy(R, 1, 300));
  end;
  // C: completion con el cursor tras 'Trip'
  var Filas5: TArray<TArray<string>> := [
    ['C0 control', L_ANSI_PLANA],
    ['C1 n~ euro', LAnsi]];
  for var Fila in Filas5 do
  begin
    Caso := Fila[0];
    Linea := Fila[1];
    R := Llama('delphi_completion', ['path', Pa, 'line', Num(Uansi, Linea), 'character', U16(Linea, 'Triple') + 4], 240);
    var Items := Cada(LosQue(TJson.De(R)['items'].Lista, function(const X: TJson): Boolean
begin
  Result := X.EsObjeto;
end), function(const X: TJson): string
begin
  Result := X['label'].Txt;
end);
    Check(Format('%s: completion en Trip|le ofrece Triple entre los primeros', [Caso]), MatchStr('Triple', Copy(Items, 0, 5)),
      Dice([Junta(Copy(Items, 0, 8)), Copy(R, 1, 200)]));
  end;
  // G: diagnostics
  var Filas6: TArray<TArray<string>> := [
    ['G0 control ANSI', 'UMalAnsi', L_MAL_PLANA],
    ['G1 ANSI n~ euro', 'UMalAnsi', LMALAnsi],
    ['G0 control UTF-8', 'UMalU8', L_MAL_PLANA],
    ['G1 UTF-8 emoji euro n~', 'UMalU8', LMALU8]];
  for var Fila in Filas6 do
  begin
    Caso := Fila[0];
    N := Fila[1];
    Linea := Fila[2];
    Ident := IfThen((Linea = L_MAL_PLANA), 'Nadie', 'Nada');
    R := Diagnostics(Carpeta_ + '\' + N + '.pas');
    var Ds := LosQue(TJson.De(R)['diagnostics'].Lista, function(const D: TJson): Boolean
begin
  Result := D['message'].Trae(Format('''%s''', [Ident]));
end);
    var Ini: TJson;
    if Ds <> nil then
      Ini := Ds[0]['range'].Debe('start')
    else
      Ini := TJson.De('{}');
    Check(Format('%s: el error de %s empieza en su columna UTF-16 (%d)', [Caso, Ident, U16(Linea, Ident)]),
      (Ini['line'].Num = Num(LosFicheros.Debe(N).Debe('[0]').Txt, Linea)) and (Ini['character'].Num = U16(Linea, Ident)),
      UnoUOtro(Juntos(Copy(Ds, 0, 1)), Copy(R, 1, 300)));
  end;
  // R: references de Doble, confirmadas
  R := Llama('delphi_references', ['path', Pa, 'line', Num(Uansi, CAB_INT), 'character', U16(CAB_INT, 'Doble') + 1], 600);
  var Confirmadas := Cada(Aciertos(TJson.De(R), 'confirmed'), function(const H: TJson): string
begin
  Result := H['line0'].Txt;
end);
  var Filas7: TArray<TArray<string>> := [
    ['R0 control: la llamada sin acentos', L_ANSI_PLANA],
    ['R1 la llamada con n~ euro', LAnsi],
    ['R2 la cabecera del cuerpo con n~ euro', CABAnsi]];
  for var Fila in Filas7 do
  begin
    Caso := Fila[0];
    Linea := Fila[1];
    Check(Format('%s sale confirmada', [Caso]), MatchStr(IntToStr(Num(Uansi, Linea)), Confirmadas), Copy(R, 1, 400));
  end;
  // N: rename de Doble a Duplo
  R := Llama('delphi_rename_symbol', ['path', Pa, 'line', Num(Uansi, CAB_INT), 'character', U16(CAB_INT, 'Doble') + 1,
    'newname', 'Duplo', 'mode', 'apply'], 600);
  var B := Crudo(Pa);
  var Esperado := AAnsi(Uansi.Replace('Doble', 'Duplo'));
  Check('N1 rename apply: las cuatro Doble son Duplo, la linea con acentos bien escrita y el fichero sigue en ANSI',
    B = Esperado, Copy(R, 1, 400));
end;

initialization
  Apunta('columna_acentos_1221', 'columna con acentos (1.22.1)', TColumnaAcentos1221);

end.
