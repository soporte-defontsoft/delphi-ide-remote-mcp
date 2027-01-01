unit Bat.Changeset;

{ E2E battery for v0.51.0-beta - delphi_changeset: multi-file transactions.

  Acceptance criteria (external review 2026-08-24, adopted):
    - a batch where operation N fails leaves ZERO net changes (byte-exact);
    - a file changed externally between preview and commit refuses the batch;
    - encodings survive (CP1252 + CRLF untouched in unedited regions);
    - commit without a clean preview is blocked.

  De tests\python\test_changeset.py. }

interface

implementation

uses
  System.SysUtils, System.Math, Lsp.Papelera, System.IOUtils, System.StrUtils, System.RegularExpressions, Bat.Arnes,
    Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TChangeset = class(TPrueba)
  strict private
    function Sha(const P: string): string;
    function Cs(const Args: array of const): string;
    function Begin_: string;
    function UnaSola(const Cuerpo: TArray<string>; const Nombre: string; Cuenta: Boolean): Boolean;
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function TChangeset.SitioDelExe: string;
begin
  Result := '';
end;

function TChangeset.Sha(const P: string): string;
begin
  Result := HuellaDe(P);
end;

function TChangeset.Cs(const Args: array of const): string;
begin
  var R := Llama('delphi_changeset', Args);
  Result := R;
end;

{ Una linea del commit, y solo una, para ese fichero; y si cuenta sus lineas (-2 lines in total) o no dice nada de lineas. }
function TChangeset.UnaSola(const Cuerpo: TArray<string>; const Nombre: string; Cuenta: Boolean): Boolean;
begin
  var Suyas := LosQue(Cuerpo, function(const L: string): Boolean
begin
  Result := L.Contains('\' + Nombre + ':');
end);
  Result := (Length(Suyas) = 1) and (if Cuenta then Suyas[0].Contains('(-2 lines in total)') else not Suyas[0].Contains('lines'));
end;

function TChangeset.Begin_: string;
begin
  var R := Cs(['command', 'begin']);
  if not Abre(R, SN_CHANGESET_BEGUN_FMT) then
  begin
    Writeln('BEGIN FALLO:', Copy(R, 1, 300));
    Exige(False, 'sin changeset no hay nada que medir');
  end;
  // el id por su FORMA (hhnnss-secuencia-secreto), no por la palabra que lo precede en la frase
  Result := IdDeChangeset(R);
end;

procedure TChangeset.Mide;
var
  I: Integer;
  OpsP: TJson;
begin
  Arranca(['DELPHI_MCP_ROOTS=' + Base]);
  // fixtures: CP1252 + CRLF file with accents, and friends
  var APath := Base + '\UnoAcentos.pas';
  var ABytes := AAnsi('unit UnoAcentos;'#13#10#13#10'interface'#13#10#13#10'// gestión de acción'#13#10'const C1 = ' +
      '1;'#13#10'const C2 = 2;'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10);
  EscribeCrudo(APath, ABytes);
  var BPath := Base + '\Dos.txt';
  Escribe(BPath, '''
    linea uno
    linea dos
    linea tres

    ''');
  // 1. happy path: edit + create + move + delete, all-or-all
  var Cid := Begin_;
  Check('begin devuelve id', Cid <> '', Cid);
  var R := Cs(['command', 'stage', 'id', Cid, 'kind', 'edit', 'path', APath, 'old', 'const C1 = 1;', 'new', 'const C1 = 111;']);
  Check('stage edit', Abre(R, SN_CHANGESET_STAGED_FMT) and R.Contains(' edit '), Copy(R, 1, 150));
  R := Cs(['command', 'stage', 'id', Cid, 'kind', 'create', 'path', Base + '\Nuevo.md', 'content', '# nuevo'#10]);
  Check('stage create', Abre(R, SN_CHANGESET_STAGED_FMT) and R.Contains(' create '), Copy(R, 1, 150));
  R := Cs(['command', 'stage', 'id', Cid, 'kind', 'move', 'path', BPath, 'dest', Base + '\DosMovido.txt']);
  Check('stage move', Abre(R, SN_CHANGESET_STAGED_FMT) and R.Contains(' move '), Copy(R, 1, 150));
  R := Cs(['command', 'preview', 'id', Cid]);
  var J := TJson.Cargado(R);
  // ready (A30, 1.37) filesCount (1.15.0)
  Check('preview limpio', (J['unresolved'].Num = 0) and J['ready'].Si and (J['filesCount'].Num = 4) and not J.Trae('files'),
    Copy(R, 1, 300));
  R := Cs(['command', 'commit', 'id', Cid]);
  Check('commit completo', Abre(R, SN_CHANGESET_COMMITTED_FMT), Copy(R, 1, 200));
  var Disk := Crudo(APath);
  Check('edit aplicado con encoding intacto', Disk.Contains('C1 = 111') and Disk.Contains('gestión') and Disk.Contains(#13#10),
    Copy(Disk, 1, 80));
  Check('create aplicado', Existe(Base + '\Nuevo.md'));
  Check('move aplicado', Existe(Base + '\DosMovido.txt') and not Existe(BPath));
  // 2. batch of 10 where op 7 fails -> ZERO net changes
  var Files: TArray<string> := nil;
  for I := 0 to 9 do
  begin
    var P := Base + '\' + Format('lote%d.txt', [I]);
    EscribeCrudo(P, AUtf8(Format('valor %d'#13#10'ancla %d'#13#10, [I, I])));
    Files := Files + [P];
  end;
  var Before := DicDe(Files, function(P: string): string
begin
  Result := Sha(P);
end);
  Cid := Begin_;
  for I := 0 to 9 do
    Cs(['command', 'stage', 'id', Cid, 'kind', 'edit', 'path', Files[I], 'old', Format('valor %d', [I]), 'new',
      Format('valor %d cambiado', [I])]);
  R := Cs(['command', 'preview', 'id', Cid]);
  J := TJson.Cargado(R);
  Check('preview del lote resuelve (la trampa es en apply)', J['unresolved'].Num = 0, Copy(R, 1, 300));
  // la trampa: en el commit, el fichero de la operacion 7 lo tiene abierto OTRO proceso, que deja leerlo (la huella pasa) pero
  // no reemplazarlo -> las 6 primeras ya escritas, la 7 falla. Hasta la 1.19.0 la trampa eran dos edits que anclaban en la
  // misma linea, y eso ya lo ve el preview (1.19.1, test_changeset_solape_1191)
  var Preso3 := Cogido(Files[6], True);
  try
    R := Cs(['command', 'commit', 'id', Cid]);
  finally
    Preso3.Free;
  end;
  // ...y falla en la 7: un commit que cayera ANTES de escribir nada (un pre-chequeo) daba "cero cambios" sin pasar por el
  // deshacer de las 6 (revisor de baterias, 18-oct-2026)
  Check('commit falla en la operacion 7 y hace ROLLBACK COMPLETO', Abre(R, SR_CHANGESET_ROLLED_BACK_FMT) and
    TRegEx.Match(R, 'operation 7 of \d+').Success, Copy(R, 1, 250));
  var After := DicDe(Files, function(P: string): string
begin
  Result := Sha(P);
end);
  Check('CERO cambios netos tras el rollback (byte a byte)', Before.Txt = After.Txt,
    Junta(LosQue(Files, function(const P: string): Boolean
begin
  Result := (Before.Debe(P).Txt <> After.Debe(P).Txt);
end)));
  // S1b de la 1.31.1: un lote que se deshace ENTERO quita las copias que hizo (la diaria de cada edit), y la nota SYS-045 no
  // tiene nada que nombrar (hasta la 1.31.0 las nombraba como recuperables, de algo que no paso). La nota sigue saliendo en un
  // fallo que deja copias (un rollback que no devolvio algo): no puede decir que la llamada cambio nada (decia "the copies of
  // what this call changed", 11-nov), y eso se mide en su texto
  var Nota := LaNota(R, SN_COPIAS_DE_LA_LLAMADA_FMT);
  var Dia := Base + '\' + PAPELERA + '\' + FormatDateTime('yyyymmdd', Date);
  var Quedan := LosQue((if TDirectory.Exists(Dia) then Nombres(Dia) else nil), function(const F: string): Boolean
begin
  Result := F.StartsWith('lote');
end);
  Check('...y no deja las copias que hizo ni la nota que las nombra (S1b; ROJO contra 1.31.0)', (Nota = '') and (Quedan = nil),
    Dice([Junta(Quedan), Cola(R, 300)]));
  Check('la nota de las copias no dice que la llamada cambiara algo (ROJO: "what this call changed")',
    not SN_COPIAS_DE_LA_LLAMADA_FMT.Contains('changed'), SN_COPIAS_DE_LA_LLAMADA_FMT);
  // 3. FILE_CHANGED entre preview y commit
  Cid := Begin_;
  Cs(['command', 'stage', 'id', Cid, 'kind', 'edit', 'path', Files[0], 'old', 'valor 0', 'new', 'valor tocado']);
  Cs(['command', 'preview', 'id', Cid]);
  // somebody else writes
  Agrega(Files[0], 'linea externa'#13#10);
  var H := Sha(Files[0]);
  R := Cs(['command', 'commit', 'id', Cid]);
  Check('commit rechazado por FILE_CHANGED', Es(R, SR_CHANGESET_FILE_CHANGED_FMT), Copy(R, 1, 250));
  Check('y no ha tocado nada', Sha(Files[0]) = H);
  // 4. commit sin preview limpio bloqueado
  Cid := Begin_;
  Cs(['command', 'stage', 'id', Cid, 'kind', 'edit', 'path', Files[1], 'old', 'no existe esta ancla', 'new', 'x']);
  R := Cs(['command', 'preview', 'id', Cid]);
  J := TJson.Cargado(R);
  Check('preview marca la ancla ausente', (J['unresolved'].Num = 1) and J['ready'].No, Copy(R, 1, 250));
  R := Cs(['command', 'commit', 'id', Cid]);
  Check('commit bloqueado sin preview limpio', Rechazado(R) and Es(R, SR_CHANGESET_NOT_PREVIEWED), Copy(R, 1, 200));
  Cs(['command', 'rollback', 'id', Cid]);
  // 6. fricciones de campo (report hermes 2026-08-24) F1: el commit debe decir el NUMERO REAL de operaciones (era 0 por leer
  // un changeset ya liberado por el diccionario que lo posee)
  var F1 := Base + '\f1.txt';
  EscribeCrudo(F1, 'uno'#13#10'dos'#13#10'tres'#13#10'cuatro'#13#10);
  Cid := Begin_;
  for var W in ['uno', 'dos', 'tres'] do
    Cs(['command', 'stage', 'id', Cid, 'kind', 'edit', 'path', F1, 'old', W, 'new', W + ' cambiado']);
  Cs(['command', 'preview', 'id', Cid]);
  R := Cs(['command', 'commit', 'id', Cid]);
  Check('F1: el commit cuenta las operaciones reales (3, no 0)', Abre(R, SN_CHANGESET_COMMITTED_FMT) and
    R.Contains('3 operations'), Copy(R, 1, 200));
  Check('F1: y los cambios estan en disco', Veces('cambiado', Crudo(F1)) = 3, Crudo(F1));
  // F2: delete-line borra una linea EN BLANCO (que no tiene ancla usable)
  var F2 := Base + '\f2.txt';
  EscribeCrudo(F2, 'alfa'#13#10#13#10'beta'#13#10);
  Cid := Begin_;
  R := Cs(['command', 'stage', 'id', Cid, 'kind', 'delete-line', 'path', F2, 'atline', 2]);
  Check('F2: stage delete-line', Abre(R, SN_CHANGESET_STAGED_FMT) and R.Contains(' delete-line '), Copy(R, 1, 150));
  Cs(['command', 'preview', 'id', Cid]);
  R := Cs(['command', 'commit', 'id', Cid]);
  Check('F2: la linea en blanco desaparece', Crudo(F2) = 'alfa'#13#10'beta'#13#10, Crudo(F2));
  Cid := Begin_;
  R := Cs(['command', 'stage', 'id', Cid, 'kind', 'delete-line', 'path', F2]);
  Check('F2: delete-line sin atline rechazado con el motivo', Rechazado(R) and Es(R, SR_CHANGESET_DELLINE_NEEDS) and
    R.Contains('atline'), Copy(R, 1, 200));
  Cs(['command', 'rollback', 'id', Cid]);
  // F3: las atline se rebasan contra lo que hicieron las ops anteriores
  var F3 := Base + '\f3.txt';
  EscribeCrudo(F3, 'L1'#13#10'L2'#13#10'L3'#13#10'L4'#13#10);
  Cid := Begin_;
  // op 1 mete DOS lineas donde habia una -> L3 pasa de la linea 3 a la 4
  Cs(['command', 'stage', 'id', Cid, 'kind', 'edit', 'path', F3, 'old', 'L1', 'new', 'L1a'#10'L1b']);
  // op 2 fija la linea 3 (la de L3 en el fichero ORIGINAL, que el preview ve)
  Cs(['command', 'stage', 'id', Cid, 'kind', 'edit', 'path', F3, 'old', 'L3', 'new', 'L3 cambiada', 'atline', 3]);
  R := Cs(['command', 'preview', 'id', Cid]);
  J := TJson.Cargado(R);
  Check('F3: preview limpio', J['unresolved'].Num = 0, Copy(R, 1, 250));
  R := Cs(['command', 'commit', 'id', Cid]);
  Check('F3: commit aplica las dos (atline rebasada, no ROLLBACK)', Abre(R, SN_CHANGESET_COMMITTED_FMT) and
    R.Contains('2 operations'), Copy(R, 1, 250));
  Disk := Crudo(F3);
  Check('F3: resultado correcto en disco', Disk.Contains('L1a') and Disk.Contains('L1b') and Disk.Contains('L3 cambiada'),
    Disk);
  // 5. jaula y contratos
  Cid := Begin_;
  R := Cs(['command', 'stage', 'id', Cid, 'kind', 'edit', 'path', 'C:\Windows\win.ini', 'old', 'x', 'new', 'y']);
  Check('stage fuera de la jaula rechazado', Rechazado(R) and Es(R, SR_JAIL_FMT), Copy(R, 1, 150));
  R := Cs(['command', 'stage', 'id', Cid, 'kind', 'explotar', 'path', Files[2]]);
  Check('kind invalido', Rechazado(R) and Es(R, SR_CHANGESET_KIND), Copy(R, 1, 120));
  R := Cs(['command', 'commit', 'id', 'noexiste']);
  Check('id desconocido', (Resultado(R) = 'NOT_FOUND') and Abre(R, SR_CHANGESET_UNKNOWN_FMT), Copy(R, 1, 120));
  R := Cs(['command', 'commit', 'id', Cid]);
  Check('commit de changeset vacio rechazado', Rechazado(R) and Es(R, SR_CHANGESET_EMPTY), Copy(R, 1, 150));
  R := Cs(['command', 'rollback', 'id', Cid]);
  Check('rollback descarta', Abre(R, SN_CHANGESET_DISCARDED), Copy(R, 1, 120));
  R := Cs(['command', 'status']);
  Check('status responde JSON', R.StartsWith('{'), Copy(R, 1, 120));
  // A-1 del revisor de la noche del 10-oct: el deshacer de un move cuyo ORIGEN tiene una ruta de 233 a 259 caracteres - no
  // cabe con el temporal del escritor atomico (GUARD-028) -. Devuelto por el atomico sin mas, el origen no volvia y el destino
  // (lo creado) se borraba sin papelera: el fichero solo quedaba en memoria. Ahora el origen vuelve escrito directo y, si algo
  // no vuelve, lo creado se queda. El commit falla por el +R puesto DESPUES del preview (los bytes no cambian: la huella no
  // salta).
  var Hondo := Base;
  while Length(Hondo) < 200 do
    Hondo := Hondo + '\' + Format('carpeta_honda_%d', [Length(Hondo)]);
  CreaCarpeta(Hondo);
  var Largo_ := Hondo + '\' + StringOfChar('L', Max(1, ((240 - Length(Hondo)) - 1) - 4)) + '.txt';
  EscribeCrudo(Largo_, 'contenido unico'#13#10);
  var Xa1 := Base + '\x_a1.txt';
  EscribeCrudo(Xa1, 'uno'#13#10);
  var Ma1 := Base + '\m_a1.txt';
  Cid := Begin_;
  // (revisor de baterias, 18-oct-2026) el move SE APILA, el preview sale limpio y el commit cae en la 2: si el move no llegaba
  // a apilarse, el commit solo llevaba el edit y no habia nada que deshacer
  var R1 := Cs(['command', 'stage', 'id', Cid, 'kind', 'move', 'path', Largo_, 'dest', Ma1]);
  Cs(['command', 'stage', 'id', Cid, 'kind', 'edit', 'path', Xa1, 'old', 'uno', 'new', 'dos']);
  R := Cs(['command', 'preview', 'id', Cid]);
  Check('A-1 preparacion: el move de origen largo se apila y el preview sale limpio', Abre(R1, SN_CHANGESET_STAGED_FMT) and
    (TJson.De(R)['unresolved'].Num = 0), Dice([Copy(R1, 1, 200), Copy(R, 1, 200)]));
  SoloLectura(Xa1, True);
  try
    R := Cs(['command', 'commit', 'id', Cid]);
    Check(Format('A-1 un move de origen largo (%d) y un commit que falla: el origen vuelve y el destino se va, sin ' +
        'perder el fichero', [Length(Largo_)]), Abre(R, SR_CHANGESET_ROLLED_BACK_FMT) and
      TRegEx.Match(R, 'operation 2 of 2').Success and Existe(Largo_) and (Crudo(Largo_) = 'contenido unico'#13#10) and
      not Existe(Ma1), Dice([Copy(R, 1, 300), Existe(Largo_), Existe(Ma1)]));
  finally
    SoloLectura(Xa1, False);
  end;
  // M-4 del revisor de la noche: delete-line SIN old borraba cualquier linea (nacio para las lineas en blanco); ahora es la
  // regla de delphi_edit: sin old, solo una en blanco - el preview lo dice (EDIT-123) y el commit no borra nada
  var Dl := Base + '\dl_m4.txt';
  EscribeCrudo(Dl, 'uno'#13#10'dos'#13#10);
  Cid := Begin_;
  Cs(['command', 'stage', 'id', Cid, 'kind', 'delete-line', 'path', Dl, 'atline', 1]);
  R := Cs(['command', 'preview', 'id', Cid]);
  Check('M-4 delete-line sin old de una linea CON texto: el preview no sale limpio (EDIT-123)',
    Es(R, SR_EDIT_LINEA_NO_EN_BLANCO_FMT) and (TJson.Cargado(R)['unresolved'].Num = 1), Copy(R, 1, 300));
  R := Cs(['command', 'commit', 'id', Cid]);
  Check('...y el commit no la borra', Rechazado(R) and (Crudo(Dl) = 'uno'#13#10'dos'#13#10), Copy(R, 1, 300));
  // ...y el COMMIT (revisor 2 de la noche, B-11: el commit de arriba se niega por el preview, CHSET-016, y no llega a su
  // propia comprobacion). MEDIDO: esa comprobacion no se alcanza por la API - el preview mira el original, una huella cambiada
  // niega el lote y el atline de un delete-line se DESPLAZA con lo que el lote anadio antes -, asi que es una GUARDA. Lo que
  // si se mide: tras una insercion del mismo lote, delete-line sin old borra la linea en blanco en su sitio nuevo, no la
  // insertada
  var Dl2 := Base + '\dl_m4b.txt';
  EscribeCrudo(Dl2, 'uno'#13#10#13#10'dos'#13#10);
  Cid := Begin_;
  Cs(['command', 'stage', 'id', Cid, 'kind', 'edit', 'path', Dl2, 'old', 'uno', 'new', 'uno'#10'mas']);
  Cs(['command', 'stage', 'id', Cid, 'kind', 'delete-line', 'path', Dl2, 'atline', 2]);
  var RPrev := Cs(['command', 'preview', 'id', Cid]);
  R := Cs(['command', 'commit', 'id', Cid]);
  Check('M-4 ...tras una insercion del mismo lote, delete-line sin old borra la linea en blanco desplazada',
    Abre(R, SN_CHANGESET_COMMITTED_FMT) and (Crudo(Dl2) = 'uno'#13#10'mas'#13#10'dos'#13#10),
    Dice([Copy(RPrev, 1, 300), Copy(R, 1, 300)]));
  // M-6 del revisor de la noche: los avisos del motor (EDIT-091: una llave dentro de un comentario de llaves) no llegaban
  // desde un changeset: el commit decia COMPLETE y nada mas. Ahora van detras (CHSET-032), con su fichero
  var M6 := Base + '\UAvisoM6.pas';
  EscribeCrudo(M6, 'unit UAvisoM6;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'{ Un ' +
      'comentario'#13#10'  la linea del medio'#13#10'  y su cierre }'#13#10#13#10'end.'#13#10);
  Cid := Begin_;
  Cs(['command', 'stage', 'id', Cid, 'kind', 'edit', 'path', M6, 'old', '  la linea del medio', 'new',
    '  con un {$I x.inc} dentro']);
  Cs(['command', 'preview', 'id', Cid]);
  R := Cs(['command', 'commit', 'id', Cid]);
  Check('M-6 el commit dice los avisos del motor (CHSET-032 con el EDIT-091 de la llave)',
    Abre(R, SN_CHANGESET_COMMITTED_FMT) and Es(R, SN_CHANGESET_AVISOS_FMT) and Es(R, SN_AVISO_LLAVE_ANIDADA_FMT), Cola(R, 600));
  // ...y el create de un .pas con una llave anidada (revisor 2, B-11: el create no tenia prueba; antes del arreglo de M-6 no
  // pasaba por ConAvisosDeLlaves)
  var M6c := Base + '\UAvisoM6c.pas';
  Cid := Begin_;
  Cs(['command', 'stage', 'id', Cid, 'kind', 'create', 'path', M6c, 'content',
    'unit UAvisoM6c;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'{ un {$I x.inc} dentro ' +
        '}'#13#10#13#10'end.'#13#10]);
  Cs(['command', 'preview', 'id', Cid]);
  R := Cs(['command', 'commit', 'id', Cid]);
  Check('M-6 ...y el create de un .pas con una llave anidada tambien (CHSET-032 con EDIT-091)',
    Abre(R, SN_CHANGESET_COMMITTED_FMT) and Es(R, SN_CHANGESET_AVISOS_FMT) and Es(R, SN_AVISO_LLAVE_ANIDADA_FMT) and
    Existe(M6c), Cola(R, 600));
  // M-3 del revisor 3: el create de un changeset escribia un form SIN el juez de delphi_create
  // (Lsp.JuicioDeForms.EncDeFormNuevo): un .fmx que el parser del IDE no lee se escribe y se AVISA, como delphi_edit (DSGN-123
  // en CHSET-032). La mitad de la codificacion (un nombre acentuado con el IDE en ANSI) no tiene rojo en esta maquina: su IDE
  // ya crea con BOM
  var M3 := Base + '\UFormM3.fmx';
  Cid := Begin_;
  Cs(['command', 'stage', 'id', Cid, 'kind', 'create', 'path', M3, 'content',
    'object Form1: TForm1'#13#10'  // un comentario que el parser no lee'#13#10'  Caption = ''x'''#13#10'end'#13#10]);
  Cs(['command', 'preview', 'id', Cid]);
  R := Cs(['command', 'commit', 'id', Cid]);
  // (B3 de la 1.28: ya no se escribe - el commit deshace el lote, CHSET-026 con DSGN-124, como delphi_create no lo crea)
  Check('M-3 el create de un .fmx que el parser del IDE no lee: el lote vuelve (CHSET-026 con DSGN-124) y no existe',
    Abre(R, SR_CHANGESET_ROLLED_BACK_FMT) and Es(R, SR_DSGN_PARSER_NO_ESCRIBE_FMT) and not Existe(M3), Cola(R, 600));
  // E1 (Hermes, completo de la 1.29): create con el eol que se pide, como delphi_textedit create y delphi_create; escribia
  // CRLF siempre, sin decirlo y sin eol. ROJO contra 0b408580 (eol no existia: CHSET no-va / SYS-015)
  var Lf := Base + '\eol-lf.txt';
  var Crlf_ := Base + '\eol-crlf.txt';
  var Plf := Base + '\UEolLf.pas';
  Cid := Begin_;
  R1 := Cs(['command', 'stage', 'id', Cid, 'kind', 'create', 'path', Lf, 'content', 'uno'#10'dos'#10, 'eol', 'lf']);
  var R2 := Cs(['command', 'stage', 'id', Cid, 'kind', 'create', 'path', Crlf_, 'content', 'uno'#10'dos'#10]);
  var R3 := Cs(['command', 'stage', 'id', Cid, 'kind', 'create', 'path', Plf, 'eol', 'lf', 'content', '''
    unit UEolLf;

    interface

    implementation

    end.
    ''']);
  // P1 del revisor del paisaje de la 1.35: un create SIN ningun salto (un .txt no gana el final): el preview decia CRLF y
  // delphi_read de lo escrito dice none
  var Sin := Base + '\eol-sin.txt';
  var R6 := Cs(['command', 'stage', 'id', Cid, 'kind', 'create', 'path', Sin, 'content', 'hola', 'eol', 'lf']);
  var Rp := Cs(['command', 'preview', 'id', Cid]);
  // P14 de la 1.29.1: el preview de un create dice el eol con el que escribira, con EL nombre de la casa, el del eol= de
  // delphi_read (en minusculas eran dos nombres para lo mismo: A5 de cierre-final-1-29-1)
  try
    OpsP := TJson.Cargado(Rp)['operations'];
  except
    OpsP := TJson.De('');
  end;
  var Ninguno := SF_READ_SIN_SALTOS;
  Check('E1 el preview de cada create dice su eol: LF, CRLF (sin eol), LF y, sin ningun salto, el de delphi_read (ROJA ' +
      'contra 78a0b9d2 en el cuarto: CRLF)', Iguales(Cada(OpsP.Lista, function(const O: TJson): string
begin
  Result := O['eol'].Txt;
end), ['LF', 'CRLF', 'LF', Ninguno]), Copy(Rp, 1, 500));
  R := Cs(['command', 'commit', 'id', Cid]);
  Check('E1 create con eol=lf escribe LF, sin eol CRLF (un .txt y un .pas)', Abre(R1, SN_CHANGESET_STAGED_FMT) and
    Abre(R3, SN_CHANGESET_STAGED_FMT) and (Crudo(Lf) = 'uno'#10'dos'#10) and (Crudo(Crlf_) = 'uno'#13#10'dos'#13#10) and
    Existe(Plf) and not Crudo(Plf).Contains(#13), Dice([Copy(R1, 1, 150), Copy(R3, 1, 150), Copy(R, 1, 300)]));
  // ...lo escrito sin saltos lo dice igual delphi_read, y el eco de delphi_edit sobre un fichero sin saltos tambien (decia
  // eol=CRLF; P1 de la 1.35)
  var Rs := Llama('delphi_read', ['path', Sin]);
  var Inc := Base + '\SinSaltos.inc';
  EscribeCrudo(Inc, '{ hola }');
  var Re := Llama('delphi_edit', ['path', Inc, 'old', '{ hola }', 'new', '{ adios }']);
  Check('E1 sin ningun salto: delphi_read de lo escrito y el eco de delphi_edit dicen lo mismo que el preview (ROJA ' +
      'contra 78a0b9d2 en el eco: CRLF)', (Crudo(Sin) = 'hola') and Rs.Contains('eol=' + Ninguno) and
    Re.Contains('eol=' + Ninguno) and (Crudo(Inc) = '{ adios }'), Dice([Copy(Rs, 1, 200), Copy(Re, 1, 300)]));
  // ...un eol que no es crlf ni lf se niega, y no va con otro kind
  Cid := Begin_;
  var R4 := Cs(['command', 'stage', 'id', Cid, 'kind', 'create', 'path', Base + '\eol-mac.txt', 'content', 'x', 'eol', 'mac']);
  var R5 := Cs(['command', 'stage', 'id', Cid, 'kind', 'delete', 'path', Lf, 'eol', 'lf']);
  Cs(['command', 'rollback', 'id', Cid]);
  Check('E1 eol=mac se niega (la regla de los que crean) y eol con kind=delete no va (CHSET no-es-de-kind)',
    Es(R4, SR_TEXT_EOL_FMT) and Abre(R5, SR_CHANGESET_NO_ES_DE_KIND_FMT) and Existe(Lf),
    Dice([Copy(R4, 1, 200), Copy(R5, 1, 200)]));
  // ...y lo que toma ese kind, dicho bien: el delete toma path y nada mas. Decia "kind=delete takes path no parameters"
  // (Hermes, dirigido 1.29b): path se pegaba delante de la lista ya compuesta. ROJO contra 7e01b8d4
  Check('E1 ...y dice lo que toma el delete: "kind=delete takes path."', R5.Contains('kind=delete takes path.') and
    not R5.Contains('no parameters'), Copy(R5, 1, 300));
  // L1 (prueba de cliente de Haiku, 7-dic-2026): el informe del commit contaba lineas de un BINARIO ("-2133 lines in total" de
  // un .res borrado) y de un MOVE ("-14 lines" de su origen, que no pierde ninguna; medido en produccion). Las lineas se
  // cuentan de un texto cuyo contenido cambia el lote: el delete de un texto las sigue contando (guarda)
  var Bin := Base + '\Recurso.res';
  EscribeCrudo(Bin, DupeString(#0#0#0#0' '#0#0#0'ÿÿ'#0#0#13#10'linea'#13#10'otra'#13#10, 50));
  var Mov := Base + '\Mueve.txt';
  EscribeCrudo(Mov, 'a'#13#10'b'#13#10'c'#13#10);
  var Txt := Base + '\Borra.txt';
  EscribeCrudo(Txt, 'uno'#13#10'dos'#13#10);
  Cid := Begin_;
  Cs(['command', 'stage', 'id', Cid, 'ops', Lista([Obj(['kind', 'delete', 'path', Bin]),
    Obj(['kind', 'move', 'path', Mov, 'dest', Base + '\Movido.txt']), Obj(['kind', 'delete', 'path', Txt])])]);
  Cs(['command', 'preview', 'id', Cid]);
  R := Cs(['command', 'commit', 'id', Cid]);
  var Cuerpo := Lineas(SinLaNota(R, SN_COPIAS_DE_LA_LLAMADA_FMT));
  Check('L1 el commit no cuenta lineas de un binario borrado ni de un move (ROJO contra la candidata del 7-dic: "-N ' +
      'lines in total" de los dos), y el delete de un texto si: (-2 lines in total)', Abre(R, SN_CHANGESET_COMMITTED_FMT) and
    UnaSola(Cuerpo, 'Recurso.res', False) and UnaSola(Cuerpo, 'Mueve.txt', False) and UnaSola(Cuerpo, 'Movido.txt', False) and
    UnaSola(Cuerpo, 'Borra.txt', True), Dice([Junta(Cuerpo), Copy(R, 1, 500)]));
  Cierra(Srv);
  // no se quedaba en la maquina (revisor de baterias de la 1.27)
end;

initialization
  Apunta('changeset', 'changeset battery', TChangeset);

end.
