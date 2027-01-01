unit Bat.OraculoXml;

{ E2E battery for 1.20.1 - the project XML reader against the judge the IDE
  loads. The IDE reads a .dproj with Xml.XMLDoc (xmlrtl370) over MSXML6
  (measured on bds.exe on 17-oct-2026); the server keeps its own scanner, which
  writes in place (no DOM rewrites a project file byte for byte), and MSXML is
  its oracle. tests/oraculo-xml is a console program that compiles the
  server's OWN reader (Lsp.Dproj and its decoder, by a relative search path,
  no copy) next to MSXML and compares, for every project file of a corpus,
  every element in document order: its attributes and, for a leaf, its value.

    X1  the oracle builds (delphi_build: the server's own tool)
    X2  the planted file - nesting of the same name, a CDATA with a '<', an
        element inside a comment, entities, an attribute with a line break and
        a tab, single quotes, an empty element, mixed content with a comment and
        a processing instruction - is read the same by both
    X3  MUTANT: with --crudo (the reader of before 17-oct: the text as written,
        not decoded) the same file DISAGREES - otherwise the oracle measures
        nothing
    X4  the corpus: the installation's Samples, ObjRepos, source and bin (the
        .defaultsdkpaths), the IDE's .sdk files, the repo, plus ORACULO_EXTRA
        (folders separated by ;) - every file read by the judge
    X5  0 discrepancies over the corpus

  Measured on 17-oct-2026: the reader of 7a3733d disagreed with MSXML in 3.537
  of 4.084 files (an element closed at the first closing of its name, a CDATA
  read with its <![CDATA[ in front); the core of 1.20.1, in none. And the
  planted file found what no file of the corpus had: MSXML6 keeps a tab or a
  line break written inside an attribute (only CRLF becomes LF), with
  preserveWhiteSpace and without it, though XML says they become blanks - the
  reader did what XML says, and now does what the judge does.

  De tests\python\test_oraculo_xml.py. }

interface

implementation

uses
  System.StrUtils, Bat.Ide, Bat.Maquina, System.SysUtils, System.IOUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba;

type
  TOraculoXml = class(TPrueba)
  strict private
    Bin: string;
    function Corre_(const ACarpetas: TArray<string>; ACrudo: Boolean; out ASalida: string): TArray<Integer>;
    procedure Planta(const ADonde: string);
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function TOraculoXml.SitioDelExe: string;
begin
  Result := '';
end;

{ Los numeros de su RESUMEN: ficheros, leidos y discrepancias; nil si no lo dice. }
function TOraculoXml.Corre_(const ACarpetas: TArray<string>; ACrudo: Boolean; out ASalida: string): TArray<Integer>;
begin
  ASalida := Ejecuta([Bin] + (if ACrudo then ['--crudo'] else nil) + ACarpetas, '', nil, 1800).Texto;
  var M := TRegEx.Match(ASalida, 'RESUMEN ficheros=(\d+) leidos=(\d+) discrepancias=(\d+)');
  Result := nil;
  if M.Success then
    for var I := 1 to 3 do
      Result := Result + [M.Groups[I].Value.ToInteger];
end;

{ Un .dproj con todo lo que un lector de XML propio puede leer mal. }
procedure TOraculoXml.Planta(const ADonde: string);
begin
  CreaCarpeta(ADonde);
  EscribeDos(ADonde + '\Plantado.dproj', '<?xml version="1.0" encoding="utf-8"?>'#10 +
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#10 +
    '    <!-- <PropertyGroup><DCC_ExeOutput>oculto</DCC_ExeOutput></PropertyGroup> -->'#10 +
    '    <PropertyGroup'#10'        Condition="''$(Base)''!=''''">'#10 +
    '        <DCC_ExeOutput>.\R&amp;D&#59;x</DCC_ExeOutput>'#10 +
    '        <PostBuildEvent><![CDATA[copy "a" "b"'#10'echo <hecho>]]></PostBuildEvent>'#10 +
    '        <Vacia/>'#10'        <Mixta>uno<!-- dos -->tres<?pi algo?></Mixta>'#10'    </PropertyGroup>'#10 +
    '    <ItemGroup Condition=''"$(Platform)"=="Win64"''>'#10 +
    '        <DeployFile Include=''lib&amp;uno.so'' Condition="a'#10#9'b"><RemoteDir>x\</RemoteDir></DeployFile>'#10 +
    '    </ItemGroup>'#10'    <ProjectExtensions>'#10'        <BorlandProject>'#10'            <VersionInfo>'#10 +
    '                <VersionInfo Name="MajorVer">1</VersionInfo>'#10'            </VersionInfo>'#10'        </BorlandProject>'#10 +
    '    </ProjectExtensions>'#10'</Project>'#10);
end;

procedure TOraculoXml.Mide;
var
  Errores, Salida: string;
begin
  // el oraculo se compila en una copia de los fuentes: el repo no se toca
  var Suyo := Base + '\repo';
  CopiaDelRepo(Suyo, ['src', 'vendor', 'tests/oraculo-xml']);
  var Oraculo := Suyo + '\tests\oraculo-xml\OraculoXml.dproj';
  Arranca(['DELPHI_MCP_ROOTS=' + Suyo], 600, '', '', 'oraculo');
  var Ok := Construye(Srv, Oraculo, Errores);
  Check('X1 el oraculo compila (delphi_build)', Ok, Errores);
  // donde esta la instalacion: lo dice el servidor, no se supone
  var Raiz := RaizInstalada;
  var Samples := VariableDeRsvars(Srv, 'BDSCOMMONDIR') + '\Samples';
  Cierra(Srv);
  if not Ok then
    Exit;
  Bin := ExtractFileDir(Oraculo) + '\Win64\Debug\OraculoXml.exe';
  var Plantado := Base + '\plantado';
  Planta(Plantado);
  var R := Corre_([Plantado], False, Salida);
  Check('X2 el fichero plantado: el juez y el lector dicen lo mismo', Pids(R) = '1 1 0', Cola(Salida, 1500));
  R := Corre_([Plantado], True, Salida);
  Check('X3 mutante --crudo (el lector sin decodificar): el plantado discrepa', Pids(R) = '1 1 1', Cola(Salida, 1500));
  var Carpetas := LosQue([Samples, Raiz + '\ObjRepos', Raiz + '\source', Raiz + '\bin', GetEnvironmentVariable('APPDATA') +
    '\Embarcadero\BDS\' + VersionDelIde, Repo] + GetEnvironmentVariable('ORACULO_EXTRA').Split([';']), function(const C: string): Boolean
    begin
      Result := (C.Trim <> '') and TDirectory.Exists(C);
    end);
  R := Corre_(Carpetas, False, Salida);
  var NoLee := LosQue(Lineas(Salida), function(const L: string): Boolean begin Result := L.StartsWith('NO LEE'); end);
  var Discrepa := LosQue(Lineas(Salida), function(const L: string): Boolean begin Result := L.StartsWith('DISCREPA'); end);
  Writeln('corpus: ' + string.Join('; ', Carpetas) + ' -> ' + Pids(R));
  // el suelo del corpus, contado en el disco: los .dproj de los Samples de ESTA instalacion. El oraculo lee esos y mas (sus mascaras y las
  // otras carpetas): menos que ellos es que se salto el corpus. Sin Samples no hay suelo
  var Suelo := if TDirectory.Exists(Samples) then Length(Ficheros(Samples, '*.dproj', True)) else 0;
  if Suelo = 0 then
    Writeln('NOTA: X4 sin suelo: no estan los Samples de esta instalacion (' + Samples + ')');
  Check(Format('X4 el corpus se lee entero por el juez (al menos los %d .dproj de los Samples, ninguno sin leer)', [Suelo]), (R <> nil) and
    (R[0] > 0) and (R[0] >= Suelo) and (R[0] = R[1]) and (NoLee = nil), Dice([Pids(R), Suelo, Junta(Copy(NoLee, 0, 5))]));
  Check('X5 0 discrepancias entre el lector y MSXML en el corpus', (R <> nil) and (R[2] = 0), Junta(Copy(Discrepa, 0, 10)));
end;

initialization
  Apunta('oraculo_xml', 'oraculo-xml battery', TOraculoXml, True); // compila su oraculo con ellos

end.
