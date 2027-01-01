unit Bat.InsertNoVisual1320;

{ 1.32.0: delphi_designer insert pone componentes NO visuales (un dataset, un timer) y, en todo insert, las
  unidades que piden los editores de seleccion de su clase, como el IDE al soltarlo.

  Informe de campo (6-dic-2026, David): el disenador no pegaba los no visuales - los de FireDAC, TFDMemTable,
  TFDQuery, TClientDataSet... -, la norma de la casa mandaba avisar con delphi_report y meterlos a mano con
  delphi_edit. Medido en los Samples guardados por el IDE: un no visual va en el form mismo (128 de 128 forms VCL), con
  su Left/Top (su DesignInfo), y el escritor lo escribe detras de los controles (124 de 128). Y al soltar uno, el IDE
  pone en el uses lo que piden sus editores de seleccion (RequiresUnits): TFDMemTable, siete unidades de FireDAC en 23
  de 23 forms. El juez es el propio editor: el ayudante del IDE lo pregunta con un disenador minimo cuyo Root es el form
  (el de FireDAC lo necesita: sin el, acceso a nil, medido).

    N1 VCL insert TFDMemTable: en el form, detras de los controles, con Left/Top en un sitio libre (ROJO contra 1.31.x:
       DSGN-079)
    N2 ...su bloque como lo escribe el IDE (sus FetchOptions/UpdateOptions de un TFDMemTable nuevo)
    N3 ...su campo, y en el uses su unidad y las que pide su editor (FireDAC.Stan.Intf, FireDAC.DApt.Intf...)
    N4 TClientDataSet (Datasnap.DBClient) y TTimer (con props=) en el sitio libre siguiente, cada uno el suyo
    N5 un CONTROL tambien recibe lo que pide su editor: TDBGrid, Data.DB (ROJO contra 1.31.x)
    N6 parent= un panel para un no visual: DSGN-208, nada escrito
    N7 el proyecto VCL compila
    N8 FMX: TFDMemTable y TTimer en el form, con las unidades de FireDAC, y el proyecto compila
    N9 control: un TButton no recibe nada de mas ni nota (el editor de LiveBindings contesta, y sin enlaces nada)
    N10 TMainMenu: el form pasa a tener Menu = MainMenu1, como al soltarlo en el IDE (TCustomForm.Notification), y la
        respuesta lo dice en othersWritten; un segundo TMainMenu no se lo quita (ROJO contra el ayudante sin el aviso)
    N11 TFDConnection: su editor contesta entero con el IDesigner completo - FireDAC.VCLUI.Wait y FireDAC.DApt, sin nota
        (ROJO contra el disenador minimo de 47 metodos: DSGN-209); el TFDQuery, rehecho por su constructor, toma la
        conexion del form como en el IDE (Connection = FDConnection1)
    N12 un componente que vive DENTRO de otro (HasParent de su clase: TStringField, TMenuItem): DSGN-210 (una
        accion o un enlace de LiveBindings solo lo dicen dentro de su lista: sueltos, su clase los deja en la raiz)
    N13 un data module, la raiz de un disenador: DSGN-079
    N14 props Left/Top: el sitio lo da el agente, y la nota (DSGN-212) y nonVisual lo dicen
    N15 data module (TFDQuery, TDataSource; un control no, DSGN-080) y frame (TActionList); el proyecto compila
    N16 FMX: el orden del IDE (sus hijos, un TTimer, delante de los componentes sin padre, un TFDMemTable)
    N17 FMX: TFDConnection pide FireDAC.FMXUI.Wait (el framework por DesignerExtention/ActiveClassGroup),
        TBindingsList contesta sin nota, un TMainMenu FMX no toca el form (ni el Top de la raiz, que el juez
        escribia distinto en cada proceso), un TCube (3D) no se inserta; el proyecto compila
    N18 un uses en ramas ($IFDEF): lo que piden los editores va a unitsNote (DSGN-213), el insert se escribe
    N19 FMX recien creado (solo clases estandar), TListView: las tres unidades de su editor (el ayudante carga
        los paquetes para preguntar)
    N20 un frame del proyecto: sin nota de editores
    N21 props Left/Top: el no visual se rehace igual (Menu del form, Connection del TFDQuery) en su sitio
    N22 una propiedad que va en el texto (una cadena): se rehace igual y la conserva (--textprops)
    N23 un data module neutro: FireDAC.ConsoleUI.Wait (--classgroup)

  De tests\python\test_insert_no_visual_1320.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TInsertNoVisual1320 = class(TPrueba)
  strict private
    procedure Ins(out ASale1: string; out ASale2: TJson; const Path: string; const Cls: string; const Kw: array of const);
    function Bloque(const Fichero: string; const Nombre: string): TArray<string>;
    function Sitio(const Fichero: string; const Nombre: string): TArray<string>;
    function Raiz(const Fichero: string): TArray<string>;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TInsertNoVisual1320.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

procedure TInsertNoVisual1320.Ins(out ASale1: string; out ASale2: TJson; const Path: string; const Cls: string; const Kw: array of const);
begin
  var R := Llama('delphi_designer', Une(['command', 'insert', 'path', Path, 'classname', Cls], Kw), 300);
  ASale1 := R;
  ASale2 := TJson.De(R);
end;

{ Las lineas del bloque de nombre (su cabecera, lo de dentro y su end). }
function TInsertNoVisual1320.Bloque(const Fichero: string; const Nombre: string): TArray<string>;
begin
  var LasLineas := Lineas(TalCual(Fichero));
  for var I := 0 to High(LasLineas) do
  begin
    var L := LasLineas[I];
    if L.Trim.StartsWith('object ' + Nombre + ':') then
    begin
      var Sangria_ := Length(L) - Length(L.TrimLeft);
      var Res: TArray<string> := [L];
      for var M in Copy(LasLineas, I + 1, MaxInt) do
      begin
        Res := Res + [M];
        if (M.Trim = 'end') and (Length(M) - Length(M.TrimLeft) = Sangria_) then
          Break;
      end;
      Exit(Res);
    end;
  end;
  Result := nil;
end;

function TInsertNoVisual1320.Sitio(const Fichero: string; const Nombre: string): TArray<string>;
begin
  Result := nil;
  for var Cual in ['Left = ', 'Top = '] do
    Result := Result + [ElPrimero(Bloque(Fichero, Nombre), function(const X: string): Boolean
begin
  Result := X.Trim.StartsWith(Cual);
end).Trim.Replace(Cual, '')];
end;

{ Las lineas de propiedades del form mismo (hasta su primer hijo). }
function TInsertNoVisual1320.Raiz(const Fichero: string): TArray<string>;
begin
  var Res: TArray<string> := nil;
  for var L in Copy(Lineas(TalCual(Fichero)), 1, MaxInt) do
  begin
    if (L.Trim.StartsWith('object ') or L.Trim.StartsWith('inline ') or L.Trim.StartsWith('inherited ')) or (L = 'end') then
      Break;
    Res := Res + [L.Trim];
  end;
  Result := Res;
end;

procedure TInsertNoVisual1320.Mide;
begin
  Arranca([], 300);
  Llama('delphi_create', ['kind', 'project-vcl', 'name', 'Nv', 'dir', Jaula + '\vcl']);
  var Dproj := Ficheros(Jaula + '\vcl', '*.dproj')[0];
  var W := Jaula + '\vcl\UMain.dfm';
  var P := Jaula + '\vcl\UMain.pas';
  var R: string;
  var J: TJson;
  Ins(R, J, W, 'TPanel', ['component', 'Panel1']);
  Check('fixture: un proyecto VCL con un panel', not Fallo(R) and (Bloque(W, 'Panel1') <> nil), Copy(R, 1, 300));
  Ins(R, J, W, 'TFDMemTable', []);
  var B := Bloque(W, 'FDMemTable1');
  var LasLineas := Lineas(TalCual(W));
  Check('N1 VCL insert TFDMemTable: en el form (nivel 1), detras del panel, con Left/Top en un sitio libre (el panel ' +
      'esta en 10,10) (ROJO contra 1.31.x: DSGN-079)', not Fallo(R) and (J['inserted'].Txt = 'FDMemTable1') and (B <> nil) and
    (B[0] = '  object FDMemTable1: TFDMemTable') and
    (IndexStr(B[0], LasLineas) > IndexStr('  object Panel1: TPanel', LasLineas)) and
    Iguales(Sitio(W, 'FDMemTable1'), ['66', '10']), Dice([Copy(R, 1, 300), Junta(B)]));
  Check('N2 ...su bloque como lo escribe el IDE para uno nuevo (FetchOptions, UpdateOptions)',
    Alguno(B, function(const X: string): Boolean
begin
  Result := X.Trim.StartsWith('FetchOptions.');
end) and Alguno(B, function(const X: string): Boolean
begin
  Result := X.Trim.StartsWith('UpdateOptions.');
end), Junta(B));
  var Pas := TalCual(P);
  var Dichas := J['usesAdded'].Txt;
  var Usos: TArray<string>;
  Check('N3 ...su campo, y en el uses su unidad y las que pide su editor de seleccion (en usesAdded tambien)',
    Pas.Contains('FDMemTable1: TFDMemTable;') and
    Todos(['FireDAC.Comp.Client', 'FireDAC.Stan.Intf', 'FireDAC.Stan.Option', 'FireDAC.DApt.Intf'],
    function(const U: string): Boolean
begin
  Result := Pas.Contains(U) and Dichas.Contains(U);
end) and not J.Trae('unitsNote'), Dice([Dichas, J['unitsNote'].Txt]));
  var R1: string;
  var J1: TJson;
  Ins(R1, J1, W, 'TClientDataSet', []);
  var R2: string;
  var J2: TJson;
  Ins(R2, J2, W, 'TTimer', ['props', 'Interval=500']);
  Check('N4 TClientDataSet (Datasnap.DBClient) y TTimer (Interval=500) en los sitios libres siguientes', not Fallo(R1) and
    J1['usesAdded'].Trae('Datasnap.DBClient') and not Fallo(R2) and
    Iguales(Sitio(W, 'ClientDataSet1'), ['122', '10']) and
    Iguales(Sitio(W, 'Timer1'), ['178', '10']) and MatchStr('    Interval = 500', Bloque(W, 'Timer1')),
    Dice([Copy(R1, 1, 400), Copy(R2, 1, 400), Copy(W, 1, 400)]));
  Ins(R, J, W, 'TDBGrid', []);
  // (1.35, W12: Data.DB ya la puso N4, la de la cadena del TClientDataSet -su TDataSet-, que el IDE pone al guardar el form;
  // lo que pide el editor de un control con Data.DB aun fuera lo mide V9 de test_designer_edit)
  Check('N5 un CONTROL, detras: su unidad en usesAdded, y Data.DB sigue en el uses, la que puso la cadena del ' +
      'TClientDataSet de N4', not Fallo(R) and TalCual(P).Contains('Data.DB') and J['usesAdded'].Trae('Vcl.DBGrids'),
    Copy(R, 1, 600));
  var Antes := TalCual(W);
  Ins(R, J, W, 'TFDQuery', ['parent', 'Panel1']);
  Check('N6 parent= un panel para un no visual: DSGN-208, nada escrito', Abre(R, SR_DESIGNER_NO_VISUAL_EN_EL_FORM_FMT) and
    (TalCual(W) = Antes), Copy(R, 1, 300));
  R := Llama('delphi_build', ['project', Dproj, 'platform', 'Win32'], 900);
  Check('N7 el proyecto VCL compila', TJson.De(R)['success'].Si, Copy(R, 1, 400));
  Llama('delphi_create', ['kind', 'project-fmx', 'name', 'Nf', 'dir', Jaula + '\fmx']);
  var DPF := Ficheros(Jaula + '\fmx', '*.dproj')[0];
  var WF := Jaula + '\fmx\UMain.fmx';
  Ins(R1, J1, WF, 'TFDMemTable', []);
  Ins(R2, J2, WF, 'TTimer', []);
  var Rb := Llama('delphi_build', ['project', DPF, 'platform', 'Win32'], 900);
  Check('N8 FMX: TFDMemTable (con las unidades de FireDAC) y TTimer en el form, y el proyecto compila', not Fallo(R1) and
    J1['usesAdded'].Trae('FireDAC.Stan.Intf') and not Fallo(R2) and
    Iguales(Copy(Bloque(WF, 'FDMemTable1'), 0, 1), ['  object FDMemTable1: TFDMemTable']) and
    Iguales(Copy(Bloque(WF, 'Timer1'), 0, 1), ['  object Timer1: TTimer']) and TJson.De(Rb)['success'].Si,
    Dice([Copy(R1, 1, 200), Copy(R2, 1, 200), Copy(Rb, 1, 300)]));
  Ins(R, J, W, 'TButton', []);
  Check('N9 control: un TButton no recibe nada de mas ni nota (el editor de LiveBindings contesta: sin enlaces, nada), ' +
      'y nada en otros (el juicio CON carga los paquetes y el SIN no: lo de los paquetes no es del gesto)', not Fallo(R) and
    (Menos(Menos(J['usesAdded'].Txt.Replace(' ', '').Split([',']), nil), ['', 'Vcl.StdCtrls']) = nil) and
    not J.Trae('unitsNote') and not (J['othersWritten'].Algo) and not (J['othersRemoved'].Algo), Copy(R, 1, 400));
  Ins(R, J, W, 'TMainMenu', []);
  Ins(R2, J2, W, 'TMainMenu', []);
  Check('N10 TMainMenu: el form pasa a tener Menu = MainMenu1, como al soltarlo en el IDE (TCustomForm.Notification), y ' +
      'othersWritten lo dice; el segundo no se lo quita', not Fallo(R) and MatchStr('Menu = MainMenu1', Raiz(W)) and
    Iguales(J['othersWritten'].Textos, ['FormMain: Menu = MainMenu1']) and not Fallo(R2) and
    MatchStr('Menu = MainMenu1', Raiz(W)) and not (J2['othersWritten'].Algo),
    Dice([Copy(R, 1, 300), Junta(Raiz(W)), Copy(R2, 1, 200)]));
  Ins(R, J, W, 'TFDConnection', []);
  Ins(R2, J2, W, 'TFDQuery', []);
  Usos := Menos(Cada((J['usesAdded'].Txt + ',' + J2['usesAdded'].Txt).Split([',']), function(X: string): string
begin
  Result := X.Trim;
end), nil);
  Check('N11 TFDConnection y TFDQuery: su editor contesta entero (IDesigner completo): FireDAC.VCLUI.Wait y ' +
      'FireDAC.DApt, sin nota (ROJO contra el disenador de 47 metodos: DSGN-209); y el TFDQuery, rehecho por su ' +
      'constructor como lo crea el IDE, toma la conexion del form (Connection = FDConnection1)', not Fallo(R) and
    not Fallo(R2) and (Menos(['FireDAC.VCLUI.Wait', 'FireDAC.DApt'], Usos) = nil) and not J.Trae('unitsNote') and
    not J2.Trae('unitsNote') and MatchStr('    Connection = FDConnection1', Bloque(W, 'FDQuery1')),
    Dice([Copy(Junta(Usos), 1, 400), Copy(W, 1, 400), Copy(J.Txt, 1, 400), Copy(J2.Txt, 1, 400)]));
  Antes := TalCual(W);
  var Ra: string;
  var Ja: TJson;
  Ins(Ra, Ja, W, 'TStringField', []);
  var Jb: TJson;
  Ins(Rb, Jb, W, 'TMenuItem', []);
  Check('N12 un componente que vive DENTRO de otro (su clase: HasParent) no va al form: TStringField y TMenuItem, ' +
      'DSGN-210 y nada escrito', Abre(Ra, SR_DESIGNER_NO_VISUAL_DENTRO_FMT) and Abre(Rb, SR_DESIGNER_NO_VISUAL_DENTRO_FMT) and
    (TalCual(W) = Antes), Dice([Copy(Ra, 1, 300), Copy(Rb, 1, 300)]));
  Antes := TalCual(W);
  var Rd: string;
  var Jd: TJson;
  Ins(Rd, Jd, W, 'TDataModule', []);
  Check('N13 un data module (la raiz de un disenador) no se inserta: DSGN-079, nada escrito',
    Abre(Rd, SR_DESIGNER_INSERT_NO_VISUAL_FMT) and (TalCual(W) = Antes), Copy(Rd, 1, 300));
  Ins(R, J, W, 'TTimer', ['component', 'TimerSitio', 'props', 'Left=300;Top=200']);
  Check('N14 props Left/Top: el sitio lo da el agente, la nota lo dice (DSGN-212) y la respuesta dice nonVisual',
    not Fallo(R) and Iguales(Sitio(W, 'TimerSitio'), ['300', '200']) and J['nonVisual'].Si and
    Abre(IfThen(J['note'].Algo, J['note'].Txt, ''), SN_DESIGNER_INSERT_NO_VISUAL_FMT) and J['note'].Trae('300,200'),
    Dice([Copy(R, 1, 300), J['note'].Txt]));
  Llama('delphi_create', ['kind', 'datamodule', 'name', 'UDatos', 'project', Dproj]);
  var D := Jaula + '\vcl\UDatos.dfm';
  Ins(R1, J1, D, 'TFDQuery', []);
  Ins(R2, J2, D, 'TDataSource', ['props', 'DataSet=FDQuery1']);
  var R3: string;
  var J3: TJson;
  Ins(R3, J3, D, 'TButton', []);
  var R5: string;
  var J5: TJson;
  Ins(R5, J5, D, 'TMainMenu', []);
  Llama('delphi_create', ['kind', 'frame-vcl', 'name', 'UMarco', 'project', Dproj]);
  var FR := Jaula + '\vcl\UMarco.dfm';
  var R4: string;
  var J4: TJson;
  Ins(R4, J4, FR, 'TActionList', []);
  Rb := Llama('delphi_build', ['project', Dproj, 'platform', 'Win32'], 900);
  Check('N15 data module (TFDQuery y TDataSource en su raiz; un control no: DSGN-080; un TMainMenu sin Menu en su raiz: ' +
      'el ayudante lo lee en una form oculta y eso no es de un TDataModule) y frame (TActionList en su raiz), y el ' +
      'proyecto compila con todo lo de arriba', not Fallo(R1) and not Fallo(R2) and
    Iguales(Copy(Bloque(D, 'FDQuery1'), 0, 1), ['  object FDQuery1: TFDQuery']) and
    MatchStr('    DataSet = FDQuery1', Bloque(D, 'DataSource1')) and Abre(R3, SR_DESIGNER_PADRE_VCL_FMT) and not Fallo(R5) and
    not (J5['othersWritten'].Algo) and not MatchStr('Menu = MainMenu1', Raiz(D)) and not Fallo(R4) and
    Iguales(Copy(Bloque(FR, 'ActionList1'), 0, 1), ['  object ActionList1: TActionList']) and TJson.De(Rb)['success'].Si,
    Dice([Copy(R1, 1, 200), Copy(R2, 1, 200), Copy(R3, 1, 200), Copy(R4, 1, 200), Copy(Rb, 1, 400)]));
  var Lf := Lineas(TalCual(WF));
  Check('N16 FMX, el orden del IDE: el form escribe primero sus hijos (un TTimer de FMX tiene la form por Parent) y ' +
      'luego los componentes sin padre (TFDMemTable): el TTimer, insertado despues, va delante',
    MatchStr('  object Timer1: TTimer', Lf) and MatchStr('  object FDMemTable1: TFDMemTable', Lf) and
    (IndexStr('  object Timer1: TTimer', Lf) < IndexStr('  object FDMemTable1: TFDMemTable', Lf)), Junta(Copy(Lf, 0, 40)));
  Ins(R1, J1, WF, 'TFDConnection', []);
  Ins(R2, J2, WF, 'TBindingsList', []);
  Ins(R3, J3, WF, 'TMainMenu', []);
  Ins(R4, J4, WF, 'TCube', []);
  Rb := Llama('delphi_build', ['project', DPF, 'platform', 'Win32'], 900);
  Check('N17 FMX: TFDConnection pide FireDAC.FMXUI.Wait (el framework por su disenador), TBindingsList contesta sin ' +
      'nota, un TMainMenu no toca el form (ni su Top: la form del juez era otra en cada proceso), un TCube (3D) no se ' +
      'inserta (DSGN-215, con la salida a mano), y el proyecto compila', not Fallo(R1) and
    J1['usesAdded'].Trae('FireDAC.FMXUI.Wait') and not J1.Trae('unitsNote') and not Fallo(R2) and not J2.Trae('unitsNote') and
    (Menos(['Data.Bind.EngExt', 'Fmx.Bind.DBEngExt'], Menos(Cada(J2['usesAdded'].Txt.Split([',']), function(X: string): string
begin
  Result := X.Trim;
end), nil)) = nil) and not Fallo(R3) and not (J3['othersWritten'].Algo) and Abre(R4, SR_DESIGNER_INSERT_3D_FMT) and
  R4.Contains('by hand') and TJson.De(Rb)['success'].Si,
  Dice([J1['usesAdded'].Txt, J1['unitsNote'].Txt, J2['unitsNote'].Txt, J3['othersWritten'].Txt, Copy(R4, 1, 200),
  Copy(Rb, 1, 300)]));
  // un uses de la interfaz partido en ramas {$IFDEF}: no se reescribe (ClausulaQueNoSeReescribe)
  Llama('delphi_create', ['kind', 'project-vcl', 'name', 'Nr', 'dir', Jaula + '\ramas']);
  var PR := Jaula + '\ramas\UMain.pas';
  var WR := Jaula + '\ramas\UMain.dfm';
  var Txt := TalCual(PR);
  var M := TRegEx.Match(Txt, 'uses\s+(.*?);', [roSingleLine]);
  var LaLista: string;
  if M.Success then
    LaLista := string.Join(' ', Palabras(M.Groups[1].Value)) + ', Vcl.DBGrids'
  else
    LaLista := '';
  var Nuevo: string;
  if M.Success then
    Nuevo := Copy(Txt, 1, M.Index - 1) + 'uses'#13#10'{$IFDEF DEBUG}'#13#10'  ' + LaLista + ';'#13#10'{$ELSE}'#13#10'  ' +
      LaLista + ';'#13#10'{$ENDIF}' + Txt.Substring(M.Index - 1 + M.Length)
  else
    Nuevo := Txt;
  EscribeCrudo(PR, #$EF#$BB#$BF + AUtf8(Nuevo));
  Ins(R, J, WR, 'TDBGrid', []);
  Check('N18 un uses en ramas donde ya esta la unidad de la clase: el insert se escribe igual y lo que pide su editor ' +
      '(Data.DB) va en unitsNote (DSGN-213); antes lo negaba entero', M.Success and not Fallo(R) and
    (Bloque(WR, 'DBGrid1') <> nil) and J['unitsNote'].Trae(Etiqueta(SN_DESIGNER_UNIDADES_DE_EDITORES_FUERA_FMT)) and
    J['unitsNote'].Trae('Data.DB'), Dice([Copy(R, 1, 400), J['unitsNote'].Txt]));
  // un form FMX recien creado, solo con clases estandar: sin una clase que falte, el ayudante no cargaba paquetes y los
  // editores no estaban (revisor de la 1.32.0)
  Llama('delphi_create', ['kind', 'project-fmx', 'name', 'Nl', 'dir', Jaula + '\lista']);
  var DPL := Ficheros(Jaula + '\lista', '*.dproj')[0];
  var WL := Jaula + '\lista\UMain.fmx';
  Ins(R, J, WL, 'TListView', []);
  Usos := Menos(Cada(J['usesAdded'].Txt.Split([',']), function(X: string): string
begin
  Result := X.Trim;
end), nil);
  Rb := Llama('delphi_build', ['project', DPL, 'platform', 'Win32'], 900);
  Check('N19 FMX recien creado, TListView (clase estandar): su editor pide FMX.ListView.Types, .Appearances y ' +
      '.Adapters.Base, como el IDE, sin nota; y compila (ROJO contra el ayudante que no cargaba paquetes)', not Fallo(R) and
    (Menos(['FMX.ListView.Types', 'FMX.ListView.Appearances', 'FMX.ListView.Adapters.Base'], Usos) = nil) and
    not J.Trae('unitsNote') and TJson.De(Rb)['success'].Si,
    Dice([Copy(R, 1, 400), Copy(Junta(Usos), 1, 400), Copy(Rb, 1, 400), Copy(J.Txt, 1, 400)]));
  // Left/Top dados: de un no visual son su DesignInfo (por codigo, sin publicar): van en el texto y el ayudante lo rehace
  // igual (suelto por --set fallaba y no se rehacia: sin Menu ni Connection)
  Llama('delphi_create', ['kind', 'project-vcl', 'name', 'Nm', 'dir', Jaula + '\menu']);
  var WM := Jaula + '\menu\UMain.dfm';
  Ins(R1, J1, WM, 'TMainMenu', ['props', 'Left=400;Top=300']);
  Ins(R2, J2, WM, 'TFDConnection', ['props', 'Left=400;Top=360']);
  Ins(R3, J3, WM, 'TFDQuery', ['props', 'Left=460;Top=360']);
  // (un form de clases estandar: el CON carga los paquetes y el SIN no; en otros, solo el Menu)
  Check('N21 con props Left/Top el no visual se rehace igual: el TMainMenu pone el Menu del form y el TFDQuery toma la ' +
      'conexion, cada uno en su sitio (ROJO contra el Left suelto por --set)', not Fallo(R1) and
    MatchStr('Menu = MainMenu1', Raiz(WM)) and Iguales(Sitio(WM, 'MainMenu1'), ['400', '300']) and
    Iguales(J1['othersWritten'].Textos, ['FormMain: Menu = MainMenu1']) and not (J1['othersRemoved'].Algo) and
    not Fallo(R2) and not Fallo(R3) and MatchStr('    Connection = FDConnection1', Bloque(WM, 'FDQuery1')) and
    Iguales(Sitio(WM, 'FDQuery1'), ['460', '360']),
    Dice([Copy(R1, 1, 200), Junta(Raiz(WM)), Junta(Bloque(WM, 'FDQuery1')), Copy(R3, 1, 200)]));
  // una propiedad que viaja en el TEXTO (una cadena no va suelta por --set): el rehecho la copia del leido
  Ins(R4, J4, WM, 'TFDQuery', ['component', 'ConTexto', 'props', 'UpdateOptions.UpdateTableName=Clientes']);
  var B4 := Cada(Bloque(WM, 'ConTexto'), function(X: string): string
begin
  Result := X.Trim;
end);
  Check('N22 una propiedad que va en el texto (UpdateOptions.UpdateTableName, una cadena): el TFDQuery se rehace igual ' +
      '(Connection = FDConnection1) y la conserva (ROJO contra el rehecho sin --textprops: no se rehacia)', not Fallo(R4) and
    MatchStr('Connection = FDConnection1', B4) and MatchStr('UpdateOptions.UpdateTableName = ''Clientes''', B4),
    Dice([Copy(R4, 1, 300), Junta(B4)]));
  // un data module NEUTRO ({%CLASSGROUP 'System.Classes.TPersistent'}): el servidor lo dice al ayudante (--classgroup, la
  // constante) y el editor de FireDAC pide la espera de consola, no la de la VCL (medido)
  Llama('delphi_create', ['kind', 'datamodule', 'name', 'UNeutro', 'project', Dproj]);
  var PN := Jaula + '\vcl\UNeutro.pas';
  var DN := Jaula + '\vcl\UNeutro.dfm';
  var Tn := TalCual(PN);
  var Tn2 := TRegEx.Replace(Tn, '\{%CLASSGROUP ''[^'']*''\}', '{%CLASSGROUP ''System.Classes.TPersistent''}');
  EscribeCrudo(PN, #$EF#$BB#$BF + AUtf8(Tn2));
  var Rn: string;
  var Jn: TJson;
  Ins(Rn, Jn, DN, 'TFDConnection', []);
  Usos := Menos(Cada(Jn['usesAdded'].Txt.Split([',']), function(X: string): string
begin
  Result := X.Trim;
end), nil);
  Check('N23 data module neutro: el editor de FireDAC pide FireDAC.ConsoleUI.Wait y no la de la VCL (el grupo de clases ' +
      'de su %CLASSGROUP, que el servidor pasa como la constante)', (Tn2 <> Tn) and not Fallo(Rn) and
    MatchStr('FireDAC.ConsoleUI.Wait', Usos) and not MatchStr('FireDAC.VCLUI.Wait', Usos),
    Dice([Copy(Rn, 1, 400), Copy(Junta(Usos), 1, 400)]));
  Ins(R, J, W, 'TFrameUMarco', []);
  Check('N20 un frame del proyecto: insertado sin nota de editores (su bloque inline no lo juzga el juez de ' +
      'propiedades: DSGN-214 decia que no contesto)', not Fallo(R) and not J.Trae('unitsNote'),
    Dice([Copy(R, 1, 300), J['unitsNote'].Txt]));
end;

initialization
  Apunta('insert_no_visual_1320', '1.32.0: insert pone los no visuales y las unidades que piden sus editores',
    TInsertNoVisual1320);

end.
