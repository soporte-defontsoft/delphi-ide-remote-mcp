unit Bat.AuditoriaRename138;

{ 1.38: los renombrados de la auditoria externa de la 1.37 (GPT Astra 6.3; M01 a M04), medidos el 23-dic-2026.

  Lo que mide es el PROGRAMA: lo que imprime antes y despues del rename. Compilar no basta: dos de los tres compilaban igual
  y hacian otra cosa.

    M01 el nombre nuevo ya es una funcion de otra unidad, y quien la llama esta en una carpeta del search path donde nadie
        escribe el viejo: RENAME-023 (ROJO contra la 1.37.0, y contra la 1.36.2: applicable, e imprimia 19 19 por 19 7)
    M01q guardas: con la llamada calificada, o con un nombre libre, el rename se aplica y el programa imprime lo mismo
    M02 con los dos en un project group: el uso que otro proyecto tiene en una carpeta de SU search path, que nadie lista,
      cambia y ese
        proyecto compila (ROJO: applicable, con su carpeta en scope, y no compilaba); references lo lista con su proyecto
    M02m ...y uno que solo puede resolver el motor de ese proyecto: un miembro, por una variable de una unidad suya
    M03 en una linea con el campo y otra cosa que se llama igual (Cliente.Saldo + Saldo, Cliente.Saldo := Saldo) cambia solo
        el campo (ROJO: las dos; no compilaba o, con otro Credito a la vista, compilaba e imprimia otro valor)
    Desde la 1.38 un rename alcanza a su proyecto y a los de su project group, y a nada mas (hasta la 1.37, allroots=true): cada
    par de proyectos de aqui va en un grupo (mc.agrupa).
    Con otro proyecto en el alcance, lo que quedaba a medias (revisor de la 1.38,
      23-dic-2026; rojos contra el commit del M01-M03):
    F1 el override de otro proyecto a traves de una clase que solo compila el (que no escribe el metodo) cambia, y compila
       (ROJO: applied, "es otro simbolo" y E2137)
    F2 el form de otro proyecto que nombra un modulo de datos compartido solo en su .dfm (DataSource = DM.DS1) cambia con el, y
       references lo lista (ROJO: se quedaba en DM.DS1, compilaba, y la rejilla salia vacia)
    F3 M01 con la unidad LISTADA por el otro proyecto (ROJO: 19 7 -> 19 19)
    F4 un uso que el motor del otro proyecto no sabe decir va con su motivo (LSP-061; ROJO: sin el)
    M04 el encabezado de un rename que no se pudo aplicar no dice como quedaron los ficheros: lo dice la causa

  De tests\python\test_auditoria_rename_138.py. }

interface

implementation

uses
  System.SysUtils, System.JSON, System.RegularExpressions, Bat.Ide, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TAuditoriaRename138 = class(TPrueba)
  strict private
    J: string;
    function Guarda(const Ruta: string; const ElTexto: string): string;
    function Unidad(const Ruta: string; const Declara: string; const Cuerpo: string; const Usa: string = ''): string;
    function Funcion(const Ruta: string; const Nombre: string; const Expresion: string; const Usa: string = ''): string;
    function Consola(const N: string; const Usa: string; const Cuerpo: string; const Carpetas: TArray<string>): string;
    function SuLinea(const Sitios, Lineas_: TArray<string>; const Empieza, Acaba: string): Integer;
    function Imprime(const N: string): string;
    function Donde(const F: string; const Aguja: string; const Nombre: string): TJson;
    function Fuentes: TJson;
    procedure ComoEstaban(const Foto: TJson);
    procedure AlGrupo(const LosNombres: TArray<string>);
    procedure Renombra(out ASale1: TJson; out ASale2: string; const DondeLeido: TJson; const Nuevo: string; const K: array of const);
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TAuditoriaRename138.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TAuditoriaRename138.Guarda(const Ruta: string; const ElTexto: string): string;
begin
  var F := J + '\' + string.Join('\', Ruta.Split(['/']));
  CreaCarpeta(ExtractFileDir(F));
  EscribeCrudo(F, AUtf8(ElTexto.Replace(#10, #13#10)));
  Result := F;
end;

function TAuditoriaRename138.Unidad(const Ruta: string; const Declara: string; const Cuerpo: string; const Usa: string = ''): string;
begin
  Result := Guarda(Ruta, Format('unit %s;'#10'interface'#10'%s'#10'implementation'#10'%s%s'#10'end.'#10,
    [ChangeFileExt(ExtractFileName(Ruta.Replace('/', '\')), ''), Declara, (if Usa <> '' then Format('uses %s;'#10, [Usa]) else ''), Cuerpo]));
end;

function TAuditoriaRename138.Funcion(const Ruta: string; const Nombre: string; const Expresion: string; const Usa: string = ''): string;
begin
  var Cab := Format('function %s: Integer;', [Nombre]);
  Result := Unidad(Ruta, Cab, Format('%s'#10'begin'#10'  Result := %s;'#10'end;', [Cab, Expresion]), Usa);
end;

function TAuditoriaRename138.Consola(const N: string; const Usa: string; const Cuerpo: string; const Carpetas: TArray<string>): string;
begin
  var D := J + '\' + N;
  Llama('delphi_create', ['kind', 'project-console', 'name', N, 'dir', D], 180);
  var F := Guarda(Format('%s/%s.dpr', [N, N]), Format('program %s;'#10'{$APPTYPE CONSOLE}'#10'uses ' +
      '%s;'#10'begin'#10'%s'#10'end.'#10, [N, Usa, Cuerpo]));
  for var C in Carpetas do
    Llama('delphi_config', ['command', 'add-searchpath', 'project', D + '\' + N + '.dproj', 'path', '..\' + C], 120);
  Result := F;
end;

{ Lo que imprime el programa recien compilado; si no compila, el primer error. }
{ Cuantos de esos sitios empiezan y acaban asi, y dicen la linea de una de esas declaraciones; -1 si alguno dice otra. }
function TAuditoriaRename138.SuLinea(const Sitios, Lineas_: TArray<string>; const Empieza, Acaba: string): Integer;
begin
  Result := 0;
  for var X in Sitios do
  begin
    var Par := X.Split([' @']);
    if Par[0].StartsWith(Empieza) and Par[0].EndsWith(Acaba) then
    begin
      if (Par[1] = '') or not MatchStr(Par[1], Lineas_) then
        Exit(-1);
      Inc(Result);
    end;
  end;
end;

function TAuditoriaRename138.Imprime(const N: string): string;
begin
  var R := Llama('delphi_build', ['project', J + '\' + N + '\' + N + '.dproj', 'platform', 'Win64'], 600);
  var JLeido := TJson.De(R);
  if not JLeido['success'].Si then
    Exit(Format('NO COMPILA %s', [Copy(IfThen(JLeido['firstError'].Algo, JLeido['firstError'].Txt, R), 1, 300)]));
  var Exe_ := LosQue(Debajo(J + '\' + N), function(const Ruta: string): Boolean
begin
  Result := (ExtractFileName(Ruta).ToLower = N.ToLower + '.exe');
end);
  Result := Ejecuta(Copy(Exe_, 0, 1)).Texto.Trim;
end;

function TAuditoriaRename138.Donde(const F: string; const Aguja: string; const Nombre: string): TJson;
begin
  var LasLineas := Lineas(TalCual(F));
  var K := IndiceDe(LasLineas, function(const L: string): Boolean
begin
  Result := L.Contains(Aguja);
end);
  Exit(TJson.De(EnJson(Obj(['path', F, 'line', K, 'character', LasLineas[K].IndexOf(Nombre, LasLineas[K].IndexOf(Aguja)) +
    1]))));
end;

{ Los fuentes de los casos, cada uno con su texto. }
function TAuditoriaRename138.Fuentes: TJson;
begin
  var Todos_ := TJSONObject.Create;
  for var F in Debajo(J) do
    if not F.Contains('__delphi') and (F.EndsWith('.pas') or F.EndsWith('.dpr')) then
      Todos_.AddPair(F, TalCual(F));
  Result := TJson.De(EnJson(Todos_));
end;

{ Cada caso parte de los mismos fuentes: uno rojo (un rename que no debia aplicarse) no se lleva por delante a los demas. }
procedure TAuditoriaRename138.ComoEstaban(const Foto: TJson);
begin
  for var F in Foto.Textos do
    if TalCual(F) <> Foto[F].Txt then
      EscribeCrudo(F, AUtf8(Foto[F].Txt));
end;

{ Esos proyectos, en UN project group: desde la 1.38, el alcance de un rename. }
procedure TAuditoriaRename138.AlGrupo(const LosNombres: TArray<string>);
begin
  var R := Agrupa(Srv, J + '\' + 'G' + LosNombres[0] + '.groupproj', Cada(LosNombres, function(N: string): string
begin
  Result := J + '\' + N + '\' + N + '.dproj';
end));
  Check(Format('fixture: %s, en un project group', [string.Join(' y ', LosNombres)]), not Fallo(R), Copy(R, 1, 300));
end;

procedure TAuditoriaRename138.Renombra(out ASale1: TJson; out ASale2: string; const DondeLeido: TJson; const Nuevo: string; const K: array of const);
begin
  ASale2 := Llama('delphi_rename_symbol', Con(Mas(DondeLeido, ['newname', Nuevo, 'mode', 'apply']), K), 900);
  ASale1 := TJson.De(ASale2);
end;

procedure TAuditoriaRename138.Mide;
begin
  var LA_BASE := Larga(Base);
  J := LA_BASE + '\jail';
  CreaCarpeta(J);
  Arranca(['DELPHI_MCP_ROOTS=' + J], 600);
  // M01
  Funcion('CajaUno/UBase.pas', 'ImporteViejo', '19');
  Funcion('CajaUno/UTarifas.pas', 'ImporteNeto', '7');
  var Informe := Funcion('CajaDos/UInforme.pas', 'Publica', 'ImporteNeto', 'UTarifas, UBase');
  var Caja := Consola('Caja', 'UBase, UInforme', '  Writeln(ImporteViejo, #32, Publica);', ['CajaUno', 'CajaDos']);
  var Antes: TArray<string> := [Imprime('Caja')];
  Check('fixture: Caja compila e imprime 19 7', Iguales(Antes, ['19 7']), Junta(Antes));
  var Foto := Fuentes;
  var JLeido: TJson;
  var R: string;
  Renombra(JLeido, R, Donde(Caja, 'ImporteViejo', 'ImporteViejo'), 'ImporteNeto', []);
  Check('M01 el nombre nuevo ya lo llama una unidad del search path que no escribe el viejo: RENAME-023, y dice donde (ROJO)',
    JLeido['applied'].No and Es(JLeido['blockers'].Txt, SR_RENAME_CAMBIA_DESTINO_FMT) and
    JLeido['retargeted'].Txt.Contains('UInforme.pas'), Copy(R, 1, 900));
  var Ahora: TArray<string> := [Imprime('Caja')];
  Check('M01 ...y nada cambia (ROJO: 19 19)', (Fuentes.Txt = Foto.Txt) and Iguales(Ahora, Antes), Junta(Ahora));
  ComoEstaban(Foto);
  Renombra(JLeido, R, Donde(Caja, 'ImporteViejo', 'ImporteViejo'), 'ImporteLibre', []);
  Check('M01q guarda: con un nombre libre se aplica y el programa imprime lo mismo', JLeido['applied'].Si and
    TalCual(Caja).Contains('ImporteLibre') and Iguales([Imprime('Caja')], Antes), Dice([Imprime('Caja'), Copy(R, 1, 600)]));
  EscribeCrudo(Informe, AUtf8(TalCual(Informe).Replace(':= ImporteNeto', ':= UTarifas.ImporteNeto')));
  Renombra(JLeido, R, Donde(Caja, 'ImporteLibre', 'ImporteLibre'), 'ImporteNeto', []);
  Check('M01q ...y con la llamada calificada, tambien al nombre de antes', JLeido['applied'].Si and
    Iguales([Imprime('Caja')], Antes), Dice([Imprime('Caja'), Copy(R, 1, 600)]));
  // M02: Dos solo busca en Comun, como Uno, y ademas en Externo
  Unidad('Comun/UComun.pas', '''
    type
      TCuenta = class
        Total: Integer;
      end;
    function SumaComun: Integer;
    ''', '''
    function SumaComun: Integer;
    begin
      Result := 5;
    end;
    ''');
  var UsaDos := Funcion('Externo/UUsaDos.pas', 'Devuelve', 'SumaComun', 'UComun');
  Unidad('Externo/UPuente.pas', 'uses UComun;'#10'var'#10'  Cuenta: TCuenta;', '');
  var Miembro := Funcion('Externo/UMiembro.pas', 'Cuanto', 'Cuenta.Total', 'UPuente');
  var Uno := Consola('Uno', 'UComun', '  Writeln(SumaComun, TCuenta.Create.Total);', ['Comun']);
  Consola('Dos', 'UComun, UPuente, UUsaDos, UMiembro',
    '  Cuenta := TCuenta.Create;'#10'  Cuenta.Total := 8;'#10'  Writeln(Devuelve, Cuanto);', ['Comun', 'Externo']);
  Antes := [Imprime('Uno'), Imprime('Dos')];
  Check('fixture: Uno y Dos compilan', Iguales(Antes, ['50', '58']), Junta(Antes));
  Foto := Fuentes;
  R := Llama('delphi_references', Con(Donde(Uno, 'SumaComun', 'SumaComun'), []), 600);
  var Suyos := LosQue(Dentro(TJson.De(R)['confirmed'].Lista, 'files'), function(const F: TJson): Boolean
begin
  Result := (F.Debe('name').Txt = 'UUsaDos.pas');
end);
  Check('M02 references lista el uso de la carpeta que solo busca el otro proyecto, y dice de quien es (ROJO)',
    (Length(Suyos) = 1) and Juntos(Suyos).Contains('Dos.dproj'), Copy(R, 1, 1200));
  AlGrupo(['Uno', 'Dos']);
  Renombra(JLeido, R, Donde(Uno, 'SumaComun', 'SumaComun'), 'TotalComun', []);
  Ahora := [Imprime('Uno'), Imprime('Dos')];
  Check('M02 con los dos en un grupo: cambia tambien alli, y los dos programas imprimen lo mismo (ROJO: Dos no compilaba)',
    JLeido['applied'].Si and TalCual(UsaDos).Contains('TotalComun') and Iguales(Ahora, Antes),
    Dice([Junta(Ahora), Copy(R, 1, 900)]));
  ComoEstaban(Foto);
  Renombra(JLeido, R, Donde(Uno, 'Create.Total', 'Total'), 'Importe', []);
  Ahora := [Imprime('Uno'), Imprime('Dos')];
  Check('M02m ...y un miembro que solo resuelve el motor del otro proyecto (ROJO)', JLeido['applied'].Si and
    TalCual(Miembro).Contains('Cuenta.Importe') and Iguales(Ahora, Antes), Dice([Junta(Ahora), Copy(R, 1, 900)]));
  // M03: UInforme no nombra la unidad del campo, y ve otro Credito (el de UTasas)
  Unidad('Tipos/UTipos.pas', '''
    type
      TCliente = class
        Saldo: Integer;
      end;
    ''', '');
  Unidad('Tipos/UDatos.pas', 'uses UTipos;'#10'var'#10'  Cliente: TCliente;', '');
  Unidad('Reportes/UTasas.pas', 'const'#10'  Credito = 100;', '');
  var Rep := Unidad('Reportes/UReporte.pas', 'procedure Pon(Saldo: Integer);'#10'function Mide: Integer;', '''
    procedure Pon(Saldo: Integer);
    begin
      Cliente.Saldo := Saldo;
    end;
    function Mide: Integer;
    const Saldo = 7;
    begin
      Result := Saldo + Cliente.Saldo * 2 + Saldo;
      if Cliente.Saldo < 10 then
        Inc(Result, Cliente.Saldo + Cliente.Saldo);
    end;
    ''', 'UDatos, UTasas');
  var Dpr := Consola('Clientes', 'UTipos, UDatos, UReporte', '''
      Cliente := TCliente.Create;
      Cliente.Saldo := 1;
      Write(Mide, #32);
      Pon(3);
      Writeln(Mide);
    ''', ['Tipos', 'Reportes']);
  Antes := [Imprime('Clientes')];
  Check('fixture: Clientes compila e imprime 18 26', Iguales(Antes, ['18 26']), Junta(Antes));
  Renombra(JLeido, R, Donde(Dpr, 'Cliente.Saldo := 1', 'Saldo'), 'Credito', []);
  var ElTexto := TalCual(Rep);
  Check('M03 en una linea con el campo y otro que se llama igual, cambia solo el campo (ROJO: los dos)',
    JLeido['applied'].Si and ElTexto.Contains('Cliente.Credito := Saldo;') and
    ElTexto.Contains('Result := Saldo + Cliente.Credito * 2 + Saldo;') and
    ElTexto.Contains('Inc(Result, Cliente.Credito + Cliente.Credito);') and ElTexto.Contains('if Cliente.Credito < 10') and
    ElTexto.Contains('procedure Pon(Saldo: Integer);') and ElTexto.Contains('const Saldo = 7;'),
    Dice([ElTexto, Copy(R, 1, 900)]));
  Ahora := [Imprime('Clientes')];
  Check('M03 ...y el programa imprime lo mismo (ROJO)', Iguales(Ahora, Antes), Junta(Ahora));
  // cada sitio: su fichero, su texto y la linea que lo declara
  var Sitios := Cada(Dentro(DeCadaGrupo(JLeido, 'keptPlaces'), 'hits'), function(const H: TJson): string
begin
  Result := H.Debe('text').Txt.Trim + ' @' + H['resolvedLine'].Txt;
end);
  var SusFicheros := Cada(DeCadaGrupo(JLeido, 'keptPlaces'), function(const F: TJson): string
begin
  Result := F['name'].Txt;
end);
  // ya renombrado
  var LasLineas := Lineas(TalCual(Rep));
  var DeclaraPon := Cada(CadaNumero(0, High(LasLineas), function(I: Integer): string
begin
  Result := (if LasLineas[I].StartsWith('procedure Pon(') then IntToStr(I + 1) else '');
end), function(X: string): string
begin
  Result := X;
end);
  var Quedan := 0;
  for var Una in LasLineas do
    Inc(Quedan, TRegEx.Matches(Una, '\bSaldo\b').Count);
  Check('M03 ...y el parametro de la cabecera va por su sitio (RENAME-039), declarado en ella misma, y no su fichero en ' +
      'otherFiles, "left alone", que si se escribe (ROJO: en changes y en otherFiles a la vez; y hasta la r5, sin decir ' +
      'que es)', Iguales(Menos(SusFicheros, nil), ['UReporte.pas']) and (SuLinea(Sitios, DeclaraPon, 'procedure Pon(Saldo: Integer);', '') = 2) and
    not (JLeido['otherFiles'].Algo) and Es(JLeido['warnings'].Txt, SN_RENAME_SITIOS_QUE_QUEDAN_FMT),
    Dice([Junta(Sitios), JLeido['otherFiles'].Txt, Copy(R, 1, 700)]));
  Check('M03 ...y el Saldo de la derecha, que ES el parametro, sale con la linea que lo declara (ROJO en la r3: no ' +
      'salia, Hermes)', (SuLinea(Sitios, DeclaraPon, 'Cliente.', ':= Saldo;') = 1), Dice([Junta(Sitios), Junta(DeclaraPon)]));
  Check('M03 ...y los que dice que quedan son los que quedan en el fichero, ni uno menos (ROJO en la r3: decia dos)',
    (Quedan > 3) and (Length(Sitios) = Quedan) and
    JLeido['warnings'].Txt.Contains(Format('[RENAME-039] %d place(s)', [Quedan])),
    Dice([Quedan, Length(Sitios), Copy(JLeido['warnings'].Txt, 1, 300)]));
  // F1
  Unidad('Base/UBase1.pas', '''
    type
      TBase = class
        procedure Pinta; virtual;
      end;
    ''', '''
    procedure TBase.Pinta;
    begin
      Write(1);
    end;
    ''');
  Unidad('SoloF/UMedio.pas', '''
    uses UBase1;
    type
      TMedio = class(TBase)
      end;
    ''', '');
  var Hija := Unidad('SoloF/UHija.pas', '''
    uses UMedio;
    type
      THija = class(TMedio)
        procedure Pinta; override;
      end;
    ''', '''
    procedure THija.Pinta;
    begin
      Write(2);
    end;
    ''');
  Dpr := Consola('FamUno', 'UBase1', '  TBase.Create.Pinta;', ['Base']);
  Consola('FamDos', 'UBase1, UMedio, UHija', '  THija.Create.Pinta;', ['Base', 'SoloF']);
  Antes := [Imprime('FamUno'), Imprime('FamDos')];
  Check('fixture: los dos de la familia compilan', Iguales(Antes, ['1', '2']), Junta(Antes));
  AlGrupo(['FamUno', 'FamDos']);
  Renombra(JLeido, R, Donde(Dpr, 'Create.Pinta', 'Pinta'), 'Dibuja', []);
  Ahora := [Imprime('FamUno'), Imprime('FamDos')];
  Check('F1 el override de otro proyecto por una clase intermedia suya cambia, y compila (ROJO: E2137)',
    JLeido['applied'].Si and TalCual(Hija).Contains('THija.Dibuja') and Iguales(Ahora, Antes),
    Dice([Junta(Ahora), Copy(R, 1, 900)]));
  // F3
  Funcion('ListaUno/UImp.pas', 'ImporteViejo', '19');
  Funcion('ListaUno/UTar.pas', 'ImporteNeto', '7');
  Funcion('ListaDos/UInf.pas', 'Publica', 'ImporteNeto', 'UTar, UImp');
  Dpr := Consola('Tres', 'UImp', '  Writeln(ImporteViejo);', ['ListaUno']);
  Consola('Cuatro', 'UImp, UInf in ''..\ListaDos\UInf.pas''', '  Writeln(ImporteViejo, #32, Publica);', ['ListaUno']);
  Antes := [Imprime('Tres'), Imprime('Cuatro')];
  Check('fixture: Tres y Cuatro compilan', Iguales(Antes, ['19', '19 7']), Junta(Antes));
  AlGrupo(['Tres', 'Cuatro']);
  Renombra(JLeido, R, Donde(Dpr, 'ImporteViejo', 'ImporteViejo'), 'ImporteNeto', []);
  Ahora := [Imprime('Tres'), Imprime('Cuatro')];
  Check('F3 una unidad que LISTA el otro proyecto y llama al nombre nuevo: RENAME-023 (ROJO: 19 19)', JLeido['applied'].No and
    Es(JLeido['blockers'].Txt, SR_RENAME_CAMBIA_DESTINO_FMT) and JLeido['retargeted'].Txt.Contains('UInf.pas') and
    Iguales(Ahora, Antes), Dice([Junta(Ahora), Copy(R, 1, 900)]));
  // F4
  Unidad('Cond/UCuenta.pas', 'var'#10'  Contador: Integer;', '');
  Unidad('CondDos/UCond.pas', 'procedure Suma;', '''
    procedure Suma;
    begin
    end;
    {$IFDEF NUNCA}
    procedure Otra;
    begin
      Inc(Contador);
    end;
    {$ENDIF}
    ''', 'UCuenta');
  Dpr := Consola('Cinco', 'UCuenta', '  Writeln(Contador);', ['Cond']);
  Consola('Seis', 'UCuenta, UCond', '  Suma;'#10'  Writeln(Contador);', ['Cond', 'CondDos']);
  AlGrupo(['Cinco', 'Seis']);
  R := Llama('delphi_rename_symbol', Con(Donde(Dpr, 'Contador', 'Contador'), ['newname', 'Cuantos']), 600);
  JLeido := TJson.De(R);
  Check('F4 un uso del otro proyecto que su motor no sabe: niega (RENAME-018) y dice de quien es y por que (ROJO: sin motivo)',
    JLeido['applicable'].No and Es(JLeido['unverified'].Txt, SN_REFS_SOLO_DE_OTRO_SIN_JUZGAR_FMT) and
    JLeido['unverified'].Txt.Contains('Seis.dproj'), Copy(R, 1, 1200));
  // F2
  for var N in ['Siete', 'Ocho'] do
    Llama('delphi_create', ['kind', 'project-vcl', 'name', N, 'dir', J + '\' + N], 180);
  Llama('delphi_create', ['kind', 'datamodule', 'name', 'UDM', 'project', J + '\Siete\Siete.dproj', 'formname', 'DM'], 180);
  var Dm := J + '\Siete\UDM.dfm';
  var Vista := J + '\Ocho\UMain.dfm';
  Llama('delphi_config', ['command', 'add-unit', 'project', J + '\Ocho\Ocho.dproj', 'path', Dm.Substring(0, Length(Dm) - 4) +
    '.pas'], 120);
  Llama('delphi_edit', ['path', Vista.Substring(0, Length(Vista) - 4) + '.pas', 'adduses', 'UDM', 'section', 'interface'], 60);
  var Filas1: TArray<TArray<string>> := [
    [Dm, '  object DS1: TDataSource'#13#10'    Left = 8'#13#10'    Top = 8'#13#10'  end'#13#10'end'],
    [Vista, '  object Rejilla: TDBGrid'#13#10'    Left = 8'#13#10'    Top = 8'#13#10'    DataSource = DM.DS1'#13#10'    ' +
        'TabOrder = 0'#13#10'  end'#13#10'end']];
  for var Fila in Filas1 do
  begin
    var F := Fila[0];
    var Bloque := Fila[1];
    var T := TalCual(F).TrimRight;
    EscribeCrudo(F, AUtf8(Copy(T, 1, T.LastIndexOf('end')) + Bloque + #13#10));
  end;
  Check('fixture: el form de Ocho nombra el modulo de Siete solo en su .dfm', TalCual(Vista).Contains('DM.DS1') and
    not TalCual(Vista.Substring(0, Length(Vista) - 4) + '.pas').Contains('DM.'));
  var Aqui := Donde(Dm.Substring(0, Length(Dm) - 4) + '.pas', '  DM: TDM', 'DM');
  R := Llama('delphi_references', Con(Aqui, []), 600);
  Check('F2 references lista el form del otro proyecto (ROJO)', (TJson.De(R)['designer'].Txt).Contains('UMain.dfm'),
    Copy(R, 1, 900));
  AlGrupo(['Siete', 'Ocho']);
  Renombra(JLeido, R, Aqui, 'Datos', []);
  Check('F2 con los dos en un grupo: su .dfm cambia con el modulo (ROJO: se quedaba en DM.DS1, sin decirlo)',
    JLeido['applied'].Si and TalCual(Dm).Contains('object Datos: TDatos') and
    TalCual(Vista).Contains('DataSource = Datos.DS1'), Copy(R, 1, 900));
  // J1: una unit de fuera de la jaula, que el .dpr nombra con su ruta (el motor la resuelve igual)
  CreaCarpeta(LA_BASE + '\fuera');
  EscribeCrudo(LA_BASE + '\fuera\UExtZz.pas', 'unit UExtZz;'#13#10'interface'#13#10'var'#13#10'  Nivel: ' +
      'Integer;'#13#10'implementation'#13#10'end.'#13#10);
  Unidad('TipJ/UTipJ.pas', '''
    type
      TCaja = class
      public
        Nivel: Integer;
      end;
    ''', '');
  Unidad('TipJ/UDatJ.pas', 'uses UTipJ;'#10'var'#10'  Caja: TCaja;', '');
  Unidad('RepJ/UIndirecta.pas', 'procedure Pasa;', '''
    procedure Pasa;
    begin
      Caja.Nivel := Nivel;
    end;
    ''', 'UDatJ, UExtZz');
  Unidad('RepK/UDirecta.pas', 'procedure Suelta;', '''
    procedure Suelta;
    begin
      Nivel := 3;
    end;
    ''', 'UTipJ, UExtZz');
  Dpr := Consola('Nueve', 'UTipJ, UDatJ, UExtZz in ''..\..\fuera\UExtZz.pas'', UIndirecta',
    '  Caja := TCaja.Create;'#10'  Pasa;'#10'  Writeln(Caja.Nivel);', ['TipJ', 'RepJ']);
  R := Llama('delphi_rename_symbol', Con(Donde(Dpr, 'Caja.Nivel', 'Nivel'), ['newname', 'Altura']), 600);
  var Kept := LosQue(Dentro(Dentro(TJson.De(R)['keptPlaces'].Lista, 'files'), 'hits'), function(const H: TJson): Boolean
begin
  Result := H.Debe('text').Trae('Caja.Nivel');
end);
  // (los avisos, aparte: RENAME-045 cita la puerta del build, BUILD-061, que nombra lo que el .dpr ESCRIBE - el agente lo lee
  // en su proyecto -, no donde se declara lo de fuera)
  var Listas := Mas(TJson.De(R), ['warnings', '']).Txt;
  Check('J1 rename: lo que se declara fuera de la jaula es "de fuera", sin su ruta ni su linea (ROJO: las daba)',
    Iguales(Cada(Kept, function(const H: TJson): string
begin
  Result := Junta([H['resolvedTo'].Txt, BoolToStr(H.Trae('resolvedLine'), True)]);
end), [Junta([SF_REFS_DE_FUERA, BoolToStr(False, True)])]) and not Listas.Contains('UExtZz.pas'),
  Dice([Juntos(Kept), Copy(R, 1, 1200)]));
  Dpr := Consola('Diez', 'UTipJ, UExtZz in ''..\..\fuera\UExtZz.pas'', UDirecta',
    '  Suelta;'#10'  with TCaja.Create do Writeln(Nivel);', ['TipJ', 'RepK']);
  R := Llama('delphi_references', Con(Donde(J + '\TipJ\UTipJ.pas', 'Nivel: Integer', 'Nivel'), []), 600);
  var R2 := Llama('delphi_references', Con(Donde(Dpr, 'Writeln(Nivel)', 'Nivel'), []), 600);
  Check('J1 references: el homonimo de fuera, tampoco (ROJO, tambien en la 1.37)', R2.Contains(SF_REFS_DE_FUERA) and
    not (R + R2).Contains('UExtZz.pas'), Copy(R2, 1, 1500));
  // M04
  Check('M04 RENAME-010 no dice como quedo el disco: SYS-018, dentro, puede decir lo contrario (ROJO: "is back to...")',
    not SR_RENAME_APPLY_FAILED_FMT.Contains('back') and SR_RENAME_APPLY_FAILED_FMT.Contains('%s'), SR_RENAME_APPLY_FAILED_FMT);
end;

initialization
  Apunta('auditoria_rename_138', '1.38: los renombrados de la auditoria de la 1.37', TAuditoriaRename138);

end.
