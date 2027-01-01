unit Bat.CampoOtraClase135;

{ 1.35: check-binding juzga la CLASE del campo publicado de cada componente.

  Medido con David en el IDE el 17-dic-2026: cambiada a mano la clase de un componente en el .fmx
  (TRectangle -> TCalloutRectangle), al escribir el form el IDE pide "Field FormMain.Rectangle3 should
  be of type FMX.Objects.TCalloutRectangle but is declared as TRectangle. Correct the declaration?",
  tambien con un campo de una antepasada. Al cargar, TComponent.SetReference pone el objeto en el campo
  sin mirar su tipo (Field^ := Self, System.Classes): compila y carga, y con una clase de otra linea el
  codigo lee la memoria de otra clase. Hasta hoy check-binding decia "Form and class MATCH" y el README
  lo declaraba como no resuelto. Un agente que cambia la clase con delphi_edit (el camino para otra
  linea: set prop=ClassName la niega con DSGN-268) no lo veia.

    F0 (guarda) el form recien hecho: clean, ninguna en fieldsOfAnotherClass
    F1 delphi_edit de un TButton a TBitBtn (otra linea) en el .dfm: su aviso tras escribir, check-binding
       la lista con el texto de otra clase, la unidad que el uses no tiene (Vcl.Buttons, adduses) y clean
       false, lint tambien (ROJO contra 9f869f66: clean)
    F2 delphi_edit de un TEdit a TSearchBox (desciende): el texto de la antepasada con Vcl.WinXCtrls,
       clean false (ROJO)
    F3 (guarda) lo que dicen, al pie de la letra: declarados como lo pide el IDE (uno con su unidad
       delante, Vcl.WinXCtrls.TSearchBox) y adduses de sus unidades en el interface: clean otra vez y el
       proyecto COMPILA (el consejo esta entero: el IDE no limpia los uses y la clase nueva puede ser de
       otra unidad; David, 17-dic-2026)
    F5 la unidad de su clase solo en el uses de la IMPLEMENTACION: el aviso dice moverla (el texto de insert,
       SF_DESIGNER_USES_EN_IMPL_FMT), no adduses al interface, que no la pondria (ROJO contra 78a0b9d2: miraba
       los dos uses y no la nombraba; B14 de la 1.35)
    F4 FMX, el caso medido en el IDE: TRectangle -> TCalloutRectangle a mano, el de la antepasada y sin
       adduses (FMX.Objects ya esta: solo la pide si falta); y a TPanel, el de otra clase, con FMX.StdCtrls
       si el uses no la tiene (ROJO)

  De tests\python\test_campo_otra_clase_135.py. }

interface

implementation

uses
  System.SysUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TCampoOtraClase135 = class(TPrueba)
  strict private
    function D(const Kw: array of const): string;
    procedure Binding(out ASale1: TJson; out ASale2: TJson; const F: string);
    function CambiaClase(const F: string; const Nombre: string; const Vieja: string; const Nueva: string): string;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TCampoOtraClase135.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TCampoOtraClase135.D(const Kw: array of const): string;
begin
  Result := Llama('delphi_designer', Kw, 300);
end;

procedure TCampoOtraClase135.Binding(out ASale1: TJson; out ASale2: TJson; const F: string);
begin
  var J := TJson.De(D(['command', 'check-binding', 'path', F]));
  ASale1 := J;
  ASale2 := J['fieldsOfAnotherClass'];
end;

function TCampoOtraClase135.CambiaClase(const F: string; const Nombre: string; const Vieja: string; const Nueva: string): string;
begin
  Result := Llama('delphi_edit', ['path', F, 'old', Format('object %s: %s', [Nombre, Vieja]), 'new',
    Format('object %s: %s', [Nombre, Nueva])], 300);
end;

procedure TCampoOtraClase135.Mide;
begin
  var VCL := Jaula + '\vcl';
  var FMX := Jaula + '\fmx';
  CreaCarpeta(VCL);
  CreaCarpeta(FMX);
  var SRV_ := Base + '\srv';
  Arranca([], 300);
  var Otra := PatronDeFormato(SF_DSGN_CAMPO_DE_OTRA_CLASE_FMT);
  var Antepasada := PatronDeFormato(SF_DSGN_CAMPO_DE_ANTEPASADA_FMT);
  for var Fw in ['vcl', 'fmx'] do
  begin
    var RLeido := EsperaTabla(Srv, Fw);
    Check(Format('fixture: tabla del disenador %s lista', [Fw]), TablaLista(RLeido), Copy(RLeido, 1, 200));
  end;
  Llama('delphi_create', ['kind', 'project-vcl', 'name', 'Cv', 'dir', VCL]);
  var F_2 := Ficheros(VCL, '*.dfm')[0];
  var P := F_2.Substring(0, Length(F_2) - 4) + '.pas';
  var R := D(['command', 'insert', 'path', F_2, 'items',
    Lista([Obj(['classname', 'TButton', 'component', 'Boton']),
    Obj(['classname', 'TEdit', 'component', 'Entrada', 'props', 'Top=60'])])]);
  Check('fixture: un boton y un edit', not Fallo(R) and TalCual(F_2).Contains('object Entrada: TEdit'), Copy(R, 1, 300));
  // F0 (guarda)
  var J: TJson;
  var L: TJson;
  Binding(J, L, F_2);
  Check('F0 (guarda) el form recien hecho: clean y ninguna de otra clase', J['clean'].Si and not L.Algo, Copy(J.Txt, 1, 400));
  // F1
  R := CambiaClase(F_2, 'Boton', 'TButton', 'TBitBtn');
  Binding(J, L, F_2);
  var Lint := D(['command', 'lint', 'path', F_2]);
  Check('F1 delphi_edit de TButton a TBitBtn (otra linea): su aviso tras escribir, check-binding la lista con el texto ' +
      'de otra clase y clean false, lint tambien (ROJO contra 9f869f66: clean)', not Fallo(R) and
    TRegEx.Match(R, Otra).Success and R.Contains('Boton') and J['clean'].No and (Length(L.Lista) = 1) and
    TRegEx.Match(L.Debe('[0]').Txt, Otra).Success and L.Debe('[0]').Txt.StartsWith('Boton: TBitBtn') and
    L.Debe('[0]').Trae('adduses=Vcl.Buttons') and TRegEx.Match(Lint, Otra).Success,
    Dice([Copy(R, 1, 600), L.Txt, Copy(Lint, 1, 400)]));
  // F2
  R := CambiaClase(F_2, 'Entrada', 'TEdit', 'TSearchBox');
  Binding(J, L, F_2);
  var De := LosQue(L.Textos, function(const X: string): Boolean
begin
  Result := X.StartsWith('Entrada');
end);
  Check('F2 delphi_edit de TEdit a TSearchBox (desciende): el texto de la antepasada, clean false (ROJO)', not Fallo(R) and
    J['clean'].No and (Length(De) = 1) and TRegEx.Match(De[0], Antepasada).Success and
    not TRegEx.Match(De[0], Otra).Success and De[0].Contains('adduses=Vcl.WinXCtrls'), Dice([Copy(R, 1, 400), L.Txt]));
  // F3 (guarda)
  R := Llama('delphi_edit', ['path', P, 'edits',
    Lista([Obj(['old', 'Boton: TButton;', 'new', 'Boton: TBitBtn;']),
    Obj(['old', 'Entrada: TEdit;', 'new', 'Entrada: Vcl.WinXCtrls.TSearchBox;'])])], 300);
  var Ru := Llama('delphi_edit', ['path', P, 'adduses', 'Vcl.Buttons;Vcl.WinXCtrls', 'section', 'interface'], 300);
  Binding(J, L, F_2);
  var Rb := TJson.De(Llama('delphi_build', ['project', VCL + '\Cv.dproj', 'platform', 'Win64', 'config', 'Debug'], 600));
  Check('F3 (guarda) lo que dicen, al pie de la letra (campos y adduses en el interface): clean otra vez y el proyecto ' +
      'compila', not Fallo(R) and not Fallo(Ru) and J['clean'].Si and not L.Algo and Rb['success'].Si,
    Dice([Copy(R, 1, 300), Copy(Ru, 1, 300), Copy(J.Txt, 1, 300), Copy(Rb.Txt, 1, 400)]));
  // F5
  var Rq := Llama('delphi_edit', ['path', P, 'removeuses', 'Vcl.Buttons', 'section', 'interface'], 300);
  var Ra := Llama('delphi_edit', ['path', P, 'adduses', 'Vcl.Buttons', 'section', 'implementation'], 300);
  var Rc := Llama('delphi_edit', ['path', P, 'old', 'Boton: TBitBtn;', 'new', 'Boton: TButton;'], 300);
  Binding(J, L, F_2);
  De := LosQue(L.Textos, function(const X: string): Boolean
begin
  Result := X.StartsWith('Boton');
end);
  Check('F5 la unidad solo en el uses de la implementacion: el aviso dice moverla (el texto de insert), no adduses al ' +
      'interface (ROJO contra 78a0b9d2: no la nombraba)', not Fallo(Rq) and not Fallo(Ra) and not Fallo(Rc) and
    (Length(De) = 1) and TRegEx.Match(De[0], PatronDeFormato(SF_DESIGNER_USES_EN_IMPL_FMT)).Success and
    De[0].Contains('Vcl.Buttons') and not De[0].Contains('adduses=Vcl.Buttons'),
    Dice([Copy(Rq, 1, 200), Copy(Ra, 1, 200), Copy(Rc, 1, 200), L.Txt]));
  // F4 (FMX)
  Llama('delphi_create', ['kind', 'project-fmx', 'name', 'Cf', 'dir', FMX]);
  var G := Ficheros(FMX, '*.fmx')[0];
  R := D(['command', 'insert', 'path', G, 'items', Lista([Obj(['classname', 'TRectangle', 'component', 'Rectangle3'])])]);
  Check('fixture F4: un TRectangle', not Fallo(R) and TalCual(G).Contains('object Rectangle3: TRectangle'), Copy(R, 1, 300));
  R := CambiaClase(G, 'Rectangle3', 'TRectangle', 'TCalloutRectangle');
  Binding(J, L, G);
  Check('F4 FMX, el caso medido en el IDE (TRectangle -> TCalloutRectangle a mano): el texto de la antepasada y sin ' +
      'adduses: FMX.Objects ya esta (ROJO)', not Fallo(R) and J['clean'].No and (Length(L.Lista) = 1) and
    TRegEx.Match(L.Debe('[0]').Txt, Antepasada).Success and not L.Debe('[0]').Trae('adduses'), Dice([Copy(R, 1, 300), L.Txt]));
  R := CambiaClase(G, 'Rectangle3', 'TCalloutRectangle', 'TPanel');
  Binding(J, L, G);
  var Falta := not TRegEx.Match(TalCual(G.Substring(0, Length(G) - 4) + '.pas'), '\bFMX\.StdCtrls\b').Success;
  Check('F4 ...y a TPanel: el de otra clase, con FMX.StdCtrls si el uses no la tiene (ROJO)', not Fallo(R) and
    J['clean'].No and (Length(L.Lista) = 1) and TRegEx.Match(L.Debe('[0]').Txt, Otra).Success and
    L.Debe('[0]').Trae('TRectangle') and (L.Debe('[0]').Trae('adduses=FMX.StdCtrls') = Falta),
    Dice([Copy(R, 1, 300), L.Txt, Falta]));
end;

initialization
  Apunta('campo_otra_clase_135', '1.35: check-binding juzga la clase del campo de cada componente', TCampoOtraClase135);

end.
