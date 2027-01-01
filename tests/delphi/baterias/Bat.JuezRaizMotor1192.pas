unit Bat.JuezRaizMotor1192;

{ El juez de la raiz del form y los componentes heredados, por EL MOTOR
  (1.19.2, medido el 15-oct en hermes1191\watch tras el H8).

  "Que clase es este ancestro" (el TBaseForm de 'TFormMain = class(TBaseForm)')
  lo decide el compilador: la unidad del uses que lo declara, el ultimo gana, y
  un nombre cualificado lo dice solo. El juez de la raiz (ClaseDeJuezDeRaiz) y
  los componentes heredados (NombresHeredados) lo decidian por un barrido de la
  CARPETA del form: la primera unidad en orden de ficheros que declaraba el
  nombre. Con una homonima delante (UA_Base.pas sin la propiedad, UB_Base.pas
  con ella), lint negaba 'Modo' con DSGN-038, set lo negaba e insert elegia
  Button1 (el campo de la base real) para un boton nuevo. Ahora la cadena de
  ancestros la contesta el motor (Lsp.Herencia), y entra solo cuando la cadena
  sale de la unidad: un form sobre TForm no lo arranca.

    R1 lint con la homonima delante: CLEAN (ROJO en produccion: DSGN-038 Modo)
    R2 control: set Caption en esa raiz: escrito (set sigue negando lo que publica la base
       del usuario, a proposito: punto declarado para la 1.20)
    R3 ModalResult = mrOK en esa raiz: lint lo nombra (el juez llega a TForm por la base real)
    R4 insert de un TButton: Button2 (Button1 es de la base real) (ROJO: Button1)
    R5 la base en una SUBCARPETA del proyecto (base\UBase2): juzgada - ModalResult
       nombrado y Alto (publicada) no (ROJO: sin juzgar, CLEAN)
    R6 sin ajustes de proyecto (ni .dpr ni .dproj): la raiz no se juzga, CLEAN sin error

  De tests\python\test_juez_raiz_motor_1192.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  HOMONIMA = '''
    unit UA_Base;

    interface

    uses
      Vcl.Forms;

    type
      // la HOMONIMA: la misma clase, en otra unidad, sin la propiedad ni el boton
      TBaseForm = class(TForm)
      end;

    implementation

    end.

    ''';
  LA_REAL = '''
    unit UB_Base;

    interface

    uses
      Vcl.Forms, Vcl.StdCtrls;

    type
      // la base REAL del form: publica Modo y tiene un Button1
      TBaseForm = class(TForm)
        Button1: TButton;
      private
        FModo: Integer;
      published
        property Modo: Integer read FModo write FModo;
      end;

    implementation

    end.

    ''';
  SUBCARPETA = '''
    unit UBase2;

    interface

    uses
      Vcl.Forms;

    type
      TBase2 = class(TForm)
      private
        FAlto: Integer;
      published
        property Alto: Integer read FAlto write FAlto;
      end;

    implementation

    end.

    ''';
  SOLA = '''
    unit USoloBase;

    interface

    uses
      Vcl.Forms;

    type
      TBaseS = class(TForm)
      private
        FZeta: Integer;
      published
        property Zeta: Integer read FZeta write FZeta;
      end;

    implementation

    end.

    ''';

type
  TJuezRaizMotor1192 = class(TPrueba)
  strict private
    function Lint(const Fichero: string): string;
    function Limpio(const R: string): Boolean;
    procedure Hereda(const Pas: string; const Dfm: string; const BaseUnit: string; const BaseClase: string; const LineasDfm: TArray<string>);
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TJuezRaizMotor1192.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TJuezRaizMotor1192.Lint(const Fichero: string): string;
begin
  Result := Llama('delphi_designer', ['command', 'lint', 'path', Fichero], 300);
end;

function TJuezRaizMotor1192.Limpio(const R: string): Boolean;
begin
  Result := Es(R, SN_DESIGNER_LINT_OK_FMT);
end;

{ El form de delphi_create pasa a heredar de base_clase (uses base_unit) y su .dfm recibe lineas_dfm debajo del Caption. }
procedure TJuezRaizMotor1192.Hereda(const Pas: string; const Dfm: string; const BaseUnit: string; const BaseClase: string; const LineasDfm: TArray<string>);
begin
  var Clase := ElPrimero(Lineas(TalCual(Pas)), function(const L: string): Boolean
begin
  Result := L.Trim.EndsWith('= class(TForm)');
end);
  var R1 := Llama('delphi_edit', ['path', Pas, 'old', Clase, 'new', Clase.Replace('(TForm)', Format('(%s)', [BaseClase]))]);
  var R2 := Llama('delphi_edit', ['path', Pas, 'adduses', BaseUnit, 'section', 'interface']);
  var Caption := ElPrimero(Lineas(TalCual(Dfm)), function(const L: string): Boolean
begin
  Result := L.Trim.StartsWith('Caption = ');
end);
  var R3 := Llama('delphi_edit', ['path', Dfm, 'old', Caption, 'new', Caption + #10 + string.Join(#10, LineasDfm)]);
  // el montaje, comprobado: un paso que fallaba dejaba el form sobre TForm y los R se median en otro caso (revisor de baterias
  // de la 1.27)
  Check(Format('fixture: %s hereda de %s (clase, uses y lineas del .dfm escritas)',
    [ExtractRelativePath(Jaula + '\', Pas), BaseClase]), not Alguno([R1, R2, R3], function(const X: string): Boolean
begin
  Result := Fallo(X);
end), Dice([Copy(R1, 1, 150), Copy(R2, 1, 150), Copy(R3, 1, 150)]));
end;

procedure TJuezRaizMotor1192.Mide;
begin
  // con sus renderizadores, como en el zip: desde la 1.20 el lint dice CLEAN solo si el lector del IDE carga lo que la tabla
  // no juzga (DSGN-061, DSGN-154)
  Arranca([], 300);
  var Listas := Tablas(Srv);
  Check('fixture: las tablas del disenador estan listas', Todos(Listas, TablaLista), Copy(Junta(Listas), 1, 300));
  var P := Jaula + '\p';
  var R := Llama('delphi_create', ['kind', 'project-vcl', 'name', 'P1192', 'dir', P], 120);
  // (revisor de baterias de la 1.27)
  Check('fixture: el proyecto P1192', not Fallo(R), Copy(R, 1, 200));
  var DPR := P + '\P1192.dpr';
  var Filas1: TArray<TArray<string>> := [
    ['UA_Base', HOMONIMA],
    ['UB_Base', LA_REAL]];
  for var Fila in Filas1 do
  begin
    var Nombre := Fila[0];
    var ElTexto := Fila[1];
    R := Llama('delphi_create', ['kind', 'unit', 'name', Nombre, 'project', DPR, 'content', ElTexto], 120);
    Check(Format('fixture: la unidad %s', [Nombre]), not Fallo(R), Copy(R, 1, 200));
  end;
  var PAS_2 := P + '\UMain.pas';
  var DFM_2 := P + '\UMain.dfm';
  Hereda(PAS_2, DFM_2, 'UB_Base', 'TBaseForm', ['  Modo = 1']);
  R := Lint(DFM_2);
  Check('R1 lint con la homonima (UA_Base) delante en la carpeta: CLEAN (Modo lo publica la base real)', Limpio(R),
    Copy(R, 1, 400));
  // (set juzga Modo por el tipo que declara la base del usuario, HojaDelUsuario: test_set_propiedad_usuario_1192 mide cada
  // tipo; aqui, que llega a la base real)
  R := Llama('delphi_designer', ['command', 'set', 'path', DFM_2, 'component', 'FormMain', 'prop', 'Modo', 'value', '2'], 300);
  Check('R2 set Modo=2 en la raiz (publicada por la base real): escrito', not Fallo(R) and TalCual(DFM_2).Contains('Modo = 2'),
    Copy(R, 1, 400));
  Llama('delphi_edit', ['path', DFM_2, 'old', '  Modo = 2', 'new', '  Modo = 2'#10'  ModalResult = mrOK']);
  R := Lint(DFM_2);
  Check('R3 ModalResult = mrOK en esa raiz: lint lo nombra (el juez llega a TForm por la base real)',
    R.Contains('ModalResult') and not Limpio(R) and not R.Replace('ModalResult', '').Contains('Modo'), Copy(R, 1, 500));
  R := Llama('delphi_designer', ['command', 'insert', 'path', DFM_2, 'classname', 'TButton'], 300);
  Check('R4 insert de un TButton en el form heredado: Button2 (Button1 es un campo de la base real)',
    R.Contains('Button2') and TalCual(DFM_2).Contains('object Button2: TButton') and
    not TalCual(DFM_2).Contains('object Button1'), Copy(R, 1, 400));
  // R5: la base en una subcarpeta del proyecto, que el barrido de la carpeta del form no veia
  Llama('delphi_create', ['kind', 'unit', 'name', 'UBase2', 'dir', 'base', 'project', DPR, 'content', SUBCARPETA], 120);
  Llama('delphi_create', ['kind', 'form-vcl', 'name', 'UDos', 'project', DPR], 120);
  var Pas2 := P + '\UDos.pas';
  var Dfm2 := P + '\UDos.dfm';
  Hereda(Pas2, Dfm2, 'UBase2', 'TBase2', ['  Alto = 1', '  ModalResult = mrOK']);
  R := Lint(Dfm2);
  Check('R5 la base en base\: la raiz se juzga - ModalResult nombrado, Alto (publicada por la base) no',
    R.Contains('ModalResult') and not Limpio(R) and not R.Contains('Alto'), Copy(R, 1, 500));
  // R6: sin ajustes de proyecto no hay motor: la raiz se queda sin juzgar, sin error falso
  var Solo := Jaula + '\solo';
  Llama('delphi_create', ['kind', 'project-vcl', 'name', 'PSolo', 'dir', Solo], 120);
  Llama('delphi_create', ['kind', 'unit', 'name', 'USoloBase', 'dir', Solo, 'content', SOLA], 120);
  var Pas3 := Solo + '\UMain.pas';
  var Dfm3 := Solo + '\UMain.dfm';
  // ModalResult, que TForm no publica: un juez que llegara a la raiz lo nombraria (R3, R5). Con Zeta sola, CLEAN salia igual
  // juzgada (Zeta la publica la base) que sin juzgar (revisor de baterias de la 1.27)
  Hereda(Pas3, Dfm3, 'USoloBase', 'TBaseS', ['  Zeta = 1', '  ModalResult = mrOK']);
  for var F in ['PSolo.dproj', 'PSolo.dpr'] do
  begin
    R := Llama('delphi_delete', ['path', Solo + '\' + F], 120);
    Exige(Es(R, SK_FILE_BORRADO_PAPELERA_FMT), R);
  end;
  R := Lint(Dfm3);
  Check('R6 sin .dpr ni .dproj: la raiz no se juzga (sin motor; ni ModalResult), CLEAN y sin error', Limpio(R),
    Copy(R, 1, 400));
end;

initialization
  Apunta('juez_raiz_motor_1192', 'el juez de la raiz y los heredados, por el motor (1.19.2)', TJuezRaizMotor1192);

end.
