unit Bat.Round49;

{ Round 49: el MODO FRAGMENTO de las tools de edicion.

  El ancla de linea completa es la regla de la casa: existe para que nadie edite
  de memoria. Pero un parrafo de README es UNA linea de 600 caracteres, y cambiar
  "68" por "69" obligaba a pegarla entera byte a byte. El fragmento no relaja la
  regla: "atline" es obligatorio y el trozo tiene que salir UNA vez en esa linea;
  un unico resolvedor (Lsp.Patch.FragmentoALinea) lo convierte en un ancla de
  linea completa y el motor de siempre vuelve a casarla antes de escribir.

  Se miden las CUATRO puertas por las que entra una edicion - delphi_textedit,
  delphi_edit, las tandas ("edits") y el stage de delphi_changeset - porque el
  fallo repetido de este repo es arreglar una gemela y dejar la otra.

  De tests\python\test_round49.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  TOK = 'r49';

type
  TRound49 = class(TPrueba)
  strict private
    Ajeno: string;
    Larga_: string;
    MD: string;
    PAS: string;
    procedure Planta;
  public
    procedure Mide; override;
  end;

procedure TRound49.Planta;
begin
  // utf-8 sin BOM, CRLF, con una linea sangrada: el resto de la linea y del fichero tiene que quedar byte a byte.
  EscribeCrudo(MD, AUtf8(Format('# Prueba'#13#10#13#10'%s'#13#10#13#10'  - sangrada: version 1.0.14-beta aqui'#13#10,
    [Larga_])));
  // CP1252 de verdad: aqui es donde una edicion descuidada destruye acentos.
  EscribeCrudo(PAS, AAnsi('unit Legado;'#13#10#13#10'interface'#13#10#13#10'const'#13#10'  AVISO = ''Atención: el ' +
      'camión lleva 68 cajas'';'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10));
  EscribeCrudo(Ajeno, 'clave=SECRETO-DE-OTRO'#13#10);
end;

procedure TRound49.Mide;
begin
  var Exedir := Base + '\srv';
  var Fuera := Base + '\fuera';
  for var D in [Exedir, Jaula, Fuera] do
    CreaCarpeta(D);
  var Port := PuertoLibre;
  EscribeDos(Exedir + '\settings.ini', string.Join(#10,
    ['[Server]', 'BindIP=127.0.0.1', '', '[Workspace.R49]', Format('Token=%s', [TOK]), Format('Roots=%s', [Jaula]), '']));
  // espera a que ESCUCHE (antes un sleep fijo de 3 s)
  ArrancaHttp(Port, nil);
  // sin texto, el mensaje entero en JSON: es lo que ensena el detalle de un FAIL
  Cliente(Port, TOK);
  Larga_ := 'La suite tiene 68 baterias y 1570 checks; de las 68, ninguna falla. ' + DupeString('Relleno ', 60) +
    'camión y señal.';
  MD := Jaula + '\LEEME.md';
  PAS := Jaula + '\Legado.pas';
  Ajeno := Fuera + '\Secreto.md';
  Planta;
  var Antes := Crudo(MD);
  // rechazos
  var R := Llama('delphi_textedit', ['path', MD, 'fragment', '68', 'new', '69', 'atline', 3]);
  Check('F1 un trozo que sale DOS veces en la linea se rechaza, no se adivina', Rechazado(R) and Es(R, SR_FRAG_SEVERAL_FMT),
    Copy(R, 1, 200));
  R := Llama('delphi_textedit', ['path', MD, 'fragment', '1570', 'new', '1575']);
  Check('F2 sin atline se rechaza: un fragmento nunca se busca por el fichero', Rechazado(R) and
    Es(R, SR_FRAG_NEEDS_ATLINE) and R.Contains('atline'), Copy(R, 1, 200));
  R := Llama('delphi_textedit', ['path', MD, 'fragment', 'CAMIÓN', 'new', 'tren', 'atline', 3]);
  Check('F3 distingue mayusculas, y el rechazo ensena la linea real', Rechazado(R) and Es(R, SR_FRAG_NOTFOUND_FMT) and
    R.Contains('3|'), Copy(R, 1, 200));
  R := Llama('delphi_textedit', ['path', MD, 'fragment', '1570', 'new', '1575', 'atline', 3, 'old', '# Prueba']);
  Check('F4 fragment + old: dos formas de decir donde, se rechaza', Rechazado(R) and Es(R, SR_FRAG_MIXED_FMT) and
    R.Contains('"old"'), Copy(R, 1, 200));
  // (un salto en "new" SI vale desde la 1.30: parte la linea - test_fragmento_salto_130)
  R := Llama('delphi_textedit', ['path', MD, 'fragment', '1570 checks;'#10'de', 'new', 'a', 'atline', 3]);
  Check('F5 un salto de linea en "fragment" se rechaza en este modo', Rechazado(R) and Es(R, SR_FRAG_MULTILINE),
    Copy(R, 1, 200));
  R := Llama('delphi_textedit', ['path', MD, 'fragment', '1570', 'new', '1575', 'atline', 99]);
  Check('F6 atline mas alla del final se rechaza', Rechazado(R) and Es(R, SR_FRAG_BEYOND_FMT) and R.Contains('99'),
    Copy(R, 1, 200));
  Check('F7 ...y tras seis rechazos el fichero sigue byte a byte', Crudo(MD) = Antes);
  R := Llama('delphi_textedit', ['path', Ajeno, 'fragment', 'SECRETO', 'new', 'x', 'atline', 1]);
  // la negativa de la JAULA (un timeout o cualquier error tampoco ensenaban la linea; revisor de baterias, 18-oct-2026)
  Check('F8 fuera de la jaula: ni se escribe ni el rechazo ensena la linea', Es(R, SR_JAIL_FMT) and
    not R.Contains('SECRETO-DE-OTRO') and (Crudo(Ajeno) = 'clave=SECRETO-DE-OTRO'#13#10), Copy(R, 1, 200));
  // delphi_textedit
  R := Llama('delphi_textedit', ['path', MD, 'fragment', '1570', 'new', '1575', 'atline', 3]);
  var Esperado := Antes.Replace('1570', '1575');
  Check('T1 delphi_textedit cambia SOLO el trozo: el resto, byte a byte', Abre(R, SK_TEXT_OK_LINEA_FMT) and
    (Crudo(MD) = Esperado), Copy(R, 1, 200));
  R := Llama('delphi_textedit', ['path', MD, 'fragment', '1.0.14', 'new', '1.0.15', 'atline', 5]);
  Esperado := Esperado.Replace('1.0.14', '1.0.15');
  Check('T2 ...y en una linea sangrada la sangria no se toca', Crudo(MD) = Esperado, Copy(R, 1, 200));
  R := Llama('delphi_textedit', ['path', MD, 'fragment', ' y señal', 'new', '', 'atline', 3]);
  Esperado := Esperado.Replace(AUtf8(' y señal'), '');
  Check('T3 new vacio quita el trozo (acentos utf-8 intactos alrededor)', Crudo(MD) = Esperado, Copy(R, 1, 200));
  // tanda
  Planta;
  R := Llama('delphi_textedit', ['path', MD, 'edits',
    EnJson(Lista([Obj(['fragment', '68 baterias', 'new', '69 baterias', 'atline', 3]),
    Obj(['fragment', 'de las 68', 'new', 'de las 69', 'atline', 3]),
    Obj(['fragment', '1.0.14', 'new', '1.0.15', 'atline', 5])]))]);
  Esperado := Antes.Replace('68', '69').Replace('1.0.14', '1.0.15');
  Check('B1 tanda: dos trozos de la MISMA linea en orden, y otro mas abajo', Abre(R, SN_PATCH_EDITS_OK_FMT) and
    (Crudo(MD) = Esperado), Copy(R, 1, 240));
  Planta;
  R := Llama('delphi_textedit', ['path', MD, 'edits',
    EnJson(Lista([Obj(['fragment', '1570', 'new', '1575', 'atline', 3]),
    Obj(['fragment', 'no-esta', 'new', 'x', 'atline', 3])]))]);
  Check('B2 tanda: si una falla, todo o nada - el fichero vuelve byte a byte', Es(R, SR_PATCH_EDITS_ROLLED_FMT) and
    (Crudo(MD) = Antes), Copy(R, 1, 240));
  R := Llama('delphi_textedit', ['path', MD, 'edits',
    EnJson(Lista([Obj(['fragment', '1570', 'new', '1575', 'atline', 3, 'delete', True])]))]);
  Check('B3 tanda: fragment + delete se rechaza', Es(R, SR_PATCH_EDITS_ROLLED_FMT) and R.Contains('"delete"') and
    (Crudo(MD) = Antes), Copy(R, 1, 240));
  // delphi_edit
  var Pas0 := Crudo(PAS);
  R := Llama('delphi_edit', ['path', PAS, 'fragment', '68', 'new', '69', 'atline', 6]);
  Check('E1 delphi_edit: el trozo cambia y el CP1252 sigue siendo CP1252', Abre(R, SK_EDIT_ESCRITO_EN_FMT) and
    (Crudo(PAS) = Pas0.Replace('68', '69')), Copy(R, 1, 240));
  R := Llama('delphi_edit', ['path', PAS, 'fragment', 'camión', 'new', 'camión grande', 'atline', 6]);
  Check1252('E2 ...tambien cuando el trozo LLEVA el acento (un byte, no dos)',
    Crudo(PAS) = Pas0.Replace('68', '69').Replace(AAnsi('camión'), AAnsi('camión grande')), Copy(R, 1, 240));
  // (revisor de baterias, 18-oct-2026) la TANDA de la gemela: B1/B2 solo se median en delphi_textedit, y la de delphi_edit (un
  // .pas en CP1252) no
  var Pas1 := Crudo(PAS);
  R := Llama('delphi_edit', ['path', PAS, 'edits',
    EnJson(Lista([Obj(['fragment', '69', 'new', '70', 'atline', 6]),
    Obj(['fragment', 'camión grande', 'new', 'camión', 'atline', 6])]))]);
  Check1252('E2b tanda de delphi_edit: dos trozos de la MISMA linea en orden, el CP1252 intacto',
    Abre(R, SN_PATCH_EDITS_OK_FMT) and (Crudo(PAS) = Pas1.Replace('69', '70').Replace(AAnsi('camión grande'),
    AAnsi('camión'))), Copy(R, 1, 240));
  var Pas2 := Crudo(PAS);
  R := Llama('delphi_edit', ['path', PAS, 'edits',
    EnJson(Lista([Obj(['fragment', '70', 'new', '71', 'atline', 6]), Obj(['fragment', 'no-esta', 'new', 'x', 'atline', 6])]))]);
  // (E2c parte de lo que dejo E2b: en otra ANSI fallaria ya el primer trozo)
  Check1252('E2c ...y si una falla, todo o nada: el .pas vuelve byte a byte', Es(R, SR_PATCH_EDITS_ROLLED_FMT) and
    (Crudo(PAS) = Pas2), Copy(R, 1, 240));
  // lo de abajo parte de E2
  EscribeCrudo(PAS, Pas1);
  R := Llama('delphi_edit', ['path', PAS, 'fragment', '69', 'new', '70', 'atline', 6, 'insert', 'rutina-global']);
  // desde la quinta revision lo dice la regla de los modos (EDIT-111), la misma para toda pareja de modos que no combinan
  Check('E3 fragment + insert se rechaza', Rechazado(R) and Es(R, SR_EDIT_MODOS_NO_COMBINAN_FMT), Copy(R, 1, 200));
  R := Llama('delphi_edit', ['path', MD, 'fragment', '1570', 'new', '1', 'atline', 3]);
  Check('E4 cada gemela sigue vigilando su extension (un .md no es de delphi_edit)', Rechazado(R) and
    Es(R, SR_EDIT_EXTENSION_SOPORTADA_ESTA_TOOL_FMT) and R.Contains('delphi_textedit'), Copy(R, 1, 200));
  // ...tambien en una TANDA cuya entrada es un BLOQUE: la rama de bloque no pasaba por la puerta de delphi_edit, escribia un
  // .md y un form que el parser del IDE no lee sin decir nada (medido el 10-oct-2026)
  var Nota := Jaula + '\NOTA.md';
  EscribeCrudo(Nota, 'uno'#13#10'dos'#13#10'tres'#13#10);
  R := Llama('delphi_edit', ['path', Nota, 'edits', EnJson(Lista([Obj(['old', 'uno'#13#10'dos', 'new', 'uno'#13#10'DOS'])]))]);
  Check('E5 tanda de delphi_edit con una entrada de bloque: un .md se niega igual (EDIT-032)', Rechazado(R) and
    Es(R, SR_EDIT_EXTENSION_SOPORTADA_ESTA_TOOL_FMT) and (Crudo(Nota) = 'uno'#13#10'dos'#13#10'tres'#13#10), Copy(R, 1, 200));
  var Fmx := Jaula + '\UTanda.fmx';
  EscribeCrudo(Fmx, 'object Form1: TForm1'#13#10'  Left = 0'#13#10'  Top = 0'#13#10'  Caption = ''F'''#13#10'end'#13#10);
  R := Llama('delphi_edit', ['path', Fmx, 'edits',
    EnJson(Lista([Obj(['old', '  Top = 0'#13#10'  Caption = ''F''', 'new',
    '  Top = 0'#13#10'  // y'#13#10'  Caption = ''F'''])]))]);
  // (B3 de la 1.28: lo que lo deja ilegible ya no se escribe - DSGN-124 y la tanda vuelve)
  Check('E6 ...y un form escrito por un bloque lo juzga el parser del IDE, como una linea: DSGN-124 y vuelve',
    Abre(R, SR_DSGN_PARSER_NO_ESCRIBE_FMT) and (Crudo(Fmx) = 'object Form1: TForm1'#13#10'  Left = 0'#13#10'  Top = ' +
        '0'#13#10'  Caption = ''F'''#13#10'end'#13#10), Copy(R, 1, 300));
  // changeset
  Planta;
  var Cs := Llama('delphi_changeset', ['command', 'begin']);
  // el id por su FORMA (hhnnss-secuencia-secreto), no por su sitio en la frase: split()[1] cogia la segunda palabra y la frase
  // cambio
  var Cid := IdDeChangeset(Cs);
  var S1 := Llama('delphi_changeset', ['command', 'stage', 'id', Cid, 'kind', 'edit', 'path', PAS, 'fragment', '68', 'new',
    '69', 'atline', 6]);
  var S2 := Llama('delphi_changeset', ['command', 'stage', 'id', Cid, 'kind', 'edit', 'path', MD, 'fragment', '1570', 'new',
    '1575', 'atline', 3]);
  var S3 := Llama('delphi_changeset', ['command', 'stage', 'id', Cid, 'kind', 'edit', 'path', MD, 'fragment', '68', 'new',
    '69', 'atline', 3]);
  Check('C1 changeset: el fragmento se resuelve al apuntar (stage)', Abre(S1, SN_CHANGESET_STAGED_FMT) and
    Abre(S2, SN_CHANGESET_STAGED_FMT), Copy(S1, 1, 120) + Copy(S2, 1, 120));
  Check('C2 ...y el ambiguo se rechaza AHI, no en el commit', Rechazado(S3) and Es(S3, SR_FRAG_SEVERAL_FMT), Copy(S3, 1, 200));
  var Pv := Llama('delphi_changeset', ['command', 'preview', 'id', Cid]);
  var Cm := Llama('delphi_changeset', ['command', 'commit', 'id', Cid]);
  Check('C3 preview limpio y commit: los dos ficheros, solo su trozo', Pv.Replace(' ', '').Contains('"unresolved":0') and
    Es(Cm, SN_CHANGESET_COMMITTED_FMT) and (Crudo(PAS) = Pas0.Replace('68', '69')) and
    (Crudo(MD) = Antes.Replace('1570', '1575')), Copy(Pv, 1, 160) + ' | ' + Copy(Cm, 1, 160));
  // La regla de siempre no se ha movido: un trozo en "old" NO es un ancla.
  R := Llama('delphi_textedit', ['path', MD, 'old', '1575', 'new', '1']);
  Check('Z1 el ancla de linea completa sigue intacta: un trozo en "old" se rechaza', Rechazado(R) and
    Es(R, SR_ANCLA_DENTRO_FMT), Copy(R, 1, 200));
end;

initialization
  Apunta('round49', 'test_round49', TRound49);

end.
