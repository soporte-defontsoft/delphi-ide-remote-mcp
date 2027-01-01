unit Bat.Autocreate129;

{ 1.29 (informe de un agente del 7-nov-2026): delphi_create de un data module o un form siempre anadia
  Application.CreateForm al .dpr, como el IDE por defecto; un proyecto que los crea a demanda (una funcion los crea
  cuando un frame los pide antes) acababa con los dos caminos y EComponentError. autocreate=no lo registra sin
  CreateForm, como "Available forms" en las opciones del proyecto; delphi_config add-unit tambien lo lleva.

    C1 datamodule autocreate=no: en el uses del .dpr y en el .dproj, sin CreateForm
    C2 control: datamodule sin decir nada: con su CreateForm (como el IDE)
    C3 form-vcl autocreate=no: sin CreateForm
    C4 add-unit autocreate=no de una unit que ya lo tenia: su CreateForm se va
    C5 autocreate=quizas: CREATE-041 y nada creado
    C6 autocreate en un frame (que no se crea al arrancar): no va con ese kind

  De tests\python\test_autocreate_129.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TAutocreate129 = class(TPrueba)
  strict private
    P: string;
    function Dpr: string;
  public
    procedure Mide; override;
  end;

function TAutocreate129.Dpr: string;
begin
  Result := TextoUtf8(P + '\App.dpr');
end;

procedure TAutocreate129.Mide;
begin
  P := Jaula + '\App';
  Arranca([], 120);
  Llama('delphi_create', ['kind', 'project-vcl', 'name', 'App', 'dir', P]);
  var Dproj := P + '\App.dproj';
  var R := Llama('delphi_create', ['kind', 'datamodule', 'name', 'UIconos', 'project', Dproj, 'autocreate', 'no']);
  var T := Dpr;
  Check('C1 datamodule autocreate=no: registrado sin CreateForm', not Fallo(R) and T.Contains('UIconos') and
    not T.Contains('CreateForm(TDMUIconos') and TextoUtf8(Dproj).Contains('UIconos.pas'), Dice([Copy(R, 1, 200), T]));
  // ...y la respuesta lo DICE (CFG-155): solo faltaba el CFG-043, y habia que leer el .dpr (Hermes, dirigido 1.29)
  Check('C1b ...y la respuesta dice que va sin CreateForm (CFG-155). ROJO contra 28ddda3f', Es(R, SN_UNIT_SIN_CREATEFORM) and
    not Es(R, SN_UNIT_CREATEFORM), Copy(R, 1, 400));
  R := Llama('delphi_create', ['kind', 'datamodule', 'name', 'UDatos', 'project', Dproj]);
  Check('C2 control: un datamodule sin decir nada lleva su CreateForm', Dpr.Contains('CreateForm(TDMUDatos, DMUDatos)'),
    Dice([Copy(R, 1, 200), Dpr]));
  Check('C2b ...y su respuesta dice CFG-043, no CFG-155', Es(R, SN_UNIT_CREATEFORM) and not Es(R, SN_UNIT_SIN_CREATEFORM),
    Copy(R, 1, 400));
  R := Llama('delphi_create', ['kind', 'form-vcl', 'name', 'UOpciones', 'project', Dproj, 'autocreate', 'false']);
  Check('C3 form-vcl autocreate=false: sin CreateForm', not Fallo(R) and not Dpr.Contains('CreateForm(TFormUOpciones'),
    Dice([Copy(R, 1, 200), Dpr]));
  R := Llama('delphi_config', ['command', 'add-unit', 'project', Dproj, 'path', P + '\UDatos.pas', 'autocreate', 'no']);
  Check('C4 add-unit autocreate=no de una unit que ya lo tenia: su CreateForm se va', not Fallo(R) and
    not Dpr.Contains('CreateForm(TDMUDatos') and Dpr.Contains('UDatos'), Dice([Copy(R, 1, 200), Dpr]));
  R := Llama('delphi_create', ['kind', 'datamodule', 'name', 'UMal', 'project', Dproj, 'autocreate', 'quizas']);
  Check('C5 autocreate=quizas: CREATE-041 y nada creado', Es(R, SR_CREATE_AUTOCREATE_NO_ES_SINO_FMT) and
    not Existe(P + '\UMal.pas'), Copy(R, 1, 200));
  R := Llama('delphi_create', ['kind', 'frame-vcl', 'name', 'UMarco', 'project', Dproj, 'autocreate', 'no']);
  Check('C6 autocreate con un frame: no va con ese kind', Es(R, SR_CREATE_NO_VA_CON_KIND_FMT), Copy(R, 1, 200));
end;

initialization
  Apunta('autocreate_129', 'delphi_create autocreate (1.29)', TAutocreate129);

end.
