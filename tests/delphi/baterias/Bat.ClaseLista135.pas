unit Bat.ClaseLista135;

{ 1.35 (W15b, informe de campo de fable, 18-dic-2026): set prop=ClassName de un campo que comparte su declaracion
  en una lista de VARIAS lineas, como las escribe a mano un proyecto real (71 nombres en una sola lista, `lblA,` / ... /
  `lblZ : TLabel;`).

  Medido aqui antes de arreglarlo (test-mcp-server\mide135dir\Clase): una lista de una linea se separa bien, y si
  cambian todos sus nombres tambien; pero el ULTIMO nombre de una lista de varias lineas, cuando queda otro en ella,
  daba DSGN-264 (CambiaElCampo quitaba el nombre de SU linea solo con una coma en esa misma linea, y la del ultimo
  esta al final de la de antes), y una tanda nombraba solo el primero que no podia; y al sacar un nombre de enmedio
  su linea se quedaba vacia con la sangria.

    C1 el ultimo de una lista de varias lineas, quedando otros: sale a una declaracion suya, la lista acaba en el de
       antes con su tipo, y compila (ROJO: DSGN-264)
    C2 uno de enmedio, solo en su linea: sale, y su linea no se queda vacia con la sangria (ROJO: una linea de
       blancos)
    C3 una tanda con DOS campos que no se pueden reescribir (el tipo en su propia linea): la negativa nombra los
       DOS y no escribe nada (ROJO: solo el primero)
    C4 (guarda) uno de una lista de una linea, como antes; y todo el proyecto compila al final
    B1 (ronda 7, revisor del paisaje A) delete del ULTIMO de una lista de varias lineas: la lista acaba en el de antes
       (ROJO: DSGN-099)
    B2 delete del PRIMERO de una lista de varias lineas: sin linea de blancos, y compila (ROJO: la deja)

  De tests\python\test_clase_lista_135.py. }

interface

implementation

uses
  System.SysUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba;

const
  NUEVA = 'TSearchBox';

type
  TClaseLista135 = class(TPrueba)
  strict private
    function D(const Kw: array of const): string;
    function Campos(const Pas: string): TArray<string>;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TClaseLista135.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TClaseLista135.D(const Kw: array of const): string;
begin
  Result := Llama('delphi_designer', Kw, 300);
end;

{ Las lineas ENTERAS de la clase del form, de la de detras de 'class(TForm)' a la de antes de 'private' (el ultimo trozo hasta 'private' es la sangria de su linea, no una linea en blanco). }
function TClaseLista135.Campos(const Pas: string): TArray<string>;
begin
  var T := TalCual(Pas);
  var I := T.IndexOf('class(TForm)');
  var J := T.IndexOf('private', I);
  Result := Recorta(T.Substring(I, J - (I)).Split([#13#10]), 1, 1);
end;

procedure TClaseLista135.Mide;
begin
  var SRV_ := Base + '\srv';
  Arranca([], 300);
  // Vcl.WinXCtrls: TSearchBox = class(TEdit), de su linea
  for var Fw in ['vcl', 'fmx'] do
  begin
    var RLeido := EsperaTabla(Srv, Fw);
    Check(Format('fixture: tabla del disenador %s lista', [Fw]), TablaLista(RLeido), Copy(RLeido, 1, 200));
  end;
  Llama('delphi_create', ['kind', 'project-vcl', 'name', 'Lista', 'dir', Jaula]);
  var F := Ficheros(Jaula, '*.dfm')[0];
  var P := F.Substring(0, Length(F) - 4) + '.pas';
  var Dproj := Jaula + '\Lista.dproj';
  var LosNombres: TArray<string> := ['edA', 'edB', 'edC', 'edD', 'edE', 'edP', 'edQ', 'edR', 'edS'];
  var R := D(['command', 'insert', 'path', F, 'items', ListaJson(CadaNumero(0, High(LosNombres), function(I: Integer): string
begin
  Result := EnJson(Obj(['classname', 'TEdit', 'component', LosNombres[I], 'props', Format('Top=%d', [10 + 25 * I])]));
end))]);
  var Sueltos := string.Join('', Cada(LosNombres, function(N: string): string
begin
  Result := Format('    %s: TEdit;'#13#10, [N]);
end));
  var Listas := '    edA,'#13#10'    edB,'#13#10'    edC : TEdit;'#13#10'    edD, edE: TEdit;'#13#10'    edP,'#13#10'   ' +
      ' edQ'#13#10'      : TEdit;'#13#10'    edR,'#13#10'    edS'#13#10'      : TEdit;'#13#10;
  var ElTexto := TalCual(P);
  var OkFixture := not Fallo(R) and ElTexto.Contains(Sueltos);
  if OkFixture then
    EscribeCrudo(P, #$EF#$BB#$BF + AUtf8(ElTexto.Replace(Sueltos, Listas)));
  var Err: string;
  var Ok := Construye(Srv, Dproj, Err);
  Check('fixture: nueve TEdit, sus campos en listas de varias lineas, y compila', OkFixture and Ok,
    Dice([Copy(R, 1, 200), Err]));
  // C1
  R := D(['command', 'set', 'path', F, 'component', 'edC', 'prop', 'ClassName', 'value', NUEVA]);
  var C := Campos(P);
  Check('C1 el ultimo de una lista de varias lineas, quedando otros: sale a una suya y la lista acaba en el de antes ' +
      '(ROJO: DSGN-264)', not Fallo(R) and Alguno(C, function(const X: string): Boolean
begin
  Result := TRegEx.Match(X, '\A' + '\s*edC: ' + NUEVA + ';').Success;
end) and Alguno(C, function(const X: string): Boolean
begin
  Result := TRegEx.Match(X, '\A' + '\s*edB\s*:\s*TEdit;').Success;
end) and not Alguno(C, function(const X: string): Boolean
begin
  Result := X.Contains('edC') and X.Contains('TEdit');
end), Dice([Copy(R, 1, 400), Junta(C)]));
  // C2
  R := D(['command', 'set', 'path', F, 'component', 'edA', 'prop', 'ClassName', 'value', NUEVA]);
  C := Campos(P);
  Check('C2 uno de enmedio, solo en su linea: sale, y no deja una linea de blancos (ROJO: la deja)', not Fallo(R) and
    Alguno(C, function(const X: string): Boolean
begin
  Result := TRegEx.Match(X, '\A' + '\s*edA: ' + NUEVA + ';').Success;
end) and not Alguno(C, function(const X: string): Boolean
begin
  Result := (X.Trim = '') and (X <> '');
end), Dice([Copy(R, 1, 300), Junta(C)]));
  // C3
  var Antes := TalCual(P) + TalCual(F);
  R := D(['command', 'set', 'path', F, 'items', Lista([Obj(['component', 'edQ', 'prop', 'ClassName', 'value', NUEVA]),
    Obj(['component', 'edS', 'prop', 'ClassName', 'value', NUEVA])])]);
  Check('C3 una tanda con dos campos que no se pueden reescribir: la negativa nombra los dos y no escribe nada (ROJO: ' +
      'solo el primero)', Fallo(R) and R.Contains('edQ') and R.Contains('edS') and (TalCual(P) + TalCual(F) = Antes),
    Copy(R, 1, 500));
  // C4
  Llama('delphi_workspace', []);
  R := D(['command', 'set', 'path', F, 'component', 'edE', 'prop', 'ClassName', 'value', NUEVA]);
  C := Campos(P);
  Ok := Construye(Srv, Dproj, Err);
  Check('C4 (guarda) uno de una lista de una linea, como antes; y el proyecto compila', not Fallo(R) and
    Alguno(C, function(const X: string): Boolean
begin
  Result := TRegEx.Match(X, '\A' + '\s*edD: TEdit;').Success;
end) and Alguno(C, function(const X: string): Boolean
begin
  Result := TRegEx.Match(X, '\A' + '\s*edE: ' + NUEVA + ';').Success;
end) and Ok, Dice([Copy(R, 1, 300), Junta(C), Err]));
  // B1/B2 (ronda 7): el BORRADO de un componente cuyo campo esta en una lista de varias lineas, por EL de su cambio de clase
  // (SacaNombreDeSuDeclaracion); el arreglo de W15b solo habia llegado al cambio de clase
  var Otros: TArray<string> := ['edU', 'edV', 'edW', 'edX'];
  R := D(['command', 'insert', 'path', F, 'items', ListaJson(CadaNumero(0, High(Otros), function(I: Integer): string
begin
  Result := EnJson(Obj(['classname', 'TEdit', 'component', Otros[I], 'props', Format('Top=%d', [260 + 25 * I])]));
end))]);
  var Sueltos2 := string.Join('', Cada(Otros, function(N: string): string
begin
  Result := Format('    %s: TEdit;'#13#10, [N]);
end));
  var Listas2 := '    edU,'#13#10'    edV : TEdit;'#13#10'    edW,'#13#10'    edX : TEdit;'#13#10;
  ElTexto := TalCual(P);
  var OkB := not Fallo(R) and ElTexto.Contains(Sueltos2);
  if OkB then
    EscribeCrudo(P, #$EF#$BB#$BF + AUtf8(ElTexto.Replace(Sueltos2, Listas2)));
  R := D(['command', 'delete', 'path', F, 'component', 'edV']);
  C := Campos(P);
  Check('B1 delete del ULTIMO de una lista de varias lineas: la lista acaba en el de antes con su tipo, sin linea de ' +
      'blancos (ROJO: DSGN-099)', OkB and not Fallo(R) and Alguno(C, function(const X: string): Boolean
begin
  Result := TRegEx.Match(X, '\A' + '\s*edU\s*:\s*TEdit;').Success;
end) and not Alguno(C, function(const X: string): Boolean
begin
  Result := X.Contains('edV');
end) and not Alguno(C, function(const X: string): Boolean
begin
  Result := (X.Trim = '') and (X <> '');
end), Dice([Copy(R, 1, 300), Junta(C)]));
  R := D(['command', 'delete', 'path', F, 'component', 'edW']);
  C := Campos(P);
  Ok := Construye(Srv, Dproj, Err);
  Check('B2 delete del PRIMERO de una lista de varias lineas: sale, sin dejar una linea de blancos con su sangria, y el ' +
      'proyecto compila (ROJO: la deja)', OkB and not Fallo(R) and Alguno(C, function(const X: string): Boolean
begin
  Result := TRegEx.Match(X, '\A' + '\s*edX\s*:\s*TEdit;').Success;
end) and not Alguno(C, function(const X: string): Boolean
begin
  Result := X.Contains('edW');
end) and not Alguno(C, function(const X: string): Boolean
begin
  Result := (X.Trim = '') and (X <> '');
end) and Ok, Dice([Copy(R, 1, 300), Junta(C), Err]));
end;

initialization
  Apunta('clase_lista_135', '1.35: el cambio de clase de un campo de una lista de varias lineas (W15b)', TClaseLista135);

end.
