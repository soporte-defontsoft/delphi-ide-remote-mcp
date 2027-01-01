unit Bat.CreateformConsola1193;

{ CFG-042 anunciaba " [CFG-043] + Application.CreateForm" sin escribirlo (Hermes,
  informe 1938c sobre la 1.19.2; medido el 15-oct): un form VCL en un proyecto de
  CONSOLA entra en la uses y en el .dproj, pero no hay Application.Run ni otro
  CreateForm donde colgarlo; CFG-046 lo decia en la linea siguiente y el .dpr no lo
  tenia. El mensaje miraba si el form NECESITA CreateForm, no si InsertCreateForm lo
  escribio (P9 lo arreglo solo para los paquetes; esto es su gemelo). Ahora CFG-043
  sale solo cuando el CreateForm esta en el .dpr.

    F1 create form-vcl en un proyecto de consola: sin CFG-043, con CFG-046, y el .dpr
       sin CreateForm (ROJO en produccion)
    F2 add-unit de un form existente en otro proyecto de consola: lo mismo (ROJO)
    C1 control: form-vcl en un proyecto VCL: CFG-043 y el CreateForm en el .dpr
    V1 un form cuya unidad NO declara su variable global (revisor de la 1.38): add-unit no escribe el CreateForm, lo
       dice (CFG-180) y el proyecto compila (ROJO: lo escribia con el Name del designer y dcc daba E2003)
    V2 ...y si la variable se llama de otra forma, el CreateForm lleva la que hay

  De tests\python\test_createform_consola_1193.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TCreateformConsola1193 = class(TPrueba)
  strict private
    Pvcl: string;
    VCL: string;
    function Crea(const Kw: array of const): string;
    function Dpr(const Dir: string; const Nombre: string): string;
    function ConVariable(const Nombre: string; const Quita: string; const Pon_: string): string;
    function Construye: TJson;
  public
    procedure Mide; override;
  end;

function TCreateformConsola1193.Crea(const Kw: array of const): string;
begin
  Result := Llama('delphi_create', Kw, 180);
end;

function TCreateformConsola1193.Dpr(const Dir: string; const Nombre: string): string;
begin
  Result := TextoUtf8(Jaula + '\' + Dir + '\' + Nombre + '.dpr');
end;

{ Un form nuevo del proyecto, fuera de el y con su linea de variable cambiada: (su .pas, la linea). }
function TCreateformConsola1193.ConVariable(const Nombre: string; const Quita: string; const Pon_: string): string;
begin
  var R := Crea(['kind', 'form-vcl', 'name', Nombre, 'project', Pvcl]);
  Exige(not Fallo(R), R);
  R := Llama('delphi_config', ['command', 'remove-unit', 'project', Pvcl, 'path', VCL + '\' + Nombre + '.pas'], 180);
  Exige(not Fallo(R), R);
  var P := VCL + '\' + Nombre + '.pas';
  var T := TextoUtf8(P);
  var Linea := Format('  Form%s: TForm%s;', [Nombre, Nombre]);
  Exige(T.Contains(Quita) and T.Contains(Linea), T);
  EscribeCrudo(P, #$EF#$BB#$BF + AUtf8(T.Replace(Quita, Pon_).Replace(#10, #13#10)));
  Result := P;
end;

function TCreateformConsola1193.Construye: TJson;
begin
  Result := TJson.De(Llama('delphi_build', ['project', Pvcl, 'platform', 'Win64'], 300));
end;

procedure TCreateformConsola1193.Mide;
begin
  Arranca([], 180);
  Crea(['kind', 'project-console', 'name', 'PCons1', 'dir', Jaula + '\cons1']);
  var R := Crea(['kind', 'form-vcl', 'name', 'UFrmCons', 'project', Jaula + '\cons1\PCons1.dproj']);
  var D := Dpr('cons1', 'PCons1');
  Check('F1 create form-vcl en un proyecto de consola: sin CFG-043, con CFG-046, y el .dpr sin CreateForm', not Fallo(R) and
    Es(R, SN_UNIT_ADDED_FORM_FMT) and not Es(R, SN_UNIT_CREATEFORM) and Es(R, SN_UNIT_NO_RUN_ANCHOR) and
    not D.Contains('CreateForm') and D.Contains('UFrmCons'), Dice([Copy(R, 1, 700), Copy(D, 1, 400)]));
  Crea(['kind', 'project-console', 'name', 'PCons2', 'dir', Jaula + '\cons2']);
  R := Llama('delphi_config', ['command', 'add-unit', 'project', Jaula + '\cons2\PCons2.dproj', 'path', Jaula +
    '\cons1\UFrmCons.pas'], 180);
  D := Dpr('cons2', 'PCons2');
  Check('F2 add-unit de un form existente en otro proyecto de consola: sin CFG-043, el .dpr sin CreateForm', not Fallo(R) and
    Es(R, SN_UNIT_ADDED_FORM_FMT) and not Es(R, SN_UNIT_CREATEFORM) and Es(R, SN_UNIT_NO_RUN_ANCHOR) and
    not D.Contains('CreateForm') and D.Contains('UFrmCons'), Dice([Copy(R, 1, 700), Copy(D, 1, 400)]));
  Crea(['kind', 'project-vcl', 'name', 'PVcl', 'dir', Jaula + '\vcl']);
  R := Crea(['kind', 'form-vcl', 'name', 'UFrmVcl', 'project', Jaula + '\vcl\PVcl.dproj']);
  D := Dpr('vcl', 'PVcl');
  Check('C1 control: form-vcl en un proyecto VCL: CFG-043 y el CreateForm en el .dpr', not Fallo(R) and
    Es(R, SN_UNIT_CREATEFORM) and D.Contains('Application.CreateForm(TFormUFrmVcl'), Dice([Copy(R, 1, 700), Copy(D, 1, 600)]));
  // V1, V2: la variable global del form, quitada o con otro nombre
  VCL := Jaula + '\vcl';
  Pvcl := VCL + '\PVcl.dproj';
  var P := ConVariable('USinVar', '''
    var
      FormUSinVar: TFormUSinVar;


    ''', '');
  R := Llama('delphi_config', ['command', 'add-unit', 'project', Pvcl, 'path', P], 180);
  D := Dpr('vcl', 'PVcl');
  Check('V1 add-unit de un form sin su variable global: sin CreateForm, y lo dice (CFG-180)', not Fallo(R) and
    Es(R, SN_UNIT_SIN_VARIABLE_FMT) and not Es(R, SN_UNIT_CREATEFORM) and D.Contains('USinVar') and
    not D.Contains('CreateForm(TFormUSinVar'), Dice([Copy(R, 1, 500), Copy(D, 1, 600)]));
  var J := Construye;
  Check('V1 ...y el proyecto compila (ROJO: E2003 por el CreateForm con el Name del designer)', J['success'].Si,
    Copy(J['errors'].Txt, 1, 400));
  P := ConVariable('UOtraVar', '  FormUOtraVar: TFormUOtraVar;', '  LaMia: TFormUOtraVar;');
  R := Llama('delphi_config', ['command', 'add-unit', 'project', Pvcl, 'path', P], 180);
  D := Dpr('vcl', 'PVcl');
  Check('V2 la variable con otro nombre: el CreateForm lleva la que la unidad declara', not Fallo(R) and
    Es(R, SN_UNIT_CREATEFORM) and D.Contains('Application.CreateForm(TFormUOtraVar, LaMia);'),
    Dice([Copy(R, 1, 500), Copy(D, 1, 700)]));
  J := Construye;
  Check('V2 ...y compila', J['success'].Si, Copy(J['errors'].Txt, 1, 400));
end;

initialization
  Apunta('createform_consola_1193', 'CFG-043 solo cuando el CreateForm se escribe 1.19.3 (Hermes 1938c)',
    TCreateformConsola1193);

end.
