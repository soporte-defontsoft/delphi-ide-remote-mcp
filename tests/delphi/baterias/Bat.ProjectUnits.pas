unit Bat.ProjectUnits;

{ E2E battery for v0.42.0-beta - project units (the IDE's Add/Remove from
  project, done by the server so the agent never edits .dpr/.dproj by hand):

  - delphi_create kind=unit: .pas skeleton + uses of the .dpr + DCCReference;
  - delphi_create form-vcl now writes the <DCCReference> with Form/FormType;
  - delphi_config add-unit / remove-unit on an EXISTING .pas (idempotent,
    file stays on disk, view lists units);
  - delphi_delete and delphi_move of a unit, as an operator (V19 of 1.23): the
    file only - its designer, its header and the projects stay - and the note
    names what still points at it; fix-references re-points the entry (with
    its form, its trailing directive and its //), remove-unit drops it;
  - refusals: header/file mismatch, non-.pas, missing path, jail.
  Every structural step is proven by a real MSBuild build.

  De tests\python\test_project_units.py. }

interface

implementation

uses
  System.SysUtils, Lsp.Papelera, System.IOUtils, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TProjectUnits = class(TPrueba)
  strict private
    function Rd(const PLeido: string): string;
    procedure PonUses(const DprLeido: string; const Clausula: string);
    function EnLaPapelera(const DLeido: string): TArray<string>;
  public
    procedure Mide; override;
  end;

{ El fichero, que TIENE que existir: aqui casi todo lo que se mide es que algo NO esta ('UManual' not in rd(DPR)), y con mc.lee a secas (vacio si no existe) eso pasaba con el .dpr borrado (revision de la 1.13.0). }
function TProjectUnits.Rd(const PLeido: string): string;
begin
  if not Existe(PLeido) then
    Check('el fichero que se lee existe: ' + PLeido, False);
  Result := TalCual(PLeido);
end;

procedure TProjectUnits.PonUses(const DprLeido: string; const Clausula: string);
begin
  var D := Rd(DprLeido);
  var I := D.IndexOf('uses');
  EscribeCrudo(DprLeido, #$EF#$BB#$BF + AUtf8(Copy(D, 1, I) + Clausula + D.Substring(D.IndexOf(';', I) + 1)));
end;

{ Lo que hay en la papelera de una carpeta (ficheros, relativos). }
function TProjectUnits.EnLaPapelera(const DLeido: string): TArray<string>;
begin
  Result := Ordena(Cada(Debajo(DLeido + '\' + PAPELERA), function(Ruta: string): string
begin
  Result := ExtractRelativePath(DLeido + '\', Ruta);
end));
end;

procedure TProjectUnits.Mide;
var
  Units: TJson;
begin
  // su PROPIA copia del servidor (antes corria el compilado en su sitio)
  // el plazo de esta bateria
  Arranca(['DELPHI_MCP_ROOTS=' + Base], 300);
  // los de la casa (mcp_cliente): un build y un fichero (que tiene que existir)
  var Vdir := Base + '\App';
  var DPR := Vdir + '\App.dpr';
  var Dproj := Vdir + '\App.dproj';
  Writeln('== project units battery ==');
  var Sale := Llama('delphi_create', ['kind', 'project-vcl', 'dir', Vdir, 'name', 'App']);
  Check('create: proyecto VCL', Abre(Sale, SK_CREATE_CREADO_PROYECTO_FMT), Sale);
  // kind=unit
  Sale := Llama('delphi_create', ['kind', 'unit', 'name', 'UUtil', 'project', DPR]);
  Check('create unit: CREADA + registrada', Abre(Sale, SK_CREATE_CREADA_UNIT_LINEAS_FMT) and Es(Sale, SN_UNIT_ADDED_FMT),
    Copy(Sale, 1, 300));
  // SYS-045 (R6 del revisor del paisaje del 10-nov-2026): la respuesta NOMBRA las copias que dejo la llamada (la primera del
  // dia del .dpr y del .dproj); decia "Backup in __delphi-patch." sin el fichero
  var Nota := LaNota(Sale, SN_COPIAS_DE_LA_LLAMADA_FMT);
  Check('create unit: nombra las copias de la papelera que hizo, del .dpr y del .dproj (ROJO: sin el fichero)',
    Es(Sale, SN_COPIAS_DE_LA_LLAMADA_FMT) and Nota.Contains(Format('\%s\', [PAPELERA])) and Nota.Contains('App.dpr') and
    Nota.Contains('App.dproj'), Cola(Sale, 400));
  Check('create unit: fichero esqueleto', Existe(Vdir + '\UUtil.pas'));
  var DprLeido := Rd(DPR);
  Check('create unit: uses del .dpr', DprLeido.Contains('UUtil in ''UUtil.pas'''), DprLeido);
  // los "sin CreateForm" miran un .dpr que SI recibio la unit: si la operacion no llega, el .dpr tampoco tiene CreateForm y
  // pasaban igual
  Check('create unit: sin CreateForm (no es form)', DprLeido.Contains('UUtil in ''UUtil.pas''') and
    not DprLeido.Contains('CreateForm(TUUtil'), DprLeido);
  // v0.46.2: the clause keeps its indent (it was re-indented to 4 spaces on every edit)
  var U := DprLeido.Substring(DprLeido.IndexOf('uses'),
    DprLeido.IndexOf(';', DprLeido.IndexOf('uses')) - (DprLeido.IndexOf('uses')));
  var Lines := LosQue(Copy(U.Split([#10]), 1, MaxInt), function(const L: string): Boolean
begin
  Result := (L.Trim <> '');
end);
  Check('uses: cada entrada con DOS espacios (sin reindentar)', Todos(Lines, function(const L: string): Boolean
begin
  Result := L.StartsWith('  ') and not L.StartsWith('   ');
end), Copy(U, 1, 300));
  var Xml := Rd(Dproj);
  Check('create unit: DCCReference autocerrado en el .dproj', Xml.Contains('<DCCReference Include="UUtil.pas"/>'),
    Cola(Xml, 900));
  Sale := Llama('delphi_create', ['kind', 'unit', 'name', 'UUtil', 'project', DPR]);
  Check('create unit: jamas sobreescribe (sugiere add-unit)', Rechazado(Sale) and
    Es(Sale, SR_CREATE_UNIT_YA_EXISTE_ADD_UNIT_FMT) and Sale.Contains('add-unit'), Sale);
  Sale := Llama('delphi_create', ['kind', 'unit', 'name', '1Mal', 'project', DPR]);
  Check('create unit: identificador invalido rechazado', Rechazado(Sale) and Es(Sale, SR_CREATE_BADNAME_FMT), Sale);
  Sale := Llama('delphi_create', ['kind', 'unit', 'name', 'UOtra', 'project', Dproj]);
  Check('create unit: acepta el .dproj como project', Abre(Sale, SK_CREATE_CREADA_UNIT_LINEAS_FMT), Copy(Sale, 1, 200));
  // form-vcl now writes the DCCReference
  Sale := Llama('delphi_create', ['kind', 'form-vcl', 'name', 'UClientes', 'project', DPR]);
  Check('create form: CREADO + alta', Abre(Sale, SK_CREATE_CREADO_FORM_FMT) and Es(Sale, SN_UNIT_ADDED_FORM_FMT),
    Copy(Sale, 1, 300));
  DprLeido := Rd(DPR);
  Check('create form: uses con {FormUClientes}', DprLeido.Contains('UClientes in ''UClientes.pas'' {FormUClientes}'), DprLeido);
  Check('create form: CreateForm', DprLeido.Contains('Application.CreateForm(TFormUClientes, FormUClientes);'), DprLeido);
  Xml := Rd(Dproj);
  var M := TRegEx.Match(Xml, '<DCCReference ' +
      'Include="UClientes.pas">\s*<Form>FormUClientes</Form>\s*<FormType>dfm</FormType>\s*</DCCReference>');
  Check('create form: DCCReference con Form + FormType dfm (forma del IDE)', M.Success, Cola(Xml, 1200));
  // order: after the main form's reference, before BuildConfiguration
  Check('create form: DCCReference antes de BuildConfiguration',
    Xml.IndexOf('Include="UClientes.pas"') < Xml.IndexOf('<BuildConfiguration'), '');
  var Err := '';
  var Compila := Construye(Srv, Dproj, Err);
  Check('build: unit + form nuevos COMPILAN', Compila, Err);
  // CreateForm goes AFTER the last existing CreateForm (main form first)
  var IMain := DprLeido.IndexOf('CreateForm(TFormMain');
  var ICli := DprLeido.IndexOf('CreateForm(TFormUClientes');
  Check('create form: CreateForm despues del form principal', IMain < ICli, DprLeido);
  // view lists units
  Sale := Llama('delphi_config', ['project', Dproj, 'section', 'units']);
  try
    var DLeido := TJson.Cargado(Sale);
    Units := PorClave(DLeido['units'].Lista, 'unit');
    Check('view: units listadas', Menos(['UMain', 'UUtil', 'UOtra', 'UClientes'], Menos(Units.Textos, nil)) = nil,
      Junta(Units.Textos));
    Check('view: form del designer', Units['UClientes']['form'].Txt = 'FormUClientes', Units['UClientes'].Txt);
    Check('view: todas en el .dproj (sin dproj:false)', Todos(Units.Valores, function(const ULeido: TJson): Boolean
begin
  Result := not ULeido.Trae('dproj');
end), Units.Txt);
  except
    on E: Exception do
    begin
      Check('view: parsea', False, Format('%s | %s', [E, Copy(Sale, 1, 200)]));
    end;
  end;
  // el control de "sin dproj:false": una unidad SOLO en el .dpr (escrita a mano, en otro proyecto) SI lo lleva; sin el,
  // 'dproj' not in u pasaba igual si el servidor no lo emitiera nunca (revisor de baterias de la 1.27)
  var Cdir := Base + '\Ctl';
  Llama('delphi_create', ['kind', 'project-console', 'dir', Cdir, 'name', 'Ctl']);
  Escribe(Cdir + '\UExtra.pas', 'unit UExtra;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10);
  var Raw := Crudo(Cdir + '\Ctl.dpr');
  EscribeCrudo(Cdir + '\Ctl.dpr', StringReplace(Raw, 'uses'#13#10, 'uses'#13#10'  UExtra in ''UExtra.pas'','#13#10, []));
  var Cu := PorClave(TJson.De(Llama('delphi_config', ['project', Cdir + '\Ctl.dproj', 'section', 'units']))['units'].Lista,
    'unit');
  Check('view (control): una unidad que solo esta en el .dpr lleva dproj:false', Cu['UExtra']['dproj'].No, Cu.Txt);
  // add-unit on an EXISTING .pas written by hand (the agent's usual case)
  var Hand := Vdir + '\UManual.pas';
  EscribeCrudo(Hand, 'unit UManual;'#13#10#13#10'interface'#13#10#13#10'function Dos: ' +
      'Integer;'#13#10#13#10'implementation'#13#10#13#10'function Dos: Integer;'#13#10'begin'#13#10'  Result := ' +
      '2;'#13#10'end;'#13#10#13#10'end.'#13#10);
  Sale := Llama('delphi_config', ['project', Dproj, 'command', 'add-unit', 'path', Hand]);
  Check('add-unit: ANADIDA', Abre(Sale, SN_UNIT_ADDED_FMT), Copy(Sale, 1, 300));
  DprLeido := Rd(DPR);
  Check('add-unit: uses del .dpr', DprLeido.Contains('UManual in ''UManual.pas'''), DprLeido);
  Check('add-unit: DCCReference', Rd(Dproj).Contains('<DCCReference Include="UManual.pas"/>'), '');
  Sale := Llama('delphi_config', ['project', Dproj, 'command', 'add-unit', 'path', Hand]);
  Check('add-unit: idempotente', Es(Sale, SN_UNIT_PRESENT_FMT), Copy(Sale, 1, 200));
  Check('add-unit: sin duplicar en el .dpr', Veces('UManual in', Rd(DPR)) = 1, Rd(DPR));
  Check('add-unit: sin duplicar en el .dproj', Veces('Include="UManual.pas"', Rd(Dproj)) = 1, '');
  // el // que va detras del ; final del .dpr es de su ULTIMA entrada (1.10.0): la unit anadida va detras y no se lo lleva
  // (salia en la nueva, medido el 2-oct-2026 con add-unit y con adduses, el mismo escritor)
  var B := Crudo(DPR);
  var Bom := IfThen(B.StartsWith('ï»¿'), 'ï»¿', '');
  var T := DeUtf8(B.Substring(Length(Bom)));
  var N := Veces('UManual in ''UManual.pas'';', T);
  EscribeCrudo(DPR, Bom + AUtf8(StringReplace(T, 'UManual in ''UManual.pas'';', 'UManual in ''UManual.pas''; // a mano', [])));
  Check('add-unit: la prueba del // final parte de UManual como ultima entrada', N = 1, T);
  // subfolder unit -> relative include with backslash
  var Sub := Vdir + '\src';
  CreaCarpeta(Sub);
  var Subpas := Sub + '\USub.pas';
  EscribeCrudo(Subpas, 'unit USub;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10);
  Sale := Llama('delphi_config', ['project', Dproj, 'command', 'add-unit', 'path', Subpas]);
  Check('add-unit: subcarpeta', Abre(Sale, SN_UNIT_ADDED_FMT), Copy(Sale, 1, 200));
  Check('add-unit: include relativo con backslash', Rd(DPR).Contains('USub in ''src\USub.pas'''), Rd(DPR));
  Check('add-unit: el // del ; final se queda con su entrada, la nueva va detras',
    Rd(DPR).Contains('UManual in ''UManual.pas'', // a mano') and Rd(DPR).Contains('USub in ''src\USub.pas'';'), Rd(DPR));
  Check('add-unit: DCCReference relativo', Rd(Dproj).Contains('Include="src\USub.pas"'), '');
  Compila := Construye(Srv, Dproj, Err);
  Check('build: con add-unit x2 COMPILA', Compila, Err);
  // present by NAME but without the in clause (1.1.1, Hermes battery 1.2) The agent wrote "USinIn," by hand in the uses; dcc
  // cannot find a unit of another folder without its path, and add-unit used to answer "ya estaba".
  var Sinin := Sub + '\USinIn.pas';
  EscribeCrudo(Sinin, 'unit USinIn;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10);
  var D := Rd(DPR);
  D := StringReplace(D, 'USub in ''src\USub.pas''', 'USub in ''src\USub.pas'','#13#10'  USinIn', []);
  EscribeCrudo(DPR, #$EF#$BB#$BF + AUtf8(D));
  Sale := Llama('delphi_config', ['project', Dproj, 'command', 'add-unit', 'path', Sinin]);
  Check('add-unit: presente sin in -> COMPLETADA', Abre(Sale, SN_UNIT_COMPLETED_FMT) and Sale.Contains('F2613'),
    Copy(Sale, 1, 300));
  Check('add-unit: la entrada gana su clausula in', Rd(DPR).Contains('USinIn in ''src\USinIn.pas'''), Rd(DPR));
  Check('add-unit: sin duplicar la entrada completada', Veces('USinIn in', Rd(DPR)) = 1, Rd(DPR));
  Check('add-unit: DCCReference de la completada', Rd(Dproj).Contains('Include="src\USinIn.pas"'), '');
  Sale := Llama('delphi_config', ['project', Dproj, 'command', 'add-unit', 'path', Sinin]);
  Check('add-unit: completada es idempotente', Es(Sale, SN_UNIT_PRESENT_FMT), Copy(Sale, 1, 200));
  Compila := Construye(Srv, Dproj, Err);
  Check('build: con la entrada completada COMPILA', Compila, Err);
  // la cabecera y el uses de un .dpr se buscan en su CODIGO (1.10.0) un 'program viejo; uses X;' dentro de un comentario de
  // arriba era la cabecera, y add-unit escribia en el uses COMENTADO contestando ADDED (sonda del lexico, 2-oct-2026). Un
  // proyecto aparte: el de arriba lo cuentan otros
  Cdir := Base + '\Cab';
  Sale := Llama('delphi_create', ['kind', 'project-console', 'dir', Cdir, 'name', 'PCab']);
  var Cdpr := Cdir + '\PCab.dpr';
  B := Crudo(Cdpr);
  Bom := IfThen(B.StartsWith('ï»¿'), 'ï»¿', '');
  EscribeCrudo(Cdpr, Bom + '{'#13#10'program viejo;'#13#10'uses UNoExiste;'#13#10'}'#13#10 + B.Substring(Length(Bom)));
  EscribeCrudo(Cdir + '\UCab.pas', 'unit UCab;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10);
  Sale := Llama('delphi_config', ['project', Cdir + '\PCab.dproj', 'command', 'add-unit', 'path', Cdir + '\UCab.pas']);
  D := Rd(Cdpr);
  Check('add-unit: al uses de verdad, no al comentado de arriba', Abre(Sale, SN_UNIT_ADDED_FMT) and
    D.Contains('{'#13#10'program viejo;'#13#10'uses UNoExiste;'#13#10'}') and D.Contains('UCab in ''UCab.pas''') and
    (D.IndexOf('UCab in') > D.IndexOf('program PCab;')), Copy(Sale, 1, 200) + ' | ' + D);
  // la clase de un form se lee en su CODIGO (1.10.0): una declaracion comentada con otro ancestro, delante de la de verdad, lo
  // hacia pasar por un frame
  Sale := Llama('delphi_create', ['kind', 'form-vcl', 'name', 'UFormCom', 'project', DPR]);
  var Fpas := Vdir + '\UFormCom.pas';
  Sale := Llama('delphi_config', ['project', Dproj, 'command', 'remove-unit', 'path', Fpas]);
  var S := Crudo(Fpas);
  N := Veces('  TFormUFormCom = class(TForm)', S);
  EscribeCrudo(Fpas, StringReplace(S, '  TFormUFormCom = class(TForm)',
    '  { TFormUFormCom = class(TFrame) era antes }'#13#10'  TFormUFormCom = class(TForm)', []));
  Check('add-unit: la prueba de la clase comentada parte de su linea de clase', N = 1, Copy(S, 1, 300));
  Sale := Llama('delphi_config', ['project', Dproj, 'command', 'add-unit', 'path', Fpas]);
  Check('add-unit: la clase del form se lee en su codigo, no en un comentario', Abre(Sale, SN_UNIT_ADDED_FORM_FMT) and
    Rd(DPR).Contains('UFormCom in ''UFormCom.pas'' {FormUFormCom}') and not Rd(DPR).Contains('TFrame'), Copy(Sale, 1, 200) +
    ' | ' + Rd(DPR));
  // lo que encontro el revisor de codigo de la 1.10.0 (medido antes con una sonda contra el exe de entonces) ---- una entrada
  // se reescribe con lo que lleva DETRAS: renombrar (delphi_move) y completar (add-unit) la rehacian con lo de delante solo,
  // el {$IFDEF DEBUG} se iba, el .dpr no compilaba y la tool decia que si
  var Ddir := Base + '\Dir';
  Llama('delphi_create', ['kind', 'project-console', 'dir', Ddir, 'name', 'PDir']);
  var Ddpr := Ddir + '\PDir.dpr';
  for var Una in ['UnitA', 'UnitB', 'DebugU'] do
    EscribeCrudo(Ddir + '\' + Una + '.pas', Format('unit ' +
        '%s;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10, [Una]));
  PonUses(Ddpr, 'uses'#13#10'  System.SysUtils,'#13#10'  UnitA in ''UnitA.pas'' {$IFDEF DEBUG},'#13#10'  DebugU in ' +
      '''DebugU.pas'' {$ENDIF},'#13#10'  UnitB {$IFDEF DEBUG},'#13#10'  DebugU2 {$ENDIF};');
  // (desde V19 un move no re-apunta: la entrada la reescribe fix-references, por el MISMO escritor, RenameProjectUnit)
  Sale := Llama('delphi_move', ['path', Ddir + '\UnitA.pas', 'dest', Ddir + '\sub\UnitA.pas']);
  Sale := Llama('delphi_config', ['project', Ddir + '\PDir.dproj', 'command', 'fix-references']);
  Check('fix-references: la directiva de DETRAS de la entrada re-apuntada se queda', Abre(Sale, SN_ARREGLA_FMT) and
    Rd(Ddpr).Contains('UnitA in ''sub\UnitA.pas'' {$IFDEF DEBUG},'#13#10), Copy(Sale, 1, 200) + ' | ' + Rd(Ddpr));
  Sale := Llama('delphi_config', ['project', Ddir + '\PDir.dproj', 'command', 'add-unit', 'path', Ddir + '\UnitB.pas']);
  Check('add-unit: completar una entrada conserva la directiva de detras', Abre(Sale, SN_UNIT_COMPLETED_FMT) and
    Rd(Ddpr).Contains('UnitB in ''UnitB.pas'' {$IFDEF DEBUG},'#13#10), Copy(Sale, 1, 200) + ' | ' + Rd(Ddpr));
  // DebugU2 no existe: el condicional entero fuera para compilar lo que queda
  PonUses(Ddpr, (Rd(Ddpr).Substring(Rd(Ddpr).IndexOf('uses')).Split([';'])[0]).Replace('  UnitB in ''UnitB.pas'' ' +
      '{$IFDEF DEBUG},'#13#10'  DebugU2 {$ENDIF}', '  UnitB in ''UnitB.pas''') + ';');
  Compila := Construye(Srv, Ddir + '\PDir.dproj', Err);
  Check('build: la re-apuntada con su condicional COMPILA', Compila, Err + ' | ' + Rd(Ddpr));
  // el CreateForm se escribe y se quita en el CODIGO del .dpr: un Application.Run comentado encima del de verdad se lo llevaba
  // DENTRO del comentario, uno comentado de la misma clase pasaba por "ya esta", y quitar uno que esta en un comentario que
  // cierra en su linea se llevaba la llave
  var Fdir := Base + '\Frm';
  Llama('delphi_create', ['kind', 'project-vcl', 'dir', Fdir, 'name', 'PFrm']);
  var Fdpr := Fdir + '\PFrm.dpr';
  D := Rd(Fdpr);
  N := Veces('  Application.Initialize;', D);
  EscribeCrudo(Fdpr, #$EF#$BB#$BF + AUtf8(StringReplace(D, '  Application.Initialize;',
    '  (* la vieja:'#13#10'  Application.Run;'#13#10'  *)'#13#10'  //Application.CreateForm(TFormUF3, FormUF3);'#13#10' ' +
        ' Application.Initialize;', [])));
  Check('CreateForm: la prueba parte de un Application.Initialize', N = 1, D);
  Sale := Llama('delphi_create', ['kind', 'form-vcl', 'name', 'UF2', 'project', Fdpr]);
  D := Rd(Fdpr);
  Check('CreateForm: delante del Application.Run de verdad, no del comentado', Abre(Sale, SK_CREATE_CREADO_FORM_FMT) and
    D.Contains('(* la vieja:'#13#10'  Application.Run;'#13#10'  *)') and
    (D.IndexOf('Application.CreateForm(TFormUF2') > D.IndexOf('*)')), D);
  Sale := Llama('delphi_create', ['kind', 'form-vcl', 'name', 'UF3', 'project', Fdpr]);
  D := Rd(Fdpr);
  Check('CreateForm: uno comentado de la misma clase no es "ya esta"', Abre(Sale, SK_CREATE_CREADO_FORM_FMT) and
    (Veces('Application.CreateForm(TFormUF3, FormUF3);', D) = 2), D);
  EscribeCrudo(Fdpr, #$EF#$BB#$BF + AUtf8(StringReplace(D, '  Application.Initialize;',
    '  { quitado:'#13#10'  Application.CreateForm(TFormUF2, FormUF2); }'#13#10'  Application.Initialize;', [])));
  Sale := Llama('delphi_config', ['project', Fdir + '\PFrm.dproj', 'command', 'remove-unit', 'path', Fdir + '\UF2.pas']);
  D := Rd(Fdpr);
  Check('remove-unit: el CreateForm de un comentario se queda, y su llave con el', Abre(Sale, SN_UNIT_REMOVED_FMT) and
    D.Contains('  { quitado:'#13#10'  Application.CreateForm(TFormUF2, FormUF2); }'#13#10) and
    (Veces('CreateForm(TFormUF2', D) = 1), D);
  // ...y de una linea que lleva algo mas que el CreateForm (el cierre de un comentario de encima) se va la sentencia sola, no
  // la linea
  N := Veces('  Application.CreateForm(TFormUF3, FormUF3);', D);
  EscribeCrudo(Fdpr, #$EF#$BB#$BF + AUtf8(StringReplace(D, '  Application.CreateForm(TFormUF3, FormUF3);',
    '  { nota'#13#10'  } Application.CreateForm(TFormUF3, FormUF3);', [])));
  Sale := Llama('delphi_config', ['project', Fdir + '\PFrm.dproj', 'command', 'remove-unit', 'path', Fdir + '\UF3.pas']);
  D := Rd(Fdpr);
  Check('remove-unit: de una linea con el cierre de un comentario se va el CreateForm, no la llave', (N = 1) and
    Abre(Sale, SN_UNIT_REMOVED_FMT) and D.Contains('  { nota'#13#10'  }'#13#10) and
    D.Contains('//Application.CreateForm(TFormUF3, FormUF3);'), D);
  Compila := Construye(Srv, Fdir + '\PFrm.dproj', Err);
  Check('build: el .dpr con sus CreateForm comentados COMPILA', Compila, Err + ' | ' + D);
  // refusals
  var Bad := Vdir + '\UMal.pas';
  EscribeCrudo(Bad, 'unit UOtroNombre;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10);
  Sale := Llama('delphi_config', ['project', Dproj, 'command', 'add-unit', 'path', Bad]);
  Check('add-unit: cabecera != fichero rechazado', Rechazado(Sale) and Es(Sale, SR_UNIT_HEADER_MISMATCH_FMT) and
    Sale.Contains('UOtroNombre'), Sale);
  Sale := Llama('delphi_config', ['project', Dproj, 'command', 'add-unit', 'path', Vdir + '\App.dpr']);
  Check('add-unit: no .pas rechazado', Rechazado(Sale) and Es(Sale, SR_UNIT_NOT_PAS_FMT), Sale);
  // accented unit name: dcc compiles it (measured 2026-09-23), and since 4-oct-2026 the server reads it too (EL identificador,
  // Lsp.Pascal): add-unit takes it, and the builds below compile it. Until then it was refused with CFG-038 (Hermes, 1.2
  // G.19); CFG-038 is now for a header that is not a unit name at all - and it still says THAT, not "no header"
  var Acc := Vdir + '\UÁrbol.pas';
  EscribeCrudo(Acc, #$EF#$BB#$BF + AUtf8('unit ' +
      'UÁrbol;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10));
  Sale := Llama('delphi_config', ['project', Dproj, 'command', 'add-unit', 'path', Acc]);
  Check('add-unit: unit acentuada -> ANADIDA (dcc la compila y el servidor ya la lee)', Abre(Sale, SN_UNIT_ADDED_FMT) and
    Rd(DPR).Contains('UÁrbol in ''UÁrbol.pas'''), Sale);
  var Mal := Vdir + '\U-Mal.pas';
  EscribeCrudo(Mal, 'unit U-Mal;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10);
  Sale := Llama('delphi_config', ['project', Dproj, 'command', 'add-unit', 'path', Mal]);
  Check('add-unit: cabecera que no es un nombre de unit -> RECHAZADO con la causa real', Rechazado(Sale) and
    Es(Sale, SR_UNIT_HEADER_NONASCII_FMT) and Sale.Contains('U-Mal') and not Rd(DPR).Contains('U-Mal'), Sale);
  Check('add-unit: ...y no dice "no tiene cabecera"', Rechazado(Sale) and Es(Sale, SR_UNIT_HEADER_NONASCII_FMT) and
    not Es(Sale, SR_UNIT_NO_HEADER_FMT), Sale);
  // un FRAME cuyo ancestro es 'class abstract(TFrame)': la cadena de ancestros se leia con 'class\s*\(' y no pasaba de
  // TMarcoBase, asi que add-unit lo tomaba por un form y le escribia un CreateForm (medido el 4-oct-2026; PATRON_ABRE_CLASE).
  // Los builds de abajo lo compilan
  var Mar := Vdir + '\UMarcoAbs.pas';
  EscribeCrudo(Mar, 'unit UMarcoAbs;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  Vcl.Forms, Vcl.Controls, ' +
      'System.Classes;'#13#10#13#10'type'#13#10'  TMarcoBase = class abstract(TFrame)'#13#10'  end;'#13#10'  TMarcoAbs ' +
      '= class(TMarcoBase)'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10'{$R *.dfm}'#13#10#13#10'end.'#13#10);
  EscribeCrudo(Vdir + '\UMarcoAbs.dfm', 'object MarcoAbs: TMarcoAbs'#13#10'  Left = 0'#13#10'  Top = 0'#13#10'  Width = ' +
      '320'#13#10'  Height = 240'#13#10'  TabOrder = 0'#13#10'end'#13#10);
  Sale := Llama('delphi_config', ['project', Dproj, 'command', 'add-unit', 'path', Mar]);
  Check('add-unit: un frame de ancestro class abstract(TFrame) entra SIN CreateForm', Abre(Sale, SN_UNIT_ADDED_FORM_FMT) and
    Rd(DPR).Contains('UMarcoAbs in ''UMarcoAbs.pas''') and not Rd(DPR).Contains('CreateForm(TMarcoAbs') and
    Copy(Rd(Dproj).Substring(Rd(Dproj).IndexOf('UMarcoAbs.pas')), 1, 300).Contains('TFrame'), Sale + ' | ' + Rd(DPR));
  Sale := Llama('delphi_config', ['project', Dproj, 'command', 'add-unit']);
  Check('add-unit: sin path -> pide path y reconectar', Es(Sale, SR_UNIT_NEED_PATH), Sale);
  Sale := Llama('delphi_config', ['project', Dproj, 'command', 'add-unit', 'path', Vdir + '\NoExiste.pas']);
  Check('add-unit: inexistente sugiere delphi_create', Rechazado(Sale) and Es(Sale, SR_UNIT_PAS_MISSING_FMT) and
    Sale.Contains('delphi_create'), Sale);
  Sale := Llama('delphi_config', ['project', Dproj, 'command', 'add-unit', 'path', 'C:\Windows\win.ini']);
  Check('add-unit: fuera de la jaula rechazado', Rechazado(Sale) and Es(Sale, SR_JAIL_FMT), Copy(Sale, 1, 200));
  // remove-unit: file stays
  Sale := Llama('delphi_config', ['project', Dproj, 'command', 'remove-unit', 'path', Hand]);
  Check('remove-unit: QUITADA', Abre(Sale, SN_UNIT_REMOVED_FMT), Copy(Sale, 1, 300));
  Check('remove-unit: fuera del .dpr', not Rd(DPR).Contains('UManual'), Rd(DPR));
  // el '// a mano' iba detras de la coma de UManual: quitada ella, se pegaba a la de antes ('{FormUClientes}, // a mano',
  // medido el 2-oct-2026); despues se quedaba en una linea suya, huerfano; ahora se va con ella (11.3, David 10-oct-2026: el
  // comentario de la linea de una entrada es suyo)
  Check('remove-unit: el // de la linea de la quitada se va con ella (11.3), no se pega a otra',
    not Rd(DPR).Contains('// a mano'), Rd(DPR));
  Check('remove-unit: fuera del .dproj', not Rd(Dproj).Contains('UManual'), '');
  Check('remove-unit: el fichero sigue en disco', Existe(Hand));
  Sale := Llama('delphi_config', ['project', Dproj, 'command', 'remove-unit', 'path', Hand]);
  Check('remove-unit: ausente informa', Es(Sale, SN_UNIT_ABSENT_FMT), Sale);
  // ...con una ruta que NO existe, la unidad se encuentra por su nombre y la respuesta no dice "still on disk" de un fichero
  // que no esta (punto 8 de la 1.18.2: removeuses en un .dpr remite a remove-unit, y la ruta la pone el agente)
  Sale := Llama('delphi_config', ['project', Dproj, 'command', 'add-unit', 'path', Hand]);
  Sale := Llama('delphi_config', ['project', Dproj, 'command', 'remove-unit', 'path', Vdir + '\NoSuch\UManual.pas']);
  // ...pero el fichero que el proyecto LISTABA (App\UManual.pas) si esta: se dice cual se quito y que sigue en disco, con la
  // ruta inventada entera al lado. CFG-112 negaba un fichero que existia (M5 de los revisores de cierre)
  Check('remove-unit con una ruta inventada y la listada en disco: CFG-113 nombra la listada (sigue en disco) y la ' +
      'inventada entera; no CFG-112', Abre(Sale, SN_UNIT_REMOVED_OTRA_RUTA_FMT) and Sale.Contains('App\UManual.pas') and
    Sale.Contains('NoSuch\UManual.pas') and not Rd(DPR).Contains('UManual') and not Rd(Dproj).Contains('UManual') and
    Existe(Hand), Copy(Sale, 1, 400));
  // ...y sin la listada en disco tampoco, CFG-112: no hay fichero que nombrar
  Sale := Llama('delphi_config', ['project', Dproj, 'command', 'add-unit', 'path', Hand]);
  Renombra(Hand, Hand + '.fuera');
  try
    Sale := Llama('delphi_config', ['project', Dproj, 'command', 'remove-unit', 'path', Vdir + '\NoSuch\UManual.pas']);
  finally
    Renombra(Hand + '.fuera', Hand);
  end;
  Check('remove-unit con una ruta inventada y la listada FUERA de disco: quitada por su nombre, CFG-112 (no "still on disk")',
    Abre(Sale, SN_UNIT_REMOVED_SIN_FICHERO_FMT) and not Rd(DPR).Contains('UManual') and not Rd(Dproj).Contains('UManual'),
    Copy(Sale, 1, 300));
  // remove a form: CreateForm goes too
  Sale := Llama('delphi_config', ['project', Dproj, 'command', 'remove-unit', 'path', Vdir + '\UClientes.pas']);
  Check('remove-unit form: QUITADA + CreateForm', Abre(Sale, SN_UNIT_REMOVED_FMT) and Sale.Contains('CreateForm'),
    Copy(Sale, 1, 300));
  DprLeido := Rd(DPR);
  Check('remove-unit form: sin uses ni CreateForm', not DprLeido.Contains('UClientes') and
    not DprLeido.Contains('FormUClientes'), DprLeido);
  Check('remove-unit form: .dproj limpio', not Rd(Dproj).Contains('UClientes'), '');
  Compila := Construye(Srv, Dproj, Err);
  Check('build: tras remove-unit COMPILA', Compila, Err);
  // and back in (the .pas + .dfm still exist): form detected from the designer
  Sale := Llama('delphi_config', ['project', Dproj, 'command', 'add-unit', 'path', Vdir + '\UClientes.pas']);
  Check('add-unit form existente: detecta el form', Sale.Contains('FormUClientes') and Sale.Contains('CreateForm'),
    Copy(Sale, 1, 300));
  DprLeido := Rd(DPR);
  Check('add-unit form existente: uses + CreateForm de vuelta', DprLeido.Contains('{FormUClientes}') and
    DprLeido.Contains('CreateForm(TFormUClientes, FormUClientes)'), DprLeido);
  Check('add-unit form existente: DCCReference con Form', Rd(Dproj).Contains('<Form>FormUClientes</Form>'), '');
  // delphi_delete of a unit, as an operator (V19): the file only
  var AntesDpr := Rd(DPR);
  Sale := Llama('delphi_delete', ['path', Vdir + '\UClientes.pas']);
  Check('delete unit: BORRADO', Abre(Sale, SK_FILE_BORRADO_PAPELERA_FMT), Copy(Sale, 1, 300));
  Check('delete unit: su designer se queda, y FILE-051 lo dice con la salida (UClientes.*)',
    Existe(Vdir + '\UClientes.dfm') and Es(Sale, SN_FILE_PAR_PARTIDO_FMT) and Sale.Contains('UClientes.*'), Sale);
  Check('delete unit: el .dpr sigue igual, y FILE-046 lo nombra', (Rd(DPR) = AntesDpr) and
    Es(Sale, SN_REFERENCIAS_A_LO_BORRADO_FMT) and Sale.Contains('App.dpr'), Sale);
  Sale := Llama('delphi_config', ['project', Dproj, 'command', 'remove-unit', 'path', Vdir + '\UClientes.pas']);
  DprLeido := Rd(DPR);
  Check('remove-unit de la borrada: sin rastro en el .dpr ni en el .dproj', Abre(Sale, SN_UNIT_REMOVED_SIN_FICHERO_FMT) and
    not DprLeido.Contains('UClientes') and not Rd(Dproj).Contains('UClientes'), Copy(Sale, 1, 300) + DprLeido);
  Compila := Construye(Srv, Dproj, Err);
  Check('build: tras delete + remove-unit COMPILA', Compila, Err);
  // a unit nobody lists: plain delete, nothing to say
  Sale := Llama('delphi_delete', ['path', Hand]);
  Check('delete unit suelta: sin nota (nadie la lista, no tiene par)', Abre(Sale, SK_FILE_BORRADO_PAPELERA_FMT) and
    not Es(Sale, SN_REFERENCIAS_A_LO_BORRADO_FMT) and not Es(Sale, SN_FILE_PAR_PARTIDO_FMT), Copy(Sale, 1, 300));
  // delphi_move of a unit, as an operator (V19 of 1.23)
  Sale := Llama('delphi_create', ['kind', 'form-vcl', 'name', 'UVenta', 'project', DPR]);
  Check('create form UVenta', Abre(Sale, SK_CREATE_CREADO_FORM_FMT), Copy(Sale, 1, 200));
  // a unit that USES UVenta and names it qualified, and one with the header and its uses on ONE line: a move rewrites none of
  // them (renaming a unit is the agent's, David 17-oct-2026; until 1.22 the move did, Hermes 2026-09-22 test 19)
  var Usa := Vdir + '\UUsaVenta.pas';
  EscribeCrudo(Usa, 'unit UUsaVenta;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  UVenta;'#13#10#13#10'function ' +
      'HayVenta: string;'#13#10#13#10'implementation'#13#10#13#10'function HayVenta: string;'#13#10'begin'#13#10'  { ' +
      'it''s } Result := UVenta.FormUVenta.Name; // de UVenta'#13#10'  if UVenta.FormUVenta <> nil then'#13#10'    ' +
      'Result := ''UVenta.FormUVenta'''#13#10'  else'#13#10'    Result := '''';'#13#10'end;'#13#10#13#10'end.'#13#10);
  Sale := Llama('delphi_config', ['project', Dproj, 'command', 'add-unit', 'path', Usa]);
  Check('unit que usa UVenta anadida al proyecto', Abre(Sale, SN_UNIT_ADDED_FMT), Copy(Sale, 1, 200));
  var Cabusa := Vdir + '\UCabUsa.pas';
  EscribeCrudo(Cabusa, 'unit UCabUsa; interface uses UVenta; implementation end.'#13#10);
  Sale := Llama('delphi_config', ['project', Dproj, 'command', 'add-unit', 'path', Cabusa]);
  Check('unit con la cabecera y el uses de UVenta en una linea anadida', Abre(Sale, SN_UNIT_ADDED_FMT), Copy(Sale, 1, 200));
  // un // detras de la coma de UVenta es suyo: la entrada re-apuntada lo conserva (la entrada se cambia EN SU SITIO: 1.10.0)
  B := Crudo(DPR);
  Bom := IfThen(B.StartsWith('ï»¿'), 'ï»¿', '');
  T := DeUtf8(B.Substring(Length(Bom)));
  N := Veces('UVenta in ''UVenta.pas'' {FormUVenta},', T);
  EscribeCrudo(DPR, Bom + AUtf8(StringReplace(T, 'UVenta in ''UVenta.pas'' {FormUVenta},',
    'UVenta in ''UVenta.pas'' {FormUVenta}, // la venta', [])));
  Check('la prueba del // parte de UVenta en medio de la clausula', N = 1, T);
  var Antes := DicDe([DPR, Dproj, Usa, Cabusa], function(PLeido: string): string
begin
  Result := Rd(PLeido);
end);
  Sale := Llama('delphi_move', ['path', Vdir + '\UVenta.pas', 'dest', Vdir + '\UVentas.pas']);
  Check('move rename: MOVIDA la unit sola; su designer se queda', Abre(Sale, SK_MOVE_MOVIDO_FMT) and
    Existe(Vdir + '\UVentas.pas') and Existe(Vdir + '\UVenta.dfm') and not Existe(Vdir + '\UVentas.dfm'), Copy(Sale, 1, 400));
  Check('move rename: nada se reescribe (su cabecera, el .dpr, el .dproj, quien la usa)',
    Rd(Vdir + '\UVentas.pas').Contains('unit UVenta;') and Todos(Antes.Textos, function(const PLeido: string): Boolean
begin
  Result := (Rd(PLeido) = Antes.Debe(PLeido).Txt);
end), Copy(Sale, 1, 400));
  Check('move rename: la nota nombra el .dpr (MOVE-023) y el par partido con su salida (FILE-051, UVenta.*)',
    Es(Sale, SN_REFERENCIAS_CRUZAN_FMT) and Sale.Contains('App.dpr') and Es(Sale, SN_FILE_PAR_PARTIDO_FMT) and
    Sale.Contains('UVenta.*'), Sale);
  // de vuelta a su nombre, y CON su form a una subcarpeta: lo que la nota dice
  Sale := Llama('delphi_move', ['path', Vdir + '\UVentas.pas', 'dest', Vdir + '\UVenta.pas']);
  Check('move de vuelta a su nombre: MOVIDA', Abre(Sale, SK_MOVE_MOVIDO_FMT), Copy(Sale, 1, 300));
  var Ventas := Vdir + '\ventas';
  Sale := Llama('delphi_move', ['path', Vdir + '\UVenta.*', 'dest', Ventas]);
  Check('move UVenta.* a una subcarpeta: la unit y su form juntos, sin aviso del par', Abre(Sale, SK_MOVE_MOVIDO_FMT) and
    Existe(Ventas + '\UVenta.pas') and Existe(Ventas + '\UVenta.dfm') and not Es(Sale, SN_FILE_PAR_PARTIDO_FMT),
    Copy(Sale, 1, 400));
  Sale := Llama('delphi_config', ['project', Dproj, 'command', 'fix-references']);
  DprLeido := Rd(DPR);
  Check('fix-references: la entrada re-apuntada con su form',
    DprLeido.Contains('UVenta in ''ventas\UVenta.pas'' {FormUVenta}') and not DprLeido.Contains('UVenta in ''UVenta.pas'''),
    Copy(Sale, 1, 300) + ' | ' + DprLeido);
  Check('fix-references: el // de la entrada se queda con ella',
    DprLeido.Contains('UVenta in ''ventas\UVenta.pas'' {FormUVenta}, // la venta'), DprLeido);
  Check('fix-references: CreateForm intacto', DprLeido.Contains('CreateForm(TFormUVenta, FormUVenta)'), DprLeido);
  Xml := Rd(Dproj);
  Check('fix-references: DCCReference nuevo con su Form, el viejo fuera', Xml.Contains('Include="ventas\UVenta.pas"') and
    not Xml.Contains('Include="UVenta.pas"') and Xml.Contains('<Form>FormUVenta</Form>'), '');
  // ...y adduses en su implementation, que no tiene uses: nace pegado a la palabra, en su linea (la seccion solo se buscaba a
  // principio de linea y se negaba; encontrada en medio, debajo de la linea caia detras del end. final; 18-oct-2026)
  var Ad := Llama('delphi_edit', ['path', Cabusa, 'adduses', 'System.Classes', 'section', 'implementation']);
  var Cab := Rd(Cabusa);
  Check('adduses en la implementation de una unit de una linea: la clausula nace detras de la palabra', not Fallo(Ad) and
    Cab.Contains('implementation uses System.Classes; end.'), Copy(Ad, 1, 300) + ' | ' + Cab);
  Compila := Construye(Srv, Dproj, Err);
  Check('build: tras el move y fix-references COMPILA', Compila, Err);
  // a una subcarpeta conservando el nombre: tampoco se re-apunta; fix-references si
  Sale := Llama('delphi_move', ['path', Vdir + '\UOtra.pas', 'dest', Sub + '\UOtra.pas']);
  Check('move a subcarpeta: MOVIDA, el .dpr igual y nombrado (MOVE-023)', Abre(Sale, SK_MOVE_MOVIDO_FMT) and
    Rd(DPR).Contains('UOtra in ''UOtra.pas''') and Es(Sale, SN_REFERENCIAS_CRUZAN_FMT), Copy(Sale, 1, 400));
  Sale := Llama('delphi_config', ['project', Dproj, 'command', 'fix-references']);
  Check('move a subcarpeta: fix-references, include relativo', Rd(DPR).Contains('UOtra in ''src\UOtra.pas'''),
    Copy(Sale, 1, 300) + Rd(DPR));
  // un .pas a otra extension o a un nombre que no es identificador: como el operador (eran MOVE-010 y FILE-026, que nacieron
  // para la cabecera que el move reescribia)
  Sale := Llama('delphi_move', ['path', Vdir + '\UUtil.pas', 'dest', Vdir + '\UUtil.txt']);
  Check('move de una unit a .txt: MOVIDA (era MOVE-010)', Abre(Sale, SK_MOVE_MOVIDO_FMT) and Existe(Vdir + '\UUtil.txt'),
    Copy(Sale, 1, 300));
  Sale := Llama('delphi_move', ['path', Vdir + '\UUtil.txt', 'dest', Vdir + '\2Mal.pas']);
  Check('move a un nombre que no es identificador: MOVIDA (era FILE-026)', Abre(Sale, SK_MOVE_MOVIDO_FMT), Copy(Sale, 1, 300));
  Sale := Llama('delphi_move', ['path', Vdir + '\2Mal.pas', 'dest', Vdir + '\UUtil.pas']);
  Check('...y de vuelta a su nombre', Abre(Sale, SK_MOVE_MOVIDO_FMT) and Existe(Vdir + '\UUtil.pas'), Copy(Sale, 1, 300));
  // move HACIA la carpeta de un proyecto que vive DEBAJO de la unit: la nota mira desde el borde y nombra el del destino
  // (Hermes, 2026-09-23: la unit volvia a la carpeta de su paquete y la contains se quedaba vieja)
  var Abajo := Vdir + '\abajo';
  Sale := Llama('delphi_create', ['kind', 'project-console', 'dir', Abajo, 'name', 'Abajo']);
  Check('move hacia abajo: proyecto creado', Abre(Sale, SK_CREATE_CREADO_PROYECTO_FMT), Copy(Sale, 1, 200));
  var Arriba := Vdir + '\UArriba.pas';
  EscribeCrudo(Arriba, 'unit UArriba;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10);
  Sale := Llama('delphi_config', ['project', Abajo + '\Abajo.dproj', 'command', 'add-unit', 'path', Arriba]);
  Check('move hacia abajo: unit de ARRIBA registrada en el proyecto de abajo', Abre(Sale, SN_UNIT_ADDED_FMT) and
    Rd(Abajo + '\Abajo.dpr').Contains('..\UArriba.pas'), Copy(Sale, 1, 200));
  Sale := Llama('delphi_move', ['path', Arriba, 'dest', Abajo + '\UArriba.pas']);
  Check('move hacia abajo: la nota nombra el proyecto de abajo (vive en el destino, no encima del origen)',
    Abre(Sale, SK_MOVE_MOVIDO_FMT) and Es(Sale, SN_REFERENCIAS_CRUZAN_FMT) and Sale.Contains('Abajo.dpr'), Copy(Sale, 1, 400));
  Sale := Llama('delphi_config', ['project', Abajo + '\Abajo.dproj', 'command', 'fix-references']);
  Check('move hacia abajo: fix-references, include nuevo sin ..\',
    Rd(Abajo + '\Abajo.dpr').Contains('UArriba in ''UArriba.pas'''), Rd(Abajo + '\Abajo.dpr'));
  Compila := Construye(Srv, Dproj, Err);
  Check('build: final COMPILA', Compila, Err);
  // frames and data modules (VCL project)
  Sale := Llama('delphi_create', ['kind', 'frame-vcl', 'name', 'UFrameLista', 'project', DPR]);
  Check('frame-vcl: CREADO frame', Abre(Sale, SK_CREATE_CREADO_FORM_FMT) and (Sale.Split([#10])[0]).Contains(' frame '),
    Copy(Sale, 1, 300));
  var Src := Rd(Vdir + '\UFrameLista.pas');
  Check('frame-vcl: clase TFrameUFrameLista = class(TFrame)', Src.Contains('TFrameUFrameLista = class(TFrame)'), Src);
  Check('frame-vcl: sin variable global (como el IDE)', not Src.Contains('FrameUFrameLista: TFrameUFrameLista;'), Src);
  var Dfm := Rd(Vdir + '\UFrameLista.dfm');
  Check('frame-vcl: dfm con TabOrder', Dfm.StartsWith('object FrameUFrameLista: TFrameUFrameLista') and
    Dfm.Contains('TabOrder = 0'), Dfm);
  DprLeido := Rd(DPR);
  Check('frame-vcl: uses con {FrameUFrameLista: TFrame}',
    DprLeido.Contains('UFrameLista in ''UFrameLista.pas'' {FrameUFrameLista: TFrame}'), DprLeido);
  Check('frame-vcl: SIN CreateForm', DprLeido.Contains('UFrameLista in ''UFrameLista.pas''') and
    not DprLeido.Contains('CreateForm(TFrameUFrameLista'), DprLeido);
  Xml := Rd(Dproj);
  M := TRegEx.Match(Xml, '<DCCReference ' +
      'Include="UFrameLista.pas">\s*<Form>FrameUFrameLista</Form>\s*<FormType>dfm</FormType>\s*<DesignClass>TFrame</DesignClass>\s*</DCCReference>');
  Check('frame-vcl: DCCReference con DesignClass TFrame', M.Success, Cola(Xml, 1500));
  Sale := Llama('delphi_create', ['kind', 'datamodule', 'name', 'UDatos', 'project', DPR, 'formname', 'DMDatos']);
  Check('datamodule: CREADO data module', Abre(Sale, SK_CREATE_CREADO_FORM_FMT) and
    (Sale.Split([#10])[0]).Contains(' data module '), Copy(Sale, 1, 300));
  Src := Rd(Vdir + '\UDatos.pas');
  Check('datamodule: clase + var + CLASSGROUP Vcl', Src.Contains('TDMDatos = class(TDataModule)') and
    Src.Contains('DMDatos: TDMDatos;') and Src.Contains('{%CLASSGROUP ''Vcl.Controls.TControl''}'), Src);
  Check('datamodule: dfm Height/Width', Rd(Vdir + '\UDatos.dfm').Contains('Height = 480'), '');
  DprLeido := Rd(DPR);
  Check('datamodule: uses con {DMDatos: TDataModule}', DprLeido.Contains('UDatos in ''UDatos.pas'' {DMDatos: TDataModule}'),
    DprLeido);
  Check('datamodule: CreateForm SI', DprLeido.Contains('Application.CreateForm(TDMDatos, DMDatos);'), DprLeido);
  Check('datamodule: DCCReference con DesignClass TDataModule', Rd(Dproj).Contains('<DesignClass>TDataModule</DesignClass>'),
    '');
  Compila := Construye(Srv, Dproj, Err);
  Check('build: frame + datamodule COMPILAN', Compila, Err);
  // a frame WITH its form to a subfolder, and fix-references: DesignClass kept, still no CreateForm
  Sale := Llama('delphi_move', ['path', Vdir + '\UFrameLista.*', 'dest', Vdir + '\frames']);
  Check('move frame UFrameLista.*: MOVIDOS los dos', Abre(Sale, SK_MOVE_MOVIDO_FMT) and
    Existe(Vdir + '\frames\UFrameLista.dfm'), Copy(Sale, 1, 300));
  Sale := Llama('delphi_config', ['project', Dproj, 'command', 'fix-references']);
  DprLeido := Rd(DPR);
  Check('fix-references del frame: {FrameUFrameLista: TFrame} con la ruta nueva',
    DprLeido.Contains('UFrameLista in ''frames\UFrameLista.pas'' {FrameUFrameLista: TFrame}'), Copy(Sale, 1, 300) + DprLeido);
  Check('fix-references del frame: sigue sin CreateForm y con su DesignClass',
    not DprLeido.Contains('CreateForm(TFrameUFrameLista') and
    TRegEx.Match(Rd(Dproj), '<DCCReference ' +
        'Include="frames\\UFrameLista.pas">\s*<Form>FrameUFrameLista</Form>\s*<FormType>dfm</FormType>\s*<DesignClass>TFrame</DesignClass>').Success, Cola(Rd(Dproj), 1500));
  // delete the data module WITH its form: the project keeps listing it, and the note says so
  Sale := Llama('delphi_delete', ['path', Vdir + '\UDatos.*']);
  Check('delete datamodule UDatos.*: BORRADOS los dos, y FILE-046 nombra el .dpr',
    Abre(Sale, SK_FILE_BORRADO_PAPELERA_FMT) and not Existe(Vdir + '\UDatos.pas') and not Existe(Vdir + '\UDatos.dfm') and
    Es(Sale, SN_REFERENCIAS_A_LO_BORRADO_FMT) and Sale.Contains('App.dpr'), Copy(Sale, 1, 600));
  Sale := Llama('delphi_config', ['project', Dproj, 'command', 'remove-unit', 'path', Vdir + '\UDatos.pas']);
  DprLeido := Rd(DPR);
  Check('remove-unit del datamodule borrado: sin uses ni CreateForm', not DprLeido.Contains('UDatos') and
    not DprLeido.Contains('DMDatos'), DprLeido);
  Compila := Construye(Srv, Dproj, Err);
  Check('build: tras frame movido + dm borrado COMPILA', Compila, Err);
  // FMX project: frame-fmx, datamodule (FMX classgroup), form-fmx
  Fdir := Base + '\Movil';
  Fdpr := Fdir + '\Movil.dpr';
  var Fdproj := Fdir + '\Movil.dproj';
  Sale := Llama('delphi_create', ['kind', 'project-fmx', 'dir', Fdir, 'name', 'Movil']);
  Check('create: proyecto FMX', Abre(Sale, SK_CREATE_CREADO_PROYECTO_FMT), Copy(Sale, 1, 200));
  Sale := Llama('delphi_create', ['kind', 'frame-fmx', 'name', 'UFrameFicha', 'project', Fdproj]);
  Check('frame-fmx: CREADO frame', Abre(Sale, SK_CREATE_CREADO_FORM_FMT) and (Sale.Split([#10])[0]).Contains(' frame '),
    Copy(Sale, 1, 300));
  var Fmx := Rd(Fdir + '\UFrameFicha.fmx');
  Check('frame-fmx: fmx con Size.PlatformDefault', Fmx.Contains('Size.PlatformDefault = False'), Fmx);
  Check('frame-fmx: DCCReference FormType fmx + TFrame',
    TRegEx.Match(Rd(Fdproj), 'Include="UFrameFicha.pas">\s*<Form>FrameUFrameFicha</Form>\s*<FormType>fmx</FormType>\s*<DesignClass>TFrame</DesignClass>').Success, Cola(Rd(Fdproj), 1200));
  Sale := Llama('delphi_create', ['kind', 'datamodule', 'name', 'UDM', 'project', Fdproj]);
  Check('datamodule FMX: CREADO', Abre(Sale, SK_CREATE_CREADO_FORM_FMT) and (Sale.Split([#10])[0]).Contains(' data module '),
    Copy(Sale, 1, 200));
  Src := Rd(Fdir + '\UDM.pas');
  Check('datamodule FMX: CLASSGROUP FMX', Src.Contains('{%CLASSGROUP ''FMX.Controls.TControl''}'), Src);
  Check('datamodule FMX: designer .dfm (no .fmx)', Existe(Fdir + '\UDM.dfm') and not Existe(Fdir + '\UDM.fmx'), '');
  Check('datamodule FMX: DCCReference FormType dfm',
    TRegEx.Match(Rd(Fdproj), 'Include="UDM.pas">\s*<Form>DMUDM</Form>\s*<FormType>dfm</FormType>\s*<DesignClass>TDataModule').Success, Cola(Rd(Fdproj), 1200));
  Sale := Llama('delphi_create', ['kind', 'form-fmx', 'name', 'USegunda', 'project', Fdproj]);
  Check('form-fmx: CREADO', Abre(Sale, SK_CREATE_CREADO_FORM_FMT) and (Sale.Split([#10])[0]).Contains(' form '),
    Copy(Sale, 1, 200));
  Compila := Construye(Srv, Fdproj, Err);
  Check('build: FMX con frame + datamodule + form COMPILA', Compila, Err);
  // v0.42.1: review fixes (2) comment/directive-aware uses parser
  var Rdir := Base + '\Rev';
  CreaCarpeta(Rdir);
  var Rdpr := Rdir + '\Rev.dpr';
  EscribeCrudo(Rdpr, '{'#13#10'  header comment'#13#10'  uses nothing, really; honest'#13#10'}'#13#10'program ' +
      'Rev;'#13#10#13#10'{$APPTYPE CONSOLE}'#13#10#13#10'uses'#13#10'  System.SysUtils, // it''s the RTL, see; ' +
      'below'#13#10'  {$IFDEF DEBUG}'#13#10'  UDebug in ''UDebug.pas'','#13#10'  {$ENDIF}'#13#10'  UMain in ' +
      '''UMain.pas'';'#13#10#13#10'begin'#13#10'  Writeln(''hola'');'#13#10'end.'#13#10);
  for var ULeido in ['UDebug', 'UMain', 'UNueva'] do
    EscribeCrudo(Rdir + '\' + ULeido + '.pas', #$EF#$BB#$BF +
      AUtf8(Format('unit %s;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10, [ULeido])));
  Sale := Llama('delphi_config', ['project', Rdpr, 'command', 'add-unit', 'path', Rdir + '\UDebug.pas']);
  // (desde la ronda 4 de la 1.35, USES-027 en todos los escritores de un uses: una unidad que solo esta dentro de un {$IFDEF}
  // esta en unos builds y falta en otros, y add-unit la daba por "ya esta" - Release no compilaba. Esta comprobacion se quedo
  // con el contrato de antes y salio roja desde a50256e5, en una tanda de la pasada del paisaje)
  Check('parser: unit dentro de {$IFDEF} reconocida (USES-027: solo en un condicional, no "ya esta")', Rechazado(Sale) and
    Abre(Sale, SR_USES_EN_CONDICIONAL_FMT), Copy(Sale, 1, 200));
  Sale := Llama('delphi_config', ['project', Rdpr, 'command', 'add-unit', 'path', Rdir + '\UNueva.pas']);
  Check('parser: add-unit con comentarios // y directivas', Abre(Sale, SN_UNIT_ADDED_FMT), Copy(Sale, 1, 200));
  DprLeido := Rd(Rdpr);
  Check('parser: cabecera con "uses" en comentario intacta',
    DprLeido.StartsWith('{'#13#10'  header comment'#13#10'  uses nothing, really; honest'#13#10'}'), Copy(DprLeido, 1, 80));
  Check('parser: program Rev; intacto', DprLeido.Contains('program Rev;'), DprLeido);
  Check('parser: comentario // intacto (sin "stuff" suelto)', DprLeido.Contains('// it''s the RTL, see; below'), DprLeido);
  Check('parser: {$IFDEF}/{$ENDIF} conservados', (Veces('{$IFDEF DEBUG}', DprLeido) = 1) and (Veces('{$ENDIF}', DprLeido) = 1),
    DprLeido);
  Check('parser: UNueva anadida una vez', (Veces('UNueva in ''UNueva.pas''', DprLeido) = 1) and
    (Veces('UDebug in', DprLeido) = 1), DprLeido);
  Sale := Llama('delphi_config', ['project', Rdpr]);
  Units := PorClave(TJson.Cargado(Sale)['units'].Lista, 'unit');
  Check('parser: view sin blobs', Mismos(Menos(Units.Textos, nil), ['UDebug', 'UMain', 'UNueva']), Junta(Units.Textos));
  Sale := Llama('delphi_config', ['project', Rdpr, 'command', 'remove-unit', 'path', Rdir + '\UDebug.pas']);
  DprLeido := Rd(Rdpr);
  Check('parser: remove-unit dentro de IFDEF mantiene las directivas balanceadas', Abre(Sale, SN_UNIT_REMOVED_FMT) and
    not DprLeido.Contains('UDebug') and (Veces('{$IFDEF DEBUG}', DprLeido) = 1) and (Veces('{$ENDIF}', DprLeido) = 1),
    DprLeido);
  Check('parser: UMain sigue', DprLeido.Contains('UMain in ''UMain.pas'''), DprLeido);
  // (3) qualified ancestor + suffix heuristics
  EscribeCrudo(Vdir + '\UPanel.pas', 'unit UPanel;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  Winapi.Windows, ' +
      'Winapi.Messages, System.SysUtils, System.Variants,'#13#10'  System.Classes, Vcl.Graphics, Vcl.Controls, ' +
      'Vcl.Forms, Vcl.Dialogs;'#13#10#13#10'type'#13#10'  TFramePanel = class(Vcl.Forms.TFrame)'#13#10'  ' +
      'private'#13#10'  public'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10'{$R *.dfm}'#13#10#13#10'end.'#13#10);
  EscribeCrudo(Vdir + '\UPanel.dfm', 'object FramePanel: TFramePanel'#13#10'  Left = 0'#13#10'  Top = 0'#13#10'  Width ' +
      '= 320'#13#10'  Height = 240'#13#10'  TabOrder = 0'#13#10'end'#13#10);
  Sale := Llama('delphi_config', ['project', Dproj, 'command', 'add-unit', 'path', Vdir + '\UPanel.pas']);
  DprLeido := Rd(DPR);
  Check('ancestro cualificado: frame sin CreateForm', Abre(Sale, SN_UNIT_ADDED_FORM_FMT) and
    not DprLeido.Contains('CreateForm(TFramePanel'), Copy(Sale, 1, 200) + DprLeido);
  Check('ancestro cualificado: {FramePanel: TFrame} + DesignClass', DprLeido.Contains('{FramePanel: TFrame}') and
    Rd(Dproj).Contains('<DesignClass>TFrame</DesignClass>'), DprLeido);
  EscribeCrudo(Vdir + '\UHost.pas', 'unit UHost;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  ' +
      'Vcl.Forms;'#13#10#13#10'type'#13#10'  TMainframeForm = class(TForm)'#13#10'  end;'#13#10'  TFormHost = ' +
      'class(TMainframeForm)'#13#10'  end;'#13#10#13#10'var'#13#10'  FormHost: ' +
      'TFormHost;'#13#10#13#10'implementation'#13#10#13#10'{$R *.dfm}'#13#10#13#10'end.'#13#10);
  EscribeCrudo(Vdir + '\UHost.dfm', 'object FormHost: TFormHost'#13#10'  Left = 0'#13#10'  Top = 0'#13#10'  ' +
      'ClientHeight = 100'#13#10'  ClientWidth = 100'#13#10'end'#13#10);
  Sale := Llama('delphi_config', ['project', Dproj, 'command', 'add-unit', 'path', Vdir + '\UHost.pas']);
  DprLeido := Rd(DPR);
  Check('ancestro "Mainframe": es un form (CreateForm, sin DesignClass)',
    DprLeido.Contains('CreateForm(TFormHost, FormHost)') and DprLeido.Contains('{FormHost}'), DprLeido);
  Compila := Construye(Srv, Dproj, Err);
  Check('build: frame cualificado + form heredado COMPILAN', Compila, Err);
  // (5) CreateForm right before Application.Run even with an {$IFDEF} CreateForm
  DprLeido := Rd(DPR).Replace('  Application.CreateForm(TFormHost, FormHost);'#13#10, '');
  DprLeido := DprLeido.Replace('  Application.Run;',
    '{$IFDEF DEBUG}'#13#10'  Application.CreateForm(TFormHost, FormHost);'#13#10'{$ENDIF}'#13#10'  Application.Run;');
  EscribeCrudo(DPR, #$EF#$BB#$BF + AUtf8(DprLeido));
  Sale := Llama('delphi_create', ['kind', 'form-vcl', 'name', 'UTardia', 'project', DPR]);
  DprLeido := Rd(DPR);
  var INew := DprLeido.IndexOf('CreateForm(TFormUTardia');
  var IEndif := DprLeido.IndexOf('{$ENDIF}');
  var IRun := DprLeido.IndexOf('Application.Run');
  Check('CreateForm: fuera del {$IFDEF}, justo antes de Application.Run', (IEndif < INew) and (INew < IRun), DprLeido);
  // (6) out-of-tree unit -> ..\ relative include
  var SH := Base + '\shared';
  CreaCarpeta(SH);
  EscribeCrudo(SH + '\UCommon.pas', 'unit UCommon;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10);
  Sale := Llama('delphi_config', ['project', Dproj, 'command', 'add-unit', 'path', SH + '\UCommon.pas']);
  DprLeido := Rd(DPR);
  Check('fuera del arbol: include relativo ..\shared', DprLeido.Contains('UCommon in ''..\shared\UCommon.pas'''), DprLeido);
  Check('fuera del arbol: DCCReference relativo', Rd(Dproj).Contains('Include="..\shared\UCommon.pas"'), '');
  Sale := Llama('delphi_config', ['project', Dproj, 'command', 'remove-unit', 'path', SH + '\UCommon.pas']);
  Check('fuera del arbol: remove limpia .dpr y .dproj', not Rd(DPR).Contains('UCommon') and not Rd(Dproj).Contains('UCommon'),
    Copy(Sale, 1, 200));
  // (7) present by name from another path -> no second DCCReference
  CreaCarpeta(Vdir + '\old');
  EscribeCrudo(Vdir + '\old\UUtil.pas', 'unit ' +
      'UUtil;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10);
  Sale := Llama('delphi_config', ['project', Dproj, 'command', 'add-unit', 'path', Vdir + '\old\UUtil.pas']);
  Check('presente por nombre: sin DCCReference duplicado', Es(Sale, SN_UNIT_PRESENT_FMT) and
    (Veces('UUtil.pas"', Rd(Dproj)) = 1) and not Rd(Dproj).Contains('old\UUtil'), Cola(Rd(Dproj), 800));
  // (8) remove by class, not by variable name alone
  DprLeido := Rd(DPR).Replace('  Application.Run;',
    '  Application.CreateForm(TSplashMain, FormHost);'#13#10'  Application.Run;');
  EscribeCrudo(DPR, #$EF#$BB#$BF + AUtf8(DprLeido));
  Sale := Llama('delphi_config', ['project', Dproj, 'command', 'remove-unit', 'path', Vdir + '\UHost.pas']);
  DprLeido := Rd(DPR);
  Check('remove por clase: CreateForm de otra unit con la misma variable sobrevive',
    not DprLeido.Contains('CreateForm(TFormHost') and DprLeido.Contains('CreateForm(TSplashMain, FormHost)'), DprLeido);
  DprLeido := Rd(DPR).Replace('  Application.CreateForm(TSplashMain, FormHost);'#13#10, '');
  EscribeCrudo(DPR, #$EF#$BB#$BF + AUtf8(DprLeido));
  // (1) a project in the parent folder INSIDE the jail is still handled (BASE is the root here); the outside-jail refusal text
  // is exercised by the guard path
  var Pdpr := Vdir + '\Padre.dpr';
  EscribeCrudo(Pdpr, 'program Padre;'#13#10#13#10'{$APPTYPE CONSOLE}'#13#10#13#10'uses'#13#10'  ' +
      'System.SysUtils,'#13#10'  UOtra in ''src\UOtra.pas'';'#13#10#13#10'begin'#13#10'end.'#13#10);
  Sale := Llama('delphi_delete', ['path', Sub + '\UOtra.pas']);
  Check('padre dentro de la jaula: FILE-046 nombra los dos proyectos que la listan',
    Es(Sale, SN_REFERENCIAS_A_LO_BORRADO_FMT) and Sale.Contains('App.dpr') and Sale.Contains('Padre.dpr'), Copy(Sale, 1, 600));
  for var P in [Dproj, Pdpr] do
    Llama('delphi_config', ['project', P, 'command', 'remove-unit', 'path', Sub + '\UOtra.pas']);
  Check('padre: remove-unit en los dos, limpios', not Rd(Pdpr).Contains('UOtra') and not Rd(DPR).Contains('UOtra'), Rd(Pdpr));
  Compila := Construye(Srv, Dproj, Err);
  Check('build: tras las correcciones COMPILA', Compila, Err);
  // delete of a plain (non-unit) file untouched by all this
  var Txt := Vdir + '\notas.txt';
  EscribeCrudo(Txt, 'x');
  Sale := Llama('delphi_delete', ['path', Txt]);
  Check('delete fichero normal: sin notas de proyecto', Abre(Sale, SK_FILE_BORRADO_PAPELERA_FMT) and
    not Es(Sale, SN_REFERENCIAS_A_LO_BORRADO_FMT) and not Es(Sale, SN_FILE_PAR_PARTIDO_FMT), Sale);
  Writeln;
  // delphi_move copy=true: the same door, a different last step (1.2.2)
  var CdirLeido := Base + '\Copia';
  CreaCarpeta(CdirLeido + '\' + PAPELERA + '\x');
  EscribeCrudo(CdirLeido + '\UOrig.pas', 'unit ' +
      'UOrig;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10);
  EscribeCrudo(CdirLeido + '\UOrig.dfm', 'object FormOrig: TFormOrig'#13#10'end'#13#10);
  var PapeleraAntes := EnLaPapelera(CdirLeido);
  Sale := Llama('delphi_move', ['path', CdirLeido + '\UOrig.pas', 'dest', CdirLeido + '\UCopia.pas', 'copy', True]);
  Check('copy unit: COPIADO y el origen sigue', Abre(Sale, SK_MOVE_COPIADO_FMT) and Existe(CdirLeido + '\UOrig.pas'),
    Copy(Sale, 1, 300));
  Check('copy unit: como la del operador, su cabecera igual (V19)', Rd(CdirLeido + '\UCopia.pas').Contains('unit UOrig;') and
    Rd(CdirLeido + '\UOrig.pas').Contains('unit UOrig;'), Copy(Sale, 1, 300));
  Check('copy unit: el designer no viaja solo (UOrig.* lo llevaria), y FILE-051 lo dice',
    not Existe(CdirLeido + '\UCopia.dfm') and Es(Sale, SN_FILE_PAR_PARTIDO_FMT) and Sale.Contains('UOrig.*'),
    Copy(Sale, 1, 400));
  // HECHOS, no la ausencia de dos notas que copy=true ya no puede dar (una solo la da fix-references y la otra va bajo "not
  // Copy"): no podia fallar desde 546555c (revisor de baterias de la 1.27). Una copia no deja copia de seguridad
  Check('copy unit: sin copia de seguridad (la papelera de la carpeta, como estaba)', not Fallo(Sale) and
    Iguales(EnLaPapelera(CdirLeido), PapeleraAntes),
    Dice([Junta(PapeleraAntes), Junta(EnLaPapelera(CdirLeido)), Copy(Sale, 1, 300)]));
  Sale := Llama('delphi_move', ['path', CdirLeido, 'dest', Base + '\Copia2', 'copy', True]);
  Check('copy carpeta: COPIADO, las dos existen, sin la papelera del origen', Abre(Sale, SK_MOVE_COPIADO_FMT) and
    Existe(Base + '\Copia2\UCopia.pas') and TDirectory.Exists(CdirLeido) and
    not TDirectory.Exists(Base + '\Copia2\' + PAPELERA), Copy(Sale, 1, 300));
  Sale := Llama('delphi_move', ['path', Vdir, 'dest', Base + '\AppCopia', 'copy', True]);
  Check('copy carpeta con .dproj: COPIADA como cualquier carpeta (V19; era MOVE-004)', Abre(Sale, SK_MOVE_COPIADO_FMT) and
    TDirectory.Exists(Base + '\AppCopia'), Copy(Sale, 1, 300));
  if TDirectory.Exists(Base + '\AppCopia') then
    Borra(Base + '\AppCopia');
  Sale := Llama('delphi_move', ['path', CdirLeido + '\UOrig.pas', 'dest', CdirLeido + '\UCopia.pas', 'copy', True]);
  Check('copy sobre destino existente: RECHAZADO, no sobreescribe', Rechazado(Sale) and
    Es(Sale, SR_FILE_DESTINO_YA_EXISTE_FMT), Copy(Sale, 1, 200));
  // the destination of a move never lands in a dead folder (25-sep-2026, approved by David): temp, __history and trash are
  // refused; moving OUT of them (restore, keep a capture) is the source and stays free. ----
  var Mdir := Base + '\MoveMuerto';
  CreaCarpeta(Mdir + '\' + TEMPORALES);
  EscribeDos(Mdir + '\a.txt', 'x');
  EscribeDos(Mdir + '\' + TEMPORALES + '\b.txt', 'y');
  Sale := Llama('delphi_move', ['path', Mdir + '\a.txt', 'dest', Mdir + '\' + TEMPORALES + '\a.txt']);
  Check('move HACIA __delphi-temp: RECHAZADO, el origen sigue', Rechazado(Sale) and Es(Sale, SR_GUARD_DEAD_TEMP) and
    Existe(Mdir + '\a.txt'), Copy(Sale, 1, 200));
  Sale := Llama('delphi_move', ['path', Mdir + '\a.txt', 'dest', Mdir + '\__history\a.txt']);
  Check('move HACIA __history: RECHAZADO', Rechazado(Sale) and Es(Sale, SR_GUARD_DEAD_IDE), Copy(Sale, 1, 200));
  Sale := Llama('delphi_move', ['path', Mdir + '\' + TEMPORALES + '\b.txt', 'dest', Mdir + '\b.txt']);
  Check('move DESDE __delphi-temp a una carpeta normal: permitido', Abre(Sale, SK_MOVE_MOVIDO_FMT) and Existe(Mdir + '\b.txt'),
    Copy(Sale, 1, 200));
  Cierra(Srv);
end;

initialization
  Apunta('project_units', 'project units battery', TProjectUnits);

end.
