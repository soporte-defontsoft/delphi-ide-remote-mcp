unit Bat.SetPropiedadUsuario1192;

{ set escribe una propiedad que publica una clase del USUARIO en la raiz del
  form (1.19.2; declarado para la 1.20 desde el H8 y cerrado aqui, David: "en
  1.19 asentamos").

  TFormMain = class(TBaseForm), con TBaseForm publicando Modo: Integer, Nombre:
  string, Activo: Boolean, Lado: TAlign, Tono: TTono (un enumerado suyo), Tonos:
  TTonos (un conjunto suyo), Tinte: TColor y Cosa: TCosa (una clase suya). lint
  ya callaba esas propiedades; set las negaba TODAS como "Modo does not exist in
  TForm" (DSGN-087), porque la tabla no las conoce. Ahora set juzga el valor por
  el tipo escrito, con los mismos jueces que los de la tabla (HojaDelUsuario): un
  tipo del compilador, uno que la tabla conoce por su nombre, o un enumerado o
  conjunto declarado en la unidad de la clase; lo que nadie puede juzgar (TCosa)
  se niega diciendo por que, y una ruta dentro de una (Modo.X) tambien.

    S1  Modo=2: escrito                     (ROJO en produccion: negado)
    S2  Modo=abc: DSGN-093, un entero
    S3  Nombre='Hola': escrito como literal (ROJO)
    S4  Activo=True: escrito                (ROJO)
    S5  Activo=Quiza: negado, False, True
    S6  Lado=alClient: escrito              (ROJO)
    S7  Lado=alNada: negado, no es un valor de TAlign
    S8  Tono=toOscuro: escrito              (ROJO)
    S9  Tono=toRojo: negado, toClaro, toOscuro
    S10 Tonos=[toClaro]: escrito            (ROJO)
    S11 Tonos=toClaro: negado, es un SET
    S11b Tonos=[toRojo]: negado con los elementos validos (toClaro, toOscuro; 1.20.1)
    S12 Tinte=clRed: escrito                (ROJO)
    S13 Tinte=clNada: negado
    S14 Cosa=X: negado diciendo que TCosa no lo puede juzgar nadie, delphi_edit (ROJO: "no existe en TForm")
    S15 Modo.X=1: negado, no sigue una ruta (ROJO)
    S16 lint con todo lo escrito: CLEAN
    S17 preview: las publicadas por la base en ignored, con la nota DSGN-152 (ROJO: sin nota)
    S18 Dato='Accion' con su o con tilde (un Variant: un literal en una propiedad que no es una
        cadena): escrito como el IDE, 'Acci'#243'n' (la rama de PonEnMemoria que no tenia check rojo,
        7.1 de la 1.17.0; ROJO contra el mutante sin ella: crudo)

  De tests\python\test_set_propiedad_usuario_1192.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  UBASE = '''
    unit UB_Base;

    interface

    uses
      Vcl.Forms, Vcl.Controls, Vcl.Graphics;

    type
      TTono = (toClaro, toOscuro);
      TTonos = set of TTono;
      TCosa = class(TObject)
      end;

      TBaseForm = class(TForm)
      private
        FModo: Integer;
        FNombre: string;
        FActivo: Boolean;
        FLado: TAlign;
        FTono: TTono;
        FTonos: TTonos;
        FTinte: TColor;
        FCosa: TCosa;
        FDato: Variant;
      published
        property Modo: Integer read FModo write FModo;
        property Nombre: string read FNombre write FNombre;
        property Activo: Boolean read FActivo write FActivo;
        property Lado: TAlign read FLado write FLado;
        property Tono: TTono read FTono write FTono;
        property Tonos: TTonos read FTonos write FTonos;
        property Tinte: TColor read FTinte write FTinte;
        property Cosa: TCosa read FCosa write FCosa;
        property Dato: Variant read FDato write FDato;
      end;

    implementation

    end.

    ''';

type
  TSetPropiedadUsuario1192 = class(TPrueba)
  strict private
    DFM: string;
    function Pon_(const Prop: string; const Valor: string): string;
    function Escrito(const R: string; const Linea: string): Boolean;
    function Negado(const R: string; const Textos: TArray<string>): Boolean;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TSetPropiedadUsuario1192.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TSetPropiedadUsuario1192.Pon_(const Prop: string; const Valor: string): string;
begin
  Result := Llama('delphi_designer', ['command', 'set', 'path', DFM, 'component', 'FormMain', 'prop', Prop, 'value', Valor],
    300);
end;

function TSetPropiedadUsuario1192.Escrito(const R: string; const Linea: string): Boolean;
begin
  Result := not Fallo(R) and TalCual(DFM).Contains(Linea);
end;

function TSetPropiedadUsuario1192.Negado(const R: string; const Textos: TArray<string>): Boolean;
begin
  Result := Fallo(R) and TraeTodas(R, Textos);
end;

procedure TSetPropiedadUsuario1192.Mide;
var
  J: TJson;
begin
  Arranca([], 300);
  var Listas := Tablas(Srv);
  Check('fixture: las tablas del disenador estan listas', Todos(Listas, TablaLista), Copy(Junta(Listas), 1, 300));
  var P := Jaula + '\p';
  Llama('delphi_create', ['kind', 'project-vcl', 'name', 'PSet1192', 'dir', P], 120);
  var DPR := P + '\PSet1192.dpr';
  Llama('delphi_create', ['kind', 'unit', 'name', 'UB_Base', 'project', DPR, 'content', UBASE], 120);
  var PAS := P + '\UMain.pas';
  DFM := P + '\UMain.dfm';
  Llama('delphi_edit', ['path', PAS, 'old', '  TFormMain = class(TForm)', 'new', '  TFormMain = class(TBaseForm)']);
  Llama('delphi_edit', ['path', PAS, 'adduses', 'UB_Base', 'section', 'interface']);
  var R := Pon_('Modo', '2');
  Check('S1 Modo=2 (Integer de la base del usuario): escrito', Escrito(R, 'Modo = 2'), Copy(R, 1, 400));
  R := Pon_('Modo', 'abc');
  Check('S2 Modo=abc: negado, un entero (DSGN-093)', Negado(R, ['DSGN-093']) and not TalCual(DFM).Contains('Modo = abc'),
    Copy(R, 1, 400));
  R := Pon_('Nombre', '''Hola''');
  Check('S3 Nombre=''Hola'' (string): escrito como literal', Escrito(R, 'Nombre = ''Hola'''), Copy(R, 1, 400));
  R := Pon_('Activo', 'True');
  Check('S4 Activo=True (Boolean): escrito', Escrito(R, 'Activo = True'), Copy(R, 1, 400));
  R := Pon_('Activo', 'Quiza');
  Check('S5 Activo=Quiza: negado, False, True', Negado(R, ['DSGN-087', 'False, True']), Copy(R, 1, 400));
  R := Pon_('Lado', 'alClient');
  Check('S6 Lado=alClient (TAlign, de la tabla): escrito', Escrito(R, 'Lado = alClient'), Copy(R, 1, 400));
  R := Pon_('Lado', 'alNada');
  Check('S7 Lado=alNada: negado, no es un valor de TAlign', Negado(R, ['DSGN-087', 'TAlign']), Copy(R, 1, 400));
  R := Pon_('Tono', 'toOscuro');
  Check('S8 Tono=toOscuro (enumerado del usuario): escrito', Escrito(R, 'Tono = toOscuro'), Copy(R, 1, 400));
  R := Pon_('Tono', 'toRojo');
  Check('S9 Tono=toRojo: negado, toClaro, toOscuro', Negado(R, ['DSGN-087', 'toClaro, toOscuro']), Copy(R, 1, 400));
  R := Pon_('Tonos', '[toClaro]');
  Check('S10 Tonos=[toClaro] (conjunto del usuario): escrito', Escrito(R, 'Tonos = [toClaro]'), Copy(R, 1, 400));
  R := Pon_('Tonos', 'toClaro');
  Check('S11 Tonos=toClaro: negado, es un SET', Negado(R, ['DSGN-087', 'SET']), Copy(R, 1, 400));
  R := Pon_('Tonos', '[toRojo]');
  Check('S11b Tonos=[toRojo]: negado con los elementos validos, como un enumerado (1.20.1)',
    Negado(R, ['DSGN-087', 'toRojo', 'valid: toClaro, toOscuro']), Copy(R, 1, 400));
  R := Pon_('Tinte', 'clRed');
  Check('S12 Tinte=clRed (TColor): escrito', Escrito(R, 'Tinte = clRed'), Copy(R, 1, 400));
  R := Pon_('Tinte', 'clNada');
  // el juicio del TIPO (DSGN-093), no un fallo cualquiera (revisor de baterias, 18-oct-2026: si dejara de juzgar un TColor del
  // usuario y lo negara como no juzgable, seguia verde)
  Check('S13 Tinte=clNada: negado por su tipo (DSGN-093)', Es(R, SR_DESIGNER_SET_TIPO_FMT) and R.Contains('clNada') and
    not TalCual(DFM).Contains('Tinte = clNada'), Copy(R, 1, 400));
  R := Pon_('Cosa', 'X');
  Check('S14 Cosa=X (una clase del usuario): negado diciendo que TCosa no lo puede juzgar, delphi_edit',
    Negado(R, ['DSGN-087', 'TCosa', 'delphi_edit']) and not R.Contains('does not exist in TForm'), Copy(R, 1, 400));
  R := Pon_('Modo.X', '1');
  Check('S15 Modo.X=1: negado, set no sigue una ruta dentro de una propiedad de la base',
    Negado(R, ['DSGN-087', 'path', 'delphi_edit']) and not R.Contains('does not exist in TForm'), Copy(R, 1, 400));
  R := Pon_('Dato', '''Acción''');
  Check('S18 Dato=''Acción'' (un Variant: no es una cadena): escrito como el IDE, ''Acci''#243''n''',
    Escrito(R, 'Dato = ''Acci''#243''n'''), Dice([Copy(R, 1, 400), Cola(TalCual(DFM), 200)]));
  R := Llama('delphi_designer', ['command', 'lint', 'path', DFM], 300);
  Check('S16 lint con todo lo escrito: CLEAN', Es(R, SN_DESIGNER_LINT_OK_FMT), Copy(R, 1, 400));
  R := Llama('delphi_designer', ['command', 'preview', 'path', DFM, 'maxwidth', 100], 300);
  try
    J := TJson.Cargado(R);
  except
    J := TJson.De('{}');
  end;
  var Ign := Cada(LosQue(J['ignored'].Lista, function(const I: TJson): Boolean
begin
  Result := (I['component'].Txt = 'FormMain');
end), function(const I: TJson): string
begin
  Result := I['property'].Txt;
end);
  Check('S17 preview: las publicadas por la base en ignored, con la nota DSGN-152 (no es un error del form)',
    MatchStr('Modo', Ign) and Es(J['ignoredUserNote'].Txt, SN_DESIGNER_PREVIEW_DEL_USUARIO_FMT) and
    J['ignoredUserNote'].Trae('TBaseForm'), Dice([Junta(Ign), J['ignoredUserNote'].Txt, Copy(R, 1, 300)]));
  // ...y sin DSGN-114 ("fix them or remove them"): lo unico saltado es de las clases del usuario, que la nota de al lado dice
  // que no es un error del form; el preview las contaba (revisor del paisaje de la 1.28, J2: las dos notas seguidas se
  // contradecian)
  Check('S17b preview: lo publicado por el usuario no cuenta para DSGN-114 (sin ignoredNote)', (Ign <> nil) and
    not J.Trae('ignoredNote'), Dice([Junta(Ign), J['ignoredNote'].Txt, Copy(R, 1, 300)]));
end;

initialization
  Apunta('set_propiedad_usuario_1192', 'set con propiedades publicadas por el usuario (1.19.2)', TSetPropiedadUsuario1192);

end.
