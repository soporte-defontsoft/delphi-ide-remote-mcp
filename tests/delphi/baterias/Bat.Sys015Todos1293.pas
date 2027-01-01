unit Bat.Sys015Todos1293;

{ SYS-015 nombra TODOS los parametros desconocidos de una llamada, no solo el primero (D3 de la 1.29.3).

  Medido en el state.db de Hermes (12-20 nov-2026, solo lectura, hq_sys015.py con los alias del fuente descontados):
  171 SYS-015 y 39 de ellos llevaban
  dos o mas desconocidos en la misma llamada (delphi_read con root, limit o maxlines; delphi_paserver output con jobid y
  where...): el mensaje nombraba el primero, el agente lo corregia y el siguiente le costaba otro rechazo. Sugerir
  el valido mas parecido se midio tambien y NO: casi nunca habia uno parecido, y el que habia despistaba
  (name -> classname, project -> parent, maxlines -> fromline, to -> toy).

    U1 delphi_read con tres desconocidos (root, readtype, tailchars: los tres de Hermes, 14-15 nov): SYS-015 abre,
       nombra el primero como siempre y los otros dos en "(and also ...)", y lista los validos; nada leido. Ojo:
       from/to/startline/endline/offset NO son desconocidos en delphi_read, son alias de fromline/toline, y limit,
       tail y su alias maxlines son suyos desde el punto B de la 1.29.3 (test_capacidades_b_1293)
    U2 control: con UNO solo, el texto de siempre, sin "(and also"
    U3 delphi_search con dos desconocidos y los buenos: los dos, y ninguno de los buenos entre los desconocidos
    U4 el caso de campo: delphi_paserver output con jobid y where (18-nov): los dos de una vez
    U5 control: una llamada sin desconocidos no da SYS-015

  Y sus HERMANOS (S2 del revisor de la 1.29.3, 1.30): los campos de una entrada (Lsp.Json.ClaveQueNoVa: edits,
  items, columns) y los parametros que no van con el modo de una tool de varios (Lsp.Guard.ParametroQueNoVa, 22
  llamadores) nombraban solo el primero:
    H1 el caso de campo (sesion de Opus en la VM, 29/30-nov): una entrada de edits con anchor y newtext, EDIT-012
       con los dos y nada escrito
    H2 delphi_list dirs=true con pattern y hash (de dirs=false): la negativa del modo y "Nor does it take" el otro
    H3 control: con UNO que no va, la negativa de siempre, sin el fragmento

  De tests\python\test_sys015_todos_1293.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TSys015Todos1293 = class(TPrueba)
  strict private
    function ElTexto(const R: string): string;
  public
    procedure Mide; override;
  end;

function TSys015Todos1293.ElTexto(const R: string): string;
begin
  // el error puede venir dentro de un JSON: las comillas, sin escapar
  Result := R.Replace('\"', '"');
end;

procedure TSys015Todos1293.Mide;
begin
  var Unit_ := Jaula + '\Uno.pas';
  Escribe(Unit_, Crlf('''
    unit Uno;

    interface

    implementation

    end.

    '''));
  Arranca([], 120);
  // el trozo fijo que abre la lista de los demas: ' (and also '
  var MAS := TrozosDeFormato(SF_SYS_UNKNOWN_TAMBIEN_FMT)[0];
  var R := ElTexto(Llama('delphi_read', ['path', Unit_, 'root', Jaula, 'readtype', 'tail', 'tailchars', 1200]));
  Check('U1 delphi_read con root, readtype y tailchars: SYS-015 con los tres de una vez, el primero como siempre y los ' +
      'demas en "(and also ...)" (ROJO sin D3: solo root)', Abre(R, SR_SYS_UNKNOWN_PARAM_FMT) and
    R.Contains(TrozoDeFormato(SR_SYS_UNKNOWN_PARAM_FMT, 0, ['root'])) and R.Contains(MAS) and R.Contains('"readtype"') and
    R.Contains('"tailchars"') and R.Contains('fromline') and not R.Contains('unit Uno'), Copy(R, 1, 400));
  R := ElTexto(Llama('delphi_read', ['path', Unit_, 'root', Jaula, 'from', 1, 'to', 3]));
  Check('U1b control: from y to son alias de fromline/toline, no desconocidos: solo root',
    Abre(R, SR_SYS_UNKNOWN_PARAM_FMT) and R.Contains(TrozoDeFormato(SR_SYS_UNKNOWN_PARAM_FMT, 0, ['root'])) and
    not R.Contains(MAS), Copy(R, 1, 400));
  R := ElTexto(Llama('delphi_read', ['path', Unit_, 'zzparam', 1]));
  Check('U2 control: con uno solo, el texto de siempre, sin "(and also"', Abre(R, SR_SYS_UNKNOWN_PARAM_FMT) and
    R.Contains(TrozoDeFormato(SR_SYS_UNKNOWN_PARAM_FMT, 0, ['zzparam', ''])) and not R.Contains(MAS), Copy(R, 1, 300));
  R := ElTexto(Llama('delphi_search', ['root', Jaula, 'query', 'unit', 'ignorecase', True, 'casesensitive', False]));
  Check('U3 delphi_search con dos desconocidos y los buenos: los dos, y root/query no estan entre ellos',
    Abre(R, SR_SYS_UNKNOWN_PARAM_FMT) and R.Contains('"ignorecase"') and R.Contains('"casesensitive"') and
    not R.Contains('"root"') and not R.Contains('"query"'), Copy(R, 1, 400));
  R := ElTexto(Llama('delphi_paserver', ['command', 'output', 'jobid', '20261119-000515475-91e46cab', 'profile', 'Fedora',
    'where', 'last']));
  Check('U4 el caso de campo: paserver output con jobid y where, los dos de una vez (Hermes, 18-nov)',
    Abre(R, SR_SYS_UNKNOWN_PARAM_FMT) and R.Contains('"jobid"') and R.Contains('"where"'), Copy(R, 1, 400));
  R := ElTexto(Llama('delphi_read', ['path', Unit_, 'fromline', 1, 'toline', 3]));
  Check('U5 control: sin desconocidos no hay SYS-015 y lee', not Es(R, SR_SYS_UNKNOWN_PARAM_FMT) and R.Contains('unit Uno'),
    Copy(R, 1, 300));
  // los hermanos (S2)
  var Antes := Crudo(Unit_);
  R := ElTexto(Llama('delphi_edit', ['path', Unit_, 'edits',
    Lista([Obj(['anchor', 'interface', 'newtext', 'interface // x'])])]));
  Check('H1 una entrada de edits con anchor y newtext: EDIT-012 con los dos de una vez, nada escrito (ROJO antes: solo ' +
      'anchor)', Es(R, SR_PATCH_EDIT_KEY_FMT) and R.Contains('"anchor"') and R.Contains(MAS) and R.Contains('"newtext"') and
    (Crudo(Unit_) = Antes), Copy(R, 1, 400));
  var NOR := TrozosDeFormato(SF_TAMBIEN_SOBRAN_FMT)[0];
  R := ElTexto(Llama('delphi_list', ['root', Jaula, 'dirs', True, 'pattern', '*.pas', 'hash', True]));
  Check('H2 delphi_list dirs=true con pattern y hash: los dos que no van, de una vez (ROJO antes: solo uno)', Rechazado(R) and
    R.Contains(NOR) and R.Contains('"pattern"') and R.Contains('"hash"'), Copy(R, 1, 400));
  R := ElTexto(Llama('delphi_list', ['root', Jaula, 'dirs', True, 'hash', True]));
  Check('H3 control: uno solo que no va, la negativa de siempre sin el fragmento', Rechazado(R) and R.Contains('"hash"') and
    not R.Contains(NOR), Copy(R, 1, 400));
end;

initialization
  Apunta('sys015_todos_1293', 'SYS-015 nombra todos los desconocidos 1.29.3 (D3)', TSys015Todos1293);

end.
