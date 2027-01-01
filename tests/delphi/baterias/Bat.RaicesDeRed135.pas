unit Bat.RaicesDeRed135;

{ R2 de la 1.35 (David, 17-dic-2026: "no comparto units de distintos proyectos entre unidades"):
  delphi_references y delphi_rename_symbol de una unidad LOCAL no buscan en las raices de RED los
  proyectos que compilan contra su carpeta (ProjectsSearching, Lsp.References); la respuesta dice que
  raices no miro (skippedRoots, LSP-057) y allroots=true las mira. Desde la 1.37 la regla es la de la
  UNIDAD DE DISCO (David, 22-dic-2026): una unidad de RED se busca solo en las raices de la suya (N5).

  CAUSA MEDIDA el 17-dic con el build de c00ab268 (sonda_r2.py, proyecto de juguete en D:, el NAS de
  segunda raiz como en produccion): references en caliente 0,3 -> 69,5 s; preview de rename 0,6 -> 70 s,
  todo leyendo cada .dproj del NAS.

  Dos raices "que no son locales" (las mira igual el juez, LugarDeRedParaRutaLocal, el de B-10):
    - SIEMPRE, una raiz en una letra que esta maquina no tiene (como una unidad de red caida): corre en
      cada regresion. Un UNC de esta misma maquina (\\localhost\C$) no vale: el servidor lo reconoce
      como alias de la carpeta local (medido al escribir esta bateria).
    - con DELPHI_MCP_TEST_NETDIR (una carpeta de una unidad de red conectada, como test_letras_red y
      test_git_jaula), una raiz de verdad en la red con un consumidor dentro.

    N1 references sin allroots: el consumidor de otra raiz LOCAL esta en scope (lo de antes sigue);
       skippedRoots nombra la raiz de la letra ausente (y la de red) y la nota es LSP-057; el
       consumidor de la red NO esta en scope.
       ROJA contra el build sin el arreglo: sin skippedRoots (y el consumidor de red en scope).
    N2 references con allroots=true: sin skippedRoots ni nota; el consumidor de red, en scope.
    N3 preview de rename: SOLO el proyecto propio (RENAME-035): ni el consumidor de la otra raiz local ni
       skippedRoots, que no se ha buscado en ninguna.
    N4 preview de rename con los consumidores en SU project group (desde la 1.38, el alcance de un rename; hasta la
       1.37, allroots=true): el de la otra raiz y el de red, en scope, y sin recorrer ninguna raiz.
    N5 (con la red) una unidad EN la raiz de red: las de los otros discos no se miran, y se dice.
    N7 (con la red) crear un fichero nuevo donde hubo otro con ese nombre: Windows contesta un instante que ya esta, y se
       negaba por "otro proceso" (medido el 22-dic-2026; la 1.36.2, no). Y borrada por delphi_delete, siempre.
    N6 la tercera puerta: delphi_designer set prop=Name sobre la raiz de un form (RenombraRaiz, sin
       grupo): aplicado, y lo mismo que N3, dicho UNA vez (la clase y la variable pasan cada una
       por el rename).

  De tests\python\test_raices_de_red_135.py. }

interface

implementation

uses
  System.SysUtils, Winapi.Windows, Bat.Ide, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  TITULO = '1.35: R2, las raices de red de una unidad local';
  FUENTE = 'unit UCuenta;'#13#10#13#10'interface'#13#10#13#10'function Suma(A, B: Integer): ' +
      'Integer;'#13#10#13#10'implementation'#13#10#13#10'function Suma(A, B: Integer): Integer;'#13#10'begin'#13#10'  ' +
      'Result := A + B;'#13#10'end;'#13#10#13#10'end.'#13#10;

type
  TRaicesDeRed135 = class(TPrueba)
  strict private
    NOLocales: TArray<string>;
    function Crea(const Kind: string; const Nombre: string; const Dir: string; const Extra: array of const): string;
    function EnScope(const J: TJson; const Dir: string): Boolean;
    function SaltadasSonLasNoLocales(const J: TJson): Boolean;
  public
    procedure Mide; override;
  end;

function TRaicesDeRed135.Crea(const Kind: string; const Nombre: string; const Dir: string; const Extra: array of const): string;
begin
  var A := Obj(['kind', Kind, 'name', Nombre, 'dir', Dir]);
  Anade(A, Extra);
  Result := Llama('delphi_create', A);
end;

{ La carpeta (por su nombre) esta en el scope de la respuesta (rutas enmascaradas). }
function TRaicesDeRed135.EnScope(const J: TJson; const Dir: string): Boolean;
begin
  var Fin := '\' + Dir.ToLower;
  Result := Alguno(J['scope'].Textos, function(const S: string): Boolean
begin
  Result := S.TrimRight(['\']).ToLower.EndsWith(Fin);
end);
end;

{ skippedRoots nombra, por su ultima carpeta, las raices no locales y nada mas. }
function TRaicesDeRed135.SaltadasSonLasNoLocales(const J: TJson): Boolean;

  function Ultimas(const Rutas: TArray<string>): TArray<string>;
  begin
    Result := Ordena(Cada(Rutas, function(R: string): string
begin
  Result := ExtractFileName(R.TrimRight(['\'])).ToLower;
end));
  end;

begin
  Result := Iguales(Ultimas(J['skippedRoots'].Textos), Ultimas(NOLocales));
end;

procedure TRaicesDeRed135.Mide;
var
  D: string;
begin
  var Local := Base + '\local';
  var Otra := Base + '\otra';
  for D in [Local, Otra] do
    CreaCarpeta(D);
  // una raiz en una letra que esta maquina no tiene
  var Ausente := '';
  for var Letra := 'Z' downto 'E' do
    if (Ausente = '') and not TDirectory.Exists(Letra + ':\') then
      Ausente := Letra + ':\r2-ausente';
  var RED := CarpetaDeRed('raices_de_red_135');
  if RED = '' then
    Writeln('NOTA: sin DELPHI_MCP_TEST_NETDIR (una carpeta de una unidad de red conectada) no se mide el consumidor en ' +
        'una raiz de red de verdad (N1-N4 lo miden con la letra ausente; N5 no corre)');
  if Ausente = '' then
    Writeln('NOTA: esta maquina tiene todas las letras de E a Z: no hay raiz en una letra ausente');
  if (Ausente = '') and (RED = '') then
  begin
    NoMide('ni letra ausente ni DELPHI_MCP_TEST_NETDIR: no hay raiz no local en la que medir R2');
    Exit;
  end;
  var Raices := LosQue([Local, Otra, Ausente, RED], function(const R: string): Boolean
begin
  Result := R <> '';
end);
  Arranca(['DELPHI_MCP_ROOTS=' + string.Join(';', Raices)], 600);
  NOLocales := LosQue([Ausente, RED], function(const R: string): Boolean
begin
  Result := (R <> '');
end);
  var FuenteRED := FUENTE.Replace('UCuenta', 'URed').Replace('Suma', 'Resta').Replace('A + B', 'A - B');
  try
    // la unidad, en una raiz local; dos consumidores que la tienen en su search path: uno en otra raiz LOCAL y otro (con la
    // red) en la de RED
    var P := Local + '\P';
    var R := Crea('project-console', 'P', P, []);
    Check('fixture: el proyecto de la unidad (delphi_create)', Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 200));
    var Unidad := P + '\UCuenta.pas';
    R := Crea('unit', 'UCuenta', P, ['project', P + '\P.dpr', 'content', FUENTE]);
    Check('fixture: la unidad UCuenta', TFile.Exists(Unidad) and not Fallo(R), Copy(R, 1, 200));
    var Consumidores: TArray<string> := [Otra + '\CLocal'];
    if RED <> '' then
      Consumidores := Consumidores + [RED + '\CRed'];
    for var Carpeta_ in Consumidores do
    begin
      var Nombre := ExtractFileName(Carpeta_);
      R := Crea('project-console', Nombre, Carpeta_, []);
      Check(Format('fixture: el consumidor %s (delphi_create)', [Nombre]), Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 200));
      R := Llama('delphi_config', ['project', Carpeta_ + '\' + Nombre + '.dproj', 'command', 'add-searchpath', 'path', P]);
      Check(Format('fixture: %s compila contra la carpeta de la unidad (add-searchpath)', [Nombre]), not Fallo(R), Copy(R, 1, 300));
    end;
    var Pos := Dic(['path', Unidad, 'line', 4, 'character', 9]);
    R := Llama('delphi_references', Con(Pos, []));
    var J := TJson.De(R);
    Check('N1 references: responde (identifier Suma)', J['identifier'].Txt = 'Suma', Copy(R, 1, 300));
    Check('N1 ...el consumidor de la otra raiz LOCAL, mirado (scope)', EnScope(J, 'CLocal'), J['scope'].Txt);
    Check(Format('N1 ...skippedRoots nombra las raices no locales (%d)', [Length(NOLocales)]), SaltadasSonLasNoLocales(J),
      J['skippedRoots'].Txt);
    Check('N1 ...y la nota es LSP-057', Es(J['skippedRootsNote'].Txt, SN_REFS_RAICES_DE_RED_FMT), J['skippedRootsNote'].Txt);
    if RED <> '' then
      Check('N1 ...el consumidor de la raiz de RED, no', not EnScope(J, 'CRed'), J['scope'].Txt);
    R := Llama('delphi_references', Con(Pos, ['allroots', True]));
    J := TJson.De(R);
    Check('N2 references allroots=true: sin skippedRoots ni nota', (J['identifier'].Txt = 'Suma') and
      not J.Trae('skippedRoots') and not Es(R, SN_REFS_RAICES_DE_RED_FMT), Copy(R, 1, 300));
    Check('N2 ...el consumidor local, mirado', EnScope(J, 'CLocal'), J['scope'].Txt);
    if RED <> '' then
      Check('N2 ...y el de la raiz de RED tambien', EnScope(J, 'CRed'), J['scope'].Txt);
    R := Llama('delphi_rename_symbol', Con(Pos, ['newname', 'Sumar']));
    J := TJson.De(R);
    Check('N3 rename preview: aplicable, y dice que solo el proyecto propio (RENAME-035)',
      Es(R, SN_RENAME_SOLO_SU_PROYECTO) and J['applicable'].Si, Copy(R, 1, 400));
    Check('N3 ...sin buscar en las demas raices: ni skippedRoots ni el consumidor local', not J.Trae('skippedRoots') and
      not EnScope(J, 'CLocal'), Dice([J['skippedRoots'].Txt, J['scope'].Txt]));
    if RED <> '' then
      Check('N3 ...el de la red, no', not EnScope(J, 'CRed'), J['scope'].Txt);
    // los consumidores, en el project group del proyecto de la unidad: es el alcance de un rename (y solo para este caso: N6
    // mide el de un proyecto suelto)
    var Grupo := P + '\ConLosQueLaUsan.groupproj';
    var Rg := Agrupa(Srv, Grupo, [P + '\P.dproj'] + Cada(Consumidores, function(C: string): string
begin
  Result := C + '\' + ExtractFileName(C) + '.dproj';
end));
    Check('fixture: el proyecto y sus consumidores, en un project group', not Fallo(Rg), Copy(Rg, 1, 300));
    R := Llama('delphi_rename_symbol', Con(Pos, ['newname', 'Sumar']));
    J := TJson.De(R);
    Check('N4 rename preview con los consumidores en su grupo: aplicable, con el de la otra raiz mirado, y sin recorrer ' +
        'ninguna raiz (ni skippedRoots ni LSP-057)', J['applicable'].Si and EnScope(J, 'CLocal') and
      not Es(R, SN_REFS_RAICES_DE_RED_FMT) and not J.Trae('skippedRoots'), Copy(R, 1, 400));
    if RED <> '' then
      Check('N4 ...el consumidor de red, mirado', EnScope(J, 'CRed'), J['scope'].Txt);
    Borra(Grupo);
    if RED <> '' then
    begin
      // una unidad de la raiz de red: la misma regla, desde el otro lado
      var CR := RED + '\CRed';
      R := Crea('unit', 'URed', CR, ['project', CR + '\CRed.dpr', 'content', FuenteRED]);
      Check('fixture: la unidad URed en la raiz de red', not Fallo(R), Copy(R, 1, 200));
      R := Llama('delphi_references', ['path', CR + '\URed.pas', 'line', 4, 'character', 9]);
      J := TJson.De(R);
      Check('N5 references de una unidad de RED: responde (identifier Resta)', J['identifier'].Txt = 'Resta', Copy(R, 1, 300));
      var Fuera := J['skippedRoots'].Txt;
      Check('N5 ...skippedRoots nombra las de los otros discos, y no la suya',
        Todos(LosQue(Raices, function(const X: string): Boolean
begin
  Result := (X <> RED);
end), function(const X: string): Boolean
begin
  Result := Fuera.Contains(ExtractFileName(X));
end) and not Fuera.Contains(ExtractFileName(RED)), Fuera);
      // N7: crear una unidad donde hubo otra, en un proyecto recien creado en una carpeta que se borro entera. Borrada por
      // DELPHI_DELETE (lo que hace un agente), siempre; borrada por OTRO proceso, nunca se le culpa a "otro proceso" de lo
      // nuestro (SYS-047). Ahi Windows se contradice solo - isdir True y lstat "no existe" en dos lineas seguidas, un proyecto
      // "que ya esta" 11 s despues de borrarlo -, tambien con la 1.36.2 (4 de 12, medido el 22-dic-2026): esa vuelta no mide
      // lo nuestro y se repite
      var Negadas: TArray<string> := nil;
      var DeWindows: TArray<string> := nil;
      var Medidas := 0;
      D := RED + '\Vuelve\Ev';
      for var K := 0 to 14 do
      begin
        if Medidas = 5 then
          Break;
        Crea('project-console', 'Ev', D, []);
        R := Crea('unit', 'UComun', D, ['project', D + '\Ev.dproj', 'content', FUENTE.Replace('UCuenta', 'UComun')]);
        if Es(R, SR_CAMBIADO_DURANTE_LA_ESCRITURA_FMT) then
          Negadas := Negadas + [Copy(R, 1, 200)];
        if Es(R, SR_CAMBIADO_DURANTE_LA_ESCRITURA_FMT) or not Fallo(R) then
          Inc(Medidas)
        else
          DeWindows := DeWindows + [Copy(R, 1, 200)];
        Borra(ExtractFileDir(D));
      end;
      if DeWindows <> nil then
        Writeln(Format('NOTA: N7 %d vuelta(s) repetidas: Windows no veia en la red lo recien creado o veia lo recien ' +
            'borrado: %s', [Length(DeWindows), DeWindows[0]]));
      // (en un mal rato de la red, 13 de 15 vueltas eran de Windows: las que se pudieron medir valen, y se dice cuantas)
      if Medidas < 5 then
        Writeln(Format('NOTA: N7 solo se midieron %d de 5 vueltas: en las demas Windows se contradecia', [Medidas]));
      Check('N7 delphi_create de una unidad en la red donde hubo otra: nunca culpa a otro proceso (ROJO contra la ' +
          'segunda candidata de la 1.37: SYS-047, casi siempre)', (Medidas > 0) and (Negadas = nil),
        Dice([Medidas, Junta(Copy(Negadas, 0, 1)), Junta(Copy(DeWindows, 0, 1))]));
      var Fallidas: TArray<string> := nil;
      D := RED + '\PorTool\Ev';
      for var K := 0 to 4 do
      begin
        Crea('project-console', 'Ev', D, []);
        R := Crea('unit', 'UComun', D, ['project', D + '\Ev.dproj', 'content', FUENTE.Replace('UCuenta', 'UComun')]);
        if Fallo(R) then
          Fallidas := Fallidas + [Copy(R, 1, 200)];
        Llama('delphi_delete', ['path', ExtractFileDir(D)], 300);
      end;
      Check('N7 ...borrada con delphi_delete y creada otra vez: 5 de 5', Fallidas = nil,
        Dice([Length(Fallidas), Junta(Copy(Fallidas, 0, 1))]));
    end;
    // la raiz de un form, por el disenador: su clase y su variable, dos pasadas del rename
    R := Crea('form-vcl', 'UVenta', P, ['formname', 'Venta', 'project', P + '\P.dpr']);
    Check('fixture: el form UVenta (Venta)', not Fallo(R), Copy(R, 1, 200));
    R := Llama('delphi_designer', ['command', 'set', 'path', P + '\UVenta.dfm', 'component', 'Venta', 'prop', 'Name', 'value',
      'Ventas'], 300);
    J := TJson.De(R);
    Check('N6 designer set prop=Name sobre la raiz: aplicado', J['applied'].Si, Copy(R, 1, 600));
    var Aviso := Format('[%s]', [Etiqueta(SN_RENAME_SOLO_APLICADO)]);
    Check('N6 ...sin skippedRoots, y el aviso una sola vez (clase y variable pasan las dos por el rename)',
      not J.Trae('skippedRoots') and (Veces(Aviso, R) = 1), Dice([J['skippedRoots'].Txt, Veces(Aviso, R)]));
  finally
    Cierra(Srv);
  end;
end;

initialization
  Apunta('raices_de_red_135', '1.35: R2, las raices de red de una unidad local', TRaicesDeRed135);

end.
