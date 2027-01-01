unit Bat.Revision4Seguridad135;

{ 1.35, cuarta revision (17-dic-2026): lo que los revisores encontraron en los arreglos de la tercera, cada punto
  medido antes con una sonda inerte contra el build anterior (ROJO alli: la marca se escribia o dcc abria el de fuera).

    R1 (4S1) TreatAsLocalProperty="PreBuildEvent" en la raiz del .dproj: el proyecto pisaba el /p:PreBuildEvent= del
       servidor y su evento corria con la cuenta del servicio. Ahora BUILD-017 nombrando el atributo, y no corre;
       guarda: el mismo evento SIN el atributo compila y no corre (el servidor lo vacia, como siempre)
    R2 (4S2) un ($I a.txt) que no esta junto a la unidad, en dos carpetas del search path: la de la config se antepone
       ('..\j2;$(DCC_UnitSearchPath)', como lo escribe el IDE) y dcc abre la de j2, con ($I C:\Windows\win.ini); el
       servidor juzgaba la de j1. Ahora BUILD-028; guardas: con las dos limpias compila, y un ($I foo) sin extension
       abre foo.pas (dcc le pone .pas: medido)
    R3 (4S3) el remoto se llama 'Origin' y branch.main.pushRemote = 'origin': git lo toma por la RUTA ./origin (un repo
       con hook). Ahora GIT-101 y el hook no corre (control: git a pelo lo corre)
    R4 (4S4) el remoto es una carpeta LLANA dentro de un repo limpio y al lado hay '<carpeta>.git' con
       core.alternateRefsCommand: el servidor juzgaba el de arriba y el push aterrizaba en el de al lado y corria su
       comando. Ahora GIT-104 y no corre (control: git a pelo lo corre y aterriza alli)

  Y la quinta revision (sobre los arreglos de la cuarta), medido igual:
    R5 (5S2) un <IncludePath>..\j2;$(IncludePath)</IncludePath> DETRAS de los Import redefine la ruta de includes
       de dcc: abria el a.txt de j2, con win.ini. Ahora BUILD-028
    R6 (5S3) un .targets importado que declara encoding="utf-7" ('<' escrito +ADw-): el escaneo no le veia elementos
       y msbuild corria su InitialTargets. Ahora BUILD-017 nombrando el encoding, y no corre
    R7 (5S4) un remoto a la antigua ($GIT_DIR/remotes/origin), que ni la config ni 'git remote' listan: un push sin
       remoto iba alli y corria su hook. Ahora GIT-105 y no corre (control: git a pelo lo corre)

  Y la sexta:
    R8 un .targets importado con BOM UTF-16, encoding="utf-8" y el cuerpo en UTF-8: el escaneo lo leia en UTF-16 (sin
       elementos) y msbuild en UTF-8, y corria su InitialTargets. Ahora BUILD-017 (sin raiz <Project>) y no corre
    R9 <BDSUSERDIR> redefinida en el proyecto: dcc buscaba el ($I) en su Imports\<plataforma> (win.ini). BUILD-019
    R10 <LANGDIR></LANGDIR> + <DCC_TranslatedLibraryPath>: lo mismo por la ruta traducida. BUILD-019

  De tests\python\test_revision4_seguridad_135.py. }

interface

implementation

uses
  System.SysUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TRevision4Seguridad135 = class(TPrueba)
  strict private
    W: string;
    procedure Guarda(const Ruta: string; const ElTexto: string; const Nl: string = #13#10);
    procedure Git(out ASale1: Integer; out ASale2: string; const A: TArray<string>; const Cwd: string = '');
    procedure Consola(out ASale1: string; out ASale2: string; out ASale3: string; const Nombre: string);
    procedure Retoca(const Dproj: string; const Atributo: string = ''; const Grupo: string = '');
    procedure Build(out ASale1: string; out ASale2: Boolean; const P: string);
    procedure ConUnidad(const D: string; const P: string; const Cuerpo: string);
    procedure RepoR3(out ASale1: string; out ASale2: string; const Nombre: string);
    procedure RepoR4(out ASale1: string; out ASale2: string; out ASale3: string; const Nombre: string);
    function Aterrizo(const Falso: string): Boolean;
    procedure RepoR7(out ASale1: string; out ASale2: string; const Nombre: string);
  public
    procedure Mide; override;
  end;

procedure TRevision4Seguridad135.Guarda(const Ruta: string; const ElTexto: string; const Nl: string = #13#10);
begin
  CreaCarpeta(ExtractFileDir(Ruta));
  Escribe(Ruta, ElTexto.Replace(#10, Nl));
end;

procedure TRevision4Seguridad135.Git(out ASale1: Integer; out ASale2: string; const A: TArray<string>; const Cwd: string = '');
begin
  var R := Ejecuta(['git'] + A, Cwd);
  ASale1 := R.Codigo;
  ASale2 := R.Texto.Trim;
end;

procedure TRevision4Seguridad135.Consola(out ASale1: string; out ASale2: string; out ASale3: string; const Nombre: string);
begin
  var D := Jaula + '\' + Nombre;
  var R := Llama('delphi_create', ['kind', 'project-console', 'name', 'R' + Nombre, 'dir', D + '\app']);
  ASale1 := D;
  ASale2 := D + '\app\' + Format('R%s.dproj', [Nombre]);
  ASale3 := R;
end;

procedure TRevision4Seguridad135.Retoca(const Dproj: string; const Atributo: string = ''; const Grupo: string = '');
begin
  var T := TextoUtf8(Dproj);
  if Atributo <> '' then
    T := StringReplace(T, '<Project xmlns=', Format('<Project %s xmlns=', [Atributo]), []);
  if Grupo <> '' then
  begin
    var I := T.IndexOf('</PropertyGroup>') + Length('</PropertyGroup>');
    T := Copy(T, 1, I) + #10'    ' + Grupo + T.Substring(I);
  end;
  Escribe(Dproj, Crlf(T));
end;

procedure TRevision4Seguridad135.Build(out ASale1: string; out ASale2: Boolean; const P: string);
begin
  var R := Llama('delphi_build', ['project', P, 'platform', 'Win64', 'config', 'Debug'], 600);
  ASale1 := R;
  ASale2 := TJson.De(R)['success'].Si;
end;

procedure TRevision4Seguridad135.ConUnidad(const D: string; const P: string; const Cuerpo: string);
begin
  Guarda(D + '\app\U.pas', Format('unit U;'#10#10'interface'#10#10'%s'#10'implementation'#10#10'end.'#10, [Cuerpo]));
  Llama('delphi_config', ['command', 'add-unit', 'project', P, 'path', D + '\app\U.pas']);
end;

procedure TRevision4Seguridad135.RepoR3(out ASale1: string; out ASale2: string; const Nombre: string);
begin
  var R_2 := Jaula + '\' + Nombre;
  var Sobra101: Integer;
  var Sobra102: string;
  Git(Sobra101, Sobra102, ['clone', '--bare', W, R_2]);
  var Origen := Jaula + '\' + Nombre + '_origen';
  var Sobra103: Integer;
  var Sobra104: string;
  Git(Sobra103, Sobra104, ['init', '--bare', '-b', 'main', Origen]);
  var Sobra105: Integer;
  var Sobra106: string;
  Git(Sobra105, Sobra106, ['remote', 'set-url', 'origin', Origen], R_2);
  var Sobra107: Integer;
  var Sobra108: string;
  Git(Sobra107, Sobra108, ['remote', 'rename', 'origin', 'Origin'], R_2);
  var Sobra109: Integer;
  var Sobra110: string;
  Git(Sobra109, Sobra110, ['config', 'branch.main.pushRemote', 'origin'], R_2);
  var Sobra111: Integer;
  var Sobra112: string;
  Git(Sobra111, Sobra112, ['config', 'push.default', 'current'], R_2);
  var Falso := R_2 + '\origin';
  var Sobra113: Integer;
  var Sobra114: string;
  Git(Sobra113, Sobra114, ['init', '--bare', '-b', 'main', Falso]);
  var Marca := Base + '\' + Format('MARCA_%s.txt', [Nombre]);
  Guarda(Falso + '\hooks\pre-receive', Format('#!/bin/sh'#10'echo corrio > "%s"'#10, [Marca.Replace('\', '/')]), #10);
  ASale1 := R_2;
  ASale2 := Marca;
end;

procedure TRevision4Seguridad135.RepoR4(out ASale1: string; out ASale2: string; out ASale3: string; const Nombre: string);
begin
  var LaBase := Jaula + '\' + Nombre;
  var R_2 := LaBase + '\r';
  var Sobra115: Integer;
  var Sobra116: string;
  Git(Sobra115, Sobra116, ['clone', '--bare', W, R_2]);
  var Alt := LaBase + '\alt';
  var Sobra117: Integer;
  var Sobra118: string;
  Git(Sobra117, Sobra118, ['clone', '--bare', W, Alt]);
  var J := LaBase + '\j';
  var Sobra119: Integer;
  var Sobra120: string;
  Git(Sobra119, Sobra120, ['init', '-b', 'main', J]);
  var Dir := J + '\Carpeta';
  Guarda(Dir + '\llano.txt', 'x'#10);
  var Falso := Dir + '.git';
  var Sobra121: Integer;
  var Sobra122: string;
  Git(Sobra121, Sobra122, ['init', '--bare', '-b', 'main', Falso]);
  var Marca := Base + '\' + Format('MARCA_%s.txt', [Nombre]);
  Guarda(Falso + '\objects\info\alternates', (Alt + '\objects').Replace('\', '/') + #10, #10);
  var Sobra123: Integer;
  var Sobra124: string;
  Git(Sobra123, Sobra124, ['config', 'core.alternateRefsCommand', Format('echo corrio > "%s"', [Marca.Replace('\', '/')])],
    Falso);
  var Sobra125: Integer;
  var Sobra126: string;
  Git(Sobra125, Sobra126, ['remote', 'add', 'dest', Dir], R_2);
  ASale1 := R_2;
  ASale2 := Falso;
  ASale3 := Marca;
end;

function TRevision4Seguridad135.Aterrizo(const Falso: string): Boolean;
var
  Codigo: Integer;
  Nada: string;
begin
  Git(Codigo, Nada, ['--git-dir', Falso, 'rev-parse', '-q', '--verify', 'refs/heads/main']);
  Result := Codigo = 0;
end;

procedure TRevision4Seguridad135.RepoR7(out ASale1: string; out ASale2: string; const Nombre: string);
begin
  var LaBase := Jaula + '\' + Nombre;
  var R_2 := LaBase + '\r';
  var Sobra127: Integer;
  var Sobra128: string;
  Git(Sobra127, Sobra128, ['init', '--bare', '-b', 'main', R_2]);
  var Sobra129: Integer;
  var Sobra130: string;
  Git(Sobra129, Sobra130, ['push', R_2, 'main'], W);
  var Y := LaBase + '\y';
  var Sobra131: Integer;
  var Sobra132: string;
  Git(Sobra131, Sobra132, ['init', '--bare', '-b', 'main', Y]);
  var Marca := Base + '\' + Format('MARCA_%s.txt', [Nombre]);
  Guarda(Y + '\hooks\pre-receive', Format('#!/bin/sh'#10'echo corrio > "%s"'#10, [Marca.Replace('\', '/')]), #10);
  Guarda(R_2 + '\remotes\origin', Format('URL: %s'#10'Push: refs/heads/main:refs/heads/main'#10, [Y.Replace('\', '/')]), #10);
  ASale1 := R_2;
  ASale2 := Marca;
end;

procedure TRevision4Seguridad135.Mide;
var
  D: string;
  M: TMatch;
  Marca: string;
  Nombre: string;
  Ok: Boolean;
  P: string;
  R: string;
  T: string;
begin
  Arranca([], 600);
  // R1
  var Filas1: TArray<TArray<string>> := [
    ['r1', 'TreatAsLocalProperty="PreBuildEvent"'],
    ['r1g', '']];
  for var Fila in Filas1 do
  begin
    Nombre := Fila[0];
    var Atributo := Fila[1];
    Consola(D, P, R, Nombre);
    Marca := Base + '\' + Format('MARCA_%s.txt', [Nombre]);
    Retoca(P, Atributo, Format('<PropertyGroup><PreBuildEvent>echo inerte&gt;"%s"</PreBuildEvent></PropertyGroup>', [Marca]));
    Build(R, Ok, P);
    if Atributo <> '' then
      Check('R1 TreatAsLocalProperty en <Project>: BUILD-017 nombrando el atributo y el evento NO corre (ROJO contra el ' +
          'build anterior: corria con la cuenta del servicio)',
        TRegEx.Match(R, PatronDeFormato(SF_CFG_HAZARD_ATRIBUTO_RAIZ_FMT)).Success and R.Contains('TreatAsLocalProperty') and
        not Ok and not Existe(Marca), Copy(R, 1, 400))
    else
      Check('R1 (guarda) el mismo evento sin el atributo: compila y no corre (el servidor lo vacia)', Ok and not Existe(Marca),
        Copy(R, 1, 400));
  end;
  // R2
  var LosNombre2: TArray<string> := ['r2', 'r2g'];
  var LosJ22: TArray<string> := ['{$I C:\Windows\win.ini}'#10, 'const DesdeJ2 = 2;'#10];
  var LosMalo2: TArray<Boolean> := [True, False];
  for var N2 := 0 to 1 do
  begin
    Nombre := LosNombre2[N2];
    var J2 := LosJ22[N2];
    var Malo := LosMalo2[N2];
    Consola(D, P, R, Nombre);
    ConUnidad(D, P, '{$I a.txt}'#10);
    Guarda(D + '\j1\a.txt', 'const DesdeJ1 = 1;'#10);
    Guarda(D + '\j2\a.txt', J2);
    T := TextoUtf8(P);
    // el grupo base con j1 y el de Debug (Cfg_1) anteponiendo j2, como los escribe el IDE
    M := TRegEx.Match(T, '<PropertyGroup Condition="\''\$\(Base\)\''!=\''\''">');
    T := Copy(T, 1, M.Index - 1 + M.Length) + #10'        ' +
        '<DCC_UnitSearchPath>..\j1;$(DCC_UnitSearchPath)</DCC_UnitSearchPath>' + T.Substring(M.Index - 1 + M.Length);
    M := TRegEx.Match(T, '<PropertyGroup Condition="\''\$\(Cfg_1\)\''!=\''\''">');
    T := Copy(T, 1, M.Index - 1 + M.Length) + #10'        ' +
        '<DCC_UnitSearchPath>..\j2;$(DCC_UnitSearchPath)</DCC_UnitSearchPath>' + T.Substring(M.Index - 1 + M.Length);
    Escribe(P, Crlf(T));
    Build(R, Ok, P);
    if Malo then
      Check('R2 un {$I} del search path en dos carpetas, la de la config antepuesta con win.ini dentro: BUILD-028 y dcc ' +
          'no lo abre (ROJO contra el build anterior: juzgaba el de j1 y dcc citaba win.ini)',
        Es(R, SR_BUILD_INCLUDE_OUTSIDE_FMT) and not Ok and not R.ToLower.Contains('win.ini('), Copy(R, 1, 400))
    else
      Check('R2 (guarda) las dos limpias: compila', Ok, Copy(R, 1, 400));
  end;
  Consola(D, P, R, 'r2e');
  ConUnidad(D, P, '{$I foo}'#10);
  Guarda(D + '\app\foo.pas', 'const DesdeFooPas = 1;'#10);
  Build(R, Ok, P);
  Check('R2 (guarda) un {$I foo} sin extension con foo.pas junto a la unidad: compila (dcc le pone .pas)', Ok, Copy(R, 1, 400));
  // R5
  Consola(D, P, R, 'r5');
  ConUnidad(D, P, '{$I a.txt}'#10);
  Guarda(D + '\j2\a.txt', '{$I C:\Windows\win.ini}'#10);
  T := TextoUtf8(P);
  Escribe(P, Crlf(T.Replace('</Project>', '    ' +
      '<PropertyGroup><IncludePath>..\j2;$(IncludePath)</IncludePath></PropertyGroup>'#10'</Project>')));
  Build(R, Ok, P);
  Check('R5 un IncludePath detras de los Import con un a.txt que trae win.ini: BUILD-028 y dcc no lo abre (ROJO contra ' +
      'a50256e5: dcc citaba win.ini)', Es(R, SR_BUILD_INCLUDE_OUTSIDE_FMT) and not Ok and not R.ToLower.Contains('win.ini('),
    Copy(R, 1, 400));
  // R6
  Consola(D, P, R, 'r6');
  Marca := Base + '\MARCA_r6.txt';
  var Cuerpo := Format('<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003" ' +
      'InitialTargets="Sonda"><Target Name="Sonda"><WriteLinesToFile File="%s" Lines="inerte" ' +
      'Overwrite="true"/></Target></Project>', [Marca]);
  Guarda(D + '\app\evil.targets', '<?xml version="1.0" encoding="utf-7"?>'#10 +
    Cuerpo.Replace('<', '+ADw-').Replace('>', '+AD4-') + #10);
  Retoca(P, '', '<Import Project="evil.targets"/>');
  Build(R, Ok, P);
  Check('R6 un .targets importado en utf-7: BUILD-017 nombrando el encoding y su target NO corre (ROJO contra a50256e5: ' +
      'la marca se escribia)', TRegEx.Match(R, PatronDeFormato(SF_CFG_HAZARD_ENCODING_FMT)).Success and
    R.Contains('utf-7') and not Ok and not Existe(Marca), Copy(R, 1, 400));
  // R8
  Consola(D, P, R, 'r8');
  Marca := Base + '\MARCA_r8.txt';
  Cuerpo := Format(#13#10'<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003" ' +
      'InitialTargets="Sonda"><Target Name="Sonda"><WriteLinesToFile File="%s" Lines="inerte" ' +
      'Overwrite="true"/></Target></Project>'#13#10, [Marca]);
  EscribeCrudo(D + '\app\poly.targets', 'ÿþ' + AUtf16('<?xml version="1.0" encoding="utf-8"?>') + AUtf8(Cuerpo));
  Retoca(P, '', '<Import Project="poly.targets"/>');
  Build(R, Ok, P);
  Check('R8 un .targets con BOM UTF-16, encoding="utf-8" y el cuerpo en UTF-8: BUILD-017 (sin raiz) y NO corre (ROJO ' +
      'contra a50256e5: la marca se escribia)', TRegEx.Match(R, PatronDeFormato(SF_CFG_HAZARD_SIN_RAIZ)).Success and
    not Ok and not Existe(Marca), Copy(R, 1, 400));
  // R9, R10
  var Filas3: TArray<TArray<string>> := [
    ['r9', '<BDSUSERDIR>..\u</BDSUSERDIR>', 'u\Imports\Win64'],
    ['r10', '<LANGDIR></LANGDIR><DCC_TranslatedLibraryPath>..\j2</DCC_TranslatedLibraryPath>', 'j2']];
  for var Fila in Filas3 do
  begin
    Nombre := Fila[0];
    var Trozo := Fila[1];
    var Dir := Fila[2];
    Consola(D, P, R, Nombre);
    ConUnidad(D, P, '{$I a.txt}'#10);
    Guarda(D + '\' + Dir + '\a.txt', '{$I C:\Windows\win.ini}'#10);
    T := TextoUtf8(P);
    M := TRegEx.Match(T, '<PropertyGroup Condition="\''\$\(Base\)\''!=\''\''">');
    Escribe(P, Crlf(Copy(T, 1, M.Index - 1 + M.Length) + #10'        ' + Trozo + T.Substring(M.Index - 1 + M.Length)));
    Build(R, Ok, P);
    Check(Format('%s una propiedad del entorno del IDE redefinida en el proyecto (%s): BUILD-019 y dcc no abre win.ini ' +
        '(ROJO contra a50256e5)', [Nombre.ToUpper, Copy(Trozo, 1, 30)]), Es(R, SR_BUILD_RESERVED_PROP_FMT) and not Ok and
      not R.ToLower.Contains('win.ini('), Copy(R, 1, 400));
  end;
  // R3, R4
  W := Jaula + '\w';
  var Sobra89: Integer;
  var Sobra90: string;
  Git(Sobra89, Sobra90, ['init', '-b', 'main', W]);
  Guarda(W + '\a.txt', 'a'#10);
  var Sobra91: Integer;
  var Sobra92: string;
  Git(Sobra91, Sobra92, ['add', '.'], W);
  var Sobra93: Integer;
  var Sobra94: string;
  Git(Sobra93, Sobra94, ['-c', 'user.name=s', '-c', 'user.email=s@s', 'commit', '-m', 'a'], W);
  var R_2: string;
  RepoR3(R_2, Marca, 'r3c');
  var Sobra95: Integer;
  var Sobra96: string;
  Git(Sobra95, Sobra96, ['push'], R_2);
  Check('control R3: git a pelo toma "origin" por la ruta ./origin y corre su hook', Existe(Marca));
  RepoR3(R_2, Marca, 'r3');
  R := Llama('delphi_git', ['repo', R_2, 'command', 'push'], 120);
  Check('R3 pushRemote "origin" con el remoto "Origin": GIT-101 y el hook NO corre (ROJO contra el build anterior)',
    Es(R, SR_GIT_CONFIG_DESTINO_FMT) and not Existe(Marca), Copy(R, 1, 300));
  var Falso: string;
  RepoR4(R_2, Falso, Marca, 'r4c');
  var Sobra97: Integer;
  var Sobra98: string;
  Git(Sobra97, Sobra98, ['push', 'dest', 'main'], R_2);
  Check('control R4: git a pelo empuja a la carpeta llana, aterriza en <carpeta>.git y corre su comando', Existe(Marca) and
    Aterrizo(Falso));
  RepoR4(R_2, Falso, Marca, 'r4');
  R := Llama('delphi_git', ['repo', R_2, 'command', 'push', 'remote', 'dest', 'ref', 'main'], 120);
  Check('R4 un remoto que es una carpeta llana con <carpeta>.git al lado: GIT-104, nada aterriza y el comando NO corre ' +
      '(ROJO contra el build anterior)', Es(R, SR_GIT_REMOTO_NO_ES_REPO_FMT) and not Existe(Marca) and not Aterrizo(Falso),
    Copy(R, 1, 300));
  // R7
  RepoR7(R_2, Marca, 'r7c');
  var Sobra99: Integer;
  var Sobra100: string;
  Git(Sobra99, Sobra100, ['push'], R_2);
  Check('control R7: git a pelo usa remotes/origin para un push sin remoto y corre el hook', Existe(Marca));
  RepoR7(R_2, Marca, 'r7');
  R := Llama('delphi_git', ['repo', R_2, 'command', 'push'], 120);
  Check('R7 un remoto a la antigua (remotes/origin): GIT-105 y el hook NO corre (ROJO contra a50256e5)',
    Es(R, SR_GIT_REMOTOS_A_LA_ANTIGUA_FMT) and not Existe(Marca), Copy(R, 1, 300));
end;

initialization
  Apunta('revision4_seguridad_135', '1.35: lo que la cuarta revision encontro en el build y en git', TRevision4Seguridad135);

end.
