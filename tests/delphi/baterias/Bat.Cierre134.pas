unit Bat.Cierre134;

{ Cierre de la 1.34 (revisores del 15-dic-2026): lo arreglado que no es del renombrado de la raiz
  (ese, test_raiz_cierre_134). Cada caso, ROJO contra el build desplegado el 14-dic (exe 79903EC2).

    T6  un form recien creado (ASCII, sin BOM desde O1) y un componente con acento: DSGN-111 lo negaba sin
        salida (en la 1.33 nacia con BOM y entraba). Ahora el form pasa a UTF-8 con BOM, como pide DSGN-111, y
        el parser del IDE lo lee
    F1  append a la coleccion de un componente HEREDADO que el hijo no escribe: el hijo se quedaba con el item
        nuevo solo (MEDIDO en vivo, Vivo134\F1). Ahora DSGN-246 y nada escrito
    F2  append a una propiedad de texto de la RAIZ (Hint): el portero miraba la clase por su nombre en la tabla
        (la del form no esta) y la lista entraba como texto. Ahora DSGN-249
    P2  un .dpr con 'IFoo = interface': UsesEnOrden lo tomaba por una unidad y el rename no veia que su llamada
        cambiaba de destino
    P3  insert=metodo con la cabecera de una clase GENERICA (TGen<T>.Bar): se escribia TGen<T>.TGen<T>.Bar
    P10 delphi_symbols de una property indexada partida en dos lineas: la cortaba en su primer ';'
    P11 un Include 'X:y' en el .dpr: create ancestor= caia (RutaDesde lanzaba)
    F7  tree de un form con un frame en linea: el Edit1 del frame salia 'Edit1' (get y set lo llaman Frame1.Edit1)
    F11 set de un conjunto mal formado ([akLeft,,akTop]): la gramatica propia lo dejaba pasar

  De tests\python\test_cierre_134.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, System.JSON, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TCierre134 = class(TPrueba)
  strict private
    BOM: string;
    function Crea(const Kind: string; const Name: string; const Kw: array of const): string;
    function Dsg(const Kw: array of const): string;
    procedure Guarda(const P: string; const ElTexto: string);
    function BytesDe(const P: string): string;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TCierre134.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TCierre134.Crea(const Kind: string; const Name: string; const Kw: array of const): string;
begin
  var R := Llama('delphi_create', Une(['kind', Kind, 'name', Name], Kw));
  Exige(not Fallo(R), R);
  Result := R;
end;

function TCierre134.Dsg(const Kw: array of const): string;
begin
  Result := Llama('delphi_designer', Kw);
end;

procedure TCierre134.Guarda(const P: string; const ElTexto: string);
begin
  CreaCarpeta(ExtractFileDir(P));
  EscribeCrudo(P, BOM + AUtf8(ElTexto.Replace(#10, #13#10)));
end;

function TCierre134.BytesDe(const P: string): string;
begin
  if Existe(P) then
    Result := Crudo(P)
  else
    Result := '';
end;

procedure TCierre134.Mide;
begin
  BOM := 'ï»¿';
  Arranca([], 300);
  var Tablas_ := Tablas(Srv);
  Check('fixture: las tablas del disenador listas', Todos(Tablas_, TablaLista),
    Copy(Junta(Tablas_), 1, 400));
  // T6: un nombre con acento en un form recien creado
  var T6 := Jaula + '\T6';
  Crea('project-fmx', 'T6App', ['dir', T6]);
  var FMX := T6 + '\UMain.fmx';
  // nace sin BOM (O1)
  Check('T6 un form recien creado nace sin BOM (O1)', not BytesDe(FMX).StartsWith(BOM), Copy(BytesDe(FMX), 1, 8));
  var R := Dsg(['command', 'insert', 'path', FMX, 'classname', 'TButton', 'component', 'Botón']);
  Check('T6 un componente con acento en un form recien creado (sin BOM): entra (ROJO: DSGN-111 sin salida)',
    TJson.De(R)['inserted'].Txt = 'Botón', Copy(R, 1, 400));
  Check('T6 ...el form pasa a UTF-8 con BOM (lo que pide DSGN-111) y la unidad lleva su campo',
    BytesDe(FMX).StartsWith(BOM) and TalCual(T6 + '\UMain.pas').Contains('Botón: TButton;'), Copy(BytesDe(FMX), 1, 8));
  R := Dsg(['command', 'lint', 'path', FMX]);
  Check('T6 ...y el parser del IDE lo lee (lint)', Es(R, SN_DESIGNER_LINT_OK_FMT), Copy(R, 1, 400));
  // ...y en la VCL, con la tanda y una propiedad: la copia que se le pregunta al lector del IDE va en la codificacion en
  // que se escribira (regresion de la 1.41.0: DSGN-289 lo negaba)
  var T6V := Jaula + '\T6V';
  Crea('project-vcl', 'T6VApp', ['dir', T6V]);
  var DFM := T6V + '\UMain.dfm';
  R := Dsg(['command', 'insert', 'path', DFM, 'items', TJSONObject.ParseJSONValue(
    '[{"classname": "TPanel", "component": "Año"}, {"classname": "TButton", "component": "Botón", "parent": "Año"}]')]);
  Check('T6 ...y una tanda en la VCL, uno dentro de otro', Iguales(TJson.De(R)['inserted'].Textos, ['Año', 'Botón']) and
    BytesDe(DFM).StartsWith(BOM), Copy(R, 1, 400));
  R := Dsg(['command', 'set', 'path', DFM, 'component', 'Botón', 'prop', 'Caption', 'value', 'Señal']);
  Check('T6 ...y sus propiedades despues', TJson.De(R)['ok'].Si, Copy(R, 1, 400));
  // F1 y F2: append a lo heredado y a la raiz
  var F1 := Jaula + '\F1';
  Crea('project-vcl', 'F1App', ['dir', F1]);
  var Main := F1 + '\UMain.dfm';
  R := Dsg(['command', 'insert', 'path', Main, 'classname', 'TStatusBar', 'component', 'Barra', 'props',
    'Panels=< item Text = ''Uno'' end item Text = ''Dos'' end >']);
  Exige(not Fallo(R), R);
  Crea('form-vcl', 'UHija', ['formname', 'Hija', 'ancestor', 'TFormMain', 'project', F1 + '\F1App.dproj']);
  var Hija := F1 + '\UHija.dfm';
  var Antes := BytesDe(Hija);
  R := Dsg(['command', 'set', 'path', Hija, 'component', 'Barra', 'prop', 'Panels', 'value', '< item Text = ''Tres'' end >',
    'append', True]);
  Check('F1 append a una coleccion heredada que el hijo no escribe: DSGN-246 y nada escrito (ROJO: el hijo se quedaba ' +
      'con Tres solo)', Abre(R, SR_DESIGNER_APPEND_HEREDADA_FMT) and (BytesDe(Hija) = Antes),
    Dice([Copy(R, 1, 400), TalCual(Hija)]));
  Antes := BytesDe(Main);
  R := Dsg(['command', 'set', 'path', Main, 'component', 'FormMain', 'prop', 'Hint', 'value', '< item end >', 'append', True]);
  Check('F2 append al Hint de la raiz (una cadena): DSGN-249 y nada escrito (ROJO: la lista entraba como texto)',
    Abre(R, SR_DESIGNER_APPEND_NO_COLECCION_FMT) and (BytesDe(Main) = Antes),
    Dice([Copy(R, 1, 400), Copy(TalCual(Main), 1, 300)]));
  // P2: un .dpr con un tipo interface
  var P2 := Jaula + '\P2';
  Crea('project-console', 'P2App', ['dir', P2]);
  Guarda(P2 + '\UOtra.pas', '''
    unit UOtra;

    interface

    function Sumar: Integer;

    implementation

    function Sumar: Integer;
    begin
      Result := 1;
    end;

    end.

    ''');
  Guarda(P2 + '\UCalc.pas', '''
    unit UCalc;

    interface

    function Resta: Integer;

    implementation

    function Resta: Integer;
    begin
      Result := 2;
    end;

    end.

    ''');
  Guarda(P2 + '\P2App.dpr', '''
    program P2App;

    {$APPTYPE CONSOLE}

    uses
      UOtra in 'UOtra.pas',
      UCalc in 'UCalc.pas';

    type
      IFoo = interface
      end;

    begin
      Writeln(Sumar);
    end.

    ''');
  var PAS := P2 + '\UCalc.pas';
  var Lin := IndiceDe(TalCual(PAS).Split([#13#10]), function(const L: string): Boolean
begin
  Result := L.StartsWith('function Resta');
end);
  R := Llama('delphi_rename_symbol', ['path', PAS, 'line', Lin, 'character', 9, 'newname', 'Sumar']);
  Check('P2 renombrar UCalc.Resta a Sumar cambia el destino del Sumar del .dpr (con un IFoo = interface): no aplicable, ' +
      'por eso (RENAME-023) y nombrando el .dpr (ROJO: lo daba aplicable)', TJson.De(R)['applicable'].No and
    Es(R, SR_RENAME_CAMBIA_DESTINO_FMT) and (TJson.De(R)['retargeted'].Txt).Contains('P2App.dpr'), Copy(R, 1, 700));
  // P3: insert=metodo con la cabecera de una clase generica
  var P3 := Jaula + '\P3';
  var GEN := P3 + '\UGen.pas';
  Guarda(GEN, '''
    unit UGen;

    interface

    type
      TGen<T> = class
      public
        procedure Foo;
      end;

    implementation

    procedure TGen<T>.Foo;
    begin
    end;

    end.

    ''');
  Antes := BytesDe(GEN);
  R := Llama('delphi_edit', ['path', GEN, 'insert', 'metodo', 'inclass', 'TGen', 'code',
    'procedure TGen<T>.Bar;'#10'begin'#10'end;']);
  Check('P3 insert=metodo con la cabecera cualificada de una clase generica: la negativa de cualificada y nada escrito ' +
      '(ROJO: TGen<T>.TGen<T>.Bar)', Es(R, SR_EDIT_FIRMA_VIENE_CUALIFICADA_CLASE) and (BytesDe(GEN) = Antes),
    Dice([Copy(R, 1, 400), TalCual(GEN)]));
  // P10: una property indexada partida en dos lineas
  var P10 := Jaula + '\P10';
  var Prop := P10 + '\UProp.pas';
  Guarda(Prop, '''
    unit UProp;

    interface

    type
      TCosa = class
      private
        function GetItem(AIndex: Integer; ASub: Integer): string;
      public
        property Items[AIndex: Integer;
          ASub: Integer]: string read GetItem;
      end;

    implementation

    function TCosa.GetItem(AIndex: Integer; ASub: Integer): string;
    begin
      Result := '';
    end;

    end.

    ''');
  // (por el camino de un FICHERO, filter: el digest de una carpeta va por otro y no la cortaba; medido en produccion el
  // 15-dic: decl "property Items[AIndex: Integer;")
  R := Llama('delphi_symbols', ['path', Prop, 'filter', 'Items']);
  // (en el texto: la respuesta lleva el aviso LSP-021 detras del JSON, sin proyecto)
  Check('P10 filter de una property indexada partida en dos lineas: su declaracion entera (ROJO: cortada en el primer ;)',
    R.Contains('ASub: Integer]: string read GetItem'), Copy(R, 1, 600));
  // P11: un Include que no es una ruta
  var P11 := Jaula + '\P11';
  Crea('project-vcl', 'P11App', ['dir', P11]);
  var DPR := P11 + '\P11App.dpr';
  var T := TalCual(DPR);
  EscribeCrudo(DPR, BOM + AUtf8(StringReplace(T, 'uses'#13#10, 'uses'#13#10'  URara in ''X:y.pas'','#13#10, [])));
  R := Llama('delphi_create', ['kind', 'form-vcl', 'name', 'UNieta', 'formname', 'Nieta', 'ancestor', 'TFormMain', 'project',
    P11 + '\P11App.dproj']);
  Check('P11 un Include ''X:y'' en el .dpr no tumba create ancestor= (ROJO: RutaDesde lanzaba)',
    Abre(R, SK_CREATE_CREADO_FORM_FMT), Copy(R, 1, 400));
  // F7: tree de un frame en linea
  var F7 := Jaula + '\F7';
  Crea('project-vcl', 'F7App', ['dir', F7]);
  Crea('frame-vcl', 'UMarco', ['formname', 'Marco', 'project', F7 + '\F7App.dproj']);
  R := Dsg(['command', 'insert', 'path', F7 + '\UMarco.dfm', 'classname', 'TEdit', 'component', 'Edit1']);
  Exige(not Fallo(R), R);
  R := Dsg(['command', 'insert', 'path', F7 + '\UMain.dfm', 'classname', 'TMarco', 'component', 'Marco1']);
  Exige(not Fallo(R), R);
  // (el form escribe del frame solo lo que difiere: con su Text, su Edit1 tiene bloque dentro del inline)
  R := Dsg(['command', 'set', 'path', F7 + '\UMain.dfm', 'component', 'Marco1.Edit1', 'prop', 'Text', 'value', 'x']);
  Exige(not Fallo(R), R);
  R := Dsg(['command', 'tree', 'path', F7 + '\UMain.dfm']);
  var LosNombres := Todas(R, '"name":"([^"]+)"');
  Check('F7 tree nombra el Edit1 del frame en linea como get y set lo piden: Marco1.Edit1 (ROJO: Edit1)',
    MatchStr('Marco1.Edit1', LosNombres) and not MatchStr('Edit1', LosNombres), Junta(LosNombres));
  // F11: un conjunto mal formado
  Antes := BytesDe(Main);
  R := Dsg(['command', 'set', 'path', Main, 'component', 'Barra', 'prop', 'Anchors', 'value', '[akLeft,,akTop]']);
  Check('F11 un conjunto mal formado: la gramatica de un valor (el parser del IDE) lo niega antes, nada escrito (ROJO: ' +
      'pasaba la gramatica propia)', Abre(R, SR_DESIGNER_SET_GRAMATICA_FMT) and (BytesDe(Main) = Antes), Copy(R, 1, 400));
end;

initialization
  Apunta('cierre_134', 'cierre de la 1.34 (T6, F1, F2, P2, P3, P10, P11, F7, F11)', TCierre134);

end.
