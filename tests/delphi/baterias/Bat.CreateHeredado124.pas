unit Bat.CreateHeredado124;

{ V76 y V77 de la 1.24, de punta a punta: lo que escribe el servidor tiene que compilar y
  abrir. V76: delphi_create hereda de un form o frame del proyecto (ningun escritor creaba un
  form heredado). V77: insert de un frame del proyecto (DSGN-015; a mano eran tres llamadas mas).

    H1 kind=form-vcl con ancestor: inherited en el form, class(TFormBase) y su unidad en el uses
    H2 se dibuja con lo del ancestro
    H3 un frame heredado de otro frame
    H4 FMX igual
    H5 un ancestor que el proyecto no lista: CREATE-038, nada creado
    H6 un frame de ancestro de una form: CREATE-039, nada creado
    H7 ancestor con un kind que no lo lleva: se dice
    I1 insert de un frame del proyecto en el heredado, con su campo
    B1 todo eso COMPILA con dcc (delphi_build): el juez de verdad
    B2 check-binding lo da por bueno

  ROJO contra un build sin los arreglos.

  De tests\python\test_create_heredado_124.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TCreateHeredado124 = class(TPrueba)
  strict private
    function J(const R: string): TJson;
    function LeeUno(const Partes: TArray<string>): string;
    function Crea(const A: array of const): string;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TCreateHeredado124.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TCreateHeredado124.J(const R: string): TJson;
begin
  try
    Exit(TJson.Cargado(R));
  except
    Exit(TJson.De('{}'));
  end;
end;

function TCreateHeredado124.LeeUno(const Partes: TArray<string>): string;
begin
  Result := TextoUtf8(string.Join('\', Partes));
end;

function TCreateHeredado124.Crea(const A: array of const): string;
begin
  Result := Llama('delphi_create', A, 120);
end;

procedure TCreateHeredado124.Mide;
begin
  Arranca([], 400);
  // VCL
  var DIR := Jaula + '\App';
  var R := Crea(['kind', 'project-vcl', 'name', 'App', 'dir', DIR]);
  Check('fixture: proyecto VCL', not Fallo(R), Copy(R, 1, 200));
  var DPR := DIR + '\App.dpr';
  var Dproj := DIR + '\App.dproj';
  R := Crea(['kind', 'form-vcl', 'name', 'UBase', 'project', Dproj, 'formname', 'FormBase', 'dir', 'base']);
  Check('fixture: el ancestro, en otra carpeta', not Fallo(R), Copy(R, 1, 200));
  R := Llama('delphi_designer', ['command', 'insert', 'path', DIR + '\base\UBase.dfm', 'classname', 'TButton', 'component',
    'ButtonBase'], 240);
  Check('fixture: un boton en el ancestro', not Fallo(R), Copy(R, 1, 300));
  R := Crea(['kind', 'form-vcl', 'name', 'UHija', 'project', Dproj, 'formname', 'FormHija', 'ancestor', 'TFormBase', 'dir',
    'forms']);
  var Dfm := LeeUno([DIR, 'forms', 'UHija.dfm']);
  var Pas := LeeUno([DIR, 'forms', 'UHija.pas']);
  Check('H1 form heredado: inherited, class(TFormBase) y su unidad en el uses', not Fallo(R) and
    Dfm.StartsWith('inherited FormHija: TFormHija') and Pas.Contains('TFormHija = class(TFormBase)') and
    (Pas.Split(['type'])[0]).Contains('UBase;'), Dice([Copy(R, 1, 300), Dfm, Copy(Pas, 1, 300)]));
  var Hija := DIR + '\forms\UHija.dfm';
  R := Llama('delphi_designer', ['command', 'preview', 'path', Hija, 'component', 'ButtonBase', 'out', Jaula + '\h.png'], 240);
  Check('H2 se dibuja con lo del ancestro', Length((J(R)['componentRect'].Txt).Split([','])) = 4, Copy(R, 1, 400));
  R := Crea(['kind', 'frame-vcl', 'name', 'UFr', 'project', Dproj, 'formname', 'Frame1', 'dir', 'frames']);
  Check('fixture: un frame', not Fallo(R), Copy(R, 1, 200));
  R := Crea(['kind', 'frame-vcl', 'name', 'UFrHijo', 'project', Dproj, 'formname', 'FrameHijo', 'ancestor', 'TFrame1', 'dir',
    'frames2']);
  Check('H3 un frame heredado de otro frame', not Fallo(R) and
    LeeUno([DIR, 'frames2', 'UFrHijo.dfm']).StartsWith('inherited FrameHijo: TFrameHijo') and
    not LeeUno([DIR, 'frames2', 'UFrHijo.dfm']).Contains('Caption') and
    LeeUno([DIR, 'frames2', 'UFrHijo.pas']).Contains('class(TFrame1)'), Copy(R, 1, 300));
  R := Crea(['kind', 'form-vcl', 'name', 'UNada', 'project', Dproj, 'ancestor', 'TNoEsta']);
  Check('H5 un ancestor que el proyecto no lista: CREATE-038, nada creado', Abre(R, SR_CREATE_ANCESTRO_NO_ESTA_FMT) and
    not Existe(DIR + '\UNada.pas'), Copy(R, 1, 300));
  R := Crea(['kind', 'form-vcl', 'name', 'UNada', 'project', Dproj, 'ancestor', 'TFrame1']);
  Check('H6 un frame de ancestro de una form: CREATE-039, nada creado', Abre(R, SR_CREATE_ANCESTRO_OTRA_RAIZ_FMT) and
    not Existe(DIR + '\UNada.pas'), Copy(R, 1, 300));
  R := Crea(['kind', 'datamodule', 'name', 'UDatos', 'project', Dproj, 'formname', 'Datos1', 'dir', 'datos']);
  Check('fixture: un data module', not Fallo(R), Copy(R, 1, 200));
  R := Crea(['kind', 'form-vcl', 'name', 'UNada', 'project', Dproj, 'ancestor', 'TDatos1']);
  Check('H6b un data module de ancestro de una form: CREATE-039 (su form llevaria un Caption que no publica), nada creado',
    Abre(R, SR_CREATE_ANCESTRO_OTRA_RAIZ_FMT) and not Existe(DIR + '\UNada.pas'), Copy(R, 1, 300));
  R := Crea(['kind', 'unit', 'name', 'UNada', 'project', Dproj, 'ancestor', 'TFormBase']);
  Check('H7 ancestor con kind=unit: se dice, no se ignora', Abre(R, SR_CREATE_NO_VA_CON_KIND_FMT) and R.Contains('ancestor'),
    Copy(R, 1, 300));
  // V77: el frame dentro del heredado, en otra carpeta las dos cosas
  R := Llama('delphi_designer', ['command', 'insert', 'path', Hija, 'classname', 'TFrame1'], 240);
  Check('I1 insert del frame en el heredado: inline, campo y unidad', not Fallo(R) and
    LeeUno([DIR, 'forms', 'UHija.dfm']).Contains('inline Frame11: TFrame1') and
    LeeUno([DIR, 'forms', 'UHija.pas']).Contains('Frame11: TFrame1;') and
    (LeeUno([DIR, 'forms', 'UHija.pas']).Split(['type'])[0]).Contains('UFr'), Copy(R, 1, 600));
  R := Llama('delphi_build', ['project', Dproj, 'platform', 'Win64', 'config', 'Debug'], 300);
  Check('B1 todo compila con dcc', J(R)['success'].Si, Copy(R, 1, 600));
  R := Llama('delphi_designer', ['command', 'check-binding', 'path', Hija], 120);
  var JLeido := J(R);
  // las claves que check-binding EMITE (Lsp.DesignerBinding): miraba missingFields y orphanFields, que no existen, y se
  // quedaba en not rechazado (revisor de baterias de la 1.27)
  Check('B2 check-binding: nada que decir del form contra su clase', not Fallo(R) and JLeido['clean'].Si and
    not (JLeido['componentsWithoutField'].Algo) and not (JLeido['fieldsWithoutComponent'].Algo), Copy(R, 1, 500));
  // FMX
  var Dirf := Jaula + '\AppF';
  Crea(['kind', 'project-fmx', 'name', 'AppF', 'dir', Dirf]);
  var Dprojf := Dirf + '\AppF.dproj';
  Crea(['kind', 'form-fmx', 'name', 'UBaseF', 'project', Dprojf, 'formname', 'FormBaseF', 'dir', 'base']);
  R := Crea(['kind', 'form-fmx', 'name', 'UHijaF', 'project', Dprojf, 'formname', 'FormHijaF', 'ancestor', 'TFormBaseF', 'dir',
    'forms']);
  Check('H4 FMX: form heredado', not Fallo(R) and
    LeeUno([Dirf, 'forms', 'UHijaF.fmx']).StartsWith('inherited FormHijaF: TFormHijaF') and
    LeeUno([Dirf, 'forms', 'UHijaF.pas']).Contains('class(TFormBaseF)'), Copy(R, 1, 300));
  R := Llama('delphi_build', ['project', Dprojf, 'platform', 'Win64', 'config', 'Debug'], 300);
  Check('H4b FMX compila', J(R)['success'].Si, Copy(R, 1, 500));
end;

initialization
  Apunta('create_heredado_124', 'formas heredadas y frames del proyecto (V76, V77)', TCreateHeredado124);

end.
