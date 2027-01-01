unit Bat.SetClase135;

{ 1.35 (C1 del campo): delphi_designer set prop=ClassName, un componente con otra clase DE SU LINEA.

  Pedido del campo (16-dic-2026): 162 a 263 etiquetas por form de TLabel a una hija suya; hasta hoy delete + insert +
  sets, con el riesgo de perder su orden, su TabOrder o sus propiedades. Ahora: su linea del form con la clase nueva,
  su campo publicado con su tipo nuevo y la unidad de la clase en el uses (como insert), y su bloque como lo escribe
  el IDE para la clase nueva. Solo a lo largo de su LINEA de clases: una que desciende de la suya o una antepasada
  (David, 17-dic-2026: "mas seguro, mas claro y menos conflictivo"); para otra clase, insertar la nueva, pasarle los
  hijos con set parent= y borrar la vieja, que es lo que dice la negativa (DSGN-268). Al subir, el juez de lo que se
  perderia es el lector del IDE (DSGN-256).

    La linea la dice el fuente: TSearchBox = class(TEdit) (Vcl.WinXCtrls), pero TBitBtn = class(TCustomButton) y no
    de TButton (Vcl.Buttons): hermanas, otra linea. Medido el 17-dic-2026 con este build.

    K1 una que desciende (TEdit -> TSearchBox): la linea, el campo y Vcl.WinXCtrls en el uses; check-binding y lint
       limpios; DSGN-257 (ROJO contra la 1.34: ClassName no es una propiedad)
    K2 una de OTRA linea (TButton -> TBitBtn, hermanas bajo TCustomButton): DSGN-268 con su camino, nada escrito
       (ROJO contra 9f869f66: se escribia)
    K2b una antepasada que perderia (un TSearchBox con SearchIndicator -> TEdit): DSGN-256 nombrando
       Entrada.SearchIndicator, nada escrito
    K3 del otro tipo (TEdit -> TTimer): DSGN-260, nada escrito
    K4 la que ya es: DSGN-259, nada escrito; una clase que la tabla no tiene: su negativa, nada escrito
    K5 la raiz: DSGN-085; ClassName en props: DSGN-261
    K6 tanda solo de ClassName: DSGN-266, las dos cambiadas en UNA carga (las pasadas del ayudante, contadas en su log:
       no mas que las de UN cambio suelto, el de K1); tanda mezclada: DSGN-265, nada escrito
    K7 un campo que comparte su declaracion ('A, B: TSearchBox;'), a su antepasada: sale a una suya, el form casa
    K8 (guarda, regla 7) set de una propiedad y el renombrado, como antes
    K9 OTRAS lineas, cada una DSGN-268 y nada escrito: una pagina (TTabSheet) -> TPanel, un TPageControl con su pagina
       -> TPanel, un TPanel con un hijo -> TLabel y -> TPageControl, un TGroupBox con un boton -> TRadioGroup
       (hermanas), un TPopupMenu al que apunta Boton.PopupMenu -> TMainMenu (hermanas bajo TMenu) (ROJO contra
       9f869f66: o se escribian o se negaban por otra regla)
    K10 una tanda con una de otra linea: DSGN-268 nombrandola y nada escrito, tampoco la de su linea
    K12 FMX, la misma linea con un hijo: un TRectangle con un TLabel -> TCalloutRectangle (desciende) se hace y el hijo
       sigue dentro (no hay que moverlo); un TPanel -> TCalloutPanel, tambien; de vuelta a TRectangle, DSGN-256
       nombrando Caja.CalloutWidth (lo que el escritor del IDE guarda de un TCalloutRectangle, medido)
    K13 FMX, otra linea: TRectangle -> TPanel (primas bajo TControl): DSGN-268 (ROJO contra 9f869f66: se hacia)
    K14 un TCustomFrame a su hija TFrame: se hace, como insert pone un TFrame (B2 de la pasada del paisaje; ROJO
        contra 78a0b9d2: DSGN-260)
    K15 insert en un form sin proyecto que hereda de una base de la misma unidad: el nombre de la base no se
        propone (B4; ROJO contra 78a0b9d2)
    K16 (D8) un TFDCustomQuery con su .pas sin las unidades de sus editores -> TFDQuery (su hija): las que piden los
        editores de seleccion de la clase nueva entran en el uses, como las pone el IDE al guardar el form (David lo vio
        en el IDE el 17-dic); insert ya las ponia (ROJO contra 3a30e53c: solo la unidad de la clase)
    K11 lint juzga el TIPO de una referencia: un PopupMenu escrito a mano apuntando a un TMainMenu sale en sus avisos
       (ROJO: CLEAN); el PopupMenu que apunta a un TPopupMenu, limpio (guarda, en el fixture de K9)

  De tests\python\test_set_clase_135.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TSetClase135 = class(TPrueba)
  strict private
    function D(const Kw: array of const): string;
    function Ambos(const F: string): string;
    procedure Limpio(out ASale1: Boolean; out ASale2: TArray<string>; const F: string);
    function OtraLinea(const R: string): Boolean;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TSetClase135.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TSetClase135.D(const Kw: array of const): string;
begin
  Result := Llama('delphi_designer', Kw, 300);
end;

function TSetClase135.Ambos(const F: string): string;
begin
  Result := Crudo(F) + #0 + Crudo(F.Substring(0, Length(F) - 4) + '.pas');
end;

procedure TSetClase135.Limpio(out ASale1: Boolean; out ASale2: TArray<string>; const F: string);
begin
  var Cb := TJson.De(D(['command', 'check-binding', 'path', F]));
  var Vacio := Cb['clean'].Si and Todos(['componentsWithoutField', 'eventsWithoutMethod', 'fieldsWithoutComponent',
    'duplicateNames'], function(const K: string): Boolean
begin
  Result := not (Cb[K].Algo);
end);
  var Lint := D(['command', 'lint', 'path', F]);
  ASale1 := Vacio and Es(Lint, SN_DESIGNER_LINT_OK_FMT);
  ASale2 := [Copy(Cb.Txt, 1, 300), Copy(Lint, 1, 200)];
end;

{ DSGN-268, con el camino que dice (insertar, set parent= de los hijos, borrar). }
function TSetClase135.OtraLinea(const R: string): Boolean;
begin
  Result := Fallo(R) and Abre(R, SR_DESIGNER_CLASE_OTRA_LINEA_FMT) and R.Contains('set parent=');
end;

procedure TSetClase135.Mide;
var
  T: string;
begin
  var VCL := Jaula + '\vcl';
  CreaCarpeta(VCL);
  // tambien si algo lanza a mitad (revisor de la 1.35)
  var SRV_ := Base + '\srv';
  Arranca([], 300);
  for var Fw in ['vcl', 'fmx'] do
  begin
    var RLeido := EsperaTabla(Srv, Fw);
    Check(Format('fixture: tabla del disenador %s lista', [Fw]), TablaLista(RLeido), Copy(RLeido, 1, 200));
  end;
  Llama('delphi_create', ['kind', 'project-vcl', 'name', 'Cl', 'dir', VCL]);
  var F_2 := Ficheros(VCL, '*.dfm')[0];
  var P := F_2.Substring(0, Length(F_2) - 4) + '.pas';
  var R := D(['command', 'insert', 'path', F_2, 'items',
    Lista([Obj(['classname', 'TButton', 'component', 'Boton']),
    Obj(['classname', 'TEdit', 'component', 'Entrada', 'props', 'Left=120;Text=''hola''']),
    Obj(['classname', 'TEdit', 'component', 'Otro', 'props', 'Left=240']),
    Obj(['classname', 'TEdit', 'component', 'Tercero', 'props', 'Top=60']),
    Obj(['classname', 'TPanel', 'component', 'Caja', 'props', 'Left=40;Top=120;Width=200;Height=100']),
    Obj(['classname', 'TEdit', 'component', 'Dentro', 'parent', 'Caja', 'props', 'Left=10;Top=20'])])]);
  Check('fixture: un boton, edits (uno con texto) y un panel con un edit dentro', not Fallo(R) and
    TalCual(F_2).Contains('object Dentro: TEdit'), Copy(R, 1, 300));
  // K1
  var P0 := PasadasDelAyudante(SRV_);
  R := D(['command', 'set', 'path', F_2, 'component', 'Entrada', 'prop', 'ClassName', 'value', 'TSearchBox']);
  var Pk1 := PasadasDelAyudante(SRV_) - P0;
  var J := TJson.De(R);
  var OkL: Boolean;
  var Info: TArray<string>;
  Limpio(OkL, Info, F_2);
  Check('K1 una que desciende (TEdit -> TSearchBox): la linea, el campo y Vcl.WinXCtrls en el uses, check-binding y ' +
      'lint limpios, DSGN-257 (ROJO contra la 1.34)', not Fallo(R) and TalCual(F_2).Contains('object Entrada: TSearchBox') and
    TalCual(P).Contains('Entrada: TSearchBox;') and TalCual(F_2).Contains('Text = ''hola''') and
    TalCual(P).Contains('Vcl.WinXCtrls') and J['fieldAt'].Algo and Es(R, SN_DESIGNER_CLASE_CAMBIADA_FMT) and OkL,
    Dice([Copy(R, 1, 500), Junta(Info)]));
  // K2
  var Antes := Ambos(F_2);
  R := D(['command', 'set', 'path', F_2, 'component', 'Boton', 'prop', 'ClassName', 'value', 'TBitBtn']);
  Check('K2 una de otra linea (TButton -> TBitBtn, hermanas bajo TCustomButton): DSGN-268 con su camino y nada escrito ' +
      '(ROJO contra 9f869f66: se escribia)', OtraLinea(R) and (Ambos(F_2) = Antes), Copy(R, 1, 500));
  // K2b
  var R0 := D(['command', 'set', 'path', F_2, 'component', 'Entrada', 'prop', 'SearchIndicator', 'value', 'sbiAudio']);
  Antes := Ambos(F_2);
  R := D(['command', 'set', 'path', F_2, 'component', 'Entrada', 'prop', 'ClassName', 'value', 'TEdit']);
  Check('K2b una antepasada que perderia (un TSearchBox con SearchIndicator -> TEdit): DSGN-256 nombrando ' +
      'Entrada.SearchIndicator y nada escrito', not Fallo(R0) and Fallo(R) and Abre(R, SR_DESIGNER_CLASE_PIERDE_FMT) and
    R.Contains('Entrada.SearchIndicator') and (Ambos(F_2) = Antes), Dice([Copy(R0, 1, 300), Copy(R, 1, 500)]));
  // K3
  R := D(['command', 'set', 'path', F_2, 'component', 'Otro', 'prop', 'ClassName', 'value', 'TTimer']);
  Check('K3 del otro tipo (un control a un no visual): DSGN-260 y nada escrito', Fallo(R) and
    Abre(R, SR_DESIGNER_CLASE_OTRO_TIPO_FMT) and (Ambos(F_2) = Antes), Copy(R, 1, 400));
  // K4
  var R1 := D(['command', 'set', 'path', F_2, 'component', 'Otro', 'prop', 'ClassName', 'value', 'TEdit']);
  var R2 := D(['command', 'set', 'path', F_2, 'component', 'Otro', 'prop', 'ClassName', 'value', 'TNoExisteEstaClase']);
  Check('K4 la que ya es (DSGN-259) y una que la tabla no tiene (su negativa): nada escrito',
    Es(R1, SN_DESIGNER_YA_ES_DE_CLASE_FMT) and Fallo(R2) and (Ambos(F_2) = Antes), Dice([Copy(R1, 1, 300), Copy(R2, 1, 300)]));
  // K5 la raiz, por la primera linea de su form ('object FormMain: TFormMain')
  var Raiz := (Palabras(Lineas(TalCual(F_2))[0])[1]).TrimRight([':']);
  R1 := D(['command', 'set', 'path', F_2, 'component', Raiz, 'prop', 'ClassName', 'value', 'TForm']);
  R2 := D(['command', 'set', 'path', F_2, 'component', 'Otro', 'props', 'Text=X;ClassName=TSearchBox']);
  Check('K5 la raiz (DSGN-085) y ClassName dentro de props (DSGN-261): nada escrito', Abre(R1, SR_DESIGNER_RAIZ_FMT) and
    Abre(R2, SR_DESIGNER_PROPS_CLASE_FMT) and (Ambos(F_2) = Antes), Dice([Copy(R1, 1, 300), Copy(R2, 1, 300)]));
  // K6
  P0 := PasadasDelAyudante(SRV_);
  R := D(['command', 'set', 'path', F_2, 'items',
    Lista([Obj(['component', 'Otro', 'prop', 'ClassName', 'value', 'TSearchBox']),
    Obj(['component', 'Tercero', 'prop', 'ClassName', 'value', 'TSearchBox'])])]);
  var Pk6 := PasadasDelAyudante(SRV_) - P0;
  J := TJson.De(R);
  var Antes6 := Ambos(F_2);
  R2 := D(['command', 'set', 'path', F_2, 'items',
    Lista([Obj(['component', 'Entrada', 'prop', 'ClassName', 'value', 'TEdit']),
    Obj(['component', 'Entrada', 'prop', 'Hint', 'value', '''h'''])])]);
  Check('K6 tanda solo de ClassName: las dos en UNA carga (DSGN-266; sus pasadas del ayudante, no mas que las de un ' +
      'cambio suelto); mezclada con otra propiedad: DSGN-265 y nada escrito', not Fallo(R) and
    Es(R, SN_DESIGNER_CLASES_TANDA_FMT) and Iguales(J['set'].Textos, ['Otro', 'Tercero']) and
    TalCual(F_2).Contains('object Otro: TSearchBox') and TalCual(F_2).Contains('object Tercero: TSearchBox') and
    (1 <= Pk6) and (Pk6 <= Pk1) and Abre(R2, SR_DESIGNER_SET_ITEMS_CLASES) and (Ambos(F_2) = Antes6),
    Dice([Copy(R, 1, 500), Pk6, Pk1, Copy(R2, 1, 300)]));
  // K7
  var Pas := TalCual(P);
  var LasLineas := LosQue(Lineas(Pas), function(const L: string): Boolean
begin
  Result := MatchStr(L.Trim, ['Otro: TSearchBox;', 'Tercero: TSearchBox;']);
end);
  if Length(LasLineas) = 2 then
    R := Llama('delphi_edit', ['path', P, 'edits',
      Lista([Obj(['old', LasLineas[0].Trim, 'new', Copy(LasLineas[0], 1,
      Length(LasLineas[0]) - Length(LasLineas[0].TrimLeft)) + 'Otro, Tercero: TSearchBox;']),
      Obj(['old', LasLineas[1].Trim, 'delete', True])])])
  else
    R := 'sin las dos lineas';
  // sin la declaracion compartida, K7 pasaria por el camino de una propia y la rama de CambiaElCampo con dos nombres quedaria
  // sin recorrer sin que nadie lo viera (revisor de la 1.35)
  Check('fixture K7: Otro y Tercero comparten su declaracion', not Fallo(R) and
    TalCual(P).Contains('Otro, Tercero: TSearchBox;'), Copy(R, 1, 300));
  R := D(['command', 'set', 'path', F_2, 'component', 'Tercero', 'prop', 'ClassName', 'value', 'TEdit']);
  Limpio(OkL, Info, F_2);
  Check('K7 un campo que comparte su declaracion, a su antepasada: sale a una suya (Tercero: TEdit;), el otro se queda, ' +
      'y el form casa con su unidad', not Fallo(R) and TalCual(P).Contains('Otro: TSearchBox;') and
    TalCual(P).Contains('Tercero: TEdit;') and not TalCual(P).Contains('Otro, Tercero') and OkL,
    Dice([Copy(R, 1, 400), Junta(Info)]));
  // K8 (guarda, regla 7)
  R1 := D(['command', 'set', 'path', F_2, 'component', 'Otro', 'prop', 'Text', 'value', '''Vale''']);
  R2 := D(['command', 'set', 'path', F_2, 'component', 'Otro', 'prop', 'Name', 'value', 'Aceptar']);
  Check('K8 (guarda) set de una propiedad y el renombrado, como antes', not Fallo(R1) and
    TalCual(F_2).Contains('Text = ''Vale''') and not Fallo(R2) and TalCual(F_2).Contains('object Aceptar: TSearchBox') and
    TalCual(P).Contains('Aceptar: TSearchBox'), Dice([Copy(R1, 1, 300), Copy(R2, 1, 300)]));
  // K9
  R := D(['command', 'insert', 'path', F_2, 'items',
    Lista([Obj(['classname', 'TPageControl', 'component', 'Pags', 'props', 'Left=300;Top=120']),
    Obj(['classname', 'TTabSheet', 'component', 'Hoja', 'parent', 'Pags']),
    Obj(['classname', 'TGroupBox', 'component', 'Grupo', 'props', 'Left=8;Top=380;Width=150;Height=80']),
    Obj(['classname', 'TButton', 'component', 'EnGrupo', 'parent', 'Grupo', 'props', 'Left=10;Top=20']),
    Obj(['classname', 'TPopupMenu', 'component', 'Menu'])])]);
  R2 := D(['command', 'set', 'path', F_2, 'component', 'Boton', 'prop', 'PopupMenu', 'value', 'Menu']);
  var LintBueno := D(['command', 'lint', 'path', F_2]);
  Check('fixture K9: un TPageControl con su pagina, un TGroupBox con un boton y un TPopupMenu al que apunta el ' +
      'PopupMenu del boton; lint no dice nada de la referencia (guarda de K11)', not Fallo(R) and not Fallo(R2) and
    TalCual(F_2).Contains('object Hoja: TTabSheet') and TalCual(F_2).Contains('object EnGrupo: TButton') and
    TalCual(F_2).Contains('PopupMenu = Menu') and
    not TRegEx.Match(LintBueno, PatronDeFormato(SF_DSGN_REFERENCIA_TIPO_FMT)).Success,
    Dice([Copy(R, 1, 300), Copy(R2, 1, 300), Copy(LintBueno, 1, 300)]));
  var Filas1: TArray<TArray<string>> := [
    ['una pagina (TTabSheet) -> TPanel', 'Hoja', 'TPanel'],
    ['un TPageControl con su pagina -> TPanel', 'Pags', 'TPanel'],
    ['un TPanel con un hijo -> TLabel', 'Caja', 'TLabel'],
    ['un TPanel con un hijo -> TPageControl', 'Caja', 'TPageControl'],
    ['un TGroupBox con un boton -> TRadioGroup (hermanas)', 'Grupo', 'TRadioGroup'],
    ['un TPopupMenu al que apunta Boton.PopupMenu -> TMainMenu (hermanas bajo TMenu)', 'Menu', 'TMainMenu']];
  for var Fila in Filas1 do
  begin
    var Que := Fila[0];
    var Comp := Fila[1];
    var Nueva := Fila[2];
    Antes := Ambos(F_2);
    R := D(['command', 'set', 'path', F_2, 'component', Comp, 'prop', 'ClassName', 'value', Nueva]);
    Check(Format('K9 otra linea, %s: DSGN-268 y nada escrito (ROJO contra 9f869f66)', [Que]), OtraLinea(R) and
      (Ambos(F_2) = Antes), Copy(R, 1, 400));
  end;
  // K10
  Antes := Ambos(F_2);
  R := D(['command', 'set', 'path', F_2, 'items',
    Lista([Obj(['component', 'Tercero', 'prop', 'ClassName', 'value', 'TSearchBox']),
    Obj(['component', 'Boton', 'prop', 'ClassName', 'value', 'TBitBtn'])])]);
  Check('K10 una tanda con una de otra linea: DSGN-268 nombrandola y nada escrito, tampoco la de su linea', OtraLinea(R) and
    R.Contains('Boton is a TButton') and (Ambos(F_2) = Antes), Copy(R, 1, 400));
  // K14 (B2 del revisor del paisaje de la 1.35): "que clase puede ser un componente de un form" estaba dos veces y no decian
  // lo mismo: insert pone un TFrame de la tabla (el lector del IDE lo carga: medido con lint y preview en la 1.34.0) y el
  // cambio de clase lo negaba con DSGN-260 ("no es de un form"). Una regla (insert ya no pone un TCustomFrame: el form no
  // carga con el - "Resource TCustomFrame not found", DSGN-279, de la 1.38 -. El que ya esta en un form, escrito a mano, si se
  // cambia a su hija)
  Antes := Ambos(F_2);
  R0 := D(['command', 'insert', 'path', F_2, 'items',
    Lista([Obj(['classname', 'TCustomFrame', 'component', 'Marco', 'props', 'Left=400;Top=300'])])]);
  Check('K14 insert de un TCustomFrame: negado, que el form no carga con el (DSGN-279), y nada escrito',
    Es(R0, SR_DESIGNER_NO_CARGA_CON_EL_FMT) and R0.Contains('TCustomFrame') and (Ambos(F_2) = Antes), Copy(R0, 1, 400));
  R0 := D(['command', 'insert', 'path', F_2, 'items',
    Lista([Obj(['classname', 'TFrame', 'component', 'Marco', 'props', 'Left=400;Top=300'])])]);
  var Filas2: TArray<TArray<string>> := [
    [F_2, 'object Marco: TFrame', 'object Marco: TCustomFrame'],
    [ChangeFileExt(F_2, '') + '.pas', 'Marco: TFrame;', 'Marco: TCustomFrame;']];
  for var Fila in Filas2 do
  begin
    var Fichero := Fila[0];
    var De := Fila[1];
    var A := Fila[2];
    T := Crudo(Fichero);
    Check(Format('fixture: el TFrame de %s, a mano a TCustomFrame', [ExtractFileName(Fichero)]), Veces(De, T) = 1,
      Copy(T, 1, 200));
    EscribeCrudo(Fichero, T.Replace(De, A));
  end;
  R := D(['command', 'set', 'path', F_2, 'component', 'Marco', 'prop', 'ClassName', 'value', 'TFrame']);
  Check('K14 un TCustomFrame a su hija TFrame (la que insert pone): se hace, como insert (ROJA contra 78a0b9d2: DSGN-260)',
    not Fallo(R0) and not Fallo(R) and TalCual(F_2).Contains('object Marco: TFrame'),
    Dice([Copy(R0, 1, 300), Copy(R, 1, 400)]));
  // K15 (B4 del revisor del paisaje de la 1.35): los nombres heredados de un form sin proyecto (sin motor) no seguian una base
  // declarada ANTES en la misma unidad - el juez de la raiz si -: insert proponia el Button1 de la base
  var B4 := Jaula + '\b4';
  CreaCarpeta(B4);
  EscribeCrudo(B4 + '\UB4.pas', 'unit UB4;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  System.Classes, ' +
      'Vcl.Controls, Vcl.Forms, Vcl.StdCtrls;'#13#10#13#10'type'#13#10'  TBase = class(TForm)'#13#10'    Button1: ' +
      'TButton;'#13#10'  end;'#13#10#13#10'  TForm2 = class(TBase)'#13#10'  end;'#13#10#13#10'var'#13#10'  Form2: ' +
      'TForm2;'#13#10#13#10'implementation'#13#10#13#10'{$R *.dfm}'#13#10#13#10'end.'#13#10);
  EscribeCrudo(B4 + '\UB4.dfm', 'object Form2: TForm2'#13#10'  Left = 0'#13#10'  Top = 0'#13#10'  Caption = ' +
      '''Form2'''#13#10'  ClientHeight = 200'#13#10'  ClientWidth = 300'#13#10'  TextHeight = 15'#13#10'end'#13#10);
  R := D(['command', 'insert', 'path', B4 + '\UB4.dfm', 'classname', 'TButton']);
  Check('K15 insert en un form sin proyecto cuya clase hereda de una base de la MISMA unidad con un Button1: propone ' +
      'Button2 (ROJA contra 78a0b9d2: Button1, el de la base)', TJson.De(R)['inserted'].Txt = 'Button2', Copy(R, 1, 400));
  // K12, K13 (FMX)
  var FMX := Jaula + '\fmx';
  CreaCarpeta(FMX);
  Llama('delphi_create', ['kind', 'project-fmx', 'name', 'Cf', 'dir', FMX]);
  var G := Ficheros(FMX, '*.fmx')[0];
  R := D(['command', 'insert', 'path', G, 'items',
    Lista([Obj(['classname', 'TRectangle', 'component', 'Caja', 'props', 'Position.X=40;Position.Y=60']),
    Obj(['classname', 'TLabel', 'component', 'Dentro', 'parent', 'Caja']),
    Obj(['classname', 'TPanel', 'component', 'Panel1', 'props', 'Position.X=300;Position.Y=60']),
    Obj(['classname', 'TRectangle', 'component', 'Rect2', 'props', 'Position.X=40;Position.Y=300']),
    Obj(['classname', 'TLabel', 'component', 'Dentro2', 'parent', 'Rect2'])])]);
  Check('fixture K12/K13: dos TRectangle, cada uno con un TLabel dentro, y un TPanel', not Fallo(R) and
    TalCual(G).Contains('object Dentro: TLabel') and TalCual(G).Contains('object Dentro2: TLabel'), Copy(R, 1, 300));
  R := D(['command', 'set', 'path', G, 'component', 'Caja', 'prop', 'ClassName', 'value', 'TCalloutRectangle']);
  T := TalCual(G);
  Check('K12 FMX, la misma linea con un hijo: TRectangle -> TCalloutRectangle se hace, el TLabel sigue dentro y el ' +
      'campo cambia', not Fallo(R) and T.Contains('object Caja: TCalloutRectangle') and
    TRegEx.Match(T, 'object Caja: TCalloutRectangle.*?object Dentro: TLabel', [roSingleLine]).Success and
    TalCual(G.Substring(0, Length(G) - 4) + '.pas').Contains('Caja: TCalloutRectangle;'), Copy(R, 1, 400));
  R := D(['command', 'set', 'path', G, 'component', 'Panel1', 'prop', 'ClassName', 'value', 'TCalloutPanel']);
  Check('K12 ...y un TPanel -> TCalloutPanel, tambien', not Fallo(R) and TalCual(G).Contains('object Panel1: TCalloutPanel'),
    Copy(R, 1, 300));
  Antes := Ambos(G);
  R := D(['command', 'set', 'path', G, 'component', 'Caja', 'prop', 'ClassName', 'value', 'TRectangle']);
  Check('K12 ...de vuelta a su antepasada (TRectangle): DSGN-256 nombrando Caja.CalloutWidth (lo que el escritor del ' +
      'IDE guarda de un TCalloutRectangle) y nada escrito', Fallo(R) and Abre(R, SR_DESIGNER_CLASE_PIERDE_FMT) and
    R.Contains('Caja.CalloutWidth') and (Ambos(G) = Antes), Copy(R, 1, 400));
  Antes := Ambos(G);
  R := D(['command', 'set', 'path', G, 'component', 'Rect2', 'prop', 'ClassName', 'value', 'TPanel']);
  Check('K13 FMX, otra linea: TRectangle -> TPanel (primas bajo TControl): DSGN-268 y nada escrito (ROJO contra ' +
      '9f869f66: se hacia)', OtraLinea(R) and (Ambos(G) = Antes), Copy(R, 1, 400));
  // K16 (D8): las unidades que piden los EDITORES de la clase nueva, como las pone el IDE al guardar
  Llama('delphi_create', ['kind', 'form-vcl', 'name', 'UDatos', 'project', VCL + '\Cl.dpr', 'autocreate', 'no']);
  var H := VCL + '\UDatos.dfm';
  var HP := H.Substring(0, Length(H) - 4) + '.pas';
  R0 := D(['command', 'insert', 'path', H, 'classname', 'TFDCustomQuery', 'component', 'Consulta']);
  // el .pas como uno escrito a mano (o por otra herramienta): de FireDAC, solo la unidad de la clase
  var B := Crudo(HP);
  EscribeCrudo(HP, TRegEx.Replace(B, ',\s*FireDAC\.(?!Comp\.Client\b)[\w.]+', ''));
  Pas := TalCual(HP);
  Check('fixture K16: un TFDCustomQuery con su .pas sin las unidades de sus editores (solo FireDAC.Comp.Client)',
    not Fallo(R0) and Pas.Contains('FireDAC.Comp.Client') and not Pas.Contains('FireDAC.DApt') and
    not Pas.Contains('FireDAC.Stan.Async'), Dice([Copy(R0, 1, 300), Copy(Pas, 1, 600)]));
  R := D(['command', 'set', 'path', H, 'component', 'Consulta', 'prop', 'ClassName', 'value', 'TFDQuery']);
  J := TJson.De(R);
  Pas := TalCual(HP);
  Limpio(OkL, Info, H);
  Check('K16 a su hija TFDQuery: con la clase, las unidades que piden los editores de seleccion de TFDQuery ' +
      '(FireDAC.DApt, FireDAC.Stan.Async...: las que el IDE pone al guardar el form) en el uses y en usesAdded; ' +
      'check-binding y lint limpios (ROJO contra 3a30e53c: solo la clase, que ya estaba)', not Fallo(R) and
    TalCual(H).Contains('object Consulta: TFDQuery') and Pas.Contains('FireDAC.DApt') and
    Pas.Contains('FireDAC.Stan.Async') and J['usesAdded'].Trae('FireDAC.DApt') and OkL, Dice([Copy(R, 1, 700), Junta(Info)]));
  // K11 (al final: deja el form con una referencia mala, escrita a mano)
  R0 := D(['command', 'insert', 'path', F_2, 'items', Lista([Obj(['classname', 'TMainMenu', 'component', 'Principal'])])]);
  R := Llama('delphi_edit', ['path', F_2, 'old', 'object Aceptar: TSearchBox', 'new',
    'object Aceptar: TSearchBox'#10'    PopupMenu = Principal']);
  var Lint := D(['command', 'lint', 'path', F_2]);
  Check('K11 lint juzga el tipo de una referencia: PopupMenu = Principal con Principal un TMainMenu sale en sus avisos ' +
      '(ROJO: CLEAN)', not Fallo(R0) and not Fallo(R) and TalCual(F_2).Contains('PopupMenu = Principal') and
    TRegEx.Match(Lint, PatronDeFormato(SF_DSGN_REFERENCIA_TIPO_FMT)).Success and Lint.Contains('TMainMenu'),
    Dice([Copy(R, 1, 300), Copy(Lint, 1, 600)]));
end;

initialization
  Apunta('set_clase_135', '1.35: set prop=ClassName, un componente con otra clase de su linea', TSetClase135);

end.
