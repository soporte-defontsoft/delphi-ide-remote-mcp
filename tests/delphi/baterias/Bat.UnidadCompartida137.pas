unit Bat.UnidadCompartida137;

{ 1.37.0: una unidad que compilan varios proyectos, preguntada por David el 22-dic-2026 ("miramos solo si estan
  dentro de los .dpr o mas cosas?"). references y rename_symbol solo buscaban a los que la alcanzan por su ruta de
  busqueda: de dos que la LISTAN (lo que escribe el IDE al anadirla) se veia uno, y el rename rompia al otro diciendo
  applicable. Rojo contra la 1.36.2.

    R1 references desde la unidad: los tres proyectos (dos la listan, uno la alcanza por search path)
    R2 ...y desde un uso, los mismos
    R3 ...y el uso que un proyecto tiene en una carpeta suya de fuera de la del .dproj (guarda: la 1.36.2 lo ve si es el
       proyecto que elige)
    R4 rename_symbol con todos en UN project group (desde la 1.38, el alcance de un rename; hasta la 1.37, allroots=true):
       los que la compilan siguen compilando
    S1 rename_symbol, sin mas: SOLO nuestro proyecto (David, 22-dic-2026: "nos centramos en nuestro proyecto"): el del
       fichero desde el que se pide cambia y compila, los demas ni un byte, y se dice (project, RENAME-035)
    S2 ...y uno AJENO metido en nuestra carpeta, con el nombre en una cadena de codigo, no lo niega: se nombra (otherFiles)
    S3 el Name de un form, solo en el nuestro: otro que lista el mismo form no se toca, y uno con OTRO form del mismo
       nombre tampoco (va por la ruta)
    S4 rename de la clase de ese form pedido desde el otro proyecto: RENAME-036, sin tocar nada
    S5 (revisor del 22-dic, rojo contra la segunda candidata) lo NUESTRO entra entero: el uso de un .inc de una unidad que
       listamos, que no es de ningun proyecto; y una unidad sin listar de nuestra carpeta, con dos .dproj en ella. O cambia y
       compila, o el rename se niega: nunca aplicado y el proyecto roto
    S6 aplicado, el aviso manda buscar por el nombre VIEJO (RENAME-037): references ya no los ve por el nuevo
    S7 guarda: el .dproj con su fuente principal en otra carpeta; dcc abre lo que lista desde la del .dproj. Desde la 1.38
       entra entero y lo comprueba el compilador. Se negaba (RENAME-040), y con el fichero suelto renombrandose quedo
       aplicado en su carpeta y el proyecto roto: el juez de FindDproj leia los in desde la carpeta del .dpr (25-dic-2026)
    S8 un uso en OTRA carpeta del search path, que nadie lista: cambia (se quedaba con el nombre viejo, tambien en la 1.36.2);
       un homonimo de al lado que no nombra la unidad no estorba
    S9 un nombre usado en mas de 40 ficheros se renombra (se negaba por "sin confirmar"); references dice los que no pregunto
    S10 un metodo que se llama como el texto de un boton se renombra; uno que un evento nombra, no
    S11 los forms en otra carpeta que el .dproj: uno heredado que ata el metodo (OnClick = X) sin escribirlo en su unidad cuenta
    S12 un miembro usado por una variable de otra unidad, en una del search path que no nombra la del simbolo, cambia
    R5 control: un proyecto con OTRA unidad del mismo nombre no se toca
    R6 una raiz de OTRA unidad de disco, tambien LOCAL, no se mira y se dice (skippedRoots, LSP-057); con allroots=true, si
       (David, 22-dic-2026: "no buscar en unidades distintas a la del proyecto, sean de red o no"). NOTA con un solo disco
    R7 guarda: con la raiz declarada por su forma corta (8.3), cada fichero se mira una vez (visto dos, era homonimo de si
       mismo y el rename se negaba: RENAME-017)

  De tests\python\test_unidad_compartida_137.py. }

interface

implementation

uses
  System.SysUtils, System.JSON, Winapi.Windows, Lsp.Papelera, Bat.Ide, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  COMUN = 'unit UComun;'#13#10#13#10'interface'#13#10#13#10'function Suma(A, B: Integer): ' +
      'Integer;'#13#10#13#10'implementation'#13#10#13#10'function Suma(A, B: Integer): Integer;'#13#10'begin'#13#10'  ' +
      'Result := A + B;'#13#10'end;'#13#10#13#10'end.'#13#10;

type
  TUnidadCompartida137 = class(TPrueba)
  strict private
    J: string;
    FProyectos: TArray<string>;
    function Cfg(const K: array of const): string;
    procedure Proyecto(const N: string; const ComunLeido: string);
    function ProyDe(const N: string): string;
    function UsoDe(const N: string): string;
    function NoCompilan: TArray<string>;
    procedure EnteroUnoUOtro(const Que: string; const JLeido: TJson; const R: string; const F: string; const Viejo: string; const Nuevo: string; const UsoLeido: string);
    function Refs(const F: string; Linea: Integer; Col: Integer): string;
    function Vistos(const R: string): TArray<string>;
    function Fuentes: TArray<string>;
    function Cambiados(const Antes: TArray<string>): TArray<string>;
    procedure RenombraLoNuestro(out ASale1: TJson; out ASale2: string; const Que: string; const Proy: string; const F: string; Linea: Integer; Col: Integer; const Nuevo: string);
    function Guarda(const Ruta: string; const ElTexto: string): string;
    function Unidad(const Ruta: string; const Usa: string; const Cuerpo: string; const Funcion: string = 'G'): string;
    procedure Consola(out ASale1: string; out ASale2: string; const N: string; const Principal: string; const CuerpoDpr: string);
  public
    procedure Mide; override;
  end;

function TUnidadCompartida137.Cfg(const K: array of const): string;
begin
  Result := Llama('delphi_config', K, 300);
end;

function TUnidadCompartida137.ProyDe(const N: string): string;
begin
  Result := J + '\' + N + '\' + N + '.dproj';
end;

function TUnidadCompartida137.UsoDe(const N: string): string;
begin
  Result := J + '\' + (if N = 'PFuera' then 'FuentesDeFuera' else N) + '\UUsa' + N + '.pas';
end;

{ Un proyecto de consola que usa Suma: ComunLeido, la unidad que lista; '', la alcanza por search path. }
procedure TUnidadCompartida137.Proyecto(const N: string; const ComunLeido: string);
begin
  FProyectos := FProyectos + [N];
  Llama('delphi_create', ['kind', 'project-console', 'name', N, 'dir', J + '\' + N], 180);
  if ComunLeido <> '' then
    Cfg(['command', 'add-unit', 'project', ProyDe(N), 'path', ComunLeido])
  else
    Cfg(['command', 'add-searchpath', 'project', ProyDe(N), 'path', '..\Comun']);
  EscribeDos(UsoDe(N), Format('unit UUsa%s;'#10'interface'#10'function F: Integer;'#10'implementation'#10'uses UComun;'#10 +
    'function F: Integer;'#10'begin'#10'  Result := Suma(1, 2);'#10'end;'#10'end.'#10, [N]));
  Cfg(['command', 'add-unit', 'project', ProyDe(N), 'path', UsoDe(N)]);
end;

{ Los que no compilan. }
function TUnidadCompartida137.NoCompilan: TArray<string>;
begin
  Result := LosQue(FProyectos, function(const N: string): Boolean
    begin
      Result := not TJson.De(Llama('delphi_build', ['project', ProyDe(N), 'platform', 'Win64'], 600))['success'].Si;
    end);
end;

{ Un rename: aplicado, con el uso dentro; o una negativa con su motivo y la unidad y el uso como estaban. }
procedure TUnidadCompartida137.EnteroUnoUOtro(const Que: string; const JLeido: TJson; const R: string; const F: string; const Viejo: string; const Nuevo: string; const UsoLeido: string);
var
  Ok: Boolean;
begin
  var EnF := TalCual(F);
  var EnUso := TalCual(UsoLeido);
  if JLeido['applied'].Si then
  begin
    Ok := EnF.Contains(Nuevo) and EnUso.Contains(Nuevo + '(') and not EnUso.Contains(Viejo + '(');
  end
  else
    Ok := not (EnF + EnUso).Contains(Nuevo) and EnF.Contains(Viejo) and EnUso.Contains(Viejo + '(') and (Ids(R) <> nil) and
      not MatchStr(Resultado(R), ['INTERNAL', 'NO_ANSWER']);
  Writeln(Format('NOTA %s: applied=%s %s', [Copy(Que, 1, 2), JLeido['applied'].Txt, Junta(Copy(Ids(R), 0, 4))]));
  Check(Que, Ok, Cola(R, 700));
end;

function TUnidadCompartida137.Refs(const F: string; Linea: Integer; Col: Integer): string;
var
  R: string;
begin
  for var X := 0 to 5 do
  begin
    R := Llama('delphi_references', ['path', F, 'line', Linea, 'character', Col], 600);
    if not Es(R, SR_LSP_ENGINE_STOPPED) then
      Break;
  end;
  Result := R;
end;

function TUnidadCompartida137.Vistos(const R: string): TArray<string>;
begin
  Result := Ordena(LosQue(FProyectos, function(const N: string): Boolean
    begin
      Result := R.Contains(ExtractFileName(UsoDe(N)));
    end));
end;

{ Cada fuente, con la huella de sus bytes. }
function TUnidadCompartida137.Fuentes: TArray<string>;
begin
  Result := nil;
  for var Ruta in Debajo(J) do
    if MatchText(ExtractFileExt(Ruta), ['.pas', '.dpr', '.dproj', '.dfm']) and not Ruta.Contains(PAPELERA) then
      Result := Result + [Ruta.Substring(Length(J) + 1) + '|' + Sha256De(Crudo(Ruta))];
end;

function TUnidadCompartida137.Cambiados(const Antes: TArray<string>): TArray<string>;
begin
  Result := Ordena(Cada(Menos(Fuentes, Antes), function(X: string): string
    begin
      Result := X.Split(['|'])[0];
    end));
end;

procedure TUnidadCompartida137.RenombraLoNuestro(out ASale1: TJson; out ASale2: string; const Que: string; const Proy: string; const F: string; Linea: Integer; Col: Integer; const Nuevo: string);
begin
  var AntesC := TJson.De(Llama('delphi_build', ['project', Proy, 'platform', 'Win64'], 600))['success'];
  var R := Llama('delphi_rename_symbol', ['path', F, 'line', Linea, 'character', Col, 'newname', Nuevo, 'mode', 'apply'], 900);
  var JLeido := TJson.De(R);
  var Ya := TJson.De(Llama('delphi_build', ['project', Proy, 'platform', 'Win64'], 600))['success'];
  Check(Format('S5 %s: nunca aplicado y roto', [Que]), AntesC.Si and Ya.Si,
    Dice([AntesC.Txt, JLeido['applied'].Txt, Ya.Txt, Cola(R, 700)]));
  ASale1 := JLeido;
  ASale2 := R;
end;

function TUnidadCompartida137.Guarda(const Ruta: string; const ElTexto: string): string;
begin
  CreaCarpeta(ExtractFileDir(Ruta));
  EscribeCrudo(Ruta, AUtf8(ElTexto.Replace(#10, #13#10)));
  Result := Ruta;
end;

function TUnidadCompartida137.Unidad(const Ruta: string; const Usa: string; const Cuerpo: string; const Funcion: string = 'G'): string;
begin
  var N := ChangeFileExt(ExtractFileName(Ruta), '');
  Result := Guarda(Ruta, Format('unit %s;'#10'interface'#10'function %s: Integer;'#10'implementation'#10'%sfunction %s: ' +
      'Integer;'#10'begin'#10'  Result := %s;'#10'end;'#10'end.'#10,
    [N, Funcion, (if (Usa <> '') then Format('uses %s;'#10, [Usa]) else ''), Funcion, Cuerpo]));
end;

procedure TUnidadCompartida137.Consola(out ASale1: string; out ASale2: string; const N: string; const Principal: string; const CuerpoDpr: string);
begin
  var D := J + '\' + N;
  Llama('delphi_create', ['kind', 'project-console', 'name', N, 'dir', D], 180);
  var Proy := D + '\' + N + '.dproj';
  if Principal <> N + '.dpr' then
  begin
    Borra(D + '\' + N + '.dpr');
    EscribeCrudo(Proy, AUtf8(TalCual(Proy).Replace(Format('<MainSource>%s.dpr', [N]), '<MainSource>' + Principal)));
  end;
  ASale1 := Proy;
  ASale2 := Guarda(D + '\' + Principal, Format('program %s;'#10'{$APPTYPE CONSOLE}'#10'%s', [N, CuerpoDpr]));
end;

procedure TUnidadCompartida137.Mide;
var
  N: string;
begin
  var LA_BASE := Larga(Base);
  J := LA_BASE + '\jail';
  CreaCarpeta(J + '\Comun');
  Arranca(['DELPHI_MCP_ROOTS=' + J], 600, '', '', 'compartida-137');
  var U := J + '\Comun\UComun.pas';
  EscribeCrudo(U, AUtf8(COMUN));
  Proyecto('PListaA', U);
  Proyecto('PListaB', U);
  Proyecto('PRuta', '');
  Proyecto('PFuera', U);
  var Otra := J + '\Ajena\UComun.pas';
  CreaCarpeta(ExtractFileDir(Otra));
  EscribeCrudo(Otra, AUtf8(COMUN));
  Proyecto('PAjena', Otra);
  var Todos_: TArray<string> := ['PFuera', 'PListaA', 'PListaB', 'PRuta'];
  var Rotos := NoCompilan;
  Check('(preparacion) los cinco compilan', Rotos = nil, Junta(Rotos));
  var R := Refs(U, 4, 9);
  var JLeido := TJson.De(R);
  var Conf := JLeido['confirmed'].Txt;
  Check('R1 references desde la unidad: los que la listan y el que la alcanza (ROJO: PListaB no)',
    (Menos(['PListaA', 'PListaB', 'PRuta'], Vistos(Conf)) = nil), Dice([Junta(Vistos(Conf)), Copy(R, 1, 500)]));
  Check('R3 ...y el uso de una carpeta de fuera de la de su .dproj', MatchStr('PFuera', Vistos(Conf)), Junta(Vistos(Conf)));
  R := Refs(UsoDe('PRuta'), 7, 13);
  var Conf2 := TJson.De(R)['confirmed'].Txt;
  Check('R2 ...y desde un uso, los mismos (ROJO)', Iguales(Vistos(Conf2), Todos_), Dice([Junta(Vistos(Conf2)), Copy(R, 1, 500)]));
  // S1: desde el uso de PListaB
  var Foto := Fuentes;
  R := Llama('delphi_rename_symbol', ['path', UsoDe('PListaB'), 'line', 7, 'character', 13, 'newname', 'Total',
    'mode', 'apply'], 900);
  JLeido := TJson.De(R);
  Check('S1 rename desde PListaB: cambian su uso y la unidad, y nada mas', JLeido['applied'].Si and
    Iguales(Cambiados(Foto), ['Comun\UComun.pas', 'PListaB\UUsaPListaB.pas']), Dice([Junta(Cambiados(Foto)), Cola(R, 600)]));
  Check('S1 ...lo dice: project, y RENAME-035', JLeido['project'].Txt.Contains('PListaB.dproj') and
    Es(JLeido['otherProjectsNote'].Txt, SN_RENAME_SOLO_APLICADO), Cola(R, 600));
  Rotos := NoCompilan;
  Check('S1 ...el nuestro compila', not MatchStr('PListaB', Rotos), Junta(Rotos));
  R := Llama('delphi_rename_symbol', ['path', UsoDe('PListaB'), 'line', 7, 'character', 13, 'newname', 'Suma',
    'mode', 'apply'], 900);
  Check('S1 ...y de vuelta, todo como estaba', Cambiados(Foto) = nil, Dice([Junta(Cambiados(Foto)), Cola(R, 400)]));
  // S2: un proyecto ajeno DENTRO de la carpeta de PListaB, con 'Suma' de cadena que nombra
  var Dentro_ := J + '\PListaB\Dentro';
  Llama('delphi_create', ['kind', 'project-console', 'name', 'Dentro', 'dir', Dentro_], 180);
  var F := Dentro_ + '\UDentro.pas';
  EscribeCrudo(F, 'unit UDentro;'#13#10'interface'#13#10'function G: string;'#13#10'function Suma(A: Integer): ' +
      'Integer;'#13#10'implementation'#13#10'function G: string;'#13#10'begin'#13#10'  Result := ' +
      '''Suma'';'#13#10'end;'#13#10'function Suma(A: Integer): Integer;'#13#10'begin'#13#10'  Result := ' +
      'A;'#13#10'end;'#13#10'end.'#13#10);
  Cfg(['command', 'add-unit', 'project', Dentro_ + '\Dentro.dproj', 'path', F]);
  R := Llama('delphi_rename_symbol', ['path', UsoDe('PListaB'), 'line', 7, 'character', 13, 'newname', 'Total'],
    900);
  JLeido := TJson.De(R);
  Check('S2 uno ajeno dentro de nuestra carpeta no niega el rename, y se nombra (ROJO: RENAME-020)',
    JLeido['applicable'].Si and JLeido['otherFiles'].Txt.Contains('UDentro.pas') and (JLeido['otherFilesCount'].Num = 1),
    Dice([JLeido['blockers'].Txt, JLeido['otherFiles'].Txt]));
  // en el mismo project group si contaria, y su cadena se diria (RENAME-051)
  Borra(Dentro_);
  // los cinco, en UN project group: es el alcance de un rename (y solo para este caso: los de despues miden el de un proyecto
  // suelto)
  var Todos_Leido := J + '\Todos.groupproj';
  var Rg := Agrupa(Srv, Todos_Leido, Cada(FProyectos, function(N: string): string
begin
  Result := ProyDe(N);
end));
  Check('(preparacion) los cinco proyectos, en un project group', not Fallo(Rg), Copy(Rg, 1, 300));
  R := Llama('delphi_rename_symbol', ['path', U, 'line', 4, 'character', 9, 'newname', 'Total', 'mode', 'apply'], 900);
  Rotos := NoCompilan;
  Check('R4 rename apply con los cinco en un grupo: aplicado, y los cinco siguen compilando (ROJO: PListaB, E2003)',
    TJson.De(R)['applied'].Si and (Rotos = nil), Dice([Junta(Rotos), Cola(R, 900)]));
  Borra(Todos_Leido);
  Check('R5 control: la otra UComun y su uso, sin tocar', TalCual(Otra).Contains('Suma') and
    TalCual(UsoDe('PAjena')).Contains('Suma(1, 2)') and TalCual(UsoDe('PRuta')).Contains('Total(1, 2)'),
    Copy(R, 1, 400));
  // S5: el .inc, y los dos proyectos en una carpeta
  var D := J + '\ConInc';
  Llama('delphi_create', ['kind', 'project-console', 'name', 'ConInc', 'dir', D], 180);
  CreaCarpeta(J + '\ComunInc');
  F := J + '\ComunInc\UInc.pas';
  EscribeCrudo(F, 'unit UInc;'#13#10'interface'#13#10'function Resta(A, B: Integer): Integer;'#13#10'function Usa: ' +
      'Integer;'#13#10'implementation'#13#10'function Resta(A, B: Integer): Integer;'#13#10'begin'#13#10'  Result := A ' +
      '- B;'#13#10'end;'#13#10'{$I UInc.inc}'#13#10'end.'#13#10);
  EscribeCrudo(J + '\ComunInc\UInc.inc', 'function Usa: Integer;'#13#10'begin'#13#10'  Result := Resta(3, ' +
      '1);'#13#10'end;'#13#10);
  Cfg(['command', 'add-unit', 'project', D + '\ConInc.dproj', 'path', F]);
  RenombraLoNuestro(JLeido, R, 'el .inc de una unidad que listamos', D + '\ConInc.dproj', F, 2, 10, 'Menos');
  EnteroUnoUOtro('S5 ...o entra entero, con el uso del .inc, o no se escribe nada', JLeido, R, F, 'Resta', 'Menos', J +
    '\ComunInc\UInc.inc');
  D := J + '\Pareja';
  for N in ['ParUno', 'ParZeta'] do
    Llama('delphi_create', ['kind', 'project-console', 'name', N, 'dir', D], 180);
  F := D + '\UCalc.pas';
  EscribeCrudo(F, AUtf8(COMUN.Replace('UComun', 'UCalc')));
  Cfg(['command', 'add-unit', 'project', D + '\ParZeta.dproj', 'path', F]);
  EscribeCrudo(D + '\USuelta.pas', 'unit USuelta;'#13#10'interface'#13#10'function G: ' +
      'Integer;'#13#10'implementation'#13#10'uses UCalc;'#13#10'function G: Integer;'#13#10'begin'#13#10'  Result := ' +
      'Suma(1, 2);'#13#10'end;'#13#10'end.'#13#10);
  // el otro programa de la carpeta la usa tambien: no es nuestro
  var Vecino := D + '\ParUno.dpr';
  EscribeCrudo(Vecino, 'program ParUno;'#13#10'{$APPTYPE CONSOLE}'#13#10'uses UCalc;'#13#10'begin'#13#10'  ' +
      'Writeln(Suma(1, 2));'#13#10'end.'#13#10);
  var XLeido := D + '\ParZeta.dpr';
  var T := TalCual(XLeido);
  EscribeCrudo(XLeido, AUtf8(StringReplace(T, 'UCalc in ''UCalc.pas''', 'UCalc in ''UCalc.pas'', USuelta', [])));
  RenombraLoNuestro(JLeido, R, 'una unidad sin listar de nuestra carpeta, con dos .dproj', D + '\ParZeta.dproj', F, 4, 10,
    'Mas');
  Check('S5 ...y entra en el rename; el .dpr del otro programa de la carpeta, no', JLeido['applied'].Si and
    TalCual(D + '\USuelta.pas').Contains('Mas(1, 2)') and TalCual(Vecino).Contains('Suma(1, 2)'), Cola(R, 700));
  Check('S6 aplicado: el aviso dice que fuera de su proyecto y su grupo no se busco (RENAME-037), no manda a references ' +
      '(RENAME-035)', Es(R, SN_RENAME_SOLO_APLICADO) and not Es(R, SN_RENAME_SOLO_SU_PROYECTO), Cola(R, 700));
  // S7: la fuente principal en otra carpeta que el .dproj; dcc abre lo que lista desde la del .dproj
  F := Guarda(J + '\LejosUno\UCal.pas', COMUN.Replace('UComun', 'UCal').Replace(#13#10, #10));
  Unidad(J + '\LejosDos\UUso.pas', 'UCal', 'Suma(1, 2)');
  var Proy: string;
  var Nada1: string;
  Consola(Proy, Nada1, 'Lejos', 'src\Lejos.dpr', '''
    uses UCal in '..\LejosUno\UCal.pas', UUso in '..\LejosDos\UUso.pas';
    begin
      Writeln(G);
    end.

    ''');
  RenombraLoNuestro(JLeido, R, 'la fuente principal en otra carpeta que el .dproj (S7)', Proy, F, 4, 10, 'Mas');
  EnteroUnoUOtro('S7 ...aplicado con el uso de la otra carpeta, o no se escribe nada', JLeido, R, F, 'Suma', 'Mas', J +
    '\LejosDos\UUso.pas');
  Check('S7 ...y se aplica: su proyecto es su .dproj, y lo comprobo el compilador (ROJO: suelta, aplicada en su carpeta)',
    JLeido['applied'].Si and JLeido['project'].Txt.EndsWith('Lejos.dproj') and JLeido['compilerChecked'].Si and
    Es(JLeido['compilerNote'].Txt, SN_RENAME_COMPILADO_FMT), Cola(R, 700));
  // S8: un uso en OTRA carpeta del search path, que nadie lista; al lado, un homonimo que no nombra la unidad
  F := Guarda(J + '\BuscaUno\UBase.pas', COMUN.Replace('UComun', 'UBase').Replace(#13#10, #10));
  var UsoLeido := Unidad(J + '\BuscaDos\UExtra.pas', 'UBase', 'Suma(1, 2)');
  var OtroLeido := Unidad(J + '\BuscaDos\UHomonima.pas', '', '1', 'Suma');
  var Dpr: string;
  Consola(Proy, Dpr, 'Busca', 'Busca.dpr', '''
    uses UBase, UExtra;
    begin
      Writeln(Suma(3, 4) + G);
    end.

    ''');
  Cfg(['command', 'add-searchpath', 'project', Proy, 'path', '..\BuscaUno']);
  Cfg(['command', 'add-searchpath', 'project', Proy, 'path', '..\BuscaDos']);
  R := Refs(Dpr, 4, 11);
  Check('S8 references: el uso en otra carpeta del search path', (TJson.De(R)['confirmed'].Txt).Contains('UExtra.pas'),
    Copy(R, 1, 600));
  RenombraLoNuestro(JLeido, R, 'un uso en otra carpeta del search path (S8)', Proy, Dpr, 4, 11, 'Mas');
  Check('S8 ...cambia, y el homonimo de al lado, que no nombra la unidad, ni lo niega ni cambia', JLeido['applied'].Si and
    TalCual(UsoLeido).Contains('Mas(1, 2)') and TalCual(OtroLeido).Contains('Suma'), Cola(R, 900));
  // S9: un nombre usado en mas de 40 ficheros
  F := Guarda(J + '\Muchas\UMuchos.pas', COMUN.Replace('UComun', 'UMuchos').Replace(#13#10, #10));
  var Usos := CadaNumero(0, 42, function(K: Integer): string
begin
  Result := Unidad(J + '\Muchas\' + Format('UM%d.pas', [K]), 'UMuchos', 'Suma(1, 2)', Format('G%d', [K]));
end);
  Consola(Proy, Nada1, 'Muchas', 'Muchas.dpr', Format('uses'#10'  %s;'#10'begin'#10'  Writeln(G0);'#10'end.'#10,
    [string.Join(','#10'  ', Cada(['UMuchos'] + CadaNumero(0, 42, function(K: Integer): string
begin
  Result := Format('UM%d', [K]);
end), function(N: string): string
begin
  Result := Format('%s in ''%s.pas''', [N, N]);
end))]));
  JLeido := TJson.De(Refs(F, 4, 10));
  Check('S9 references de 44 ficheros: los que no se preguntaron por el tope de 40, dichos (LSP-059)',
    (Length(JLeido['unverified'].Lista) > 0) and Es(JLeido['unverifiedNote'].Txt, SN_REFS_SIN_ABRIR_FMT),
    Cola(JLeido.Txt, 500));
  RenombraLoNuestro(JLeido, R, 'un nombre usado en 44 ficheros (S9)', Proy, F, 4, 10, 'Mas');
  Check('S9 ...y cambian todos (ROJO: RENAME-018, sin confirmar)', JLeido['applied'].Si and
    Todos(Usos, function(const XLeido: string): Boolean
begin
  Result := TalCual(XLeido).Contains('Mas(1, 2)');
end), Cola(R, 700));
  // S10: un metodo que se llama como el texto de un boton, y uno que un evento SI nombra
  D := J + '\Textos';
  Llama('delphi_create', ['kind', 'project-vcl', 'name', 'Textos', 'dir', D], 180);
  Llama('delphi_create', ['kind', 'form-vcl', 'name', 'UFicha', 'formname', 'Ficha', 'dir', D, 'project', D + '\Textos.dpr'],
    180);
  Llama('delphi_designer', ['command', 'insert', 'path', D + '\UFicha.dfm', 'classname', 'TButton', 'component', 'Button1'],
    300);
  Llama('delphi_designer', ['command', 'set', 'path', D + '\UFicha.dfm', 'component', 'Button1', 'prop', 'Caption', 'value',
    '''Guardar'''], 300);
  F := D + '\UFicha.pas';
  Llama('delphi_edit', ['path', F, 'insert', 'metodo', 'inclass', 'TFicha', 'visibility', 'public', 'code',
    'procedure Guardar;'#13#10'begin'#13#10'end;']);
  var Linea := IndiceDe(Lineas(TalCual(F)), function(const L: string): Boolean
begin
  Result := L.Contains('procedure Guardar;');
end);
  RenombraLoNuestro(JLeido, R, 'un metodo que se llama como el texto de un boton (S10)', D + '\Textos.dproj', F, Linea,
    (Lineas(TalCual(F))[Linea]).IndexOf('Guardar') + 1, 'Salvar');
  Check('S10 ...se renombra, el Caption se queda y se dice (designerKept, RENAME-038; ROJO: RENAME-019)',
    JLeido['applied'].Si and TalCual(D + '\UFicha.dfm').Contains('Caption = ''Guardar''') and
    TalCual(F).Contains('TFicha.Salvar') and (Length(JLeido['designerKept'].Lista) = 1) and
    Es(R, SN_RENAME_EN_CADENA_DE_FORM_FMT), Cola(R, 900));
  XLeido := D + '\UFicha.dfm';
  Llama('delphi_edit', ['path', F, 'old', '  procedure Salvar;', 'new', '  procedure Salvar(Sender: TObject);']);
  EscribeCrudo(XLeido, AUtf8(StringReplace(TalCual(XLeido), 'Caption = ''Guardar''',
    'Caption = ''Guardar'''#13#10'    OnClick = Salvar', [])));
  JLeido := TJson.De(Llama('delphi_rename_symbol',
    ['path', F, 'line', Linea, 'character', (Lineas(TalCual(F))[Linea]).IndexOf('Salvar') + 1, 'newname', 'Grabar'], 600));
  Check('S10 guarda: el que nombra un evento del form sigue negado (RENAME-019)', JLeido['applicable'].No and
    Es(JLeido['blockers'].Txt, SR_RENAME_DESIGNER_FMT), Cola(JLeido.Txt, 600));
  // S11: el .dproj en una carpeta y los forms en otra; el heredado ata un metodo de su base sin escribirlo en su unidad
  var VCL := '''
    unit %s;
    interface
    uses System.Classes, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls%s;
    type
      %s
    %s  end;
    var
      %s;
    implementation
    {$R *.dfm}
    %send.

    ''';
  var Fb := Guarda(J + '\FormsFuera\UPadre.pas', Format(VCL, ['UPadre', '', 'TPadre = class(TForm)', '    procedure CerrarClick(Sender: TObject);'#10, 'Padre: TPadre', '''
    procedure TPadre.CerrarClick(Sender: TObject);
    begin
      Close;
    end;

    ''']));
  Guarda(J + '\FormsFuera\UPadre.dfm', '''
    object Padre: TPadre
      Left = 0
    end

    ''');
  var Fh := Guarda(J + '\FormsFuera\UHijo.pas', Format(VCL,
    ['UHijo', ', UPadre', 'THijo = class(TPadre)', '    Button1: TButton;'#10, 'Hijo: THijo', '']));
  var Dh := Guarda(J + '\FormsFuera\UHijo.dfm', '''
    inherited Hijo: THijo
      object Button1: TButton
        Left = 8
        OnClick = CerrarClick
      end
    end

    ''');
  D := J + '\AppAparte';
  Llama('delphi_create', ['kind', 'project-vcl', 'name', 'AppAparte', 'dir', D], 180);
  for var Form in [Fb, Fh] do
    Cfg(['command', 'add-unit', 'project', D + '\AppAparte.dproj', 'path', Form]);
  RenombraLoNuestro(JLeido, R, 'un form heredado de otra carpeta que ata el metodo (S11)', D + '\AppAparte.dproj', Fb, 5, 15,
    'SalirClick');
  Check('S11 ...nunca aplicado y el form con el nombre viejo, que no cargaria (ROJO: applied)',
    (if JLeido['applied'].Algo then TalCual(Dh).Contains('SalirClick') else Es(JLeido['blockers'].Txt,
    SR_RENAME_DESIGNER_FMT)), Cola(R, 700));
  // S12: un miembro usado por una variable de otra unidad, en una que no nombra la del simbolo
  Guarda(J + '\BuscaA\UTipos.pas', '''
    unit UTipos;
    interface
    type
      TCliente = class
        Nombre: string;
      end;
    implementation
    end.

    ''');
  Guarda(J + '\BuscaA\UDatos.pas', '''
    unit UDatos;
    interface
    uses UTipos;
    var
      Cliente: TCliente;
    implementation
    end.

    ''');
  UsoLeido := Guarda(J + '\BuscaB\UInforme.pas', '''
    unit UInforme;
    interface
    function Pinta: string;
    implementation
    uses UDatos;
    function Pinta: string;
    begin
      Result := Cliente.Nombre;
    end;
    end.

    ''');
  Consola(Proy, Dpr, 'Miembro', 'Miembro.dpr', '''
    uses UTipos, UInforme;
    var
      C: TCliente;
    begin
      C := TCliente.Create;
      Writeln(C.Nombre + Pinta);
    end.

    ''');
  Cfg(['command', 'add-searchpath', 'project', Proy, 'path', '..\BuscaA']);
  Cfg(['command', 'add-searchpath', 'project', Proy, 'path', '..\BuscaB']);
  RenombraLoNuestro(JLeido, R, 'un miembro usado por una variable de otra unidad (S12)', Proy, Dpr, 7, 13, 'Titulo');
  Check('S12 ...cambia tambien alli (ROJO: se quedaba con el nombre viejo)', JLeido['applied'].Si and
    TalCual(UsoLeido).Contains('Cliente.Titulo'), Cola(R, 700));
  // S3 y S4: Uno y Dos, cada uno SU UVenta; Tres lista la de Uno
  for N in ['Uno', 'Dos', 'Tres'] do
  begin
    D := J + '\' + N;
    Llama('delphi_create', ['kind', 'project-vcl', 'name', N, 'dir', D], 180);
  end;
  for N in ['Uno', 'Dos'] do
    Llama('delphi_create', ['kind', 'form-vcl', 'name', 'UVenta', 'dir', J + '\' + N, 'formname', 'Venta', 'project',
      ProyDe(N)]);
  var Venta := J + '\Uno\UVenta.pas';
  Cfg(['command', 'add-unit', 'project', ProyDe('Tres'), 'path', Venta]);
  F := J + '\Tres\UAbre.pas';
  EscribeCrudo(F, 'unit UAbre;'#13#10'interface'#13#10'procedure Abre;'#13#10'implementation'#13#10'uses ' +
      'UVenta;'#13#10'procedure Abre;'#13#10'begin'#13#10'  TVenta.Create(nil).Show;'#13#10'end;'#13#10'end.'#13#10);
  Cfg(['command', 'add-unit', 'project', ProyDe('Tres'), 'path', F]);
  Foto := Fuentes;
  R := Llama('delphi_rename_symbol', ['path', F, 'line', 7, 'character', 3, 'newname', 'TFactura', 'mode', 'apply'], 900);
  Check('S4 la clase de un form que sirve OTRO proyecto: RENAME-036 y nada cambia', Es(R, SR_RENAME_RAIZ_DE_OTRO_FMT) and
    (Cambiados(Foto) = nil), Dice([Junta(Cambiados(Foto)), Copy(R, 1, 500)]));
  R := Llama('delphi_designer', ['command', 'set', 'path', Venta.Substring(0, Length(Venta) - 4) + '.dfm', 'component',
    'Venta', 'prop', 'Name', 'value', 'Factura'], 300);
  Check('S3 el Name del form de Uno: solo Uno, ni Tres (lo lista) ni Dos (otro form igual), y se dice (ROJO: Tres tambien)',
    TJson.De(R)['applied'].Si and Iguales(Cambiados(Foto),
    Ordena(['Uno\UVenta.dfm', 'Uno\UVenta.pas', 'Uno\Uno.dpr', 'Uno\Uno.dproj'])) and Es(R, SN_RENAME_SOLO_APLICADO),
    Dice([Junta(Cambiados(Foto)), Cola(R, 700)]));
  Cierra(Srv);
  // R7
  var RaizCorta := Corta(OtraCarpeta('unidad_compartida_137_corta'));
  if RaizCorta = '' then
    Writeln('NOTA: R7 no se mide: el disco del temporal no da formas cortas')
  else
  begin
    Arranca(['DELPHI_MCP_ROOTS=' + RaizCorta], 600, '', CopiaExe(LA_BASE + '\srv7', []), 'compartida-137-corta');
    D := RaizCorta + '\P';
    Llama('delphi_create', ['kind', 'project-console', 'name', 'P', 'dir', D], 180);
    Llama('delphi_create', ['kind', 'unit', 'name', 'UComun', 'dir', D, 'project', D + '\P.dpr', 'content', COMUN]);
    R := Llama('delphi_rename_symbol', ['path', D + '\UComun.pas', 'line', 4, 'character', 9, 'newname', 'Total'], 600);
    JLeido := TJson.De(R);
    Check('R7 raiz en su forma corta: el rename es aplicable, con los dos usos una vez', JLeido['applicable'].Si and
      (JLeido['occurrences'].Num = 2), Cola(R, 700));
  end;
  // R6: la otra raiz, en una unidad que es una carpeta de aqui (subst): para el servidor, otra letra es otra unidad
  if Srv <> nil then
    Cierra(Srv);
  CreaCarpeta(LA_BASE + '\otra');
  var Letra := MontaUnidad(LA_BASE + '\otra');
  try
    var Otro := Letra + '\mcp-otra-unidad';
    CreaCarpeta(Otro);
    Arranca(['DELPHI_MCP_ROOTS=' + J + ';' + Otro], 600, '', CopiaExe(LA_BASE + '\srv6', []), 'compartida-137-discos');
    D := Otro + '\PLejos';
    Llama('delphi_create', ['kind', 'project-console', 'name', 'PLejos', 'dir', D], 180);
    Cfg(['command', 'add-searchpath', 'project', D + '\PLejos.dproj', 'path', ExtractFileDir(U)]);
    JLeido := TJson.De(Refs(U, 4, 9));
    Check('R6 una raiz de otro disco local: no se mira y se dice (ROJO: se miraba)', JLeido['scope'].Hay and
      not JLeido['scope'].Txt.Contains('PLejos') and JLeido['skippedRoots'].Txt.Contains('mcp-otra-unidad') and
      Es(JLeido['skippedRootsNote'].Txt, SN_REFS_RAICES_DE_RED_FMT), Dice([JLeido['scope'].Txt, JLeido['skippedRoots'].Txt]));
    R := Llama('delphi_references', ['path', U, 'line', 4, 'character', 9, 'allroots', True], 600);
    JLeido := TJson.De(R);
    Check('R6 ...con allroots=true, si', JLeido['scope'].Txt.Contains('PLejos') and not JLeido.Trae('skippedRoots'),
      Copy(R, 1, 400));
    // un simbolo de la RTL, preguntado desde el otro disco: se mira en el del que pregunta, no en el de Delphi
    F := D + '\ULejos.pas';
    EscribeDos(F, 'unit ULejos;'#10'interface'#10'uses System.SysUtils;'#10'procedure Q;'#10'implementation'#10'procedure Q;'#10 +
      'var'#10'  O: TObject;'#10'begin'#10'  FreeAndNil(O);'#10'end;'#10'end.'#10);
    Cfg(['command', 'add-unit', 'project', D + '\PLejos.dproj', 'path', F]);
    R := Llama('delphi_references', ['path', F, 'line', 9, 'character', 4], 600);
    JLeido := TJson.De(R);
    Check('R6 ...references de FreeAndNil: la raiz saltada es la otra, no la nuestra', (JLeido['identifier'].Txt = 'FreeAndNil') and
      not JLeido['skippedRoots'].Txt.Contains('mcp-otra-unidad'), Dice([JLeido['skippedRoots'].Txt, Copy(R, 1, 300)]));
    Cierra(Srv);
  finally
    DesmontaUnidad(Letra);
  end;
end;

initialization
  Apunta('unidad_compartida_137', '1.37.0: una unidad que compilan varios proyectos', TUnidadCompartida137);

end.
