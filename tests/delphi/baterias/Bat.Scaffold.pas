unit Bat.Scaffold;

{ E2E battery for delphi_create: scaffold projects/forms and BUILD them.

  The acid test: a scaffolded project must compile with delphi_build, and a
  scaffolded form must leave the project still compiling.

  De tests\python\test_scaffold.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TScaffold = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure TScaffold.Mide;
var
  BplGordo: Integer;
  Sug: string;
  D: TJson;
  Ok: Boolean;
  Err: string;
begin
  // su propia copia, fuera de la jaula: el compilado no se ejecuta en su sitio
  var LA_BASE := Base + '\jaula';
  CreaCarpeta(LA_BASE);
  // v0.98: sin jaula declarada = solo lectura
  Arranca(['DELPHI_MCP_ROOTS=' + LA_BASE], 300);
  Exige(Srv.Inicio <> '', 'no initialize response');
  // el de la casa (mcp_cliente)
  // console project
  var Cdir := LA_BASE + '\HolaConsola';
  var Sale := Llama('delphi_create', ['kind', 'project-console', 'dir', Cdir, 'name', 'HolaConsola']);
  Check('create: proyecto console', Abre(Sale, SK_CREATE_CREADO_PROYECTO_FMT), Sale);
  Ok := Construye(Srv, Cdir + '\HolaConsola.dproj', Err);
  Check('build: proyecto console COMPILA', Ok, Err);
  // v0.29: a successful build DECLARES the artifact it produced (stateless protocol: the agent must not have to hunt the disk
  // for its own output)
  Sale := Llama('delphi_build', ['project', Cdir + '\HolaConsola.dproj', 'platform', 'Win64', 'config', 'Debug', 'target',
    'Build'], 600);
  try
    D := TJson.Cargado(Sale);
    var Outp := RutaReal(D['output'].Txt);
    Check('build: resultado declara el artefacto (output)', Outp.ToLower.EndsWith('holaconsola.exe') and TFile.Exists(Outp),
      D['output'].Txt);
    Check('build: outputSize > 0', D['outputSize'].Num(0) > 0, Copy(Sale, 1, 200));
    // 1.13.0 (revisor de tokens): la nota fija BUILD-002 (recogerlo con delphi_package) iba en cada build; lo dice
    // delphi_package. Tampoco el eco del proyecto, ni la version de Delphi con una sola instalacion
    Check('build: sin las notas fijas ni el eco del proyecto', not D.Trae('outputNote') and not D.Trae('project') and
      not D.Trae('warningsNote'), Copy(Sale, 1, 300));
  except
    on E: Exception do
    begin
      Check('build: output parsea', False, Format('%s | %s', [E, Copy(Sale, 1, 200)]));
    end;
  end;
  Sale := Llama('delphi_create', ['kind', 'project-console', 'dir', Cdir, 'name', 'HolaConsola']);
  Check('create: jamas sobreescribe', Rechazado(Sale) and Es(Sale, SR_CREATE_YA_EXISTE_PROYECTO_FMT), Sale);
  // test project (24-sep-2026): a DUnitX runner + first fixture, green at birth. Hermes had to get this skeleton by note (test
  // 27); now the tool writes it and delphi_test recognises it. DUnitX ships with RAD Studio.
  var Tdir := LA_BASE + '\HolaTest';
  Sale := Llama('delphi_create', ['kind', 'project-test', 'dir', Tdir, 'name', 'HolaTest']);
  Check('create: proyecto test (DUnitX)', Abre(Sale, SK_CREATE_CREADO_PROYECTO_FMT) and Sale.Contains('delphi_test') and
    Sale.Contains('AllowTests'), Copy(Sale, 1, 300));
  Check('create test: .dpr + .dproj + UHolaTest.pas',
    Todos(['HolaTest.dpr', 'HolaTest.dproj', 'UHolaTest.pas'], function(const F: string): Boolean
begin
  Result := TFile.Exists(Tdir + '\' + F);
end), Junta(Nombres(Tdir)));
  var Dpr := TextoUtf8(Tdir + '\HolaTest.dpr');
  Check('create test: el runner usa DUnitX y sale con ExitCode 1 si falla', Dpr.Contains('DUnitX.TestFramework') and
    Dpr.Contains('ExitCode := 1'), Copy(Dpr, 1, 200));
  Check('create test: el .dproj registra el fixture',
    TextoUtf8(Tdir + '\HolaTest.dproj').Contains('DCCReference Include="UHolaTest.pas"'), '');
  Ok := Construye(Srv, Tdir + '\HolaTest.dproj', Err);
  Check('build: proyecto test COMPILA (DUnitX en el Library Path)', Ok, Err);
  Sale := Llama('delphi_test', ['command', 'discover', 'path', Tdir]);
  Check('delphi_test discover lo reconoce como DUnitX', Sale.Contains('DUnitX') and Sale.Contains('HolaTest'),
    Copy(Sale, 1, 300));
  Sale := Llama('delphi_create', ['kind', 'project-test', 'dir', Tdir, 'name', 'HolaTest']);
  Check('create test: jamas sobreescribe', Rechazado(Sale) and Es(Sale, SR_CREATE_YA_EXISTE_PROYECTO_FMT), Copy(Sale, 1, 200));
  Sale := Llama('delphi_create', ['kind', 'project-web', 'dir', Tdir, 'name', 'Web']);
  Check('create: el rechazo de kind nombra project-test', Rechazado(Sale) and Es(Sale, SR_CREATE_PROJECT_KIND) and
    Sale.Contains('project-test'), Copy(Sale, 1, 300));
  // runtime package (1.2 candidate, pulled forward on 2026-09-23: Hermes' battery 1.2 case 1 could not even start a package by
  // tools) ---
  var Pdir := LA_BASE + '\PaqueteUno';
  var Pdpk := Pdir + '\PaqueteUno.dpk';
  var Pdproj := Pdir + '\PaqueteUno.dproj';
  Sale := Llama('delphi_create', ['kind', 'project-package', 'dir', Pdir, 'name', 'PaqueteUno']);
  Check('package: CREADO', Abre(Sale, SK_CREATE_CREADO_PROYECTO_FMT) and Sale.Contains('contains'), Copy(Sale, 1, 300));
  Check('package: .dpk + .dproj', TFile.Exists(Pdpk) and TFile.Exists(Pdproj),
    (if TDirectory.Exists(Pdir) then Junta(Nombres(Pdir)) else 'sin carpeta'));
  var K := SinMarca(DeUtf8(Crudo(Pdpk)));
  Check('package: requires rtl, sin contains', K.Contains('requires') and K.Contains('rtl;') and not K.Contains('contains'), K);
  var X := SinMarca(DeUtf8(Crudo(Pdproj)));
  Check('package: .dproj de paquete (MainSource .dpk, AppType Package, bpl en la carpeta)',
    X.Contains('<MainSource>PaqueteUno.dpk</MainSource>') and X.Contains('<AppType>Package</AppType>') and
    X.Contains('<DCC_BplOutput>') and X.Contains('<DCC_DcpOutput>') and
    X.Contains('<Borland.ProjectType>Package</Borland.ProjectType>'), Copy(X, 1, 400));
  Sale := Llama('delphi_build', ['project', Pdproj, 'platform', 'Win64', 'config', 'Debug', 'target', 'Build'], 600);
  try
    D := TJson.Cargado(Sale);
    Check('package: vacio COMPILA a .bpl', D.Debe('success').Algo and D['output'].Txt.ToLower.EndsWith('paqueteuno.bpl'),
      Copy(Sale, 1, 250));
    Check('package: .dcp en la carpeta del proyecto (no en la publica de Embarcadero)',
      TFile.Exists(Pdir + '\Win64\Debug\PaqueteUno.dcp'),
      (if TDirectory.Exists(Pdir + '\Win64\Debug') then Junta(Nombres(Pdir + '\Win64\Debug')) else 'sin salida'));
  except
    on E: Exception do
    begin
      Check('package: build parsea', False, Format('%s | %s', [E, Copy(Sale, 1, 200)]));
    end;
  end;
  // the first unit OPENS the contains clause
  Sale := Llama('delphi_create', ['kind', 'unit', 'name', 'UPkgUno', 'project', Pdpk]);
  Check('package: kind=unit registra en contains', Abre(Sale, SK_CREATE_CREADA_UNIT_LINEAS_FMT) and
    Es(Sale, SN_UNIT_ADDED_FMT), Copy(Sale, 1, 300));
  K := SinMarca(DeUtf8(Crudo(Pdpk)));
  Check('package: contains estrenada antes de end.', K.Contains('contains'#13#10'  UPkgUno in ''UPkgUno.pas'';') and
    (K.IndexOf('contains') < K.IndexOf('end.')), K);
  Check('package: requires intacta', K.Contains('requires'#13#10'  rtl;'), K);
  // a second unit by hand + add-unit, into a subfolder
  var Sub := Pdir + '\src';
  CreaCarpeta(Sub);
  var Dos := Sub + '\UPkgDos.pas';
  EscribeCrudo(Dos, 'unit UPkgDos;'#13#10#13#10'interface'#13#10#13#10'function Dos: ' +
      'Integer;'#13#10#13#10'implementation'#13#10#13#10'function Dos: Integer;'#13#10'begin'#13#10'  Result := ' +
      '2;'#13#10'end;'#13#10#13#10'end.'#13#10);
  Sale := Llama('delphi_config', ['project', Pdproj, 'command', 'add-unit', 'path', Dos]);
  Check('package: add-unit por el .dproj (resuelve al .dpk)', Abre(Sale, SN_UNIT_ADDED_FMT), Copy(Sale, 1, 300));
  K := SinMarca(DeUtf8(Crudo(Pdpk)));
  Check('package: contains con dos entradas y coma',
    K.Contains('UPkgUno in ''UPkgUno.pas'','#13#10'  UPkgDos in ''src\UPkgDos.pas'';'), K);
  Check('package: DCCReference de las dos', SinMarca(DeUtf8(Crudo(Pdproj))).Contains('Include="UPkgUno.pas"') and
    SinMarca(DeUtf8(Crudo(Pdproj))).Contains('Include="src\UPkgDos.pas"'), '');
  Sale := Llama('delphi_config', ['project', Pdproj, 'section', 'units']);
  try
    var U := Cada(TJson.Cargado(Sale)['units'].Lista, function(const ULeido: TJson): string
begin
  Result := ULeido.Debe('unit').Txt;
end);
    Check('package: view units lista las dos', Mismos(U, ['UPkgUno', 'UPkgDos']), Junta(U));
  except
    on E: Exception do
    begin
      Check('package: view units parsea', False, Format('%s | %s', [E, Copy(Sale, 1, 200)]));
    end;
  end;
  Ok := Construye(Srv, Pdproj, Err);
  Check('package: con dos units COMPILA', Ok, Err);
  // a unit that uses another package's units: the IDE lists them and offers to add their packages to requires; here the build
  // lists them and add-requires writes them (measured 2026-09-23: 25 W1033 and a 4.6 MB BPL with the VCL inside, invisible in
  // quiet)
  Sale := Llama('delphi_create', ['kind', 'unit', 'name', 'UUsaVcl', 'project', Pdpk, 'content',
    'unit UUsaVcl;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  Vcl.Dialogs, Data.DB;'#13#10#13#10'procedure ' +
        'Saluda;'#13#10#13#10'implementation'#13#10#13#10'procedure Saluda;'#13#10'begin'#13#10'  ' +
        'ShowMessage(''hola'');'#13#10'end;'#13#10#13#10'end.'#13#10]);
  Check('package: unit que usa Vcl y Data', Abre(Sale, SK_CREATE_CREADA_UNIT_LINEAS_FMT), Copy(Sale, 1, 200));
  Sale := Llama('delphi_build', ['project', Pdproj, 'platform', 'Win64', 'config', 'Debug', 'target', 'Build'], 600);
  try
    D := TJson.Cargado(Sale);
    Check('package: build quiet en verde pero con implicitImports', D.Debe('success').Algo and
      D['implicitImports'].Trae('Vcl.Dialogs'), Copy(Sale, 1, 300));
    Check('package: requiresSuggested trae vcl y dbrtl (leido de los BPL)',
      Menos(['vcl', 'dbrtl'], Menos(D['requiresSuggested'].Textos, nil)) = nil, D['requiresSuggested'].Txt);
    Check('package: requiresNote con la orden add-requires', D['requiresNote'].Trae('add-requires'),
      Copy(D['requiresNote'].Txt, 1, 200));
    // la frase nombraba un paquete una vez por cada unit suya ('vcl' x20; Fable sobre la 1.22.2, B3)
    var Req := TRegEx.Match(D['requiresNote'].Txt, 'requires="([^"]*)"');
    var Lista_: TArray<string>;
    if Req.Success then
      Lista_ := Req.Groups[1].Value.Split([';'])
    else
      Lista_ := nil;
    Check('package: BUILD-008 nombra cada paquete UNA vez (requires="vcl;dbrtl", no vcl x N)', (Lista_ <> nil) and
      (Length(Lista_) = Length(Menos(Lista_, nil))) and Mismos(Menos(Lista_, nil), Menos(D['requiresSuggested'].Textos, nil)),
      Copy(D['requiresNote'].Txt, 1, 400));
    Check('package: en quiet sigue sin warnings[]', not D.Trae('warnings'), Junta(D.Textos));
    Sug := string.Join(';', D['requiresSuggested'].Textos);
    BplGordo := D['outputSize'].Num(0);
  except
    on E: Exception do
    begin
      Check('package: build con W1033 parsea', False, Format('%s | %s', [E, Copy(Sale, 1, 200)]));
      Sug := 'vcl;dbrtl';
      BplGordo := 0;
    end;
  end;
  Sale := Llama('delphi_config', ['project', Pdproj, 'command', 'add-requires', 'requires', Sug]);
  Check('package: add-requires ANADIDOS', Abre(Sale, SN_REQUIRES_ADDED_FMT), Copy(Sale, 1, 200));
  K := SinMarca(DeUtf8(Crudo(Pdpk)));
  Check('package: requires con rtl, vcl y dbrtl, una por linea', K.Contains('requires'#13#10'  rtl,'#13#10) and
    (K.Split(['contains'])[0]).Contains('vcl') and (K.Split(['contains'])[0]).Contains('dbrtl'), K);
  Sale := Llama('delphi_config', ['project', Pdproj, 'command', 'add-requires', 'requires', 'vcl']);
  Check('package: add-requires idempotente', Es(Sale, SN_REQUIRES_PRESENT_FMT), Copy(Sale, 1, 200));
  // un .dpk de UNA linea sin requires: el requires va DELANTE de contains (EL lector de la clausula, FindUses); contains se
  // buscaba al principio de una linea y el requires caia detras de el (revisor 8, B2)
  Sale := Llama('delphi_create', ['kind', 'project-package', 'name', 'PUna', 'dir', LA_BASE + '\PUna']);
  var PdpkLeido := LA_BASE + '\PUna\PUna.dpk';
  Check('package de una linea: creado', Existe(PdpkLeido), Copy(Sale, 1, 200));
  EscribeCrudo(LA_BASE + '\PUna\UPu.pas', 'unit UPu;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10);
  EscribeCrudo(PdpkLeido, 'package PUna; contains UPu in ''UPu.pas''; end.'#13#10);
  Sale := Llama('delphi_config', ['project', LA_BASE + '\PUna\PUna.dproj', 'command', 'add-requires', 'requires', 'rtl']);
  K := SinMarca(DeUtf8(Crudo(PdpkLeido)));
  Check('package de una linea: add-requires lo pone DELANTE de contains', Abre(Sale, SN_REQUIRES_ADDED_FMT) and
    K.Contains('requires') and (K.IndexOf('requires') < K.IndexOf('contains')), Copy(Sale, 1, 200) + ' | ' + K);
  // ...y un .dpk de una linea que YA tiene requires: se amplia ESE (lo primero tras la cabecera, donde lo lee FindUses); se
  // buscaba a principio de linea, se estrenaba otro detras ('requires rtl; requires vcl;', E2029) y la respuesta decia que la
  // clausula era solo vcl (revisor de version de la 1.18.0, medido con dcc)
  EscribeCrudo(PdpkLeido, 'package PUna; requires rtl; contains UPu in ''UPu.pas''; end.'#13#10);
  Sale := Llama('delphi_config', ['project', LA_BASE + '\PUna\PUna.dproj', 'command', 'add-requires', 'requires', 'vcl']);
  K := SinMarca(DeUtf8(Crudo(PdpkLeido)));
  Check('package de una linea con requires: se amplia el suyo (rtl y vcl, un solo requires)',
    Abre(Sale, SN_REQUIRES_ADDED_FMT) and (Veces('requires', K.ToLower) = 1) and K.Contains('rtl') and K.Contains('vcl') and
    Sale.Contains('rtl'), Copy(Sale, 1, 200) + ' | ' + K);
  Sale := Llama('delphi_build', ['project', LA_BASE + '\PUna\PUna.dproj', 'platform', 'Win64', 'config', 'Debug', 'target',
    'Build'], 600);
  Check('package de una linea con requires ampliado: COMPILA', Sale.Replace(' ', '').Contains('"success":true'),
    Copy(Sale, 1, 300));
  // ...y un requires con un {$IFDEF} y un comentario: se amplia CONSERVANDOLOS (EL escritor de contains, ReplaceUses); se
  // reescribia entera, un nombre por linea, y vcl pasaba a ser de todas las plataformas (medido el 18-oct-2026)
  EscribeCrudo(PdpkLeido, 'package PUna;'#13#10#13#10'requires'#13#10'  rtl, // la base'#13#10'  dbrtl{$IFDEF ' +
      'MSWINDOWS},'#13#10'  vcl{$ENDIF};'#13#10#13#10'contains'#13#10'  UPu in ''UPu.pas'';'#13#10#13#10'end.'#13#10);
  Sale := Llama('delphi_config', ['project', LA_BASE + '\PUna\PUna.dproj', 'command', 'add-requires', 'requires', 'xmlrtl']);
  K := SinMarca(DeUtf8(Crudo(PdpkLeido)));
  Check('package con {$IFDEF} y un comentario en requires: add-requires los conserva (vcl sigue en su rama)',
    Abre(Sale, SN_REQUIRES_ADDED_FMT) and K.Contains('// la base') and (K.Split(['contains'])[0]).Contains('xmlrtl') and
    (K.IndexOf('{$IFDEF MSWINDOWS}') < K.IndexOf('vcl')) and (K.IndexOf('vcl') < K.IndexOf('{$ENDIF}')) and
    (K.IndexOf('{$IFDEF MSWINDOWS}') > 0), Copy(Sale, 1, 200) + ' | ' + K);
  Sale := Llama('delphi_build', ['project', LA_BASE + '\PUna\PUna.dproj', 'platform', 'Win64', 'config', 'Debug', 'target',
    'Build'], 600);
  Check('package con {$IFDEF} en requires ampliado: COMPILA', Sale.Replace(' ', '').Contains('"success":true'),
    Copy(Sale, 1, 300));
  // ...y uno partido en RAMAS (su ';' dentro del condicional): no sabe en que rama va, y no se toca (como contains,
  // SR_USES_EN_RAMAS_FMT)
  var Ramas := 'package PUna;'#13#10#13#10'requires'#13#10'  rtl{$IFDEF MSWINDOWS},'#13#10'  ' +
      'vcl;{$ELSE};{$ENDIF}'#13#10#13#10'contains'#13#10'  UPu in ''UPu.pas'';'#13#10#13#10'end.'#13#10;
  EscribeCrudo(PdpkLeido, Ramas);
  Sale := Llama('delphi_config', ['project', LA_BASE + '\PUna\PUna.dproj', 'command', 'add-requires', 'requires', 'xmlrtl']);
  Check('package con requires partido en ramas: add-requires lo niega y no escribe', Rechazado(Sale) and
    Es(Sale, SR_USES_EN_RAMAS_FMT) and (Crudo(PdpkLeido) = Ramas), Copy(Sale, 1, 300));
  Sale := Llama('delphi_build', ['project', Pdproj, 'platform', 'Win64', 'config', 'Debug', 'target', 'Build'], 600);
  try
    D := TJson.Cargado(Sale);
    Check('package: con requires COMPILA sin implicitImports', D.Debe('success').Algo and not D.Trae('implicitImports'),
      Copy(Sale, 1, 300));
    Check('package: el BPL adelgaza (ya no lleva la VCL dentro)', (0 < D['outputSize'].Num(0)) and
      (D['outputSize'].Num(0) < BplGordo), Format('%s -> %s', [IntToStr(BplGordo), D['outputSize'].Txt]));
  except
    on E: Exception do
    begin
      Check('package: build con requires parsea', False, Format('%s | %s', [E, Copy(Sale, 1, 200)]));
    end;
  end;
  Sale := Llama('delphi_config', ['project', Pdproj, 'command', 'remove-unit', 'path', Pdir + '\UUsaVcl.pas']);
  Check('package: remove-unit de la unit VCL dice contains', Abre(Sale, SN_UNIT_REMOVED_FMT) and Sale.Contains('(contains'),
    Copy(Sale, 1, 200));
  Sale := Llama('delphi_config', ['project', Pdproj, 'command', 'remove-unit', 'path', Pdir + '\UPkgUno.pas']);
  Check('package: remove-unit', Abre(Sale, SN_UNIT_REMOVED_FMT), Copy(Sale, 1, 200));
  K := SinMarca(DeUtf8(Crudo(Pdpk)));
  Check('package: contains se queda con la otra', K.Contains('contains'#13#10'  UPkgDos in ''src\UPkgDos.pas'';') and
    not K.Contains('UPkgUno'), K);
  Ok := Construye(Srv, Pdproj, Err);
  Check('package: tras remove-unit COMPILA', Ok, Err);
  // un form en un paquete dado por su .dproj: el marco sale de su requires (vcl aqui), sin el aviso de consola y sin el
  // CreateForm que un paquete no lleva (P9 de la segunda revision de la 1.17.0: se juzgaba como un programa)
  Sale := Llama('delphi_create', ['kind', 'form-vcl', 'name', 'UFormPaq', 'project', Pdproj]);
  K := SinMarca(DeUtf8(Crudo(Pdpk)));
  Check('package: form VCL por el .dproj, sin "consola" ni CreateForm', Abre(Sale, SK_CREATE_CREADO_FORM_FMT) and
    not Es(Sale, SN_CREATE_CONSOLE_FORM) and not Es(Sale, SN_UNIT_CREATEFORM) and not Es(Sale, SN_UNIT_NO_RUN_ANCHOR) and
    K.Contains('UFormPaq') and not K.Contains('CreateForm'), Copy(Sale, 1, 400));
  Sale := Llama('delphi_create', ['kind', 'form-fmx', 'name', 'UFormFmxPaq', 'project', Pdproj]);
  Check('package: un form FMX en un paquete que requiere vcl: RECHAZADO por el marco', Rechazado(Sale) and
    Es(Sale, SR_CREATE_FRAMEWORK_FMT), Copy(Sale, 1, 300));
  Ok := Construye(Srv, Pdproj, Err);
  Check('package: con su form COMPILA', Ok, Err);
  Sale := Llama('delphi_create', ['kind', 'project-package', 'dir', Pdir, 'name', 'PaqueteUno']);
  Check('package: jamas sobreescribe', Rechazado(Sale) and Es(Sale, SR_CREATE_YA_EXISTE_PROYECTO_FMT), Sale);
  // VCL project + extra form
  var Vdir := LA_BASE + '\HolaVcl';
  Sale := Llama('delphi_create', ['kind', 'project-vcl', 'dir', Vdir, 'name', 'HolaVcl']);
  Check('create: proyecto VCL', Abre(Sale, SK_CREATE_CREADO_PROYECTO_FMT), Sale);
  Ok := Construye(Srv, Vdir + '\HolaVcl.dproj', Err);
  Check('build: proyecto VCL COMPILA', Ok, Err);
  Sale := Llama('delphi_create', ['kind', 'form-vcl', 'name', 'UClientes', 'project', Vdir + '\HolaVcl.dpr']);
  Check('create: form VCL + alta en dpr', Abre(Sale, SK_CREATE_CREADO_FORM_FMT), Sale);
  var DprLeido := SinMarca(DeUtf8(Crudo(Vdir + '\HolaVcl.dpr')));
  Check('form: registrado en uses y CreateForm', DprLeido.Contains('UClientes in ''UClientes.pas''') and
    DprLeido.Contains('TFormUClientes'), Cola(DprLeido, 300));
  Ok := Construye(Srv, Vdir + '\HolaVcl.dproj', Err);
  Check('build: VCL con form nuevo COMPILA', Ok, Err);
  // package the deploy and verify the zip
  Sale := Llama('delphi_package', ['dir', Vdir + '\Win64\Debug']);
  try
    D := TJson.Cargado(Sale);
    // since v0.12 server paths travel with virtual drive units (srvX: = X:)
    var Zp := RutaReal(D.Debe('zip').Txt);
    var Names := NombresDelZip(Zp);
    Check('package: zip creado con el exe', MatchStr('HolaVcl.exe', Names), Junta(Names));
    Check('package: sin dcu dentro', not Alguno(Names, function(const N: string): Boolean
begin
  Result := N.EndsWith('.dcu');
end), Junta(Names));
    // la cuenta se llama filesCount: 'files' es una LISTA en la casa (1.15.0)
    Check('package: filesCount es lo que hay en el zip (y files ya no es una cuenta)',
      (D['filesCount'].Num = Length(LosQue(Names, function(const N: string): Boolean
begin
  Result := not N.EndsWith('/');
end))) and not D.Trae('files'), DicDe(['filesCount', 'files'], function(KLeido: string): string
begin
  Result := D[KLeido].Txt;
end).Txt);
  except
    Check('package: parsea', False, Copy(Sale, 1, 200));
  end;
  // new unit in a NEW subfolder of an existing project (era delphi_edit createunit, que salio en la 1.28: la unit SUELTA de
  // delphi_create, sin registrar)
  Sale := Llama('delphi_create', ['kind', 'unit', 'name', 'UUtilidades', 'dir', Vdir + '\nucleo']);
  Check('unit suelta: en subcarpeta NUEVA', Abre(Sale, SN_CREATE_UNIT_SUELTA_FMT) and Existe(Vdir + '\nucleo\UUtilidades.pas'),
    Sale);
  // FMX project
  var Fdir := LA_BASE + '\HolaFmx';
  Sale := Llama('delphi_create', ['kind', 'project-fmx', 'dir', Fdir, 'name', 'HolaFmx']);
  Check('create: proyecto FMX', Abre(Sale, SK_CREATE_CREADO_PROYECTO_FMT), Sale);
  Ok := Construye(Srv, Fdir + '\HolaFmx.dproj', Err);
  Check('build: proyecto FMX COMPILA', Ok, Err);
  // 1.20.1: los ambitos de unidad como los reparte el IDE (Samples de la 37.0): sin los de la VCL en un FMX, y los de Windows
  // en Base_Win32/Win64. Con la plantilla de antes, 'uses Dialogs' sin calificar compilaba contra Vcl.Dialogs en Win32 y no en
  // Linux64 (RetoFMX de Hermes, 17-oct)
  var Dp := TextoUtf8(Fdir + '\HolaFmx.dproj');
  Check('create FMX: el .dproj no lleva los ambitos de la VCL, y los de Windows van en Base_Win32 y Base_Win64',
    not Dp.Contains('Vcl;') and Dp.Contains('''$(Base_Win32)''!=''''') and Dp.Contains('''$(Base_Win64)''!=''''') and
    Dp.Contains('Xml.Win;Bde;$(DCC_Namespace)'), Copy(Dp, 1, 1500));
  var Rc := Llama('delphi_create', ['kind', 'unit', 'name', 'USinCalificar', 'project', Fdir + '\HolaFmx.dpr', 'content', '''
    unit USinCalificar;

    interface

    uses
      Dialogs;

    implementation

    end.

    ''']);
  Ok := Construye(Srv, Fdir + '\HolaFmx.dproj', Err);
  // la unit SE CREO y el fallo es el de la unit no encontrada (F2613 Dialogs), no uno cualquiera que nombre Dialogs (revisor
  // de baterias, 18-oct-2026)
  Check('create FMX: el compilador no resuelve un "uses Dialogs" sin calificar contra la VCL',
    TFile.Exists(Fdir + '\USinCalificar.pas') and not Ok and Err.Contains('F2613') and Err.Contains('Dialogs'),
    Dice([Copy(Rc, 1, 120), Err]));
  // B0: a new unit accepts DOTTED namespace unit names
  Sale := Llama('delphi_create', ['kind', 'unit', 'name', 'Lsp.BuildRunner', 'dir', Vdir]);
  Check('unit suelta: nombre dotted (Lsp.BuildRunner) aceptado', Abre(Sale, SN_CREATE_UNIT_SUELTA_FMT) and
    Sale.Contains('Lsp.BuildRunner') and TFile.Exists(Vdir + '\Lsp.BuildRunner.pas'), Copy(Sale, 1, 150));
  // M1: whole unit content in ONE call (create-with-content) + eol
  var Uc := '''
    unit Mi.Unidad.Nueva;

    interface

    function Saluda: string;

    implementation

    function Saluda: string;
    begin
      Result := '¡hola gestoría!';
    end;

    end.
    ''';
  var Up := Vdir + '\Mi.Unidad.Nueva.pas';
  Sale := Llama('delphi_create', ['kind', 'unit', 'name', 'Mi.Unidad.Nueva', 'dir', Vdir, 'content', Uc]);
  Check('unit suelta: COMPLETA en una llamada', Abre(Sale, SN_CREATE_UNIT_SUELTA_FMT), Copy(Sale, 1, 200));
  var Raw := Crudo(Up);
  Check('unit con content: UTF-8 con BOM y CRLF (sin LF sueltos)', (Copy(Raw, 1, 3) = 'ï»¿') and
    (Veces(#10, Raw) = Veces(#13#10, Raw)), Copy(Raw, 1, 40));
  Check('unit con content: acentos intactos', SinMarca(DeUtf8(Raw)).Contains('¡hola gestoría!'), Cola(Raw, 120));
  Sale := Llama('delphi_textedit', ['path', Vdir + '\unix.md', 'create', True, 'content', 'a'#10'b'#10, 'eol', 'lf']);
  Check('textedit: eol=lf produce LF puro', not Crudo(Vdir + '\unix.md').Contains(#13), Copy(Sale, 1, 120));
  // B1: old given + new="" blanks the line (no Access Violation)
  var Bp := Vdir + '\BlankMe.pas';
  Llama('delphi_create', ['kind', 'unit', 'name', 'BlankMe', 'dir', Vdir]);
  Sale := Llama('delphi_edit', ['path', Bp, 'old', 'interface', 'new', '']);
  Check('edit: new="" blanquea la linea sin AccessViolation', Es(Sale, SK_EDIT_BLANQUEADA_LINEA_FMT) and
    not Sale.Contains('AccessViolation'), Copy(Sale, 1, 150));
  // scaffold ships a basic .gitignore (remote agent may edit it later)
  var Gi := Vdir + '\.gitignore';
  Check('gitignore: creado por el scaffold', Existe(Gi) and Texto(Gi).Contains('__delphi-patch/'), Gi);
  // BOM audit false positive: accents into a UTF8-BOM unit must NOT warn
  Sale := Llama('delphi_edit', ['path', Vdir + '\UMain.pas', 'insert', 'metodo', 'inclass', 'TFormMain', 'visibility',
    'public', 'code', 'function Saludar: string;'#13#10'begin'#13#10'  Result := ''¡Bienvenida, gestoría!'';'#13#10'end;']);
  Check('edit: acentos en fichero utf8-bom SIN falso positivo', Es(Sale, SK_EDIT_ESCRITO_EN_FMT) and
    not Es(Sale, SN_EDIT_ACENTOS_FUERA_CUADRO_FMT), Copy(Sale, 1, 300));
  var Body := SinMarca(DeUtf8(Crudo(Vdir + '\UMain.pas')));
  Check('edit: literal con acentos intacto en disco', Body.Contains('¡Bienvenida, gestoría!'), Cola(Body, 200));
  // stale-buffer fix: the LSP must see edits made AFTER its didOpen
  Sale := Llama('delphi_symbols', ['path', Vdir + '\UMain.pas'], 300);
  Check('lsp: symbols inicial (didOpen)', Sale.Contains('TFormMain'), Copy(Sale, 1, 150));
  Sale := Llama('delphi_edit', ['path', Vdir + '\UMain.pas', 'insert', 'metodo', 'inclass', 'TFormMain', 'visibility',
    'public', 'code', 'procedure Despedir;'#13#10'begin'#13#10'  Caption := ''adios'';'#13#10'end;']);
  Check('lsp: insert posterior al didOpen', Es(Sale, SK_EDIT_ESCRITO_EN_FMT), Copy(Sale, 1, 200));
  Sale := Llama('delphi_symbols', ['path', Vdir + '\UMain.pas'], 300);
  Check('lsp: symbols VE el metodo nuevo (buffer refrescado, no rancio)', Sale.Contains('Despedir'), Copy(Sale, 1, 300));
  Cierra(Srv);
end;

initialization
  Apunta('scaffold', 'scaffold battery', TScaffold);

end.
