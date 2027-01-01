unit Bat.DirigidoQwen4135;

{ 1.35: lo que encontro el dirigido de la 1.35 con qwen4-35b-a3b-nvfp4 por Hermes en la VM (18-dic-2026), medido
  aqui antes de arreglarlo (los tres primeros, iguales en la 1.34.0: no eran de la 1.35).

    Q1 delphi_move de un .dproj a otro nombre en su carpeta, sin su .dpr: MOVE-029 dice que el .dproj y su fuente
       principal se llaman distinto y que el build fallara (ROJO: nada lo decia). Medido el juez: msbuild nombra el
       .res por el .dproj ($(MSBuildProjectName), CodeGear.Delphi.Targets) y el ($R *.res) del .dpr pide el suyo
    Q2 ...y su build falla (E1026) con projectNameNote, BUILD-085, que dice la causa y save-as (ROJO)
    Q3 (guarda) de vuelta a su nombre: sin MOVE-029, y el build compila sin projectNameNote
    Q4 set con items de DOS entradas del MISMO componente (Text y Tag de un boton): el alsoWritten de la primera no
       trae el Tag de la segunda, y la nota cuenta UN componente (ROJO: "Tag = 2" con DSGN-189, "Set 2 components")
    Q5 (guarda) lo que el escritor del IDE escribe de verdad sigue en alsoWritten: el Width de un TListBox FMX en la
       misma tanda que el Text de otro componente
    Q6 check-binding de un form que cuadra con unitsTheIdeAdds no vacio: su nota lo dice (DSGN-273) (ROJO: solo
       DSGN-034, y quien leia clean=true no lo veia)

  Y lo que encontro el COMPLETO con el mismo modelo (preexistente):

    Q7 delphi_create de un proyecto en una unidad virtual que esta sesion no sirve (srvz:\X): CFG-006 con las que si
       sirve, como delphi_move (ROJO: GUARD-021 "is a RELATIVE path" y "Repeat with the full path")
    Q8 ...y una unidad suelta (kind=unit sin project) en ella: CFG-006 (ROJO: CREATE-002, "dir = the ABSOLUTE folder")
    Q9 (guarda) una de verdad relativa sigue como antes: el proyecto, GUARD-021; la unidad suelta, CREATE-002

  De tests\python\test_dirigido_qwen4_135.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TDirigidoQwen4135 = class(TPrueba)
  strict private
    function D(const Kw: array of const): string;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TDirigidoQwen4135.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TDirigidoQwen4135.D(const Kw: array of const): string;
begin
  Result := Llama('delphi_designer', Kw, 300);
end;

procedure TDirigidoQwen4135.Mide;
begin
  for var Sub in ['uno', 'dos'] do
    CreaCarpeta(Jaula + '\' + Sub);
  var SRV_ := Base + '\srv';
  Arranca([], 300);
  for var Fw in ['vcl', 'fmx'] do
  begin
    var RLeido := EsperaTabla(Srv, Fw);
    Check(Format('fixture: tabla del disenador %s lista', [Fw]), TablaLista(RLeido), Copy(RLeido, 1, 200));
  end;
  // Q1-Q3
  var UNO := Jaula + '\uno';
  Llama('delphi_create', ['kind', 'project-console', 'name', 'Uno', 'dir', UNO]);
  var R := Llama('delphi_move', ['path', UNO + '\Uno.dproj', 'dest', UNO + '\UnoB.dproj']);
  Check('Q1 un .dproj renombrado sin su .dpr: MOVE-029, con su fuente y save-as (ROJO: nada lo decia)', not Fallo(R) and
    Es(R, SN_MOVE_PROYECTO_OTRO_NOMBRE_FMT) and R.Contains('Uno.dpr') and R.Contains('save-as'), Copy(R, 1, 600));
  var B := Llama('delphi_build', ['project', UNO + '\UnoB.dproj'], 600);
  var J := TJson.De(B);
  Check('Q2 ...su build falla (E1026 del .res) con projectNameNote, BUILD-085 (ROJO)', J['success'].No and
    J['errors'].Txt.Contains('E1026') and Es(IfThen(J['projectNameNote'].Algo, J['projectNameNote'].Txt, ''),
    SN_BUILD_PROYECTO_OTRO_NOMBRE_FMT), Copy(B, 1, 700));
  R := Llama('delphi_move', ['path', UNO + '\UnoB.dproj', 'dest', UNO + '\Uno.dproj']);
  B := Llama('delphi_build', ['project', UNO + '\Uno.dproj'], 600);
  J := TJson.De(B);
  Check('Q3 (guarda) de vuelta a su nombre: sin MOVE-029, y compila sin projectNameNote', not Fallo(R) and
    not Es(R, SN_MOVE_PROYECTO_OTRO_NOMBRE_FMT) and J['success'].Si and not J.Trae('projectNameNote'),
    Dice([Copy(R, 1, 300), Copy(B, 1, 400)]));
  // Q4-Q5
  var DOS := Jaula + '\dos';
  Llama('delphi_create', ['kind', 'project-fmx', 'name', 'Dos', 'dir', DOS]);
  var F := Ficheros(DOS, '*.fmx')[0];
  var P := F.Substring(0, Length(F) - 4) + '.pas';
  var R0 := D(['command', 'insert', 'path', F, 'items',
    Lista([Obj(['classname', 'TButton', 'component', 'Boton', 'props', 'Text=F1']),
    Obj(['classname', 'TListBox', 'component', 'Lista'])])]);
  R := D(['command', 'set', 'path', F, 'items', Lista([Obj(['component', 'Boton', 'prop', 'Text', 'value', 'F1b']),
    Obj(['component', 'Boton', 'prop', 'Tag', 'value', '2'])])]);
  J := TJson.De(R);
  var Items := J['items'];
  var Primero_: TJson;
  if Items.Algo then
    Primero_ := Items.Debe('[0]')
  else
    Primero_ := TJson.De('{}');
  // (desde la 1.38 van en UNA respuesta, la del componente, con sus dos propiedades)
  Check('Q4 set con items de dos entradas del mismo componente: el alsoWritten de la primera no trae el Tag de la ' +
      'segunda, y la nota cuenta un componente (ROJO: "Tag = 2" y "Set 2 components")', not Fallo(R0) and not Fallo(R) and
    Iguales(J.TextosDe(['items', 'props', 'prop']), ['Text', 'Tag']) and
    not IfThen(Primero_['alsoWritten'].Algo, Primero_['alsoWritten'].Txt, '').Contains('Tag = 2') and
    J['note'].Trae('Set 1 component(s)'), Copy(R, 1, 700));
  R := D(['command', 'set', 'path', F, 'items', Lista([Obj(['component', 'Boton', 'prop', 'Text', 'value', 'F1c']),
    Obj(['component', 'Lista', 'prop', 'Width', 'value', '150'])])]);
  J := TJson.De(R);
  Items := J['items'];
  var LaLista: TJson;
  if Length(Items.Lista) > 1 then
    LaLista := Items.Debe('[1]')
  else
    LaLista := TJson.De('{}');
  Check('Q5 (guarda) el Width de un TListBox FMX en una tanda con otro componente: su alsoWritten sigue diciendo lo que ' +
      'escribe el escritor del IDE (Size.*), y la nota cuenta dos componentes', not Fallo(R) and
    (LaLista['alsoWritten'].Txt + LaLista['props'].Txt).Contains('Size.') and J['note'].Trae('Set 2 component(s)'),
    Copy(R, 1, 900));
  // Q6
  R0 := Llama('delphi_edit', ['path', P, 'removeuses', 'FMX.Controls.Presentation', 'section', 'interface']);
  var Cb := TJson.De(D(['command', 'check-binding', 'path', F]));
  Check('Q6 check-binding de un form que cuadra con unitsTheIdeAdds no vacio: su nota lo dice (DSGN-273) (ROJO)',
    not Fallo(R0) and Cb['clean'].Si and Cb['unitsTheIdeAdds'].Algo and
    Es(IfThen(Cb['note'].Algo, Cb['note'].Txt, ''), SN_DESIGNER_BINDING_IDE_ANADE_FMT), Copy(Cb.Txt, 1, 700));
  // Q7-Q9
  var R1 := Llama('delphi_create', ['kind', 'project-console', 'name', 'PFuera', 'dir', 'srvz:\TestFuera']);
  Llama('delphi_workspace', []);
  Check('Q7 un proyecto en una unidad virtual que la sesion no sirve: CFG-006, como delphi_move (ROJO: GUARD-021)',
    Abre(R1, SR_UNIT_UNKNOWN_FMT) and not Es(R1, SR_GUARD_RUTA_RELATIVA_FMT), Copy(R1, 1, 400));
  var R2 := Llama('delphi_create', ['kind', 'unit', 'name', 'UFuera', 'dir', 'srvz:\TestFuera']);
  Llama('delphi_workspace', []);
  Check('Q8 ...y una unidad suelta en ella: CFG-006 (ROJO: CREATE-002)', Abre(R2, SR_UNIT_UNKNOWN_FMT) and
    not Es(R2, SR_CREATE_UNIT_NEED_PROJECT), Copy(R2, 1, 400));
  var R3 := Llama('delphi_create', ['kind', 'project-console', 'name', 'PRel', 'dir', 'Relativa']);
  Llama('delphi_workspace', []);
  var R4 := Llama('delphi_create', ['kind', 'unit', 'name', 'URel', 'dir', 'Relativa']);
  Check('Q9 (guarda) una de verdad relativa, como antes: el proyecto GUARD-021, la unidad suelta CREATE-002',
    Abre(R3, SR_GUARD_RUTA_RELATIVA_FMT) and Abre(R4, SR_CREATE_UNIT_NEED_PROJECT), Dice([Copy(R3, 1, 300), Copy(R4, 1, 300)]));
end;

initialization
  Apunta('dirigido_qwen4_135', '1.35: lo que encontro el dirigido con Qwen4 por Hermes', TDirigidoQwen4135);

end.
