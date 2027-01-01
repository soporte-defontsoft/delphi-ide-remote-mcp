unit Bat.DefinesDcc129;

{ 1.29 (EH10 del revisor del paisaje): los simbolos que el compilador define siempre, en la tabla del
  evaluador de ramas (Lsp.Preproceso.SimbolosDeDelphi, la que usa el generador de las tablas de clases para los
  IFDEF de los fuentes instalados), son una LISTA que imita a dcc: aqui se le pregunta a dcc. Un programa con un
  ($IFDEF X)($MESSAGE WARN 'DEF=X')($ENDIF) por simbolo, compilado en Win32 y en Win64, dice cuales define; la
  tabla del fuente tiene que decir lo mismo (sin lo que pone el PROYECTO: CONSOLE de una consola, DEBUG de su
  DCC_Define). Medido el 7-nov-2026 con dcc 37.0: faltaban CPU386 (Win32), WEAKREF y WEAKINTFREF.

    D1 Win32: lo que define dcc = la tabla (siempre + Win32). ROJO contra 166bea8b (CPU386, WEAKREF, WEAKINTFREF)
    D2 Win64: lo que define dcc = la tabla (siempre + Win64). ROJO contra 166bea8b (WEAKREF, WEAKINTFREF)
    D3 el VER<n> que define dcc es el que la tabla deriva de CompilerVersion (37.0 -> VER370)

  De tests\python\test_defines_dcc_129.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba;

{$TEXTBLOCK LF}

type
  TDefinesDcc129 = class(TPrueba)
  strict private
    P: string;
    function LaLista(const ElTexto: string; const Ancla: string): TArray<string>;
    procedure Define(out ASale1: TArray<string>; out ASale2: string; const Plat: string);
  public
    procedure Mide; override;
  end;

function TDefinesDcc129.LaLista(const ElTexto: string; const Ancla: string): TArray<string>;
begin
  var M := TRegEx.Match(ElTexto, TRegEx.Escape(Ancla) + '\s*(\[[^\]]*\])', [roSingleLine]);
  if M.Success then
    Result := Menos(Todas(M.Groups[1].Value, '''(\w+)'''), nil)
  else
    Result := nil;
end;

procedure TDefinesDcc129.Define(out ASale1: TArray<string>; out ASale2: string; const Plat: string);
begin
  var R := Llama('delphi_build', ['project', P + '\Defs.dproj', 'platform', Plat, 'verbosity', 'normal'], 300);
  var J := TJson.De(R);
  ASale1 := Menos(Todas(string.Join(#10, J['warnings'].Textos), 'DEF=(\w+)'), nil);
  ASale2 := R;
end;

procedure TDefinesDcc129.Mide;
begin
  // los que dcc PODRIA definir (los predefinidos de la documentacion de Delphi y los de otras plataformas), mas los de la
  // tabla: lo que dcc defina de aqui y la tabla no tenga sale como diferencia
  var Candidatos: TArray<string> := ['DCC', 'CONDITIONALEXPRESSIONS', 'NATIVECODE', 'UNICODE', 'MSWINDOWS', 'ASSEMBLER',
    'WIN32', 'WIN64', 'CPUX86', 'CPUX64', 'CPU386', 'CPU32BITS', 'CPU64BITS', 'UNDERSCOREIMPORTNAME', 'ALIGN_STACK', 'PIC',
    'POSIX', 'POSIX32', 'POSIX64', 'LINUX', 'LINUX32', 'LINUX64', 'MACOS', 'MACOS32', 'MACOS64', 'OSX', 'OSX32', 'OSX64',
    'ANDROID', 'ANDROID32', 'ANDROID64', 'IOS', 'IOS32', 'IOS64', 'CPUARM', 'CPUARM32', 'CPUARM64', 'EXTERNALLINKER', 'ELF',
    'WEAKREF', 'WEAKINSTREF', 'WEAKINTFREF', 'AUTOREFCOUNT', 'NEXTGEN', 'PC_MAPPED_EXCEPTIONS', 'BCB', 'ARM_NO_VFP_USE',
    'LLVM', 'WINDOWS', 'UNIX', 'CPU64', 'CPU32', 'FRAMEWORK_VCL', 'FRAMEWORK_FMX', 'GENERICS', 'INLINE', 'WIN32ORWIN64',
    'CPUX64_WIN64'];
  var DELProyecto: TArray<string> := ['CONSOLE', 'DEBUG', 'RELEASE'];
  var Tabla := FuenteEntero('Server/Lsp.Preproceso.pas').Replace(#13#10, #10);
  var Cuerpo := Tabla.Substring(Tabla.IndexOf('function SimbolosDeDelphi', Tabla.IndexOf(#10'implementation')));
  var Siempre := LaLista(Cuerpo, 'for var S in');
  var M64 := TRegEx.Match(Cuerpo, 'SameText\(APlataforma, ''Win64''\).*?for var S in\s*(\[[^\]]*\])', [roSingleLine]);
  var W64: TArray<string>;
  if M64.Success then
    W64 := Menos(Todas(M64.Groups[1].Value, '''(\w+)'''), nil)
  else
    W64 := nil;
  var M32 := TRegEx.Match(Cuerpo, 'else\s*begin\s*for var S in\s*(\[[^\]]*\])', [roSingleLine]);
  var W32: TArray<string>;
  if M32.Success then
    W32 := Menos(Todas(M32.Groups[1].Value, '''(\w+)'''), nil)
  else
    W32 := nil;
  Check('preparacion: la tabla se lee del fuente (siempre, Win64, Win32)', (Siempre <> nil) and (W64 <> nil) and (W32 <> nil),
    Dice([Junta(Siempre), Junta(W64), Junta(W32)]));
  Arranca([], 300);
  P := Jaula + '\Defs';
  Llama('delphi_create', ['kind', 'project-console', 'name', 'Defs', 'dir', P]);
  var Todos_ := Ordena(Menos(Candidatos + Siempre + W64 + W32 + CadaNumero(36, 41, function(N: Integer): string
begin
  Result := Format('VER%d', [10 * N]);
end), nil));
  EscribeCrudo(P + '\Defs.dpr', #$EF#$BB#$BF + AUtf8(Crlf('''
    program Defs;

    {$APPTYPE CONSOLE}


    ''' + string.Join('', Cada(Todos_, function(S: string): string
begin
  Result := Format('{$IFDEF %s}{$MESSAGE WARN ''DEF=%s''}{$ENDIF}'#10, [S, S]);
end)) + #10'begin'#10'end.'#10)));
  var LosClave1: TArray<string> := ['D1', 'D2'];
  var LosPlat1: TArray<string> := ['Win32', 'Win64'];
  var LosPropios1: TArray<TArray<string>> := [W32, W64];
  for var N1 := 0 to 1 do
  begin
    var Clave := LosClave1[N1];
    var Plat := LosPlat1[N1];
    var Propios := LosPropios1[N1];
    var Dcc: TArray<string>;
    var R: string;
    Define(Dcc, R, Plat);
    var DccSin := LosQue(Dcc, function(const S: string): Boolean
begin
  Result := not MatchStr(S, DELProyecto) and not S.StartsWith('VER');
end);
    var TablaP := Menos(Siempre + Propios, nil);
    Check(Format('%s %s: lo que define dcc = la tabla de SimbolosDeDelphi', [Clave, Plat]), Mismos(DccSin, TablaP),
      Format('dcc y no la tabla: %s | la tabla y no dcc: %s | %s',
      [Junta(Menos(DccSin, TablaP)), Junta(Menos(TablaP, DccSin)), Copy(R, 1, 160)]));
    if Plat = 'Win64' then
      Check(Format('D3 el VER que define dcc es VER%s, el que la tabla deriva de CompilerVersion', [SufijoDelIde]),
        Mismos(LosQue(Dcc, function(const S: string): Boolean
begin
  Result := S.StartsWith('VER');
end), ['VER' + SufijoDelIde]));
  end;
end;

initialization
  Apunta('defines_dcc_129', 'los simbolos predefinidos de dcc frente a la tabla (1.29)', TDefinesDcc129);

end.
