unit Bat.UnidadesDelIde135;

{ 1.35 (W12, informe de campo de fable, 18-dic-2026): las unidades que el IDE pone en el uses de la INTERFAZ al
  guardar un form son las de la CADENA de la clase de cada componente, y las pone sin mirar la implementacion.

  MEDIDO CON EL JUEZ (David en el IDE, 18-dic-2026 09:34, test-mcp-server\vivo135uses): un form FMX con un
  TFDMemTable, un TButton, un TEdit, un TListBox y un TMemo puestos por insert, y Data.DB en el uses de la
  implementacion. Al guardarlo, el IDE anadio a la interfaz Data.DB, FireDAC.Comp.DataSet, FMX.ScrollBox, FMX.Layouts y
  FMX.Controls.Presentation, las unidades de sus clases madre, y el build dio E2004 en Data.DB. Lo predicho antes de
  guardar y lo que salio, exacto. El informe: lint CLEAN y, tras guardar en el IDE, el proyecto no compilaba.

    U1 insert de esos cinco en un form FMX nuevo: las cinco en el uses de la interfaz, y compila (ROJO contra c50fd3a0:
       solo la unidad de cada clase y las de sus editores)
    U2 con Data.DB en la implementacion ANTES del insert: pasa a la interfaz con DSGN-272, sale de la implementacion, y
       el proyecto compila (ROJO: se decia y se quedaba)
    U3 check-binding con una de ellas quitada de la interfaz: unitsTheIdeAdds la nombra y clean sigue true (compila
       igual)
    U4 ...y con ella en la implementacion: unitsTheIdeRedeclares la nombra y clean=false (ROJO: clean true)
    U5 adduses SIN section en la unidad del form: la que el form pide, a la interfaz con USES-029, y la que no, a la
       implementacion en la misma llamada (ROJO: las dos a la implementacion); una sola que no pide, a la
       implementacion y sin USES-029; con section=implementation, donde se dice (guardas, regla 7)
    U6 VCL: insert de un TDBGrid pone Vcl.Grids, la de su TCustomGrid (la misma regla en el otro marco)
    U7 (guarda, regla 7) un uses de la interfaz partido en ramas ($IFDEF): el insert de un TButton con FMX.StdCtrls ya
       puesta se escribe igual, con DSGN-271 por las de su cadena (ni niega ni las mete)
    U8 (guarda, regla 7: el nucleo de removeuses es ahora compartido) removeuses de dos, una que no esta: quita la que
       esta y dice la otra
    U9 (revisor de correccion de la 1.35) adduses SIN section que mezcla una que el form pide y otra que no, con el
       uses de la implementacion partido por un ($IFDEF) (USES-030, una unidad por rama): TODO O NADA, la llamada falla al
       principio y la unidad queda byte a byte como estaba (ROJO: la interfaz se quedaba escrita y la respuesta, que
       empezaba por USES-029, no era un fallo)

  De tests\python\test_unidades_del_ide_135.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TUnidadesDelIde135 = class(TPrueba)
  strict private
    function D(const Kw: array of const): string;
    function E(const Kw: array of const): string;
    function UsesDe(const Pas: string; const Sec: string): TArray<string>;
    function Tiene(const LaLista: TArray<string>; const Unidad: string): Boolean;
    procedure Proyecto(out ASale1: string; out ASale2: string; out ASale3: string; const Kind: string; const Nombre: string; const SubLeido: string);
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TUnidadesDelIde135.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TUnidadesDelIde135.D(const Kw: array of const): string;
begin
  Result := Llama('delphi_designer', Kw, 300);
end;

function TUnidadesDelIde135.E(const Kw: array of const): string;
begin
  Result := Llama('delphi_edit', Kw, 120);
end;

{ Las unidades del uses de la seccion sec ('interface' o 'implementation') de pas, sin directivas. }
function TUnidadesDelIde135.UsesDe(const Pas: string; const Sec: string): TArray<string>;
begin
  var Txt := TalCual(Pas);
  var M := TRegEx.Match(Txt, '^\s*' + Sec + '\b', [roMultiLine, roIgnoreCase]);
  if not M.Success then
    Exit(nil);
  var Resto := Txt.Substring(M.Index - 1 + M.Length);
  if Sec = 'interface' then
  begin
    var F := TRegEx.Match(Resto, '^\s*implementation\b', [roMultiLine, roIgnoreCase]);
    if F.Success then
      Resto := Copy(Resto, 1, F.Index - 1)
    else
      Resto := Resto;
  end;
  var U := TRegEx.Match(Resto, '^\s*uses\b(.*?);', [roMultiLine, roSingleLine, roIgnoreCase]);
  if not U.Success then
    Exit(nil);
  var Cuerpo := TRegEx.Replace(U.Groups[1].Value, '\{[^}]*\}', '');
  Result := Cada(LosQue(Cuerpo.Split([',']), function(const XLeido: string): Boolean
begin
  Result := (XLeido.Trim <> '');
end), function(XLeido: string): string
begin
  Result := XLeido.Trim;
end);
end;

function TUnidadesDelIde135.Tiene(const LaLista: TArray<string>; const Unidad: string): Boolean;
begin
  Result := MatchStr(Unidad.ToLower, Cada(LaLista, function(XLeido: string): string
begin
  Result := XLeido.ToLower;
end));
end;

procedure TUnidadesDelIde135.Proyecto(out ASale1: string; out ASale2: string; out ASale3: string; const Kind: string; const Nombre: string; const SubLeido: string);
begin
  Llama('delphi_create', ['kind', Kind, 'name', Nombre, 'dir', Jaula + '\' + SubLeido]);
  var Ext := IfThen((Kind = 'project-fmx'), '.fmx', '.dfm');
  var F := Ficheros(Jaula + '\' + SubLeido, '*' + Ext)[0];
  ASale1 := F;
  ASale2 := F.Substring(0, Length(F) - 4) + '.pas';
  ASale3 := Jaula + '\' + SubLeido + '\' + Nombre + '.dproj';
end;

procedure TUnidadesDelIde135.Mide;
begin
  for var Sub in ['fmx', 'fmx2', 'vcl', 'ramas', 'todo'] do
    CreaCarpeta(Jaula + '\' + Sub);
  var SRV_ := Base + '\srv';
  Arranca([], 300);
  // lo que el IDE anadio al guardar (medido): las unidades de las clases madre de los cinco
  var DELIDE: TArray<string> := ['Data.DB', 'FireDAC.Comp.DataSet', 'FMX.ScrollBox', 'FMX.Layouts',
    'FMX.Controls.Presentation'];
  var Cinco: TArray<string> := [Junta(['TFDMemTable', 'Tabla']), Junta(['TButton', 'Boton']), Junta(['TEdit', 'Entrada']),
    Junta(['TListBox', 'Lista']), Junta(['TMemo', 'Nota'])];
  for var Fw in ['vcl', 'fmx'] do
  begin
    var RLeido := EsperaTabla(Srv, Fw);
    Check(Format('fixture: tabla del disenador %s lista', [Fw]), TablaLista(RLeido), Copy(RLeido, 1, 200));
  end;
  // U1
  var F_2: string;
  var P: string;
  var Dproj: string;
  Proyecto(F_2, P, Dproj, 'project-fmx', 'Uf', 'fmx');
  var R := D(['command', 'insert', 'path', F_2, 'items', Lista([Obj(['classname', 'TFDMemTable', 'component', 'Tabla']), Obj(['classname', 'TButton', 'component', 'Boton']),
    Obj(['classname', 'TEdit', 'component', 'Entrada']), Obj(['classname', 'TListBox', 'component', 'Lista']),
    Obj(['classname', 'TMemo', 'component', 'Nota'])])]);
  var Faltan := LosQue(DELIDE, function(const U: string): Boolean
begin
  Result := not Tiene(UsesDe(P, 'interface'), U);
end);
  var Errores: string;
  var Ok := Construye(Srv, Dproj, Errores);
  Check('U1 insert de un TFDMemTable, un TButton, un TEdit, un TListBox y un TMemo: las cinco unidades de sus clases ' +
      'madre que el IDE anade al guardar estan en el uses de la interfaz, y compila (ROJO contra c50fd3a0)', not Fallo(R) and
    (Faltan = nil) and Ok, Dice([Copy(R, 1, 300), Junta(Faltan), Errores]));
  // U2
  var F2: string;
  var P2: string;
  var Dproj2: string;
  Proyecto(F2, P2, Dproj2, 'project-fmx', 'Uf2', 'fmx2');
  var R0 := E(['path', P2, 'adduses', 'Data.DB', 'section', 'implementation']);
  R := D(['command', 'insert', 'path', F2, 'classname', 'TFDMemTable', 'component', 'Tabla']);
  Ok := Construye(Srv, Dproj2, Errores);
  Check('U2 con Data.DB en la implementacion antes del insert de un TFDMemTable: pasa a la interfaz (DSGN-272), sale de ' +
      'la implementacion y el proyecto compila (ROJO: se decia y se quedaba)', not Fallo(R0) and not Fallo(R) and
    Es(R, SN_DESIGNER_USES_MOVIDA_FMT) and Tiene(UsesDe(P2, 'interface'), 'Data.DB') and
    not Tiene(UsesDe(P2, 'implementation'), 'Data.DB') and Ok,
    Dice([Copy(R0, 1, 200), Copy(R, 1, 400), Junta(UsesDe(P2, 'implementation')), Errores]));
  // U3
  R0 := E(['path', P, 'removeuses', 'FMX.Controls.Presentation', 'section', 'interface']);
  var Cb := TJson.De(D(['command', 'check-binding', 'path', F_2]));
  var Nombrada := LosQue(Cb['unitsTheIdeAdds'].Textos, function(const XLeido: string): Boolean
begin
  Result := XLeido.Contains('FMX.Controls.Presentation');
end);
  Check('U3 check-binding sin FMX.Controls.Presentation en la interfaz: unitsTheIdeAdds la nombra y clean sigue true ' +
      '(compila igual)', not Fallo(R0) and (Nombrada <> nil) and Cb['clean'].Si and not (Cb['unitsTheIdeRedeclares'].Algo),
    Dice([Copy(R0, 1, 200), Copy(Cb.Txt, 1, 600)]));
  // U4
  R0 := E(['path', P, 'adduses', 'FMX.Controls.Presentation', 'section', 'implementation']);
  Cb := TJson.De(D(['command', 'check-binding', 'path', F_2]));
  Nombrada := LosQue(Cb['unitsTheIdeRedeclares'].Textos, function(const XLeido: string): Boolean
begin
  Result := XLeido.Contains('FMX.Controls.Presentation');
end);
  var Lint := D(['command', 'lint', 'path', F_2]);
  Check('U4 ...y con ella en la implementacion: unitsTheIdeRedeclares la nombra (E2004 desde que el IDE guarde) y ' +
      'clean=false; el lint del form lo dice tambien (ROJO: clean true)', not Fallo(R0) and (Nombrada <> nil) and
    Cb['clean'].No and Lint.Contains('FMX.Controls.Presentation'),
    Dice([Copy(R0, 1, 200), Copy(Cb.Txt, 1, 600), Copy(Lint, 1, 300)]));
  // U5
  R0 := E(['path', P, 'removeuses', 'FMX.Controls.Presentation', 'section', 'implementation']);
  R := E(['path', P, 'adduses', 'FMX.Controls.Presentation;System.Hash']);
  var Mezcla := not Fallo(R0) and not Fallo(R) and Es(R, SN_ADDUSES_LAS_PIDE_EL_FORM_FMT) and
    Tiene(UsesDe(P, 'interface'), 'FMX.Controls.Presentation') and Tiene(UsesDe(P, 'implementation'), 'System.Hash') and
    not Tiene(UsesDe(P, 'implementation'), 'FMX.Controls.Presentation');
  var R2 := E(['path', P, 'adduses', 'System.JSON']);
  var R3 := E(['path', P, 'adduses', 'System.Math', 'section', 'implementation']);
  var Guardas := not Fallo(R2) and not Es(R2, SN_ADDUSES_LAS_PIDE_EL_FORM_FMT) and
    Tiene(UsesDe(P, 'implementation'), 'System.JSON') and not Fallo(R3) and Tiene(UsesDe(P, 'implementation'), 'System.Math');
  Check('U5 adduses SIN section en la unidad del form: la que el form pide (FMX.Controls.Presentation) a la interfaz ' +
      'con USES-029 y la que no (System.Hash) a la implementacion, en la misma llamada (ROJO: las dos a la ' +
      'implementacion); una sola que no pide, a la implementacion sin USES-029; con section, donde se dice', Mezcla and
    Guardas, Dice([Copy(R, 1, 500), Copy(R2, 1, 200), Copy(R3, 1, 200), Junta(UsesDe(P, 'interface')),
    Junta(UsesDe(P, 'implementation'))]));
  // U6
  var FV: string;
  var PV: string;
  var Nada2: string;
  Proyecto(FV, PV, Nada2, 'project-vcl', 'Uv', 'vcl');
  R := D(['command', 'insert', 'path', FV, 'classname', 'TDBGrid', 'component', 'Rejilla']);
  Check('U6 VCL: insert de un TDBGrid pone Vcl.Grids (la unidad de su TCustomGrid) y Vcl.DBGrids en la interfaz',
    not Fallo(R) and Tiene(UsesDe(PV, 'interface'), 'Vcl.Grids') and Tiene(UsesDe(PV, 'interface'), 'Vcl.DBGrids'),
    Dice([Copy(R, 1, 300), Junta(UsesDe(PV, 'interface'))]));
  // U7
  var FR: string;
  var PR: string;
  Proyecto(FR, PR, Nada2, 'project-fmx', 'Ur', 'ramas');
  var Ultima := LosQue(Lineas(TalCual(PR)), function(const Ln: string): Boolean
begin
  Result := Ln.Trim.StartsWith('FMX.Types,');
end);
  R0 := E(['path', PR, 'old', (if (Ultima <> nil) then Ultima[0].Trim else 'NO HAY'), 'new',
    '  FMX.Types, FMX.Controls, FMX.Forms, FMX.Graphics, FMX.Dialogs, FMX.StdCtrls'#10'  {$IFDEF DEBUG}, ' +
        'System.Diagnostics;{$ELSE};{$ENDIF}']);
  R := D(['command', 'insert', 'path', FR, 'classname', 'TButton', 'component', 'Boton']);
  Check('U7 (guarda) un uses de la interfaz partido en ramas {$IFDEF} con FMX.StdCtrls: el insert de un TButton se ' +
      'escribe igual, con DSGN-271 por las de su cadena, que no entran', not Fallo(R0) and not Fallo(R) and
    TalCual(FR).Contains('object Boton: TButton') and Es(R, SN_DESIGNER_UNIDADES_DE_LA_CADENA_FUERA_FMT) and
    not TalCual(PR).Contains('FMX.Controls.Presentation'), Dice([Copy(R0, 1, 300), Copy(R, 1, 500)]));
  // U8
  R := E(['path', P, 'removeuses', 'System.Variants;NoEstaEnElUses', 'section', 'interface']);
  Check('U8 (guarda) removeuses de dos, una que no esta: quita la que esta y dice la otra (el nucleo, compartido)',
    not Fallo(R) and Es(R, SN_REMOVEUSES_REMOVED_FMT) and R.Contains('NoEstaEnElUses') and
    not Tiene(UsesDe(P, 'interface'), 'System.Variants'), Copy(R, 1, 400));
  // U9
  var F9: string;
  var P9: string;
  Proyecto(F9, P9, Nada2, 'project-vcl', 'Ut', 'todo');
  R0 := D(['command', 'insert', 'path', F9, 'classname', 'TButton', 'component', 'Boton']);
  var R1 := E(['path', P9, 'removeuses', 'Vcl.StdCtrls', 'section', 'interface']);
  R2 := E(['path', P9, 'old', 'implementation', 'new', '''
    implementation

    uses
      {$IFDEF DEBUG}System.Math{$ELSE}System.Types{$ENDIF};
    ''']);
  var Antes := Crudo(P9);
  R := E(['path', P9, 'adduses', 'Vcl.StdCtrls;System.Hash']);
  Check('U9 adduses sin section que mezcla (Vcl.StdCtrls la pide el form, System.Hash no) con un {$IFDEF} en el uses de ' +
      'la implementacion: falla (USES-030 desde la 1.38) y la unidad queda como estaba (ROJO: la interfaz se quedaba ' +
      'escrita y la respuesta no era un fallo)', not Fallo(R0) and not Fallo(R1) and not Fallo(R2) and Fallo(R) and
    Abre(R, SR_USES_ENTRADA_EN_RAMAS_FMT) and (Crudo(P9) = Antes),
    Dice([Copy(R0, 1, 150), Copy(R1, 1, 150), Copy(R2, 1, 150), Copy(R, 1, 400)]));
end;

initialization
  Apunta('unidades_del_ide_135', '1.35: las unidades que el IDE pone en la interfaz al guardar un form (W12)',
    TUnidadesDelIde135);

end.
