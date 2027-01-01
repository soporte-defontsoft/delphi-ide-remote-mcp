unit Bat.FragmentoSalto130;

{ 1.30.0, de la sesion de Opus en la VM (30-nov-2026): dos fricciones de edicion.

  FRAGMENTO CON SALTO. Un Pendientes.md con filas de tabla de miles de caracteres: para anadir una linea
  detras de una de ellas el ancla de linea entera es inmanejable, y el modo fragment negaba un salto en "new"
  (EDIT-004, cinco veces); acabo editandolo con su Edit local. Ahora "new" puede partir la linea; "fragment"
  sigue siendo de UNA linea. Las cuatro puertas del modo (Lsp.Patch.FragmentoALinea): delphi_textedit,
  delphi_edit, las tandas y el stage de delphi_changeset.
    R1 textedit: una linea nueva detras de la fila larga; CRLF, y el resto del fichero byte a byte
    R2 delphi_edit en un .pas CP1252: la linea partida, acentos y codificacion intactos
    R3 tanda: la entrada fragment anade dos lineas y la siguiente cae en su sitio
    R4 changeset: stage + preview + commit
    R5 control: un salto en "fragment" sigue siendo EDIT-004, nada escrito

  UNA LINEA CON SU SALTO. Copiar la linea de delphi_read con su salto final daba EDIT-013 ("send it as it
  is") a dos agentes (29 y 30-nov). Ahora es esa linea, si hay algo que poner (o delete):
    E1 textedit old "X" + LF, new "Y": cambiada
    E2 delphi_edit old "X" + CRLF, new "Y" + LF: cambiada
    E3 control: old "X" + LF con new vacio sigue siendo EDIT-013 con su pista de borrar (D12 de la 1.29.3)
    E4 tanda: una entrada con old "X" + LF
    E5 changeset: stage de old "X" + LF
    E6 old "X" + LF con toline: el rango desde X
    E7 control: un bloque de verdad con toline sigue siendo EDIT-020

  De tests\python\test_fragmento_salto_130.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  PAS_TXT = 'unit Legado;'#13#10#13#10'interface'#13#10#13#10'const'#13#10'  AVISO = ''Atención: el camión lleva 68 ' +
      'cajas'';'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10;
  NOTA_TXT = 'uno'#13#10'dos'#13#10'tres'#13#10'cuatro'#13#10;

type
  TFragmentoSalto130 = class(TPrueba)
  strict private
    function Fichero(const Nombre: string; const ElTexto: string; const Cod: string = 'utf-8'): string;
    function LeeUno(const Ruta: string; const Cod: string = 'utf-8'): string;
  public
    procedure Mide; override;
  end;

function TFragmentoSalto130.Fichero(const Nombre: string; const ElTexto: string; const Cod: string = 'utf-8'): string;
begin
  var Ruta := Jaula + '\' + Nombre;
  EscribeCrudo(Ruta, Codifica(ElTexto, Cod));
  Result := Ruta;
end;

function TFragmentoSalto130.LeeUno(const Ruta: string; const Cod: string = 'utf-8'): string;
begin
  Result := Descodifica(Crudo(Ruta), Cod);
end;

procedure TFragmentoSalto130.Mide;
begin
  var Fila := '| Pendiente | ' + DupeString('texto largo de la fila ', 120) + 'fin de la fila |';
  var MDTXT := '# Pendientes'#13#10#13#10'| Que | Detalle |'#13#10'|---|---|'#13#10 + Fila + #13#10'| Otra | corta |'#13#10;
  Arranca([], 60);
  // fragmento con salto
  var Md := Fichero('R1.md', MDTXT);
  var R := Llama('delphi_textedit', ['path', Md, 'fragment', 'fin de la fila |', 'new',
    'fin de la fila |'#10'| Nueva | detras |', 'atline', 5]);
  Check('R1 textedit: una linea nueva detras de la fila larga, CRLF y lo demas igual. ROJO antes: EDIT-004',
    LeeUno(Md) = MDTXT.Replace(Fila + #13#10, Fila + #13#10'| Nueva | detras |'#13#10),
    Dice([Copy(R, 1, 200), Cola(LeeUno(Md), 80)]));
  var Pas := Fichero('Legado.pas', PAS_TXT, 'cp1252');
  R := Llama('delphi_edit', ['path', Pas, 'fragment', 'lleva 68 cajas'';', 'new', 'lleva 68 cajas'';'#10'  OTRO = ''señal'';',
    'atline', 6]);
  Check('R2 delphi_edit en un .pas CP1252: la linea partida, acentos y codificacion intactos',
    LeeUno(Pas, 'cp1252') = PAS_TXT.Replace('cajas'';'#13#10, 'cajas'';'#13#10'  OTRO = ''señal'';'#13#10),
    Dice([Copy(R, 1, 200), LeeUno(Pas, 'cp1252')]));
  Md := Fichero('R3.md', MDTXT);
  R := Llama('delphi_textedit', ['path', Md, 'edits',
    Lista([Obj(['fragment', 'fin de la fila |', 'new', 'fin de la fila |'#10'| Nueva | 1 |'#10'| Nueva | 2 |', 'atline', 5]),
    Obj(['old', '| Otra | corta |', 'new', '| Otra | cambiada |'])])]);
  Check('R3 tanda: la entrada fragment anade dos lineas y la siguiente cae en su sitio',
    LeeUno(Md) = MDTXT.Replace(Fila + #13#10'| Otra | corta |', Fila +
    #13#10'| Nueva | 1 |'#13#10'| Nueva | 2 |'#13#10'| Otra | cambiada |'), Dice([Copy(R, 1, 300), Cola(LeeUno(Md), 80)]));
  Md := Fichero('R4.md', MDTXT);
  var Cid := IdDeChangeset(Llama('delphi_changeset', ['command', 'begin']));
  var St := Llama('delphi_changeset', ['command', 'stage', 'id', Cid, 'kind', 'edit', 'path', Md, 'fragment',
    'fin de la fila |', 'new', 'fin de la fila |'#10'| Cs | 1 |', 'atline', 5]);
  Llama('delphi_changeset', ['command', 'preview', 'id', Cid]);
  var Cm := Llama('delphi_changeset', ['command', 'commit', 'id', Cid]);
  Check('R4 changeset: el fragmento con salto se apunta, se ensaya y se escribe', Es(Cm, SN_CHANGESET_COMMITTED_FMT) and
    (LeeUno(Md) = MDTXT.Replace(Fila + #13#10, Fila + #13#10'| Cs | 1 |'#13#10)), Dice([Copy(St, 1, 200), Copy(Cm, 1, 200)]));
  Md := Fichero('R5.md', MDTXT);
  R := Llama('delphi_textedit', ['path', Md, 'fragment', 'la fila |'#13#10'| Otra', 'new', 'x', 'atline', 5]);
  Check('R5 control: un salto en "fragment" sigue siendo EDIT-004, nada escrito', Rechazado(R) and
    Es(R, SR_FRAG_MULTILINE) and (LeeUno(Md) = MDTXT), Copy(R, 1, 200));
  // una linea con su salto final
  var Nota := Fichero('E1.txt', NOTA_TXT);
  R := Llama('delphi_textedit', ['path', Nota, 'old', 'dos'#10, 'new', 'DOS']);
  Check('E1 textedit old con su salto final: la linea cambia. ROJO antes: EDIT-013',
    LeeUno(Nota) = NOTA_TXT.Replace('dos'#13#10, 'DOS'#13#10), Dice([Copy(R, 1, 200), LeeUno(Nota)]));
  Pas := Fichero('E2.pas', PAS_TXT, 'cp1252');
  R := Llama('delphi_edit', ['path', Pas, 'old', 'const'#13#10, 'new', 'const // las de siempre'#10]);
  Check('E2 delphi_edit old con CRLF final y new con LF final: la linea cambia, CP1252 intacto',
    LeeUno(Pas, 'cp1252') = PAS_TXT.Replace('const'#13#10, 'const // las de siempre'#13#10),
    Dice([Copy(R, 1, 200), LeeUno(Pas, 'cp1252')]));
  Nota := Fichero('E3.txt', NOTA_TXT);
  R := Llama('delphi_textedit', ['path', Nota, 'old', 'dos'#10, 'new', '']);
  Check('E3 control: con new vacio sigue siendo EDIT-013 con la pista de borrar, nada escrito', Rechazado(R) and
    Es(R, SR_PATCH_BLOCK_SHORT) and R.Contains(SF_PATCH_BLOCK_SHORT_QUITAR) and (LeeUno(Nota) = NOTA_TXT), Copy(R, 1, 300));
  Nota := Fichero('E4.txt', NOTA_TXT);
  R := Llama('delphi_textedit', ['path', Nota, 'edits',
    Lista([Obj(['old', 'tres'#10, 'new', 'TRES']), Obj(['old', 'uno', 'new', 'UNO'])])]);
  Check('E4 tanda: una entrada con old y su salto final',
    LeeUno(Nota) = NOTA_TXT.Replace('tres', 'TRES').Replace('uno', 'UNO'), Dice([Copy(R, 1, 300), LeeUno(Nota)]));
  Nota := Fichero('E5.txt', NOTA_TXT);
  Cid := IdDeChangeset(Llama('delphi_changeset', ['command', 'begin']));
  St := Llama('delphi_changeset', ['command', 'stage', 'id', Cid, 'kind', 'edit', 'path', Nota, 'old', 'cuatro'#13#10, 'new',
    'CUATRO']);
  Llama('delphi_changeset', ['command', 'preview', 'id', Cid]);
  Cm := Llama('delphi_changeset', ['command', 'commit', 'id', Cid]);
  Check('E5 changeset: stage de una linea con su salto final', Es(Cm, SN_CHANGESET_COMMITTED_FMT) and
    (LeeUno(Nota) = NOTA_TXT.Replace('cuatro', 'CUATRO')), Dice([Copy(St, 1, 200), Copy(Cm, 1, 200)]));
  Nota := Fichero('E6.txt', NOTA_TXT);
  R := Llama('delphi_textedit', ['path', Nota, 'old', 'dos'#10, 'toline', 3, 'new', 'DOS-TRES']);
  Check('E6 old con su salto final y toline: el rango desde esa linea',
    LeeUno(Nota) = 'uno'#13#10'DOS-TRES'#13#10'cuatro'#13#10, Dice([Copy(R, 1, 300), LeeUno(Nota)]));
  Nota := Fichero('E7.txt', NOTA_TXT);
  R := Llama('delphi_textedit', ['path', Nota, 'old', 'dos'#10'tres', 'toline', 4, 'new', 'x']);
  Check('E7 control: un bloque de verdad con toline sigue siendo EDIT-020, nada escrito', Rechazado(R) and
    Es(R, SR_RANGE_WITH_BLOCK) and (LeeUno(Nota) = NOTA_TXT), Copy(R, 1, 200));
end;

initialization
  Apunta('fragmento_salto_130', 'fragmento con salto y una linea con su salto final (1.30)', TFragmentoSalto130);

end.
