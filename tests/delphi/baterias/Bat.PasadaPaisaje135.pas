unit Bat.PasadaPaisaje135;

{ 1.35: los FIX de la pasada del paisaje que no tienen bateria propia, cada uno con su roja.

  La pasada (censo de composiciones repetidas, revisores por familias sobre todo src y uno calibrado)
  dejo la lista del vault projects/lsp-mcp-server/decisions/cierre-1-35-0.md. Los que tocaban una
  bateria que ya los recorria llevan su check alli (test_set_clase_135 K14/K15, test_campo_otra_clase_135
  F5...); estos no tenian ninguna.

    T1 (B5) un componente con su TabOrder escrito DOS veces (a mano: el lector se queda con la ultima)
       llevado a otro padre: el juez del orden se preguntaba sin la ULTIMA linea y leia la primera, la
       vieja, lo ponia el primero y renumeraba a sus hermanos (Boton2 al 0, Boton1 al 1), y la primera
       linea se quedaba en el fichero con el 0. Ahora el juez sin ninguna (DeleteProp, todas las veces
       que esta) y el numero en cada una (SetProp, la regla de set): el ultimo de su tabulador nuevo,
       como uno sin duplicado (ROJO contra 33a25b86)
    T2 (C4) un .dproj con un MainSource por configuracion (escrito a mano: ni el IDE ni delphi_config lo
       escriben): delphi_test juzgaba el PRIMERO del fichero y msbuild compilaba el de la config. Base Cn.dpr
       (no es un test), Release Tc.dpr (DUnitX): en Debug dice que no es un test (guarda); en Release corre
       el test (ROJO contra 3a30e53c: decia que Cn.dpr no era un test)
    T3 (P12) un fichero bajo una carpeta con enye, nombrado primero con la enye en mayuscula y despues en
       minuscula: delphi_diagnostics daba 0 errores la segunda vez. MEDIDO en la 1.34.0 publicada: E2003 con
       la primera, 0 errores con la otra y con la del disco. LA CAUSA, medida: arreglar solo la comparacion
       de uris (SameText solo pliega ASCII) la dejaba en rojo; dandole al motor la grafia del disco
       (GrafiaDelDisco en PathToUri y en la sesion), verde: DelphiLSP toma el mismo fichero en otra caja no
       ASCII por OTRO documento, fuera de su proyecto, y su lint sale vacio (ROJO contra 3a30e53c)

  De tests\python\test_pasada_paisaje_135.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TPasadaPaisaje135 = class(TPrueba)
  strict private
    function D(const Kw: array of const): string;
    procedure Diag(out ASale1: TJson; out ASale2: string; const Ruta: string);
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TPasadaPaisaje135.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TPasadaPaisaje135.D(const Kw: array of const): string;
begin
  Result := Llama('delphi_designer', Kw, 300);
end;

procedure TPasadaPaisaje135.Diag(out ASale1: TJson; out ASale2: string; const Ruta: string);
var
  J: TJson;
  R: string;
begin
  for var X_2 := 0 to 7 do
  begin
    R := Llama('delphi_diagnostics', ['path', Ruta], 300);
    J := TJson.De(R);
    if J['status'].Txt <> 'in-progress' then
      Break;
  end;
  ASale1 := J;
  ASale2 := R;
end;

{ La primera linea, desde ADesde, que empieza por eso. }
function DesdeDonde(const A: TArray<string>; ADesde: Integer; const AEmpieza: string): Integer;
begin
  for var I := ADesde to High(A) do
    if A[I].Trim.StartsWith(AEmpieza) then
      Exit(I);
  raise EBateria.Create('ninguna linea empieza por ' + AEmpieza);
end;

procedure TPasadaPaisaje135.Mide;
begin
  var VCL := Jaula + '\vcl';
  CreaCarpeta(VCL);
  var SRV_ := Base + '\srv';
  Arranca(['DELPHI_MCP_ALLOW_TESTS=1'], 600);
  for var Fw in ['vcl', 'fmx'] do
  begin
    var RLeido := EsperaTabla(Srv, Fw);
    Check(Format('fixture: tabla del disenador %s lista', [Fw]), TablaLista(RLeido), Copy(RLeido, 1, 200));
  end;
  Llama('delphi_create', ['kind', 'project-vcl', 'name', 'Pp', 'dir', VCL]);
  var F := Ficheros(VCL, '*.dfm')[0];
  var R := D(['command', 'insert', 'path', F, 'items',
    Lista([Obj(['classname', 'TPanel', 'component', 'Panel1', 'props', 'Left=8;Top=8;Width=300;Height=120']),
    Obj(['classname', 'TButton', 'component', 'Boton1', 'parent', 'Panel1', 'props', 'Left=8;Top=8']),
    Obj(['classname', 'TButton', 'component', 'Boton2', 'parent', 'Panel1', 'props', 'Left=8;Top=40']),
    Obj(['classname', 'TEdit', 'component', 'Entrada', 'props', 'Left=8;Top=200'])])]);
  var ElTexto := TalCual(F);
  Check('fixture: un panel con dos botones y un edit fuera', not Fallo(R) and ElTexto.Contains('object Entrada: TEdit'),
    Copy(R, 1, 300));
  // T1 (B5)
  var LasLineas := ElTexto.Split([#13#10]);
  var Desde := IndicesDe(LasLineas, function(const L: string): Boolean
begin
  Result := L.Contains('object Entrada: TEdit');
end)[0];
  var NTab := DesdeDonde(LasLineas, Desde, 'TabOrder = ');
  var LineaTab := LasLineas[NTab];
  // (atline: la misma linea esta en Boton2, otra sangria)
  R := Llama('delphi_edit', ['path', F, 'old', LineaTab, 'atline', NTab + 1, 'new',
    LineaTab.Replace(LineaTab.Trim, 'TabOrder = 0') + #13#10 + LineaTab], 300);
  Check('fixture T1: Entrada con su TabOrder escrito dos veces (la primera, 0)', (Veces('TabOrder = 0', TalCual(F)) >= 2) and
    not Fallo(R), Copy(R, 1, 300));
  R := D(['command', 'set', 'path', F, 'component', 'Entrada', 'parent', 'Panel1']);
  var J := TJson.De(R);
  var Despues := TalCual(F);
  var Entrada := Despues.Substring(Despues.IndexOf('object Entrada: TEdit'));
  Entrada := Copy(Entrada, 1, Entrada.IndexOf(#13#10'    end'));
  Check('T1 (B5) llevado a Panel1 con su TabOrder dos veces: el ultimo de su tabulador nuevo (2) en sus DOS lineas, ' +
      'como set (el lector se queda con la ultima y el IDE las guarda iguales) - y sin tocar a sus hermanos: el juez, ' +
      'preguntado sin la ultima, leia la primera (0) y movia Boton2 al 0 y Boton1 al 1 (ROJO contra 33a25b86)',
    (J['moved'].Txt = 'Entrada') and (J['tabOrder'].Num = 2) and (Veces('TabOrder = 2', Entrada) = 2) and
    not Entrada.Contains('TabOrder = 0') and not Alguno(J['othersWritten'].Textos, function(const X: string): Boolean
begin
  Result := X.Contains('TabOrder');
end), Dice([Copy(R, 1, 700), Entrada]));
  // T2 (C4)
  var C4 := Jaula + '\c4';
  R := Llama('delphi_create', ['kind', 'project-test', 'name', 'Tc', 'dir', C4]);
  var Dproj := C4 + '\Tc.dproj';
  EscribeCrudo(C4 + '\Cn.dpr', 'program Cn;'#13#10#13#10'{$APPTYPE CONSOLE}'#13#10#13#10'begin'#13#10'end.'#13#10);
  var X := Crudo(Dproj);
  // la base compila Cn.dpr (un programa que no es un test) y Release, Tc.dpr (el test): un .dproj escrito a mano por una
  // persona (ni el IDE ni delphi_config ponen un MainSource por configuracion)
  var Cabecera := '<PropertyGroup Condition="''$(Cfg_2)''!=''''">';
  var Hay := X.Contains('<MainSource>Tc.dpr</MainSource>') and X.Contains(Cabecera);
  X := StringReplace(X, '<MainSource>Tc.dpr</MainSource>', '<MainSource>Cn.dpr</MainSource>', []);
  X := StringReplace(X, Cabecera, Cabecera + #13#10'        <MainSource>Tc.dpr</MainSource>', []);
  EscribeCrudo(Dproj, X);
  Check('fixture T2: un test DUnitX cuyo .dproj compila Cn.dpr en la base y Tc.dpr en Release', Hay and not Fallo(R),
    Copy(R, 1, 300));
  R := Llama('delphi_test', ['command', 'run', 'project', Dproj, 'config', 'Debug'], 600);
  Check('T2 (guarda) en Debug la fuente es Cn.dpr, que no es un test: TEST lo dice', Fallo(R) and
    Es(R, SR_TEST_NOTATEST_FMT) and R.Contains('Cn.dpr'), Copy(R, 1, 300));
  R := Llama('delphi_test', ['command', 'run', 'project', Dproj, 'config', 'Release'], 600);
  J := TJson.De(R);
  Check('T2 (C4) en Release la fuente es la que msbuild compila en Release, Tc.dpr: corre su test (ROJO contra ' +
      '3a30e53c: juzgaba el primer MainSource del .dproj, Cn.dpr, y decia que no era un test)', not Fallo(R) and
    (J['framework'].Txt = 'DUnitX') and (J['config'].Txt = 'Release'), Copy(R, 1, 500));
  // T3 (P12): la carpeta con una letra no ASCII, nombrada en dos cajas
  var P12 := Jaula + '\Ñandú';
  R := Llama('delphi_create', ['kind', 'project-console', 'name', 'Pn', 'dir', P12]);
  var Dpr := P12 + '\Pn.dpr';
  var R2 := Llama('delphi_edit', ['path', Dpr, 'old', '    Writeln(''Pn running'');', 'new',
    '    Writeln(''Pn running'');'#13#10'    NoExisteEsto := 1;'], 300);
  Check('fixture T3: un programa con un E2003 bajo una carpeta con enye', not Fallo(R) and not Fallo(R2),
    Dice([Copy(R, 1, 200), Copy(R2, 1, 200)]));
  var J1: TJson;
  var R1: string;
  Diag(J1, R1, Jaula + '\ÑANDÚ\Pn.dpr');
  Check('fixture T3: nombrado con la enye en MAYUSCULA, el motor da su E2003', J1['errors'].Num = 1, Copy(R1, 1, 300));
  var J2: TJson;
  Diag(J2, R2, Jaula + '\ñandú\Pn.dpr');
  Check('T3 (P12) el MISMO fichero nombrado con la enye en minuscula: su E2003 tambien (ROJO contra 3a30e53c y la ' +
      '1.34.0: 0 errores, el motor lo tomaba por otro documento fuera de su proyecto)', J2['errors'].Num = 1, Copy(R2, 1, 300));
end;

initialization
  Apunta('pasada_paisaje_135', '1.35: los FIX de la pasada del paisaje sin bateria propia', TPasadaPaisaje135);

end.
