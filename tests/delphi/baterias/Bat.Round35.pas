unit Bat.Round35;

{ E2E battery: el RANGO (old + toline), el muro de los tres intentos.

  Hasta la 1.0.5 no habia forma de quitar un tramo de lineas sin pegarlo entero
  como ancla de bloque: para tirar un metodo de 40 lineas habia que mandar las
  40. Con "toline" el ancla deja de ser UNA linea y pasa a ser la PRIMERA de un
  tramo que acaba ahi, incluida.

  Lo que vigila esta bateria:

    R1  borrado por rango en delphi_textedit
    R2  ...y en delphi_edit, que es el gemelo (mismo helper, RangoHasta)
    R3  rango + "new": el tramo se sustituye entero
    R4  rango al reves -> rechazo, y el fichero intacto
    R5  toline mas alla del final -> rechazo, y el fichero intacto
    R6  rango que se lleva el fichero ENTERO -> rechazo (es reescribirlo
        entero por la puerta de al lado, y eso ya estaba prohibido)
    R7  EN UNA TANDA el rango se ARRASTRA: si una entrada anterior anade
        lineas, toline se corrige solo. Sin esto se lleva por delante lineas
        que no eran, contestando OK.
    R8  ancla de BLOQUE + toline -> rechazo (dos formas de decir lo mismo)
    R9  toline en un modo que no va por lineas (create) -> rechazo, no se
        traga en silencio
    R10 los acentos DENTRO del tramo no disparan la alarma de "acentos fuera
        de cuadro" (el recuento mira lo que sale de verdad, no el ancla)
    R11 los apodos del parametro (to / endline) llegan a toline
    R12 la respuesta DICE cuantas lineas se han ido y desde donde
    R13 un campo que NO existe dentro de una entrada de "edits" se rechaza.
        Se leen a mano, uno a uno, asi que una errata no daba "Unknown
        parameter": se ignoraba, y la entrada acababa haciendo otra cosa y
        contestando OK. (Lo destapo esta misma bateria: contra el binario
        anterior "toline" entraba sin protestar.)

  De tests\python\test_round35.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  TOK = 'r35';
  SEIS = '''
    uno
    dos
    tres
    cuatro
    cinco
    seis

    ''';
  LA_UNIT = '''
    unit Prueba;

    interface

    implementation

    procedure Sobra;
    begin
      WriteLn(1);
      WriteLn(2);
    end;

    procedure Queda;
    begin
      WriteLn(3);
    end;

    end.

    ''';

type
  TRound35 = class(TPrueba)
  strict private
    function LasLineas(const Path: string): TArray<string>;
  public
    procedure Mide; override;
  end;

function TRound35.LasLineas(const Path: string): TArray<string>;
begin
  Result := TextoUtf8(Path).Replace(#13#10, #10).Split([#10]);
end;

procedure TRound35.Mide;
begin
  var Exedir := Base + '\srv';
  CreaCarpeta(Exedir);
  var Port := PuertoLibre;
  EscribeDos(Exedir + '\settings.ini', string.Join(#10,
    ['[Server]', 'BindIP=127.0.0.1', '', '[Workspace.R35]', Format('Token=%s', [TOK]), Format('Roots=%s', [Jaula]), '']));
  // espera a que ESCUCHE (antes un sleep fijo de 3 s)
  ArrancaHttp(Port);
  // sin texto, el mensaje entero en JSON: es lo que ensena el detalle de un FAIL
  Cliente(Port, TOK, 120, 'r35');
  // Un fuente Pascal de verdad: delphi_edit audita la estructura (un solo 'end.', y que sea la ultima linea), asi que el rango
  // tiene que respetarla.
  // R1
  var F := Jaula + '\rango.md';
  Escribe(F, SEIS, Ansi);
  var R := Llama('delphi_textedit', ['path', F, 'old', 'dos', 'toline', 4, 'delete', True]);
  var Ls := LosQue(LasLineas(F), function(const L: string): Boolean
begin
  Result := (L <> '');
end);
  Check('R1 textedit: old+toline+delete quita el tramo entero', Iguales(Ls, ['uno', 'cinco', 'seis']),
    Format('%s | %s', [Junta(Ls), Copy(R, 1, 140)]));
  // R12
  Check('R12 la respuesta dice cuantas lineas y desde donde', Es(R, SN_RANGE_DELETED_FMT) and
    R.Contains('3 lines (from 2 to 4)'), Copy(R, 1, 200));
  // R2
  var Fp := Jaula + '\Prueba.pas';
  Escribe(Fp, LA_UNIT, Ansi);
  R := Llama('delphi_edit', ['path', Fp, 'old', 'procedure Sobra;', 'toline', 11, 'delete', True]);
  var Txt := TextoUtf8(Fp);
  Check('R2 edit: el gemelo Pascal borra el mismo rango', not Txt.Contains('procedure Sobra') and
    Txt.Contains('procedure Queda'), Copy(R, 1, 160));
  Check('R2b ...y la estructura sigue sana (un solo end. al final)', (Veces(#10'end.', Txt) = 1) and
    not Es(R, SN_EDIT_ESTRUCTURA_ROTA_END_FMT) and not Es(R, SN_EDIT_ESTRUCTURA_ROTA_ULTIMA), Copy(R, 1, 200));
  // R3
  F := Jaula + '\sust.md';
  Escribe(F, SEIS, Ansi);
  R := Llama('delphi_textedit', ['path', F, 'old', 'dos', 'toline', 5, 'new', 'EN SU LUGAR']);
  Ls := LosQue(LasLineas(F), function(const L: string): Boolean
begin
  Result := (L <> '');
end);
  Check('R3 rango + new: el tramo entero se sustituye', Iguales(Ls, ['uno', 'EN SU LUGAR', 'seis']),
    Format('%s | %s', [Junta(Ls), Copy(R, 1, 140)]));
  Check('R3b ...y lo dice como sustitucion, no como borrado', Es(R, SN_RANGE_REPLACED_FMT) and
    not Es(R, SN_RANGE_DELETED_FMT) and R.Contains('4 lines (from 2 to 5)'), Copy(R, 1, 200));
  // R4
  F := Jaula + '\reves.md';
  Escribe(F, SEIS, Ansi);
  var Antes := Crudo(F);
  R := Llama('delphi_textedit', ['path', F, 'old', 'cuatro', 'toline', 2, 'delete', True]);
  Check('R4 rango al reves: rechazado', R.Contains('toline=2') and Es(R, SR_RANGE_BACKWARDS_FMT), Copy(R, 1, 200));
  Check('R4b ...y el fichero intacto', Crudo(F) = Antes, 'el fichero cambio');
  // R5
  R := Llama('delphi_textedit', ['path', F, 'old', 'dos', 'toline', 99, 'delete', True]);
  Check('R5 toline mas alla del final: rechazado', Es(R, SR_RANGE_BEYOND_FMT) and R.Contains('toline=99') and
    R.Contains('6 lines'), Copy(R, 1, 200));
  Check('R5b ...y el fichero intacto', Crudo(F) = Antes, 'el fichero cambio');
  // R6
  R := Llama('delphi_textedit', ['path', F, 'old', 'uno', 'toline', 6, 'delete', True]);
  Check('R6 un rango que se lleva el fichero entero: rechazado', Rechazado(R) and Es(R, SR_RANGE_WHOLE_FMT), Copy(R, 1, 200));
  Check('R6b ...y el fichero intacto', Crudo(F) = Antes, 'el fichero cambio');
  // R7 EL caso que muerde. La entrada 1 mete DOS lineas delante; la entrada 2 pide un rango cuyos numeros ya no valen. Si
  // toline no se arrastra, o se lleva lineas que no eran o el rango queda al reves y todo hace ROLLBACK; en los dos casos,
  // mal.
  var Filas1: TArray<TArray<string>> := [
    ['delphi_textedit', '.md'],
    ['delphi_edit', '.pas']];
  for var Fila in Filas1 do
  begin
    var Tool := Fila[0];
    var Ext := Fila[1];
    F := Jaula + '\' + 'tanda' + Ext;
    Escribe(F, SEIS, Ansi);
    R := Llama(Tool, ['path', F, 'edits', EnJson(Lista([Obj(['old', 'uno', 'new', 'uno'#10'EXTRA1'#10'EXTRA2']),
      Obj(['old', 'tres', 'toline', 4, 'delete', True])]))]);
    Ls := LosQue(LasLineas(F), function(const L: string): Boolean
begin
  Result := (L <> '');
end);
    Check(Format('R7 %s: el rango se arrastra tras una entrada que anade', [Tool]),
      Iguales(Ls, ['uno', 'EXTRA1', 'EXTRA2', 'dos', 'cinco', 'seis']), Format('%s | %s', [Junta(Ls), Copy(R, 1, 160)]));
    // R7b ...y con "atline", el rango cuenta como su ancla: las dos en los numeros que dejo la entrada 1 (tres es la 5 y
    // cuatro la 6). El final se arrastraba contra un atline tal cual: 6 pasaba a 8 y se llevaba hasta el final del fichero
    // contestando APPLIED (revisor de version de la 1.18.0, medido)
    Escribe(F, SEIS, Ansi);
    R := Llama(Tool, ['path', F, 'edits', EnJson(Lista([Obj(['old', 'uno', 'new', 'uno'#10'EXTRA1'#10'EXTRA2']),
      Obj(['old', 'tres', 'atline', 5, 'toline', 6, 'delete', True])]))]);
    Ls := LosQue(LasLineas(F), function(const L: string): Boolean
begin
  Result := (L <> '');
end);
    Check(Format('R7b %s: con atline, toline cuenta en los mismos numeros movidos', [Tool]),
      Iguales(Ls, ['uno', 'EXTRA1', 'EXTRA2', 'dos', 'cinco', 'seis']), Format('%s | %s', [Junta(Ls), Copy(R, 1, 160)]));
  end;
  // R8
  F := Jaula + '\bloque.md';
  Escribe(F, SEIS, Ansi);
  Antes := Crudo(F);
  R := Llama('delphi_textedit', ['path', F, 'edits',
    EnJson(Lista([Obj(['old', 'dos'#10'tres', 'toline', 5, 'delete', True])]))]);
  // el rechazo CONCRETO de la tanda (antes valia cualquier texto con 'toline' y 'error': un envoltorio JSON-RPC, o un aplicado
  // que lo nombrara)
  Check('R8 ancla de bloque + toline: rechazado', Abre(R, SR_PATCH_EDITS_ROLLED_FMT) and Es(R, SR_RANGE_WITH_BLOCK),
    Copy(R, 1, 300));
  Check('R8b ...y el fichero intacto', Crudo(F) = Antes, 'el fichero cambio');
  // R9
  var Nuevo := Jaula + '\nacido.md';
  R := Llama('delphi_textedit', ['path', Nuevo, 'create', True, 'content', 'hola'#10, 'toline', 3]);
  // la regla general de "lo que no va con el modo" (EDIT-115) contesta antes que la del motor (SR_RANGE_WRONG_MODE_FMT): las
  // dos lo rechazan
  Check('R9 toline en un modo que no va por lineas: rechazado, no ignorado',
    (Es(R, SR_EDIT_NO_VA_CON_MODO_FMT) or Es(R, SR_RANGE_WRONG_MODE_FMT)) and R.Contains('toline') and not Existe(Nuevo),
    Copy(R, 1, 200));
  // R10 El recuento de bytes altos de delphi_edit comparaba lo que entra con lo que sale... y "lo que sale" era el ANCLA. Con
  // un rango salen tambien las lineas de debajo, asi que cualquier acento ahi dentro disparaba la alarma que manda PARAR y
  // restaurar.
  var Fa := Jaula + '\Acentos.pas';
  Escribe(Fa, (('''
    unit Acentos;

    interface

    implementation

    procedure Fuera;
    begin
      WriteLn('camion');
      WriteLn('accion numero dos');
    end;

    end.

    ''').Replace('camion', 'camión')).Replace('accion', 'acción'));
  R := Llama('delphi_edit', ['path', Fa, 'old', 'procedure Fuera;', 'toline', 11, 'delete', True]);
  Check('R10 los acentos del tramo no disparan la alarma de acentos', not Es(R, SN_EDIT_ACENTOS_FUERA_CUADRO_FMT) and
    not TextoUtf8(Fa).Contains('procedure Fuera'), Copy(R, 1, 240));
  // R13
  F := Jaula + '\errata.md';
  Escribe(F, SEIS, Ansi);
  Antes := Crudo(F);
  var Filas2: TArray<TArray<string>> := [
    ['occurence', 'occurrence'],
    ['atlines', 'atline'],
    ['Old', 'old']];
  for var Fila in Filas2 do
  begin
    var Malo := Fila[0];
    var Bueno := Fila[1];
    R := Llama('delphi_textedit', ['path', F, 'edits', EnJson(Lista([Obj(['old', 'dos', 'new', 'DOS', Malo, 1])]))]);
    Check(Format('R13 el campo inventado "%s" se rechaza (no se ignora)', [Malo]), R.Contains(Malo) and R.Contains(Bueno) and
      Rechazado(R) and Es(R, SR_PATCH_EDIT_KEY_FMT), Copy(R, 1, 200));
  end;
  Check('R13b ...y el fichero intacto', Crudo(F) = Antes, 'el fichero cambio');
  // R14 occurrence fuera de rango se IGNORABA: la resolucion devolvia 0, el motor lo leia como "sin desempate" y la edicion
  // caia en la PRIMERA aparicion. El parametro que existe para no equivocarse de sitio te llevaba al sitio equivocado,
  // contestando OK. El ancla es UNICA: sin ambiguedad que lo cace, pedir la ocurrencia 3 se resolvia a 0, el motor lo leia
  // como "sin desempate" y editaba la unica que hay, contestando OK. Con un ancla repetida el viejo ya protestaba -por
  // ambigua, no por el occurrence-, asi que el agujero solo se ve aqui.
  F := Jaula + '\occ.md';
  Escribe(F, '''
    a
    solo
    b
    c

    ''');
  Antes := Crudo(F);
  R := Llama('delphi_textedit', ['path', F, 'edits',
    EnJson(Lista([Obj(['old', 'solo', 'new', 'CAMBIADA', 'occurrence', 3])]))]);
  Check('R14 occurrence fuera de rango se rechaza, no se ignora', Rechazado(R) and Es(R, SR_PATCH_OCCURRENCE_FMT) and
    R.Contains('occurrence 3') and R.Contains('there are only 1'), Copy(R, 1, 220));
  Check('R14b ...y no ha tocado la unica aparicion que hay', Crudo(F) = Antes, Copy(Texto(F), 1, 80));
  // Y el caso repetido sigue protestando (por otra puerta, pero protesta)
  var F2 := Jaula + '\occ2.md';
  Escribe(F2, '''
    a
    rep
    b
    rep
    c

    ''');
  var Antes2 := Crudo(F2);
  R := Llama('delphi_textedit', ['path', F2, 'edits',
    EnJson(Lista([Obj(['old', 'rep', 'new', 'CAMBIADA', 'occurrence', 5])]))]);
  Check('R14c con el ancla repetida tampoco pasa de largo', Abre(R, SR_PATCH_OCCURRENCE_FMT) and (Crudo(F2) = Antes2),
    Copy(R, 1, 220));
  // R16: un ancla VACIA con occurrence en una tanda tumbaba la tool con un Access violation (el mensaje de rechazo hacia
  // ''.Split()[0]; medido 2026-09-26 contra produccion). Se rechaza como cualquier otra.
  R := Llama('delphi_textedit', ['path', F2, 'edits', EnJson(Lista([Obj(['old', '', 'new', 'CAMBIADA', 'occurrence', 5])]))]);
  Check('R16 ancla vacia + occurrence: se rechaza, sin Access violation', Abre(R, SR_PATCH_OCURRENCIA_SIN_TEXTO_FMT) and
    not R.Contains('Access violation') and (Crudo(F2) = Antes2), Copy(R, 1, 220));
  // R17: el salto FINAL de new, una regla (LineasDeNew): uno es el fin de linea, cada uno de mas una linea en blanco - de una
  // linea o de bloque. Habia tres reglas; con ancla de bloque se comia las lineas en blanco del final y contestaba APLICADAS
  // (medido 2026-09-26).
  var LosNombre3: TArray<string> := ['linea, un salto', 'linea, dos saltos', 'bloque, un salto', 'bloque, dos saltos'];
  var LosArgs3: TArray<TJson> := [Dic(['old', 'b', 'new', 'B'#10]), Dic(['old', 'b', 'new', 'B'#10#10]), Dic(['edits', EnJson(Lista([Obj(['old', 'a'#10'b', 'new', 'a'#10'B'#10])]))]), Dic(['edits', EnJson(Lista([Obj(['old', 'a'#10'b', 'new', '''
    a
    B


    '''])]))])];
  var LosEsperado3: TArray<string> := ['''
    a
    B
    c

    ''', '''
    a
    B

    c

    ''', '''
    a
    B
    c

    ''', '''
    a
    B

    c

    '''];
  for var N3 := 0 to 3 do
  begin
    var Nombre := LosNombre3[N3];
    var Args := LosArgs3[N3];
    var Esperado := LosEsperado3[N3];
    var F3 := Jaula + '\salto.md';
    Escribe(F3, '''
      a
      b
      c

      ''');
    R := Llama('delphi_textedit', Con(Args, ['path', F3]));
    var Hay := DeAnsi(Crudo(F3));
    Check(Format('R17 salto final de new (%s)', [Nombre]), Hay = Esperado, Format('%s | %s', [Repr(Hay), Copy(R, 1, 120)]));
  end;
  // R18: un ancla que es un TROZO de una linea. delphi_edit contestaba "el ancla no aparece" a un texto que estaba ahi, dentro
  // de una linea (lo cazo un agente creyendo que el culpable era un '|'); su gemela delphi_textedit si ensenaba las lineas que
  // lo contienen. UN texto ahora para las dos (AnclaPerdida), y el bloque dice QUE linea le falta.
  Fp := Jaula + '\Trozo.pas';
  Escribe(Fp, LA_UNIT, Ansi);
  var Ft := Jaula + '\trozo.md';
  Escribe(Ft, LA_UNIT, Ansi);
  var AntesP := Crudo(Fp);
  var AntesT := Crudo(Ft);
  var Re := Llama('delphi_edit', ['path', Fp, 'old', 'WriteLn(3)', 'new', 'WriteLn(4)']);
  var Rt := Llama('delphi_textedit', ['path', Ft, 'old', 'WriteLn(3)', 'new', 'WriteLn(4)']);
  Check('R18 delphi_edit con un TROZO de linea: dice que esta DENTRO, en que linea y como', Rechazado(Re) and
    Es(Re, SR_ANCLA_DENTRO_FMT) and not Es(Re, SR_ANCLA_NO_ESTA_FMT) and Re.Contains('15|  WriteLn(3);') and
    Re.Contains('fragment=') and (Crudo(Fp) = AntesP), Copy(Re, 1, 300));
  Check('R18b ...y delphi_textedit, su gemela, dice LO MISMO',
    (Rt.Replace('trozo.md', 'X') = Re.Replace('Trozo.pas', 'X')) and (Crudo(Ft) = AntesT), Copy(Rt, 1, 300));
  var Rb := Llama('delphi_textedit', ['path', Ft, 'edits',
    EnJson(Lista([Obj(['old', 'begin'#10'WriteLn(3)', 'new', 'begin'#10'  WriteLn(4);'])]))]);
  // en tanda: ROLLBACK + el motivo
  Check('R18c un bloque dice QUE linea no esta entera, con la misma pista', Abre(Rb, SR_PATCH_EDITS_ROLLED_FMT) and
    Es(Rb, SN_BLOQUE_LINEA_FALTA_FMT) and Rb.Contains('Line 2 of your block') and Rb.Contains('15|  WriteLn(3);') and
    (Crudo(Ft) = AntesT), Copy(Rb, 1, 300));
  var Rn := Llama('delphi_edit', ['path', Fp, 'old', 'WriteLn(99);', 'new', 'x']);
  Check('R18d lo que no esta en ningun sitio sigue siendo "no aparece"', Rechazado(Rn) and Es(Rn, SR_ANCLA_NO_ESTA_FMT) and
    not Es(Rn, SR_ANCLA_DENTRO_FMT), Copy(Rn, 1, 200));
  // R11
  for var Apodo in ['to', 'endline'] do
  begin
    F := Jaula + '\' + Format('apodo-%s.md', [Apodo]);
    Escribe(F, SEIS, Ansi);
    R := Llama('delphi_textedit', ['path', F, 'old', 'dos', Apodo, 4, 'delete', True]);
    Ls := LosQue(LasLineas(F), function(const L: string): Boolean
begin
  Result := (L <> '');
end);
    Check(Format('R11 el apodo "%s" llega a toline', [Apodo]), Iguales(Ls, ['uno', 'cinco', 'seis']),
      Format('%s | %s', [Junta(Ls), Copy(R, 1, 140)]));
  end;
end;

initialization
  Apunta('round35', 'test_round35', TRound35);

end.
