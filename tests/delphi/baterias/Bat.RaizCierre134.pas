unit Bat.RaizCierre134;

{ Cierre de la 1.34 (revisores del 15-dic-2026, antes del ritual): el renombrado de la RAIZ de un form (C4)
  visto por los revisores del diff y de las descripciones. Cada caso, ROJO contra el build anterior al arreglo
  (el desplegado el 14-dic, exe 79903EC2) o cerrado por medida.

    T1 un proyecto Demo\ dentro de la carpeta de otro, los dos con UMain/TFormMain: renombrar la raiz del de
       fuera reescribia la cabecera del form del de DENTRO (otro proyecto: otro simbolo). MEDIDO en vivo el
       15-dic (test-mcp-server\Vivo134\T1). Ahora un designer ajeno entra solo si su unidad es de un proyecto
       que lista la nuestra o el motor confirmo cambios en ella, y su raiz nunca
    D1 un data module SIN variable global: los 'DM.Popup1' de otro form se quedaban (solo se buscaban por el
       rename de la variable)
    D2 'PopupParent = FormMain' en otro form (el form por su Name, o un enumerado que se escribe igual): se
       aplicaba y quedaba roto (aviso en designerKept). Ahora no aplicable (RENAME-033), nada escrito
    D3 el .dpr con una entrada COMENTADA de la misma unidad antes de la real, y una ruta con comilla doblada
       ('David''s'): el (Name) del .dpr y el <Form> del .dproj se quedaban viejos
    D4 otra clase con un campo del tipo del form ANTES de la variable: VariableDeLaClase tomaba el campo y la
       variable global no se renombraba
    D6 el apply de un nombre ilegal: la respuesta sin applied=false
    D7 solo las mayusculas (FormMain -> FORMMAIN): dos negativas enganosas; ahora RENAME-015 sola
    T7 set prop=Name con el valor entre comillas ('Ajeno2'): RENAME-013 ("no es un identificador"); un
       componente lo toma (NombreDeValor)
    T14 rename_symbol a una clase sin T: RENAME-025 y ademas RENAME-019 ("usa esta tool sobre la clase")

  De tests\python\test_raiz_cierre_134.py. }

interface

implementation

uses
  System.SysUtils, System.RegularExpressions, System.JSON, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TRaizCierre134 = class(TPrueba)
  strict private
    BOM: string;
    procedure Cambia(const P: string; const Patron: string; const Nuevo: string);
    function Huellas(const Raiz: string): string;
    procedure Posicion(out ASale1: Integer; out ASale2: Integer; const P: string; const Linea: string);
    function Crea(const Kind: string; const Name: string; const Kw: array of const): string;
    function Raiz(const Dfm: string; const Viejo: string; const Nuevo: string): string;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TRaizCierre134.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

{ Una sustitucion (regex) en un fuente del fixture, con su BOM si lo tenia. }
procedure TRaizCierre134.Cambia(const P: string; const Patron: string; const Nuevo: string);
begin
  var B := Crudo(P);
  var BomLeido := B.StartsWith(BOM);
  var S := DeUtf8((if BomLeido then B.Substring(3) else B));
  var Rx := TRegEx.Create(Patron);
  var N := Ord(Rx.IsMatch(S));
  var S2 := Rx.Replace(S, Nuevo, 1);
  Exige(N = 1, Dice([P, Patron, Copy(S, 1, 600)]));
  EscribeCrudo(P, IfThen(BomLeido, BOM, '') + AUtf8(S2));
end;

function TRaizCierre134.Huellas(const Raiz: string): string;
begin
  var Sale := TJSONObject.Create;
  for var F in Debajo(Raiz) do
    if MatchStr(ExtractFileExt(F), ['.pas', '.dpr', '.dfm', '.fmx', '.dproj']) and not TRegEx.IsMatch(F.Substring(Length(Raiz)),
      '\\(' + TRegEx.Escape(PAPELERA) + '|Win32|Win64|__history|__recovery)\\') then
      Anade(Sale, [F, HuellaDe(F)]);
  Result := EnJson(Sale);
end;

procedure TRaizCierre134.Posicion(out ASale1: Integer; out ASale2: Integer; const P: string; const Linea: string);
begin
  var Todos1 := TalCual(P).Split([#13#10]);
  for var I := 0 to High(Todos1) do
  begin
    var L := Todos1[I];
    if L.Trim = Linea then
    begin
      ASale1 := I;
      ASale2 := Length(L) - Length(L.TrimLeft);
      Exit;
    end;
  end;
  raise EBateria.Create(Format('no esta %s en %s', [Repr(Linea), P]));
end;

function TRaizCierre134.Crea(const Kind: string; const Name: string; const Kw: array of const): string;
begin
  var R := Llama('delphi_create', Une(['kind', Kind, 'name', Name], Kw));
  Exige(not Fallo(R), R);
  Result := R;
end;

function TRaizCierre134.Raiz(const Dfm: string; const Viejo: string; const Nuevo: string): string;
begin
  Result := Llama('delphi_designer', ['command', 'set', 'path', Dfm, 'component', Viejo, 'prop', 'Name', 'value', Nuevo]);
end;

procedure TRaizCierre134.Mide;
begin
  // insertar un no visual (TPopupMenu) lo juzga el ayudante
  BOM := 'ï»¿';
  Arranca([], 300);
  var Tablas_ := Tablas(Srv);
  Check('fixture: las tablas del disenador listas', Todos(Tablas_, TablaLista),
    Copy(Junta(Tablas_), 1, 400));
  // T1: el form de OTRO proyecto con la misma clase
  var T1 := Jaula + '\T1';
  var Demo := T1 + '\Demo';
  Crea('project-vcl', 'T1Fuera', ['dir', T1]);
  Crea('project-vcl', 'T1Demo', ['dir', Demo]);
  var DemoLeido := Huellas(Demo);
  var R := Raiz(T1 + '\UMain.dfm', 'FormMain', 'Principal');
  Check('T1 la raiz renombrada, y el form de OTRO proyecto (Demo\UMain, su TFormMain) intacto (ROJO: su cabecera pasaba ' +
      'a TPrincipal)', TJson.De(R)['applied'].Si and TalCual(T1 + '\UMain.dfm').StartsWith('object Principal: TPrincipal') and
    (Huellas(Demo) = DemoLeido), Dice([Copy(R, 1, 500), Copy(TalCual(Demo + '\UMain.dfm'), 1, 60)]));
  // D1: un data module sin variable global; otro form lo nombra por su Name
  var D1 := Jaula + '\D1';
  Crea('project-vcl', 'D1App', ['dir', D1]);
  var DP1 := D1 + '\D1App.dproj';
  Crea('datamodule', 'UDatos', ['formname', 'DM', 'project', DP1]);
  Crea('form-vcl', 'UForm2', ['formname', 'Form2', 'project', DP1]);
  Cambia(D1 + '\UDatos.pas', 'var\r\n\s+DM: TDM;\r\n', '');
  R := Llama('delphi_designer', ['command', 'insert', 'path', D1 + '\UDatos.dfm', 'classname', 'TPopupMenu', 'component',
    'Popup1']);
  Exige(not Fallo(R), R);
  R := Llama('delphi_designer', ['command', 'insert', 'path', D1 + '\UForm2.dfm', 'classname', 'TButton', 'component',
    'Button1']);
  Exige(not Fallo(R), R);
  Cambia(D1 + '\UForm2.dfm', 'object Button1: TButton\r\n', 'object Button1: TButton'#13#10'    PopupMenu = DM.Popup1'#13#10);
  R := Raiz(D1 + '\UDatos.dfm', 'DM', 'Datos');
  var F2 := TalCual(D1 + '\UForm2.dfm');
  Check('D1 sin variable global: el DM.Popup1 de otro form pasa a Datos.Popup1 (ROJO: se quedaba)',
    TJson.De(R)['applied'].Si and F2.Contains('PopupMenu = Datos.Popup1') and not F2.Contains('DM.Popup1'),
    Dice([Copy(R, 1, 500), Junta(LosQue(F2.Split([#13#10]), function(const L: string): Boolean
begin
  Result := L.Contains('Popup');
end))]));
  // D2: el form por su Name a secas en otro form
  var D2 := Jaula + '\D2';
  Crea('project-vcl', 'D2App', ['dir', D2]);
  Crea('form-vcl', 'UForm2', ['formname', 'Form2', 'project', D2 + '\D2App.dproj']);
  Cambia(D2 + '\UForm2.dfm', 'object Form2: TForm2\r\n', 'object Form2: TForm2'#13#10'  PopupParent = FormMain'#13#10);
  var Antes := Huellas(D2);
  R := Raiz(D2 + '\UMain.dfm', 'FormMain', 'Principal');
  Check('D2 PopupParent = FormMain en otro form: no aplicable (RENAME-033, dice donde) y nada escrito (ROJO: se ' +
      'aplicaba y la referencia quedaba rota)', TJson.De(R)['applied'].No and
    (SR_RENAME_RAIZ_VALOR_DESNUDO_FMT).Contains(SR_RENAME_RAIZ_VALOR_DESNUDO_FMT) and Es(R, SR_RENAME_RAIZ_VALOR_DESNUDO_FMT) and
    R.Contains('UForm2.dfm') and (Huellas(D2) = Antes), Copy(R, 1, 600));
  // D3: el .dpr con una entrada comentada antes, y una ruta con comilla
  var D3 := Jaula + '\D3';
  Crea('project-vcl', 'D3App', ['dir', D3]);
  var Dpr3 := D3 + '\D3App.dpr';
  Cambia(Dpr3, 'uses\r\n', 'uses'#13#10'  // UMain in ''viejo\\UMain.pas'' {FormMain},'#13#10);
  R := Raiz(D3 + '\UMain.dfm', 'FormMain', 'Principal');
  var Dpr := TalCual(Dpr3);
  Check('D3 una entrada comentada antes de la real: el {Name} de la real y el <Form> cambian, el comentario no (ROJO: ' +
      'se editaba el comentario)', TJson.De(R)['applied'].Si and Dpr.Contains('UMain in ''UMain.pas'' {Principal}') and
    Dpr.Contains('{FormMain},') and TalCual(D3 + '\D3App.dproj').Contains('<Form>Principal</Form>'),
    Dice([Copy(R, 1, 400), Dpr]));
  // (delphi_create no deja una carpeta con comilla; el IDE si: se monta a mano, la entrada como la escribe el IDE)
  Crea('form-vcl', 'UOtro', ['formname', 'Otro', 'dir', 'Sub', 'project', D3 + '\D3App.dproj']);
  Renombra(D3 + '\Sub', D3 + '\David''s');
  Cambia(Dpr3, '''Sub\\UOtro\.pas''', '''David''''s\\UOtro.pas''');
  Cambia(D3 + '\D3App.dproj', 'Include="Sub\\UOtro\.pas"', 'Include="David''s\\UOtro.pas"');
  R := Raiz(D3 + '\David''s\UOtro.dfm', 'Otro', 'Ajeno');
  Dpr := TalCual(Dpr3);
  Check('D3 una ruta con comilla (''David''''s''): su {Name} y su <Form> cambian (ROJO: la regex cortaba la ruta)',
    TJson.De(R)['applied'].Si and Dpr.Contains('{Ajeno}') and not Dpr.Contains('{Otro}') and
    TalCual(D3 + '\D3App.dproj').Contains('<Form>Ajeno</Form>'),
    Dice([Copy(R, 1, 400), Junta(LosQue(Dpr.Split([#13#10]), function(const L: string): Boolean
begin
  Result := L.Contains('UOtro');
end))]));
  // D4: un campo del tipo del form en otra clase, antes de la variable
  var D4 := Jaula + '\D4';
  Crea('project-vcl', 'D4App', ['dir', D4]);
  var Pas4 := D4 + '\UMain.pas';
  Cambia(Pas4, '  end;\r\n\r\nvar', '  end;'#13#10#13#10'  TWorker = class'#13#10'    FOwner: TFormMain;'#13#10'  ' +
      'end;'#13#10#13#10'var');
  R := Raiz(D4 + '\UMain.dfm', 'FormMain', 'Principal');
  var Pas := TalCual(Pas4);
  Check('D4 la variable global se renombra aunque otra clase tenga antes un campo de ese tipo (ROJO: tomaba FOwner)',
    TJson.De(R)['applied'].Si and (TJson.De(R)['form']['variable'].Txt = 'FormMain') and
    Pas.Contains('Principal: TPrincipal;') and Pas.Contains('FOwner: TPrincipal;'), Dice([Copy(R, 1, 400), Pas]));
  // D6: el apply de un nombre ilegal
  var L0: Integer;
  var C0: Integer;
  Posicion(L0, C0, Pas4, 'TPrincipal = class(TForm)');
  R := Llama('delphi_rename_symbol', ['path', Pas4, 'line', L0, 'character', C0 + 2, 'newname', 'TBegin', 'mode', 'apply']);
  Check('D6 apply de TBegin (Begin, reservada): applied=false en la respuesta (ROJO: no venia)',
    TJson.De(R)['applied'].No and Es(R, SR_RENAME_RESERVED_FMT), Copy(R, 1, 400));
  // D7: solo las mayusculas
  Antes := Huellas(D4);
  R := Raiz(D4 + '\UMain.dfm', 'Principal', 'PRINCIPAL');
  Check('D7 solo las mayusculas: RENAME-015 sola, nada escrito (ROJO: SAME_NAME y COLLISION)', Es(R, SR_RENAME_SAME_NAME) and
    not Es(R, SR_RENAME_COLLISION_FMT) and (Huellas(D4) = Antes), Copy(R, 1, 500));
  // T7: el valor entre comillas
  R := Raiz(D3 + '\David''s\UOtro.dfm', 'Ajeno', '''Ajeno2''');
  Check('T7 set prop=Name value=''Ajeno2'' (entre comillas, como un componente lo toma): renombrado (ROJO: RENAME-013)',
    TJson.De(R)['applied'].Si and (TJson.De(R)['form']['newName'].Txt = 'Ajeno2'), Copy(R, 1, 400));
  // T14: la clase sin T
  Posicion(L0, C0, Pas4, 'TPrincipal = class(TForm)');
  R := Llama('delphi_rename_symbol', ['path', Pas4, 'line', L0, 'character', C0 + 2, 'newname', 'Xyz']);
  Check('T14 rename_symbol a una clase de form sin T: RENAME-025, sin RENAME-019 detras (ROJO: las dos)',
    Es(R, SR_RENAME_RAIZ_SIN_T_FMT) and not Es(R, SR_RENAME_DESIGNER_FMT), Copy(R, 1, 600));
end;

initialization
  Apunta('raiz_cierre_134', 'el renombrado de la raiz, cierre de la 1.34 (T1, D1-D4, D6, D7, T7, T14)', TRaizCierre134);

end.
