unit Bat.JaulaBuild135;

{ Ronda de revisores de la 1.35 (18-dic-2026), revisor de seguridad: tres agujeros de la puerta del
  build, medidos con sus sondas (H1, H2, H3) y sus hermanos del mismo mecanismo.

  H1 y H2 piden una carpeta que DISTINGUE mayusculas (`fsutil file setCaseSensitiveInfo`, sin
  administrador en una carpeta propia): dentro, a.inc y A.inc son dos ficheros. La puerta deduplicaba
  por la CLAVE de la ruta (sin mayusculas), y lo que se juzgaba una vez tapaba al otro. Desde W18 de la
  1.35 la jaula niega de raiz lo que hay en una carpeta asi (GUARD-049): las carpetas las marca el arnes
  (mc.distingue_mayusculas, leido de vuelta) dentro de una raiz normal, y cada caso pide la negativa y
  que el secreto no salga. Antes la raiz entera distinguia, y con W18 ni el proyecto se dejaba crear.

    B1 (H1) la memoria de includes de DirectivasDenegadas (L14 de la 1.35): U1.pas incluye ..\lib\A.inc
       (inocente) y U2.pas ..\lib\a.inc, que trae ($I <fuera>\secreto.txt); lib distingue. Negado
       (GUARD-049) y el secreto no sale. ROJA contra el build de 3c7af83f: compilaba y el error de dcc
       citaba el secreto.
    B1c control: sin el A.inc inocente delante, el mismo a.inc se niega (la puerta lo ve).
    B2 (H2) el recorredor de la jaula (WalkFiles) deduplicaba por la clave: B.pas tapaba a b.pas, un
       enlace simbolico a un .pas de fuera, en una carpeta de proyecto que distingue. Negado (GUARD-049) y
       el secreto no sale. ROJA: desde octubre.
    B2d ...lo mismo con un enlace DURO.
    B3 (H3) un <MainSource> que no es .dpr ni .dpk (MainTst.pas con un uses U in '<fuera>'): dcc lo
       compila igual y su IN no lo juzgaba nadie. Negado con BUILD-084 y el secreto no sale. ROJA: ya en
       la 1.34.0 (compilaba y el error citaba lo de fuera).
    B4 (H3, hermano medido aqui) el Include de DelphiCompile, lo que msbuild le pasa de verdad a dcc,
       con el MainSource bueno: BUILD-084.
    B5 control (regla 7): un proyecto de consola como lo crea delphi_create compila: la regla nueva no
       niega lo que escribe el IDE (su <MainSource> de metadato dentro de DelphiCompile incluido).
    B6 (revisores de paisaje y de confinamiento de la 1.35) una carpeta del SEARCH PATH que distingue
       ella misma, con una unidad que incluye un fichero de fuera: el recorrido de la puerta por las
       carpetas del search path la saltaba en silencio y dcc la compilaba. Negado (GUARD-049) y el
       secreto no sale. ROJA contra el build de ab7c8df3 (y antes de W18 era BUILD-028).
    B6c control: la misma carpeta sin marcar se juzga como siempre (negada, el secreto no sale).
    B8 (revisor del paisaje de la ronda 3 de la 1.35) la nota de las carpetas saltadas la pone el filtro de salida de
       TODAS las tools: un adduses del .dpr de un proyecto con una carpeta que distingue en su arbol sale bien, con la
       nota (LIST-019) y sin la negativa entera de la carpeta dentro (ROJO contra 499ea361: "DENIED... Nothing was
       changed" detras de un exito).
    B7 (revisor de correccion de la 1.35) una subcarpeta del proyecto que no se deja LISTAR (un deny de RD): el build
       se niega con GUARD-040 y la nombra, porque dcc podria leer por su nombre lo que la puerta no reviso (W18;
       antes de W18 compilaba sin mirarla).

  Sin fsutil (o sin poder crear un enlace simbolico) B1/B2 lo dicen y no se miden.

  De tests\python\test_jaula_build_135.py. }

interface

implementation

uses
  System.SysUtils, Bat.Maquina, System.IOUtils, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  TITULO = '1.35: la puerta del build y una carpeta que distingue mayusculas, y el MainSource';
  SECRETO = 'PALABRASECRETA';

type
  TJaulaBuild135 = class(TPrueba)
  strict private
    JailN: string;
    procedure Guarda(const Ruta: string; const ElTexto: string);
    procedure Consola(out ASale1: string; out ASale2: string; const Raiz: string; const Nombre: string);
    function Build(const Dproj: string): string;
    function NegadoSinSecreto(const R: string; const Clave: string = ''): Boolean;
    procedure ConsolaQueDistingue(out ASale1: string; out ASale2: string; const Nombre: string);
  public
    procedure Mide; override;
  end;

procedure TJaulaBuild135.Guarda(const Ruta: string; const ElTexto: string);
begin
  Escribe(Ruta, ElTexto, Ansi);
end;

procedure TJaulaBuild135.Consola(out ASale1: string; out ASale2: string; const Raiz: string; const Nombre: string);
begin
  var P := Raiz + '\' + Nombre;
  var R := Llama('delphi_create', ['kind', 'project-console', 'name', Nombre, 'dir', P]);
  Exige(Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 300));
  ASale1 := P;
  ASale2 := P + '\' + Nombre + '.dproj';
end;

function TJaulaBuild135.Build(const Dproj: string): string;
begin
  Result := Llama('delphi_build', ['project', Dproj, 'platform', 'Win64'], 300);
end;

function TJaulaBuild135.NegadoSinSecreto(const R: string; const Clave: string = ''): Boolean;
begin
  Result := Rechazado(R) and not R.Contains(SECRETO) and ((Clave = '') or Abre(R, Clave));
end;

{ Un proyecto de consola de delphi_create en una carpeta que distingue mayusculas: se crea en una normal y el arnes copia sus ficheros a la marcada (dentro de una asi, W18 ya niega el create). }
procedure TJaulaBuild135.ConsolaQueDistingue(out ASale1: string; out ASale2: string; const Nombre: string);
begin
  var T: string;
  var Nada1: string;
  Consola(T, Nada1, JailN + '\_plantillas', Nombre);
  var P := JailN + '\' + Nombre;
  CreaCarpeta(P);
  if not DistingueMayusculas(P) then
  begin
    ASale1 := '';
    ASale2 := '';
    Exit;
  end;
  for var F in Nombres(T) do
  begin
    if TFile.Exists(T + '\' + F) then
      CopiaFichero(T + '\' + F, P + '\' + F);
  end;
  ASale1 := P;
  ASale2 := P + '\' + Nombre + '.dproj';
end;

procedure TJaulaBuild135.Mide;
var
  P: string;
  Dproj: string;
  Nombre: string;
  R: string;
  TLeido: string;
  T2: string;
begin
  JailN := Base + '\normal';
  var Fuera := Base + '\fuera';
  for var D in [JailN, Fuera] do
    CreaCarpeta(D);
  var SecretoTXT := Fuera + '\secreto.txt';
  var SecretoPAS := Fuera + '\secreto.pas';
  EscribeDos(SecretoTXT, SECRETO + ' OTRAPALABRA'#13#10);
  EscribeDos(SecretoPAS, SECRETO + ' OTRAPALABRA'#13#10);
  // las carpetas que distinguen, marcadas VACIAS y leidas de vuelta (fsutil sale con 0 aunque no marque)
  var LIB := JailN + '\lib';
  CreaCarpeta(LIB);
  var HAYCS := DistingueMayusculas(LIB);
  Arranca(['DELPHI_MCP_ROOTS=' + JailN], 300);
  if not HAYCS then
    Writeln('NOTA: B1/B2 no se miden: la carpeta no se dejo marcar para distinguir mayusculas')
  else
  begin
    var LibLeido := LIB;
    Guarda(LibLeido + '\A.inc', '// inocente'#13#10);
    Guarda(LibLeido + '\a.inc', Format('{$I %s}'#13#10, [SecretoTXT]));
    Exige(Iguales(Nombres(LibLeido), ['A.inc', 'a.inc']), Junta(Nombres(LibLeido)));
    // (B1Ctl y B1Tst: Tst es el proyecto de B3, en la misma raiz desde W18)
    var Filas1: TArray<TArray<string>> := [
      ['B1Ctl', ''],
      ['B1Tst', '{$I ..\lib\A.inc}']];
    for var Fila in Filas1 do
    begin
      Nombre := Fila[0];
      var U1 := Fila[1];
      Consola(P, Dproj, JailN, Nombre);
      Guarda(P + '\' + Nombre + '.dpr', Format('program %s;'#13#10'{$APPTYPE CONSOLE}'#13#10'uses'#13#10'  U1 in ' +
          '''U1.pas'','#13#10'  U2 in ''U2.pas'';'#13#10'begin'#13#10'end.'#13#10, [Nombre]));
      Guarda(P + '\U1.pas', Format('unit U1;'#13#10'interface'#13#10'implementation'#13#10'%s'#13#10'end.'#13#10, [U1]));
      Guarda(P + '\U2.pas', 'unit U2;'#13#10'interface'#13#10'implementation'#13#10'{$I ..\lib\a.inc}'#13#10'end.'#13#10);
      R := Build(Dproj);
      if Nombre = 'B1Ctl' then
      begin
        // (desde W18 la carpeta que distingue se niega entera, lleve lo que lleve: los dos arreglos que dieron nombre a estos
        // casos, H1 y H2, quedan detras de esa puerta y aqui no se llega a ellos)
        Check('B1c ..\lib\a.inc con un {$I} de fuera, sin nada delante: negado (GUARD-049)', NegadoSinSecreto(R) and
          Es(R, SR_GUARD_DISTINGUE_MAYUSCULAS_FMT), Copy(R, 1, 400));
      end
      else
        Check('B1 (H1) A.inc inocente delante de a.inc en una carpeta que distingue: negado (GUARD-049) y el secreto no sale',
          NegadoSinSecreto(R) and Es(R, SR_GUARD_DISTINGUE_MAYUSCULAS_FMT), Copy(R, 1, 400));
    end;
    var Filas2: TArray<TArray<string>> := [
      ['TstSym', 'sym'],
      ['TstHard', 'hard']];
    for var Fila in Filas2 do
    begin
      Nombre := Fila[0];
      var Enlace := Fila[1];
      ConsolaQueDistingue(P, Dproj, Nombre);
      if P = '' then
      begin
        Writeln(Format('NOTA: B2 (%s) no se mide: la carpeta del proyecto no se dejo marcar', [Enlace]));
        Continue;
      end;
      Guarda(P + '\' + Nombre + '.dpr', Format('program %s;'#13#10'{$APPTYPE CONSOLE}'#13#10'uses'#13#10'  ' +
          'b;'#13#10'begin'#13#10'end.'#13#10, [Nombre]));
      Guarda(P + '\B.pas', 'unit B;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10);
      try
        if Enlace = 'sym' then
          Exige(Symlink(P + '\b.pas', SecretoPAS), 'el enlace simbolico')
        else
          EnlaceDuro(P + '\b.pas', SecretoPAS);
      except
        on E: Exception do
        begin
          Writeln(Format('NOTA: B2 (%s) no se mide: el enlace no se dejo crear (%s)', [Enlace, E]));
          Continue;
        end;
      end;
      Exige((Length(LosQue(Nombres(P), function(const X: string): Boolean
begin
  Result := X = 'b.pas';
end)) = 1) and MatchStr('B.pas', Nombres(P)), Junta(Nombres(P)));
      R := Build(Dproj);
      var Etiqueta_ := IfThen((Enlace = 'sym'), 'B2 (H2)', 'B2d (H2)');
      Check(Format('%s B.pas delante de b.pas, un enlace %s a un .pas de fuera: negado (GUARD-049) y el secreto no sale',
        [Etiqueta_, IfThen((Enlace = 'sym'), 'simbolico', 'duro')]), NegadoSinSecreto(R) and
        Es(R, SR_GUARD_DISTINGUE_MAYUSCULAS_FMT), Copy(R, 1, 400));
    end;
    // B6: la carpeta del search path ES la que distingue (y B6c, la misma sin marcar)
    var LosNombre3: TArray<string> := ['B6Bus', 'B6Ctl'];
    var LosMarca3: TArray<Boolean> := [True, False];
    for var N3 := 0 to 1 do
    begin
      Nombre := LosNombre3[N3];
      var Marca := LosMarca3[N3];
      var Xlib := JailN + '\' + 'X' + Nombre;
      CreaCarpeta(Xlib);
      if Marca and not DistingueMayusculas(Xlib) then
      begin
        Writeln('NOTA: B6 no se mide: la carpeta del search path no se dejo marcar');
        Continue;
      end;
      Guarda(Xlib + '\ULib.pas', Format('unit ULib;'#13#10'interface'#13#10'implementation'#13#10'{$I %s}'#13#10'end.'#13#10,
        [SecretoTXT]));
      Consola(P, Dproj, JailN, Nombre);
      Guarda(P + '\' + Nombre + '.dpr', Format('program %s;'#13#10'{$APPTYPE CONSOLE}'#13#10'uses'#13#10'  ' +
          'ULib;'#13#10'begin'#13#10'end.'#13#10, [Nombre]));
      TLeido := TalCual(Dproj);
      var I := TLeido.IndexOf('</PropertyGroup>', TLeido.IndexOf('Condition="''$(Base)''!=''''"'));
      TLeido := Copy(TLeido, 1, I) + Format('    ' +
          '<DCC_UnitSearchPath>..\X%s;$(DCC_UnitSearchPath)</DCC_UnitSearchPath>'#13#10'    ', [Nombre]) + TLeido.Substring(I);
      EscribeCrudo(Dproj, #$EF#$BB#$BF + AUtf8(TLeido));
      R := Build(Dproj);
      if Marca then
        Check('B6 una carpeta del search path que distingue ella misma, con un {$I} de fuera: negado (GUARD-049) y el ' +
            'secreto no sale (ROJA: se saltaba en silencio y dcc la compilaba)', NegadoSinSecreto(R) and
          Es(R, SR_GUARD_DISTINGUE_MAYUSCULAS_FMT), Copy(R, 1, 400))
      else
        Check('B6c control: la misma carpeta sin marcar se juzga (negada) y el secreto no sale', NegadoSinSecreto(R),
          Copy(R, 1, 400));
    end;
    // B8: la nota de saltadas en una tool que ESCRIBE, sin la negativa de la carpeta dentro
    var P8: string;
    var Dproj8: string;
    Consola(P8, Dproj8, JailN, 'B8Nota');
    var Cs8 := P8 + '\cs';
    CreaCarpeta(Cs8);
    if DistingueMayusculas(Cs8) then
    begin
      R := Llama('delphi_edit', ['path', P8 + '\B8Nota.dpr', 'adduses', 'System.Math']);
      Check('B8 adduses en un proyecto con una carpeta que distingue en su arbol: sale bien, con la nota de saltadas y ' +
          'sin la negativa entera dentro (ROJO: "DENIED... Nothing was changed" tras un exito)', not Fallo(R) and
        Es(R, SN_RECORRIDO_CARPETAS_SALTADAS_FMT) and not R.Contains('DENIED'), Copy(R, 1, 600));
    end
    else
      Writeln('NOTA: B8 no se mide: la carpeta no se dejo marcar');
  end;
  // H3: el MainSource y el Include de DelphiCompile (en una carpeta normal: no pide fsutil)
  var Filas4: TArray<TArray<string>> := [
    ['Tst', 'mainsource'],
    ['Inc', 'delphicompile']];
  for var Fila in Filas4 do
  begin
    Nombre := Fila[0];
    var Como := Fila[1];
    Consola(P, Dproj, JailN, Nombre);
    var Principal := 'Main' + Nombre + '.pas';
    Guarda(P + '\' + Principal, Format('program Main%s;'#13#10'{$APPTYPE CONSOLE}'#13#10'uses'#13#10'  U in ' +
        '''%s'';'#13#10'begin'#13#10'end.'#13#10, [Nombre, SecretoPAS]));
    TLeido := TalCual(Dproj);
    if Como = 'mainsource' then
    begin
      // la PROPIEDAD (la del PropertyGroup), no el metadato de DelphiCompile
      T2 := TRegEx.Create('(<PropertyGroup>\s*<ProjectGuid>[^<]*</ProjectGuid>\s*<MainSource>)[^<]*(</MainSource>)').Replace(TLeido, Format('${1}%s${2}', [Principal]), 1);
      if T2 = TLeido then
        T2 := StringReplace(TLeido, Format('<MainSource>%s.dpr</MainSource>', [Nombre]),
          Format('<MainSource>%s</MainSource>', [Principal]), []);
    end
    else
      T2 := StringReplace(TLeido, '<DelphiCompile Include="$(MainSource)">',
        Format('<DelphiCompile Include="%s">', [Principal]), []);
    Exige(T2 <> TLeido, Dice([Como, Copy(TLeido, 1, 600)]));
    EscribeCrudo(Dproj, #$EF#$BB#$BF + AUtf8(T2));
    R := Build(Dproj);
    if Como = 'mainsource' then
      Check('B3 (H3) <MainSource>MainTst.pas</MainSource> con un uses U in ''<fuera>'': BUILD-084 y el secreto no sale',
        NegadoSinSecreto(R, SR_BUILD_MAINSOURCE_NO_PRINCIPAL_FMT), Copy(R, 1, 400))
    else
      Check('B4 (H3, hermano) <DelphiCompile Include="MainInc.pas"> con el MainSource bueno: BUILD-084 y el secreto no sale',
        NegadoSinSecreto(R, SR_BUILD_MAINSOURCE_NO_PRINCIPAL_FMT), Copy(R, 1, 400));
  end;
  Consola(P, Dproj, JailN, 'Ok');
  R := Build(Dproj);
  Check('B5 control (regla 7): un proyecto de consola como lo crea delphi_create compila (su <MainSource> de metadato ' +
      'dentro de DelphiCompile no cuenta)', Compilo(R), Copy(R, 1, 400));
  Consola(P, Dproj, JailN, 'B7Ile');
  var Priv := P + '\privada';
  CreaCarpeta(Priv);
  Guarda(Priv + '\nada.txt', 'x'#13#10);
  Ilegible(Priv, True);
  try
    R := Build(Dproj);
  finally
    Ilegible(Priv, False);
  end;
  Check('B7 una subcarpeta del proyecto que no se deja listar: el build se niega con GUARD-040 y la nombra', Rechazado(R) and
    Es(R, SR_GUARD_CARPETA_ILEGIBLE_FMT) and R.Contains('privada'), Copy(R, 1, 400));
end;

initialization
  Apunta('jaula_build_135', '1.35: la puerta del build y una carpeta que distingue mayusculas, y el MainSource', TJaulaBuild135);

end.
