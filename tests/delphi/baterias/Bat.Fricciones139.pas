unit Bat.Fricciones139;

{ Cuatro fricciones pequenas de los informes de los agentes (E7, E10, E11 y E15 de la 1.39).

    P1 la posicion que da delphi_search para "&Type" vale en definition, references y en el preview de un rename
       (ROJO con la 1.38: LSP-029 y LSP-030; una columna mas alla, si)
    P2 ...y contesta lo mismo que la de "Type"
    P3 un USO de un nombre escapado no lo resuelve el motor, ni en el nombre, y la respuesta lo dice entre lo que no contesta
    P4 hover no contesta ni donde se declara, y lo dice (ROJO con la r4: decia que ahi si; completo de la 1.39)
    D1 delphi_build de un paquete dice donde dejo su .dcp, y esta alli (ROJO con la 1.38)
    D2 ...tambien cuando va en otra carpeta que el .bpl
    D3 un programa no lo dice
    D4 con una carpeta para Debug y otra para Release, la de ESE build, con los dos .dcp ya en su sitio (ROJO con la candidata
       r1 de la 1.39: tras compilar Release contestaba el de Debug; segundo lector)
    R1 un rename de &Type a Clase deja Clase, y no &Clase, en la declaracion y en dos usos de una linea, y compila (ROJO con
       la r3 de la 1.39: Mistral 5 Nano, en su encargo dirigido)
    V1 set-property VerInfo_AutoIncVersion=true con platform y config deja en ese grupo las dos claves con que msbuild cuenta
       (VerInfo_Build y VerInfo_Keys), desde la version que lleva, y lo dice
    V2 ...y es verdad en el BINARIO: 1.2.3.45 y despues 1.2.3.46 (ROJO con la r3: avisaba, y lo que mandaba poner subia el
       contador y dejaba el binario siempre igual; esta bateria miraba el contador)
    V3 con su VerInfo_Build puesto antes, cuenta desde el, tambien en el binario (ROJO con la r3)
    V4 un proyecto nuevo: 1.0.0.0 y despues 1.0.0.1
    V5 sin platform ni config no escribe en el grupo de ningun build: dice que se repita con ellos
    V6 set-version despues: cuenta desde la nueva
    V7 un grupo con su VerInfo_Keys y sin VerInfo_Build (el proyecto del informe, y 8 de los 46 reales que pueden bajar)
    V8 sin platform ni config, los builds que bajarian se nombran aunque el de por defecto ya cuente
    V9 el binario que no lleva la version lo dice (V7 a V9, segundo lector de la r5)
    L1 una unidad que ningun proyecto alcanza se niega en diagnostics, como dice ahora su descripcion

  De tests\python\test_fricciones_139.py. }

interface

implementation

uses
  System.SysUtils, System.JSON, System.IOUtils, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TFricciones139 = class(TPrueba)
  strict private
    L: Integer;
    U: string;
    procedure Crea(out ASale1: string; out ASale2: string; const Kind: string; const Nombre: string);
    function Pon_(const Dproj: string; const Nombre: string; const Valor: string; const Kw: array of const): string;
    procedure Compila(out ASale1: string; out ASale2: TJson; const Dproj: string; const Kw: array of const);
    function Suyo(const Dproj: string; const Nombre: string; const Grupo: string): string;
    function Pregunta(const Tool: string; Col: Integer; Mas_: TJson): string;
    function Limpia(const T: string): string;
    function DosBuilds(const Dproj: string): TArray<string>;
    procedure DelGrupo(out ASale1: string; out ASale2: string; const Dproj: string; const Cfg: string = 'Cfg_2_Win64');
    function DelGrupoTodo(const Dproj: string; const Cfg: string = 'Cfg_2_Win64'): TArray<string>;
  public
    procedure Mide; override;
  end;

procedure TFricciones139.Crea(out ASale1: string; out ASale2: string; const Kind: string; const Nombre: string);
begin
  var R := Llama('delphi_create', ['kind', Kind, 'name', Nombre, 'dir', Jaula + '\' + Nombre]);
  ASale1 := Jaula + '\' + Nombre + '\' + Nombre + '.dproj';
  ASale2 := R;
end;

function TFricciones139.Pon_(const Dproj: string; const Nombre: string; const Valor: string; const Kw: array of const): string;
begin
  Result := Llama('delphi_config', Une(['command', 'set-property', 'project', Dproj, 'name', Nombre, 'value', Valor], Kw));
end;

procedure TFricciones139.Compila(out ASale1: string; out ASale2: TJson; const Dproj: string; const Kw: array of const);
begin
  var R := Llama('delphi_build', Une(['project', Dproj, 'platform', 'Win64', 'config', 'Release'], Kw));
  ASale1 := R;
  ASale2 := TJson.De(R);
end;

{ El valor de esa propiedad en el PropertyGroup con esa Condition ('' si no esta). }
function TFricciones139.Suyo(const Dproj: string; const Nombre: string; const Grupo: string): string;
begin
  var Xml := TalCual(Dproj);
  var V: string := '';
  for var M in TRegEx.Matches(Xml, '<PropertyGroup Condition="''\$\(([^)]+)\)''!=''''">(.*?)</PropertyGroup>', [roSingleLine]) do
  begin
    if M.Groups[1].Value = Grupo then
    begin
      for var WLeido in Todas(M.Groups[2].Value, Format('<%s>([^<]*)</%s>', [Nombre, Nombre])) do
        V := WLeido;
    end;
  end;
  Result := V;
end;

function TFricciones139.Pregunta(const Tool: string; Col: Integer; Mas_: TJson): string;
begin
  Result := Llama(Tool, Con(Dic(['path', U, 'line', L, 'character', Col]), Mas_));
end;

function TFricciones139.Limpia(const T: string): string;
begin
  Result := TRegEx.Replace(T, '"(durationMs|ms|seconds)":[\d.]+', '');
end;

{ La version de los binarios de dos builds seguidos de Release. }
function TFricciones139.DosBuilds(const Dproj: string): TArray<string>;
begin
  var V: TArray<string> := nil;
  for var X := 0 to 1 do
  begin
    var R: string;
    var J: TJson;
    Compila(R, J, Dproj, []);
    V := V + [(if Compilo(R) then VersionDelExe(RutaReal(IfThen(J['output'].Algo, J['output'].Txt, ''))) else Copy(R, 1, 300))];
  end;
  Result := V;
end;

procedure TFricciones139.DelGrupo(out ASale1: string; out ASale2: string; const Dproj: string; const Cfg: string = 'Cfg_2_Win64');
begin
  var M := TRegEx.Match(Suyo(Dproj, 'VerInfo_Keys', Cfg), 'FileVersion=([\d.]*)');
  ASale1 := Suyo(Dproj, 'VerInfo_Build', Cfg);
  ASale2 := (if M.Success then M.Groups[1].Value else '');
end;

function TFricciones139.DelGrupoTodo(const Dproj: string; const Cfg: string = 'Cfg_2_Win64'): TArray<string>;
begin
  var V1: string;
  var V2: string;
  DelGrupo(V1, V2, Dproj, Cfg);
  Result := [V1, V2];
end;

procedure TFricciones139.Mide;
var
  C: string;
begin
  Arranca([], 240);
  // P: la posicion de un nombre escapado
  var P: string;
  var R: string;
  Crea(P, R, 'project-console', 'Escapado');
  U := Jaula + '\Escapado\UEsc.pas';
  Llama('delphi_create', ['kind', 'unit', 'name', 'UEsc', 'project', P, 'content',
    'unit UEsc;'#13#10#13#10'interface'#13#10#13#10'type'#13#10'  TCosa = class'#13#10'    &Type: Integer;'#13#10'    ' +
        'procedure Pinta;'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10'procedure ' +
        'TCosa.Pinta;'#13#10'begin'#13#10'  &Type := &Type + 1;'#13#10'end;'#13#10#13#10'end.'#13#10]);
  var J := TJson.De(Llama('delphi_search', ['root', U, 'query', '&Type']));
  var Hits := Dentro(Dentro(J['folders'].Lista, 'files'), 'hits');
  Check('fixture: search da la posicion del &', (Length(Hits) >= 2) and
    (Lineas(TalCual(U))[Hits[0]['line0'].Num].Substring(Hits[0]['character0'].Num, 1) = '&'), Copy(J.Txt, 1, 300));
  // donde se declara: lo unico que el motor resuelve de un nombre escapado (P3)
  L := Hits[0]['line0'].Num;
  var C1 := Hits[0]['character0'].Num;
  var EnElAnd := True;
  var LoMismo := True;
  var Dichas := '';
  for var Tool in ['delphi_definition', 'delphi_hover', 'delphi_references', 'delphi_rename_symbol'] do
  begin
    var Suyos := (if Tool = 'delphi_rename_symbol' then Dic(['newname', 'Clase', 'mode', 'preview']) else Dic([]));
    var A := Pregunta(Tool, C1, Suyos);
    var B := Pregunta(Tool, C1 + 1, Suyos);
    Dichas := Dichas + Tool + ': ' + Copy(A, 1, 200) + ' || ' + Copy(B, 1, 200) + ' | ';
    if Tool <> 'delphi_hover' then
      EnElAnd := EnElAnd and not Fallo(A) and not Es(A, SR_LSP_NO_IDENTIFIER) and not Es(A, SN_LSP_NULL_NOTE);
    LoMismo := LoMismo and (Limpia(A) = Limpia(B));
  end;
  Check('P1 en el & contestan (ROJO con la 1.38: LSP-029 y LSP-030); hover no, ni en el nombre: es del motor', EnElAnd, Dichas);
  Check('P2 ...lo mismo que en el nombre', LoMismo, Dichas);
  R := Pregunta('delphi_hover', C1 + 1, Dic([]));
  Check('P4 hover no contesta ni donde se declara, y lo dice', Es(R, SN_LSP_NULL_NOTE) and
    R.Contains('and delphi_hover not even there'), Cola(R, 400));
  L := Hits[1]['line0'].Num;
  var C2 := Hits[1]['character0'].Num;
  var Uso := Cada(['delphi_definition', 'delphi_references'], function(T: string): string
begin
  Result := Pregunta(T, C2 + 1, Dic([]));
end);
  Check('P3 un uso no lo resuelve el motor, y se dice', Todos(Uso, function(const R: string): Boolean
begin
  Result := R.Contains('a use of a name written with &');
end), Junta(Cada(Uso, function(R: string): string
begin
  Result := Cola(R, 300);
end)));
  // R: ...y su rename, escrito
  R := Llama('delphi_rename_symbol', ['path', U, 'line', Hits[0]['line0'].Num, 'character', C1, 'newname',
    'Clase', 'mode', 'apply']);
  var Queda := TalCual(U);
  var R2: string;
  Compila(R2, J, P, []);
  Check('R1 &Type a Clase deja Clase, sin el &, tambien dos veces en una linea, y compila (ROJO con la r3)',
    Queda.Contains('    Clase: Integer;') and Queda.Contains('  Clase := Clase + 1;') and Compilo(R2),
    Dice([Queda, Cola(R, 600), Copy(R2, 1, 300)]));
  // D: el .dcp de un paquete
  var PK: string;
  Crea(PK, R, 'project-package', 'Paquete');
  Compila(R, J, PK, []);
  var Dcp := RutaReal(IfThen(J['dcp'].Algo, J['dcp'].Txt, ''));
  Check('D1 el build de un paquete dice donde esta su .dcp, y esta alli (ROJO con la 1.38)', Compilo(R) and
    Dcp.ToLower.EndsWith('paquete.dcp') and TFile.Exists(Dcp), Copy(R, 1, 500));
  var Otra := Jaula + '\Paquete\dcps';
  var R0 := Pon_(PK, 'DCC_DcpOutput', '.\dcps', []);
  Compila(R, J, PK, []);
  Dcp := RutaReal(IfThen(J['dcp'].Algo, J['dcp'].Txt, ''));
  Check('D2 ...tambien en otra carpeta que el .bpl', Compilo(R) and TFile.Exists(Dcp) and
    MismaCarpeta(ExtractFileDir(Dcp), Otra) and not MismaCarpeta(ExtractFileDir(RutaReal(IfThen(J['output'].Algo,
    J['output'].Txt, ''))), Otra), Dice([Copy(R, 1, 500), Copy(R0, 1, 200)]));
  Compila(R, J, P, []);
  Check('D3 un programa no lo dice', Compilo(R) and not J.Trae('dcp') and J['output'].Algo, Copy(R, 1, 300));
  var DOS: string;
  Crea(DOS, R, 'project-package', 'DosCarpetas');
  var Suya := '';
  for C in ['Debug', 'Release'] do
    Pon_(DOS, 'DCC_DcpOutput', '.\dcp' + C, ['platform', 'Win64', 'config', C]);
  for C in ['Debug', 'Release', 'Debug'] do
  begin
    Compila(R, J, DOS, ['config', C]);
    Suya := Suya + (if Compilo(R) then ExtractFileName(ExtractFileDir(RutaReal(J['dcp'].Txt))) else Copy(R, 1, 300)) + ' ';
  end;
  Check('D4 con una carpeta por configuracion, la de ese build (ROJO con la r1)',
    Suya = 'dcpDebug dcpRelease dcpDebug ', Suya);
  // V: el autoincremento. El juez es el binario: el contador del .dproj puede subir y el no moverse
  var Siembra := TrozoDeFormato(SF_CFG_AUTOINC_SIEMBRA_FMT, 0);
  var Otro := TrozoDeFormato(SF_CFG_AUTOINC_SIN_GRUPO_FMT, 0);
  var SINElla := SF_CFG_AUTOINC_NO_INCLUIDA.Trim;
  var V_2: string;
  Crea(V_2, R, 'project-vcl', 'Version');
  R0 := Llama('delphi_config', ['command', 'set-version', 'project', V_2, 'version', '1.2.3.45', 'include', True]);
  R := Pon_(V_2, 'VerInfo_AutoIncVersion', 'true', []);
  Check('V5 sin platform ni config: que se repita con ellos, y en el grupo de ningun build se escribe nada',
    R.Contains(Otro) and R.Contains('Win64 Release (1.2.3.45)') and not R.Contains(Siembra) and
    Iguales(DelGrupoTodo(V_2, 'Cfg_1_Win64') + DelGrupoTodo(V_2, 'Cfg_2_Win64'), ['', '', '', '']), Dice([R, R0]));
  R := Pon_(V_2, 'VerInfo_AutoIncVersion', 'true', ['platform', 'Win64', 'config', 'Release']);
  Check('V1 con ellos, las dos claves con que cuenta msbuild en ese grupo, desde la version que lleva, y se dice',
    R.Contains(Siembra) and R.Contains('1.2.3.45') and Iguales(DelGrupoTodo(V_2), ['45', '1.2.3.45']) and
    Iguales(DelGrupoTodo(V_2, 'Cfg_1_Win64'), ['', '']), Dice([R, Junta(DelGrupoTodo(V_2))]));
  var V := DosBuilds(V_2);
  Check('V2 ...y es verdad en el binario (ROJO con la r3)', Iguales(V, ['1.2.3.45', '1.2.3.46']),
    Dice([Junta(V), Junta(DelGrupoTodo(V_2))]));
  Llama('delphi_config', ['command', 'set-version', 'project', V_2, 'version', '2.0.0.10']);
  V := DosBuilds(V_2);
  Check('V6 set-version despues: cuenta desde la nueva', Iguales(V, ['2.0.0.10', '2.0.0.11']),
    Dice([Junta(V), Junta(DelGrupoTodo(V_2))]));
  var W: string;
  Crea(W, R, 'project-vcl', 'Sembrada');
  Llama('delphi_config', ['command', 'set-version', 'project', W, 'version', '1.0.0.7', 'include', True]);
  Pon_(W, 'VerInfo_Build', '41', ['platform', 'Win64', 'config', 'Release']);
  R := Pon_(W, 'VerInfo_AutoIncVersion', 'true', ['platform', 'Win64', 'config', 'Release']);
  V := DosBuilds(W);
  Check('V3 con su VerInfo_Build puesto antes, desde el, tambien en el binario (ROJO con la r3)', R.Contains('1.0.0.41') and
    Iguales(V, ['1.0.0.41', '1.0.0.42']), Dice([R, Junta(V), Junta(DelGrupoTodo(W))]));
  var N: string;
  Crea(N, R, 'project-vcl', 'Nueva');
  Llama('delphi_config', ['command', 'set-version', 'project', N, 'version', '1.0.0.0', 'include', True]);
  R := Pon_(N, 'VerInfo_AutoIncVersion', 'true', ['platform', 'Win64', 'config', 'Release']);
  V := DosBuilds(N);
  Check('V4 un proyecto nuevo, desde 1.0.0.0', Es(R, SN_CFG_PROPERTY_PUESTA_FMT) and Iguales(V, ['1.0.0.0', '1.0.0.1']),
    Dice([R, Junta(V)]));
  var I: string;
  Crea(I, R, 'project-vcl', 'DelInforme');
  Llama('delphi_config', ['command', 'set-version', 'project', I, 'version', '2.98.0.3', 'include', True]);
  Pon_(I, 'VerInfo_Keys', 'CompanyName=;FileVersion=2.98.0.10;ProductVersion=2.98', ['platform', 'Win64', 'config', 'Release']);
  R := Pon_(I, 'VerInfo_AutoIncVersion', 'true', ['platform', 'Win64', 'config', 'Release']);
  V := DosBuilds(I);
  Check('V7 un grupo con sus claves y sin contador, como el del informe (ROJO con la r5)', R.Contains('2.98.0.10') and
    Iguales(V, ['2.98.0.10', '2.98.0.11']), Dice([R, Junta(V), Junta(DelGrupoTodo(I))]));
  Pon_(I, 'VerInfo_AutoIncVersion', 'true', ['platform', 'Win64', 'config', 'Debug']);
  R := Pon_(I, 'VerInfo_AutoIncVersion', 'true', []);
  Check('V8 sin platform ni config, nombra los builds que bajarian aunque el de por defecto ya cuente (ROJO con la r5)',
    R.Contains(Otro) and R.Contains('Win32 Release (2.98.0.3)') and not R.Substring(R.IndexOf(Otro)).Contains('Win64'), R);
  R0 := Pon_(I, 'VerInfo_AutoIncVersion', 'true', ['platform', 'Win32', 'config', 'Release']);
  R := Pon_(P, 'VerInfo_AutoIncVersion', 'true', ['platform', 'Win64', 'config', 'Release']);
  Check('V9 un binario que no lleva la version (una consola recien creada): lo dice; el que la lleva, no (ROJO con la r5)',
    R.Contains(SINElla) and R0.Contains(Siembra) and not R0.Contains(SINElla), Dice([R, R0]));
  // L: una unidad sin proyecto
  var Suelta := Base + '\jail\suelta';
  Llama('delphi_create', ['kind', 'unit', 'name', 'USola', 'dir', Suelta]);
  R := Llama('delphi_diagnostics', ['path', Suelta + '\USola.pas']);
  Check('L1 una unidad que ningun proyecto alcanza se niega en diagnostics', Es(R, SR_LSP_LINT_SIN_AJUSTES_FMT),
    Copy(R, 1, 300));
end;

initialization
  Apunta('fricciones_139', 'fricciones de los informes (1.39)', TFricciones139);

end.
