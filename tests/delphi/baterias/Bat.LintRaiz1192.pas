unit Bat.LintRaiz1192;

{ H8 de la 1.19.2 (Hermes sobre la 1.19.1, informe 111720; medido el 15-oct en
  hermes1191\lintmodal): lint, y el aviso de delphi_edit (EDIT-076), no juzgaban la
  RAIZ del form. `ModalResult = mrOK` (un TForm no lo publica) y `Color = clNoExiste`
  en la raiz de un form VCL: lint DSGN-020 CLEAN y la edicion sin aviso, mientras el
  cargador los ignora (preview DSGN-114: el form no abre). set SI juzga la raiz: por
  la cadena de ancestros de su .pas, hasta la primera clase que la tabla conoce
  (TForm), nunca por su nombre (un TForm1 de las demos se llama igual: la 1.12.0
  dejo la raiz sin juzgar por eso). Ahora lint la juzga igual, con el mismo
  recorredor; y calla lo que publican las clases del USUARIO de esa cadena (un
  TBaseForm con su property Foo: la clase real la lee, la tabla no la conoce).

    L1 VCL, raiz con ModalResult = mrOK: la edicion avisa (EDIT-076) y lint lo
       nombra (ROJO en produccion)
    L2 VCL, raiz con Color = clNoExiste: lint lo nombra (ROJO)
    L3 FMX, raiz con una propiedad que no existe: lint la nombra (ROJO)
    L4 la base del usuario publica Foo: Foo = 1 en la raiz NO se nombra, y
       ModalResult = mrOK al lado si
    C1-C5 control: los esqueletos de delphi_create (form VCL, form FMX, frame VCL,
       frame FMX, data module) siguen CLEAN

  De tests\python\test_lint_raiz_1192.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TLintRaiz1192 = class(TPrueba)
  strict private
    function Lint(const Fichero: string): string;
    function Limpio(const R: string): Boolean;
    function Mete(const Fichero: string; const Ancla: string; const Nueva: string): string;
    function PrimeraPropiedad(const Fichero: string): string;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TLintRaiz1192.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TLintRaiz1192.Lint(const Fichero: string): string;
begin
  Result := Llama('delphi_designer', ['command', 'lint', 'path', Fichero], 300);
end;

function TLintRaiz1192.Limpio(const R: string): Boolean;
begin
  Result := Es(R, SN_DESIGNER_LINT_OK_FMT);
end;

{ Una linea debajo de ancla, con delphi_edit como un agente: su respuesta. }
function TLintRaiz1192.Mete(const Fichero: string; const Ancla: string; const Nueva: string): string;
begin
  Result := Llama('delphi_edit', ['path', Fichero, 'old', Ancla, 'new', Ancla + #10 + Nueva]);
end;

function TLintRaiz1192.PrimeraPropiedad(const Fichero: string): string;
begin
  Result := ElPrimero(Copy(Lineas(TalCual(Fichero)), 1, MaxInt), function(const L: string): Boolean
begin
  Result := L.Contains('=');
end);
end;

procedure TLintRaiz1192.Mide;
var
  R: string;
begin
  // con sus renderizadores, como en el zip: desde la 1.20 el lint dice CLEAN solo si el lector del IDE carga lo que la tabla
  // no juzga (DSGN-061, DSGN-154)
  Arranca([], 300);
  var Listas := Tablas(Srv);
  Check('fixture: las tablas del disenador estan listas', Todos(Listas, TablaLista), Copy(Junta(Listas), 1, 300));
  var Vcl := Jaula + '\vcl';
  Llama('delphi_create', ['kind', 'project-vcl', 'name', 'RaizVcl', 'dir', Vcl]);
  var Dproj := Vcl + '\RaizVcl.dproj';
  var DFM := Vcl + '\UMain.dfm';
  Llama('delphi_create', ['kind', 'frame-vcl', 'name', 'UMarco', 'project', Dproj]);
  Llama('delphi_create', ['kind', 'datamodule', 'name', 'UDatos', 'project', Dproj]);
  var Fmx := Jaula + '\fmx';
  Llama('delphi_create', ['kind', 'project-fmx', 'name', 'RaizFmx', 'dir', Fmx]);
  var FMX_2 := Fmx + '\UMain.fmx';
  Llama('delphi_create', ['kind', 'frame-fmx', 'name', 'UMarcoF', 'project', Fmx + '\RaizFmx.dproj']);
  // los controles primero, con los esqueletos sin tocar
  var Filas1: TArray<TArray<string>> := [
    ['C1 form VCL', DFM],
    ['C2 form FMX', FMX_2],
    ['C3 frame VCL', Vcl + '\UMarco.dfm'],
    ['C4 frame FMX', Fmx + '\UMarcoF.fmx'],
    ['C5 data module', Vcl + '\UDatos.dfm']];
  for var Fila in Filas1 do
  begin
    var N := Fila[0];
    var F := Fila[1];
    R := Lint(F);
    Check(Format('%s: el esqueleto de delphi_create sigue CLEAN', [N]), Limpio(R), Copy(R, 1, 400));
  end;
  var E := Mete(DFM, '  TextHeight = 15', '  ModalResult = mrOK');
  R := Lint(DFM);
  Check('L1 VCL, raiz con ModalResult = mrOK: la edicion avisa (EDIT-076) y lint lo nombra',
    Es(E, SN_EDIT_AVISO_DESIGNER_PROPIEDADES_FMT) and E.Contains('ModalResult') and not Limpio(R) and
    R.Contains('ModalResult'), Dice([Cola(E, 300), Copy(R, 1, 300)]));
  Llama('delphi_edit', ['path', DFM, 'old', '  Color = clBtnFace', 'new', '  Color = clNoExiste']);
  R := Lint(DFM);
  Check('L2 VCL, raiz con Color = clNoExiste: lint lo nombra', R.Contains('clNoExiste') and not Limpio(R), Copy(R, 1, 400));
  Llama('delphi_edit', ['path', DFM, 'old', '  Color = clNoExiste', 'new', '  Color = clBtnFace']);
  Mete(FMX_2, PrimeraPropiedad(FMX_2), '  Frobnica = 1');
  R := Lint(FMX_2);
  Check('L3 FMX, raiz con una propiedad que no existe: lint la nombra', R.Contains('Frobnica') and not Limpio(R),
    Copy(R, 1, 400));
  // L4: una base del usuario que publica su propiedad
  Llama('delphi_create', ['kind', 'unit', 'name', 'UBase', 'project', Dproj, 'content', '''
    unit UBase;

    interface

    uses
      Vcl.Forms;

    type
      TBaseForm = class(TForm)
      private
        FFoo: Integer;
      published
        property Foo: Integer read FFoo write FFoo;
      end;

    implementation

    end.

    ''']);
  var PAS := Vcl + '\UMain.pas';
  Llama('delphi_edit', ['path', PAS, 'old', '  TFormMain = class(TForm)', 'new', '  TFormMain = class(TBaseForm)']);
  Llama('delphi_edit', ['path', PAS, 'adduses', 'UBase', 'section', 'interface']);
  Mete(DFM, '  TextHeight = 15', '  Foo = 1');
  R := Lint(DFM);
  Check('L4 lo que publica la base del usuario (Foo) no se nombra; ModalResult a su lado si', not R.Contains('Foo = 1') and
    R.Contains('ModalResult'), Copy(R, 1, 500));
end;

initialization
  Apunta('lint_raiz_1192', 'lint de la raiz del form 1.19.2 (H8)', TLintRaiz1192);

end.
