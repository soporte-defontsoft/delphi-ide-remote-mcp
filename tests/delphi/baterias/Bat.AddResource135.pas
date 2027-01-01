unit Bat.AddResource135;

{ W24 de la 1.35: delphi_config add-resource / remove-resource, el Resources and Images del IDE.

  El juez es el IDE, medido el 18-dic-2026 con dos guardados de David (test-mcp-server\vivo135res y su gemela que lo
  quita): al ANADIR datos.txt, en el .dpr '($R *.dres)' y una linea en blanco tras 'program X;' y la suya; en el .dproj su
  RcItem detras de las DCCReference y un DeployFile del fichero (ProjectFile, .\) en la configuracion y la plataforma
  activas. Al QUITAR el ultimo: se van el RcItem y su DeployFile, y la linea de la directiva queda VACIA (el IDE no la
  borra). Los bloques del IDE van aqui literales.

    A1 add-resource path=datos.txt: CFG-167, el .dpr y el RcItem como los escribio el IDE (ROJO contra b3855afd: el
       comando no existe)
    A2 ...y su DeployFile, el del IDE (LocalName, Configuration, Class ProjectFile; Platform con RemoteDir .\ y Overwrite)
    A3 el build lo mete en el exe: el contenido del fichero esta dentro
    A4 otra vez: CFG-168, nada cambia
    A5 un segundo (name=Otro): su RcItem detras del primero, la directiva no se repite
    A6 nombres malos: name con espacio, value con espacio (CFG-171), name ya usado (CFG-172); nada cambia
    A7 remove-resource del segundo: CFG-169, el primero sigue y la directiva tambien
    A8 remove-resource del ultimo: se van su RcItem y su DeployFile y la linea de la directiva queda VACIA, como el IDE
    A9 otra vez: CFG-170
    A10 (ronda 7) un .dproj en LF se queda en LF tras add-resource (ROJO: su DeployFile en CRLF)
    A11 (1.38) un fichero de una subcarpeta y uno de FUERA de la carpeta del proyecto (..\): el build los mete en el exe
    A12 (1.38, con DELPHI_MCP_TEST_NETDIR, una carpeta de una unidad de red) alli cgrc no abre una ruta que sube: el
        build falla, y add-resource lo dice (CFG-179; ROJO en la 1.37: solo CFG-167, "msbuild lo compila"); el de la
        subcarpeta si se compila, y no lleva la nota

  De tests\python\test_add_resource_135.py. }

interface

implementation

uses
  System.SysUtils, Winapi.Windows, System.IOUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  NOMBRE = 'ConRecurso';
  DATOS = 'CONTENIDODEW24';
  RCITEM_IDE = '        <RcItem Include="datos.txt">'#13#10'            <ContainerId>ResourceItem</ContainerId>'#13#10' ' +
      '           <ResourceType>RCDATA</ResourceType>'#13#10'            <ResourceId>Resource_1</ResourceId>'#13#10'    ' +
      '    </RcItem>'#13#10;

type
  TAddResource135 = class(TPrueba)
  strict private
    Dproj: string;
    function Cfg(const A: array of const): string;
    function LeeUno(const F: string): string;
    function DeployfileDe(const X: string; const Local: string): string;
    function ConLosDos(const Raiz: string; const Donde: string): TArray<TArray<string>>;
  public
    procedure Mide; override;
  end;

function TAddResource135.Cfg(const A: array of const): string;
begin
  Result := Llama('delphi_config', Une(['project', Dproj], A), 120);
end;

function TAddResource135.LeeUno(const F: string): string;
begin
  Result := TalCual(F);
end;

{ El DeployFile de un LocalName en el .dproj (su bloque) o ''. }
function TAddResource135.DeployfileDe(const X: string; const Local: string): string;
begin
  var M := TRegEx.Match(X, Format('<DeployFile LocalName="%s"[^>]*>.*?</DeployFile>', [TRegEx.Escape(Local)]), [roSingleLine]);
  if M.Success then
    Result := M.Value
  else
    Result := '';
end;

{ Un proyecto en RAIZ con un recurso de una subcarpeta y otro de fuera: [(respuesta, exe)] de cada uno. }
function TAddResource135.ConLosDos(const Raiz: string; const Donde: string): TArray<TArray<string>>;
begin
  var Salen: TArray<TArray<string>> := nil;
  var Filas1: TArray<TArray<string>> := [
    ['Dentro', 'datos\dentro.txt'],
    ['Fuera', Format('..\%s_comunes\fuera.txt', [Donde])]];
  for var Fila in Filas1 do
  begin
    var N := Fila[0];
    var Trozo := Fila[1];
    var PLeido := Raiz + '\' + Donde + N;
    Llama('delphi_create', ['kind', 'project-console', 'name', N, 'dir', PLeido], 120);
    var F := ExpandFileName(PLeido + '\' + Trozo);
    CreaCarpeta(ExtractFileDir(F));
    EscribeCrudo(F, AUtf8(DATOS + N));
    var D := PLeido + '\' + N + '.dproj';
    var R := Cfg(['project', D, 'command', 'add-resource', 'path', Trozo]);
    var B := Llama('delphi_build', ['project', D], 300);
    var Exe_: string;
    if TJson.De(B)['success'].Algo then
      Exe_ := RutaReal(TJson.De(B)['output'].Txt)
    else
      Exe_ := '';
    Salen := Salen + [TArray<string>.Create(R, BoolToStr((Exe_ <> '') and Crudo(Exe_).Contains(AUtf8(DATOS + N)), True), B)];
  end;
  Result := Salen;
end;

procedure TAddResource135.Mide;
begin
  var RED := CarpetaDeRed('add_resource_135');
  Arranca(['DELPHI_MCP_ROOTS=' + string.Join(';', LosQue([Jaula, RED], function(const X: string): Boolean
begin
  Result := (X <> '');
end))], 300);
  var P := Jaula + '\' + NOMBRE;
  var DPR := P + '\' + NOMBRE + '.dpr';
  Dproj := P + '\' + NOMBRE + '.dproj';
  // los bloques del IDE (vivo135res, guardado por David el 18-dic)
  try
    var R := Llama('delphi_create', ['kind', 'project-vcl', 'name', NOMBRE, 'dir', P], 120);
    Check('(preparacion) el proyecto', not Fallo(R), Copy(R, 1, 200));
    Escribe(P + '\datos.txt', DATOS + #13#10, Ansi);
    EscribeCrudo(P + '\otro.bin', 'OTROW24'#0#1);
    var Activa := TJson.De(Cfg(['command', 'view']));
    var CfgAct := Activa['defaultConfig'];
    var PlatAct := Activa['defaultPlatform'];
    R := Cfg(['command', 'add-resource', 'path', 'datos.txt']);
    var DprLeido := LeeUno(DPR);
    var X := LeeUno(Dproj);
    Check('A1 add-resource: CFG-167, {$R *.dres} y su blanca tras la cabecera y el RcItem del IDE detras de las ' +
        'unidades (ROJO contra b3855afd: el comando no existe)', Abre(R, SN_RECURSO_ADDED_FMT) and
      DprLeido.Contains(Format('program %s;'#13#10#13#10'{$R *.dres}'#13#10#13#10, [NOMBRE])) and X.Contains(RCITEM_IDE) and
      (X.LastIndexOf('</DCCReference>') < X.IndexOf('<RcItem ')) and
      (X.IndexOf('<RcItem ') < X.IndexOf('<BuildConfiguration')),
      Dice([Copy(R, 1, 300), Copy(DprLeido, 1, 120), X.Substring(X.IndexOf('<RcItem'), 300)]));
    var Df := DeployfileDe(X, 'datos.txt');
    Check(Format('A2 ...y su DeployFile, el del IDE: ProjectFile en %s/%s, RemoteDir .\ y Overwrite, sin RemoteName',
      [CfgAct.Txt, PlatAct.Txt]), Df.Contains(Format('Configuration="%s" Class="ProjectFile"', [CfgAct.Txt])) and
      Df.Contains(Format('<Platform Name="%s">', [PlatAct.Txt])) and Df.Contains('<RemoteDir>.\</RemoteDir>') and
      Df.Contains('<Overwrite>true</Overwrite>') and not Df.Contains('RemoteName'), Df);
    var B := TJson.De(Llama('delphi_build', ['project', Dproj], 300));
    var Exe_ := RutaReal(B['output'].Txt);
    Check('A3 el build lo mete en el exe', B['success'].Si and TFile.Exists(Exe_) and Crudo(Exe_).Contains(AUtf8(DATOS)),
      Dice([B['success'].Txt, B['errors'].Txt]));
    var Antes: TArray<string> := [LeeUno(DPR), LeeUno(Dproj)];
    R := Cfg(['command', 'add-resource', 'path', 'datos.txt']);
    Check('A4 otra vez: CFG-168 y nada cambia', Abre(R, SN_RECURSO_PRESENT_FMT) and
      Iguales([LeeUno(DPR), LeeUno(Dproj)], Antes), Copy(R, 1, 200));
    R := Cfg(['command', 'add-resource', 'path', 'otro.bin', 'name', 'Otro']);
    DprLeido := LeeUno(DPR);
    X := LeeUno(Dproj);
    Check('A5 un segundo (name=Otro): su RcItem detras del primero y la directiva una sola vez',
      Abre(R, SN_RECURSO_ADDED_FMT) and (X.IndexOf('<ResourceId>Resource_1') < X.IndexOf('<ResourceId>Otro')) and
      (Veces('{$R *.dres}', DprLeido) = 1), Dice([Copy(R, 1, 200), Veces('{$R *.dres}', DprLeido)]));
    Antes := [LeeUno(DPR), LeeUno(Dproj)];
    var Malos: TArray<string> := [Cfg(['command', 'add-resource', 'path', 'otro.bin', 'name', 'mal nombre']),
      Cfg(['command', 'add-resource', 'path', 'datos.txt', 'value', 'RC DATA', 'name', 'Otra']),
      Cfg(['command', 'add-resource', 'path', 'UMain.pas', 'name', 'Resource_1'])];
    Check('A6 nombres malos: CFG-171, CFG-171, CFG-172, y nada cambia', Abre(Malos[0], SR_RECURSO_NO_ES_NOMBRE_FMT) and
      Abre(Malos[1], SR_RECURSO_NO_ES_NOMBRE_FMT) and Abre(Malos[2], SR_RECURSO_ID_USADO_FMT) and
      Iguales([LeeUno(DPR), LeeUno(Dproj)], Antes), Junta(Cada(Malos, function(M: string): string
begin
  Result := Copy(M, 1, 160);
end)));
    R := Cfg(['command', 'remove-resource', 'path', 'otro.bin']);
    DprLeido := LeeUno(DPR);
    X := LeeUno(Dproj);
    Check('A7 remove-resource del segundo: CFG-169, el primero y la directiva siguen', Abre(R, SN_RECURSO_REMOVED_FMT) and
      not X.Contains('otro.bin') and X.Contains(RCITEM_IDE) and DprLeido.Contains('{$R *.dres}'), Copy(R, 1, 200));
    R := Cfg(['command', 'remove-resource', 'path', 'datos.txt']);
    DprLeido := LeeUno(DPR);
    X := LeeUno(Dproj);
    Check('A8 remove-resource del ultimo: sin RcItem ni su DeployFile, y la linea de la directiva VACIA como la deja el IDE',
      Abre(R, SN_RECURSO_REMOVED_FMT) and not X.Contains('<RcItem') and (DeployfileDe(X, 'datos.txt') = '') and
      DprLeido.Contains(Format('program %s;'#13#10#13#10#13#10#13#10, [NOMBRE])) and not DprLeido.Contains('*.dres'),
      Dice([Copy(R, 1, 200), Copy(DprLeido, 1, 80)]));
    R := Cfg(['command', 'remove-resource', 'path', 'datos.txt']);
    Check('A9 otra vez: CFG-170', Abre(R, SN_RECURSO_ABSENT_FMT), Copy(R, 1, 200));
    // A10 (ronda 7, revisor del paisaje B): un .dproj en LF se queda en LF (su DeployFile se compone en CRLF y se guardaba sin
    // el salto del fichero)
    var P2 := Jaula + '\EnLf';
    R := Llama('delphi_create', ['kind', 'project-vcl', 'name', 'EnLf', 'dir', P2], 120);
    var D2 := P2 + '\EnLf.dproj';
    X := LeeUno(D2);
    EscribeCrudo(D2, #$EF#$BB#$BF + AUtf8(X.Replace(#13#10, #10)));
    Escribe(P2 + '\datos.txt', DATOS + #13#10, Ansi);
    R := Cfg(['project', D2, 'command', 'add-resource', 'path', 'datos.txt']);
    X := LeeUno(D2);
    Check('A10 un .dproj en LF se queda en LF tras add-resource (ROJO: el bloque del DeployFile en CRLF)',
      Abre(R, SN_RECURSO_ADDED_FMT) and not X.Contains(#13#10) and (DeployfileDe(X, 'datos.txt') <> ''),
      Dice([Copy(R, 1, 200), Veces(#13#10, X)]));
    var Locales := ConLosDos(Jaula, 'local');
    Check('A11 un fichero de una subcarpeta y uno de fuera (..\): los dos en el exe, sin nota', (Locales[0][1] = 'True') and
      (Locales[1][1] = 'True') and not Es(Locales[0][0] + Locales[1][0], SN_RECURSO_FUERA_POR_LA_RED_FMT),
      Dice([Copy(Locales[0][0], 1, 200), Copy(Locales[1][0], 1, 200), Copy(Locales[1][2], 1, 300)]));
    if RED <> '' then
    begin
      var PorRed := ConLosDos(RED, 'red');
      Check('A12 por la red, el de la subcarpeta se compila y no lleva la nota', (PorRed[0][1] = 'True') and
        not Es(PorRed[0][0], SN_RECURSO_FUERA_POR_LA_RED_FMT), Dice([Cola(PorRed[0][0], 300), Copy(PorRed[0][2], 1, 300)]));
      Check('A12 ...y el de fuera no se compila, y add-resource lo dice (ROJO en la 1.37)', (PorRed[1][1] <> 'True') and
        Es(PorRed[1][0], SN_RECURSO_FUERA_POR_LA_RED_FMT), Dice([Cola(PorRed[1][0], 400), Copy(PorRed[1][2], 1, 400)]));
    end
    else
      Writeln('NOTA: sin DELPHI_MCP_TEST_NETDIR no se mide el recurso por la red (A12)');
  finally
    Cierra(Srv);
  end;
end;

initialization
  Apunta('add_resource_135', '1.35 (W24): add-resource y remove-resource, como Resources and Images del IDE', TAddResource135);

end.
