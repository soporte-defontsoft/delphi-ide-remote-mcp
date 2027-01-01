unit Bat.EolMixto1182;

{ Battery 1.18.2, point 1: an edit does not rewrite the line endings of the
  lines it does not touch.

  Measured 2026-10-10 (pendientes 1.18.1, point 7): delphi_textedit on a file
  'a CRLF, b LF, c CRLF, d CRLF' editing d left 'b CRLF' - it rewrote a line
  it did not touch, while every editor promises the line endings are kept
  (delphi_help conventions: "ENCODING AND LINE ENDINGS are kept as they are").
  Each engine joined ALL the lines with the file's dominant ending: DoEdit
  (delphi_edit), DoEditLine and ApplyBlockEdit (both tools), the changeset's
  delete-line, the CreateForm line that delphi_create / remove-unit write in a
  .dpr, and the vault (vault_patch, vault_append).

  The rule, door by door: what lies outside the edit keeps its bytes, line
  endings included; the edited line keeps the ending it had; the breaks INSIDE
  a new text of several lines are the file's dominant one (text being written);
  a file without a final line ending keeps none. And the controls: a no-op on a
  mixed file is UNCHANGED and writes nothing, a pure CRLF file stays pure, and
  EDIT-082 (foreign endings) does not fire for endings the edit did not bring.

  De tests\python\test_eol_mixto_1182.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TEolMixto1182 = class(TPrueba)
  strict private
    function Fichero(const Nombre: string; const Contenido: string; const Dentro: string = ''): string;
    function LeeUno(const P: string): string;
    function Corto(const T: string): string;
    function Sin082(const R: string): Boolean;
  public
    procedure Mide; override;
  end;

function TEolMixto1182.Fichero(const Nombre: string; const Contenido: string; const Dentro: string = ''): string;
begin
  var P := Dentro + '\' + Nombre;
  if Dentro = '' then
    P := Jaula + P;
  EscribeCrudo(P, Contenido);
  Result := P;
end;

function TEolMixto1182.LeeUno(const P: string): string;
begin
  Exit(Crudo(P));
end;

function TEolMixto1182.Corto(const T: string): string;
begin
  Result := Copy(string.Join(' ', Palabras(T)), 1, 240);
end;

function TEolMixto1182.Sin082(const R: string): Boolean;
begin
  // por su constante: con el id a mano un renumerado pasaba siempre (revisor de baterias, 18-oct-2026)
  Result := not Es(R, SN_EDIT_FINALES_LINEA_AJENOS_FMT);
end;

procedure TEolMixto1182.Mide;
begin
  var Vault := Base + '\vault';
  for var D in [Jaula, Vault] do
    CreaCarpeta(D);
  Arranca(['DELPHI_MCP_VAULT_PATH=' + Vault, 'DELPHI_MCP_VAULT_READONLY=0'], 300);
  // CRLF el dominante; "dos" acaba en LF
  var Mixto := 'uno'#13#10'dos'#10'tres'#13#10'cuatro'#13#10'cinco'#13#10;
  // delphi_textedit: DoEditLine y ApplyBlockEdit
  var P := Fichero('t1.txt', Mixto);
  var R := Llama('delphi_textedit', ['path', P, 'old', 'cuatro', 'new', 'CUATRO']);
  Check('T1 textedit: cambia una linea CRLF y la LF de "dos" sigue LF',
    LeeUno(P) = 'uno'#13#10'dos'#10'tres'#13#10'CUATRO'#13#10'cinco'#13#10, LeeUno(P));
  P := Fichero('t2.txt', Mixto);
  Llama('delphi_textedit', ['path', P, 'old', 'dos', 'new', 'DOS']);
  Check('T2 textedit: la linea LF cambiada conserva su LF',
    LeeUno(P) = 'uno'#13#10'DOS'#10'tres'#13#10'cuatro'#13#10'cinco'#13#10, LeeUno(P));
  P := Fichero('t3.txt', Mixto);
  Llama('delphi_textedit', ['path', P, 'old', 'dos', 'new', 'd1'#10'd2']);
  Check('T3 textedit: un new de dos lineas lleva dentro el dominante y al final el salto de la linea',
    LeeUno(P) = 'uno'#13#10'd1'#13#10'd2'#10'tres'#13#10'cuatro'#13#10'cinco'#13#10, LeeUno(P));
  P := Fichero('t4.txt', Mixto);
  Llama('delphi_textedit', ['path', P, 'old', 'tres', 'delete', True]);
  Check('T4 textedit: borrar una linea deja las demas con su salto',
    LeeUno(P) = 'uno'#13#10'dos'#10'cuatro'#13#10'cinco'#13#10, LeeUno(P));
  P := Fichero('t5.txt', Mixto);
  R := Llama('delphi_textedit', ['path', P, 'edits',
    Lista([Obj(['old', 'uno', 'new', 'UNO']), Obj(['old', 'tres'#10'cuatro', 'new', 'TC'])])]);
  Check('T5 textedit edits (una linea y un BLOQUE): lo de fuera con su salto',
    LeeUno(P) = 'UNO'#13#10'dos'#10'TC'#13#10'cinco'#13#10, Format('%s %s', [LeeUno(P), Corto(R)]));
  P := Fichero('t6.txt', Mixto);
  Llama('delphi_textedit', ['path', P, 'old', 'tres', 'toline', 4, 'new', 'X']);
  Check('T6 textedit toline: el rango se va, la nueva lleva el salto con que acababa y "dos" sigue LF',
    LeeUno(P) = 'uno'#13#10'dos'#10'X'#13#10'cinco'#13#10, LeeUno(P));
  P := Fichero('t7.txt', 'a'#13#10'b'#10'c');
  Llama('delphi_textedit', ['path', P, 'old', 'c', 'new', 'C']);
  Check('T7 textedit: sin salto final, la ultima cambiada sigue sin el y "b" sigue LF', LeeUno(P) = 'a'#13#10'b'#10'C',
    LeeUno(P));
  P := Fichero('t7b.txt', 'a'#10'b'#13#10'c'#13#10'd');
  Llama('delphi_textedit', ['path', P, 'old', 'd', 'delete', True]);
  Check('T7b textedit: borrar la ultima de un fichero sin salto final lo deja sin el, y "a" sigue LF',
    LeeUno(P) = 'a'#10'b'#13#10'c', LeeUno(P));
  P := Fichero('t8.txt', 'a'#13#10'a'#10'b'#13#10);
  Llama('delphi_textedit', ['path', P, 'old', 'a', 'atline', 1, 'delete', True]);
  Check('T8 textedit: de dos lineas iguales se va la PEDIDA con su salto', LeeUno(P) = 'a'#10'b'#13#10, LeeUno(P));
  P := Fichero('t9.txt', 'x'#13#10'y'#13#10);
  R := Llama('delphi_textedit', ['path', P, 'old', 'y', 'new', 'y1'#10'y2']);
  Check('T9 control: un fichero todo CRLF sigue todo CRLF', LeeUno(P) = 'x'#13#10'y1'#13#10'y2'#13#10, LeeUno(P));
  P := Fichero('t10.txt', Mixto);
  R := Llama('delphi_textedit', ['path', P, 'old', 'cuatro', 'new', 'cuatro']);
  Check('T10 control: old == new en un fichero mixto es UNCHANGED y no escribe', Es(R, SN_EDIT_SIN_CAMBIOS_FMT) and
    (LeeUno(P) = Mixto), Format('%s %s', [LeeUno(P), Corto(R)]));
  P := Fichero('t11.txt', Mixto);
  R := Llama('delphi_textedit', ['path', P, 'old', 'dos', 'new', '']);
  Check('T11 textedit: old sin new deja la linea EN BLANCO con su LF (no la borra)',
    LeeUno(P) = 'uno'#13#10#10'tres'#13#10'cuatro'#13#10'cinco'#13#10, Format('%s %s', [LeeUno(P), Corto(R)]));
  P := Fichero('t12.txt', Mixto);
  R := Llama('delphi_textedit', ['path', P, 'edits', Lista([Obj(['old', 'tres'#10'cuatro', 'new', ''])])]);
  Check('T12 textedit: un BLOQUE con new vacio se va entero (sin dejar una en blanco)',
    LeeUno(P) = 'uno'#13#10'dos'#10'cinco'#13#10, Format('%s %s', [LeeUno(P), Corto(R)]));
  // T13: un CR suelto que la edicion deja delante de una linea VACIA en LF se leeria como UN CRLF y esa linea desapareceria
  // (revisor propio de la 1.18.2, medido): sale CRLF y la linea en blanco sigue
  P := Fichero('t13.txt', 'a'#13'X'#10#10'b'#10);
  Llama('delphi_textedit', ['path', P, 'old', 'X', 'delete', True]);
  Check('T13 textedit: un CR suelto no se funde con la linea en blanco de debajo', LeeUno(P) = 'a'#13#10#10'b'#10, LeeUno(P));
  P := Fichero('t14.txt', 'x'#10'y'#10);
  Llama('delphi_textedit', ['path', P, 'old', 'y', 'new', 'y1'#10'y2']);
  Check('T14 control: un fichero todo LF sigue todo LF', LeeUno(P) = '''
    x
    y1
    y2

    ''', LeeUno(P));
  P := Fichero('t15.txt', 'x'#13'y'#13);
  Llama('delphi_textedit', ['path', P, 'old', 'y', 'new', 'y1'#10'y2']);
  Check('T15 control: un fichero todo CR sigue todo CR', LeeUno(P) = 'x'#13'y1'#13'y2'#13, LeeUno(P));
  P := Fichero('t16.txt', Mixto);
  R := Llama('delphi_textedit', ['path', P, 'edits', Lista([Obj(['old', 'dos'#10'tres', 'new', 'dos'#10'tres'])])]);
  Check('T16 textedit: un BLOQUE con old == new no reescribe nada (la LF de "dos" sigue)',
    Abre(R, SN_PATCH_EDITS_SIN_CAMBIOS_FMT) and (LeeUno(P) = Mixto), Format('%s %s', [LeeUno(P), Corto(R)]));
  P := Fichero('t17.txt', Mixto);
  Llama('delphi_textedit', ['path', P, 'old', 'dos', 'new', 'dos'#10'NUEVA']);
  Check('T17 textedit: anadir detras de una linea le deja SU salto y la nueva lleva el dominante',
    LeeUno(P) = 'uno'#13#10'dos'#10'NUEVA'#13#10'tres'#13#10'cuatro'#13#10'cinco'#13#10, LeeUno(P));
  P := Fichero('t18.txt', Mixto);
  Llama('delphi_textedit', ['path', P, 'old', 'uno', 'toline', 3, 'new', 'UNO'#10'dos'#10'tres']);
  Check('T18 textedit: un rango cuyas ultimas lineas no cambian las deja con su salto',
    LeeUno(P) = 'UNO'#13#10'dos'#10'tres'#13#10'cuatro'#13#10'cinco'#13#10, LeeUno(P));
  // delphi_edit: DoEdit y ApplyBlockEdit en Pascal
  var PAS := 'unit UMix;'#13#10#13#10'interface'#10#13#10'implementation'#13#10#13#10'// nota uno'#13#10'// nota ' +
      'dos'#10'// nota tres'#13#10#13#10'end.'#13#10;
  P := Fichero('UMix.pas', PAS);
  R := Llama('delphi_edit', ['path', P, 'old', '// nota tres', 'new', '// nota TRES']);
  Check('E1 delphi_edit: cambia una linea y las dos LF siguen LF', LeeUno(P) = PAS.Replace('// nota tres', '// nota TRES'),
    Format('%s %s', [LeeUno(P), Corto(R)]));
  P := Fichero('UMix.pas', PAS);
  R := Llama('delphi_edit', ['path', P, 'old', '// nota dos', 'new', '// d1'#10'// d2']);
  Check('E2 delphi_edit: un new de dos lineas en la linea LF: dentro CRLF, al final su LF',
    LeeUno(P) = PAS.Replace('// nota dos'#10, '// d1'#13#10'// d2'#10), Format('%s %s', [LeeUno(P), Corto(R)]));
  Check('E2b ...sin EDIT-082', Sin082(R), Corto(R));
  P := Fichero('UMix.pas', PAS);
  Llama('delphi_edit', ['path', P, 'old', '// nota uno', 'toline', 9, 'delete', True]);
  Check('E3 delphi_edit: borrar un rango deja "interface" con su LF',
    LeeUno(P) = 'unit UMix;'#13#10#13#10'interface'#10#13#10'implementation'#13#10#13#10#13#10'end.'#13#10, LeeUno(P));
  P := Fichero('UMix.pas', PAS);
  R := Llama('delphi_edit', ['path', P, 'edits',
    Lista([Obj(['old', '// nota uno', 'new', '// UNO']), Obj(['old', '// nota dos'#10'// nota tres', 'new', '// DT'])])]);
  Check('E4 delphi_edit edits (una linea y un BLOQUE): lo de fuera con su salto',
    LeeUno(P) = 'unit UMix;'#13#10#13#10'interface'#10#13#10'implementation'#13#10#13#10'// UNO'#13#10'// ' +
        'DT'#13#10#13#10'end.'#13#10, Format('%s %s', [LeeUno(P), Corto(R)]));
  // old sin new: la linea queda EN BLANCO, con su salto. La respuesta lo dice (EDIT-089), y ninguna bateria miraba los bytes:
  // un ''.Split vacio la BORRABA diciendo BLANKED (mutante del compositor, 11-oct-2026)
  P := Fichero('UMix.pas', PAS);
  R := Llama('delphi_edit', ['path', P, 'old', '// nota dos', 'new', '']);
  Check('E6 delphi_edit: old sin new deja la linea EN BLANCO con su LF (no la borra)',
    LeeUno(P) = PAS.Replace('// nota dos'#10, #10), Format('%s %s', [LeeUno(P), Corto(R)]));
  P := Fichero('UMix.pas', PAS);
  R := Llama('delphi_edit', ['path', P, 'old', '// nota dos', 'new', '// nota dos']);
  Check('E5 control: old == new en un .pas mixto es UNCHANGED y no escribe', Es(R, SN_EDIT_SIN_CAMBIOS_FMT) and
    (LeeUno(P) = PAS), Format('%s %s', [LeeUno(P), Corto(R)]));
  // delphi_changeset delete-line
  P := Fichero('c1.txt', Mixto);
  R := Llama('delphi_changeset', ['command', 'begin']);
  var Cid := IdDeChangeset(R);
  Llama('delphi_changeset', ['command', 'stage', 'id', Cid, 'kind', 'delete-line', 'path', P, 'atline', 4, 'old', 'cuatro']);
  Llama('delphi_changeset', ['command', 'preview', 'id', Cid]);
  R := Llama('delphi_changeset', ['command', 'commit', 'id', Cid]);
  Check('C1 changeset delete-line: las demas lineas con su salto', LeeUno(P) = 'uno'#13#10'dos'#10'tres'#13#10'cinco'#13#10,
    Format('%s %s', [LeeUno(P), Corto(R)]));
  // el .dpr: CreateForm al crear un form y al quitar la unit
  var Proy := Jaula + '\PMix';
  R := Llama('delphi_create', ['kind', 'project-vcl', 'name', 'PMix', 'dir', Proy]);
  var DPR := Proy + '\PMix.dpr';
  if not Existe(DPR) then
    Check('P0 fixture: el proyecto VCL', False, Corto(R))
  else
  begin
    var DLeido := LeeUno(DPR);
    Check('P0 fixture: el .dpr nace todo CRLF y con Application.Initialize', not DLeido.Replace(#13#10, '').Contains(#10) and
      DLeido.Contains('Application.Initialize;'#13#10), DLeido);
    EscribeCrudo(DPR, DLeido.Replace('Application.Initialize;'#13#10, 'Application.Initialize;'#10));
    R := Llama('delphi_create', ['kind', 'form-vcl', 'name', 'UOtro', 'project', Proy + '\PMix.dproj']);
    DLeido := LeeUno(DPR);
    Check('P1 un form nuevo entra en el .dpr (su CreateForm)', DLeido.Contains('CreateForm(TFormUOtro'),
      Format('%s %s', [DLeido, Corto(R)]));
    Check('P1b ...y la linea LF de Application.Initialize sigue LF, sola', DLeido.Contains('Application.Initialize;'#10) and
      (Veces(#10, DLeido) - Veces(#13#10, DLeido) = 1), DLeido);
    // la linea del CreateForm lleva algo mas detras y acaba en LF: al quitar la unit se va la sentencia sola, y lo que queda
    // de la linea, con su LF
    DLeido := DLeido.Replace('Application.CreateForm(TFormUOtro, FormUOtro);'#13#10,
      'Application.CreateForm(TFormUOtro, FormUOtro); { resto }'#10);
    EscribeCrudo(DPR, DLeido);
    Check('P3 fixture: el CreateForm con algo detras y en LF', DLeido.Contains('{ resto }'#10), DLeido);
    R := Llama('delphi_config', ['command', 'remove-unit', 'project', Proy + '\PMix.dproj', 'path', Proy + '\UOtro.pas']);
    DLeido := LeeUno(DPR);
    Check('P2 remove-unit quita su CreateForm', not DLeido.Contains('UOtro'), Format('%s %s', [DLeido, Corto(R)]));
    Check('P2b ...y las dos lineas LF siguen LF: Initialize y lo que quedo del CreateForm',
      DLeido.Contains('Application.Initialize;'#10) and DLeido.Contains('{ resto }'#10) and
      (Veces(#10, DLeido) - Veces(#13#10, DLeido) = 2), DLeido);
  end;
  // el vault: vault_patch y vault_append
  var N := Fichero('n.md', '# Nota'#13#10'uno'#10'dos'#13#10, Vault);
  R := Llama('vault_patch', ['path', 'n.md', 'old_text', 'dos', 'new_text', 'DOS']);
  Check('V1 vault_patch: la linea LF de otra linea sigue LF', LeeUno(N) = '# Nota'#13#10'uno'#10'DOS'#13#10,
    Format('%s %s', [LeeUno(N), Corto(R)]));
  R := Llama('vault_append', ['path', 'n.md', 'content', 'tres']);
  Check('V2 vault_append: lo anadido con el dominante, lo de antes con su salto',
    LeeUno(N) = '# Nota'#13#10'uno'#10'DOS'#13#10'tres'#13#10, Format('%s %s', [LeeUno(N), Corto(R)]));
  // una nota VACIA (Obsidian las crea asi): daba SYS-009 (revisor propio)
  N := Fichero('vacia.md', '', Vault);
  R := Llama('vault_append', ['path', 'vacia.md', 'content', 'hola']);
  Check('V3 vault_append a una nota vacia escribe como antes', LeeUno(N) = #13#10'hola'#13#10,
    Format('%s %s', [LeeUno(N), Corto(R)]));
  N := Fichero('ancla.md', '# Nota'#13#10'uno'#10'dos'#13#10, Vault);
  R := Llama('vault_append', ['path', 'ancla.md', 'content', 'tres', 'anchor', 'uno']);
  Check('V4 vault_append con ancla: el ancla conserva su LF, lo anadido con el dominante',
    LeeUno(N) = '# Nota'#13#10'uno'#10'tres'#13#10#13#10'dos'#13#10, Format('%s %s', [LeeUno(N), Corto(R)]));
  // V4b lo mismo con el dominante al reves. En V4 el dominante es CRLF, que es tambien el de Windows y el de una nota sin
  // saltos (SaltoDominante): un CRLF fijo para lo anadido salia igual de verde
  N := Fichero('ancla-lf.md', '# Nota'#10'uno'#13#10'dos'#10, Vault);
  R := Llama('vault_append', ['path', 'ancla-lf.md', 'content', 'tres', 'anchor', 'uno']);
  Check('V4b ...y en una nota LF con el ancla en CRLF: el ancla conserva su CRLF, lo anadido va en LF',
    LeeUno(N) = '# Nota'#10'uno'#13#10'tres'#10#10'dos'#10, Format('%s %s', [LeeUno(N), Corto(R)]));
end;

initialization
  Apunta('eol_mixto_1182', 'eol: an edit keeps the line endings of the lines it does not touch (1.18.2)', TEolMixto1182);

end.
