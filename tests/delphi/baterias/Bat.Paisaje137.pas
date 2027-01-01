unit Bat.Paisaje137;

{ 1.37.0: lo que encontro la pasada del paisaje sobre todo src (cierre-1-37-0 del vault), medido el 22-dic-2026.

    D1 rename de un campo con 450 usos: los 450 (ROJO contra la 1.36.2: cambiaba 400, applicable, y el proyecto dejaba de
       compilar); references dice cuantos no pregunto (notChecked, LSP-058)
    D2 V.Range['A1'].End.Row, de un OleVariant (Office): compila; un edit debajo no dice BROKEN y un insert entra (ROJO:
       EDIT-086 y EDIT-049)
    D4 add-resource en un .dpr con un comentario de dos lineas en su cabecera: la directiva detras del comentario, y
       compila (ROJO: dentro de el, y no compilaba)
    A1 git worktree remove de un arbol que contiene un ReadOnlyPaths: MOVE-001, como delphi_delete (ROJO: lo borraba)
    A2 git stash con un cambio de una persona en un ReadOnlyPaths: GIT-065 y el cambio sigue (ROJO: se lo llevaba y el pop
       se negaba a devolverlo); con paths de otra carpeta, entra

  De tests\python\test_paisaje_137.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TPaisaje137 = class(TPrueba)
  strict private
    J: string;
    R: string;
    procedure Proyecto(out ASale1: string; out ASale2: string; out ASale3: string; const Nombre: string; const Unidad: string = ''; const ElTexto: string = '');
    function Compila(const P: string): TJson;
    function Git(const A: TArray<string>): TSalida;
  public
    procedure Mide; override;
  end;

procedure TPaisaje137.Proyecto(out ASale1: string; out ASale2: string; out ASale3: string; const Nombre: string; const Unidad: string = ''; const ElTexto: string = '');
begin
  var D := J + '\' + Nombre;
  Llama('delphi_create', ['kind', 'project-console', 'name', Nombre, 'dir', D], 180);
  var P := D + '\' + Nombre + '.dproj';
  var F := D + '\' + Unidad + '.pas';
  if Unidad <> '' then
  begin
    EscribeCrudo(F, AUtf8(ElTexto.Replace(#10, #13#10)));
    Llama('delphi_config', ['command', 'add-unit', 'project', P, 'path', F], 120);
  end;
  ASale1 := D;
  ASale2 := P;
  ASale3 := F;
end;

function TPaisaje137.Compila(const P: string): TJson;
begin
  var RLeido := Llama('delphi_build', ['project', P, 'platform', 'Win64'], 300);
  var Bien := TJson.De(RLeido)['success'];
  // un rojo de aqui sin lo que dijo el compilador no se podia explicar (23-dic-2026)
  if not Bien.Algo then
    Writeln(Format('     delphi_build de %s: %s', [ExtractFileName(P), Copy(RLeido, 1, 1500)]));
  Result := Bien;
end;

function TPaisaje137.Git(const A: TArray<string>): TSalida;
begin
  Result := Ejecuta(['git', '-C', R, '-c', 'user.name=t', '-c', 'user.email=t@e.com'] + A);
end;

procedure TPaisaje137.Mide;
begin
  var LA_BASE := Larga(Base);
  J := LA_BASE + '\jail';
  R := J + '\repo';
  var WT := J + '\wt';
  CreaCarpeta(R + '\vendor');
  Arranca(['DELPHI_MCP_ROOTS=' + J, 'DELPHI_MCP_READONLY_PATHS=' + R + '\vendor' + ';' + WT + '\vendor'], 600);
  // D1
  var Cuerpo := string.Join('', CadaNumero(0, 224, function(I: Integer): string
begin
  Result := Format('  FDato := FDato + %d;'#10, [I]);
end));
  var D: string;
  var P: string;
  var F: string;
  Proyecto(D, P, F, 'PTope', 'UTope', '''
    unit UTope;
    interface
    type
      TT = class
        FDato: Integer;
        procedure P;
      end;
    implementation
    procedure TT.P;
    begin

    ''' + Cuerpo + 'end;'#10'end.'#10);
  var Antes := Compila(P);
  var RLeido := Llama('delphi_references', ['path', F, 'line', 4, 'character', 5], 600);
  var JLeido := TJson.De(RLeido);
  Check('D1 references de 451 usos: pregunta 400 y dice los 51 que no (LSP-058)', (JLeido['candidates'].Num = 400) and
    (JLeido['notChecked'].Num = 51) and Es(RLeido, SN_REFS_SIN_JUZGAR_FMT), Dice([Copy(JLeido.Txt, 1, 400)]));
  RLeido := Llama('delphi_rename_symbol', ['path', F, 'line', 4, 'character', 5, 'newname', 'FOtro', 'mode', 'apply'], 900);
  var T := TalCual(F);
  Check('D1 rename de 451 usos: todos, y el proyecto sigue compilando (ROJO: 400 de 451)', Antes.Algo and
    (Veces('FDato', T) = 0) and (Veces('FOtro', T) = 451) and Compila(P).Algo,
    Dice([Antes.Txt, Veces('FDato', T), Copy(RLeido, 1, 500)]));
  // D2
  Proyecto(D, P, F, 'POle', 'UO', '''
    unit UO;
    interface
    implementation
    uses System.Win.ComObj;
    procedure Q;
    var
      V: OleVariant;
      N: Integer;
    begin
      V := 0;
      N := V.Range['A1'].End.Row;
      N := N + 1;
    end;
    end.

    ''');
  Antes := Compila(P);
  RLeido := Llama('delphi_edit', ['path', F, 'old', '  N := N + 1;', 'new', '  N := N + 2;']);
  Check('D2 un edit debajo de .End.Row: escrito y sin aviso de estructura rota (ROJO: EDIT-086)', Antes.Algo and
    not Fallo(RLeido) and not RLeido.Contains('BROKEN STRUCTURE'), Dice([Antes.Txt, Copy(RLeido, 1, 600)]));
  RLeido := Llama('delphi_edit', ['path', F, 'insert', 'rutina-global', 'code', 'procedure Nueva;'#10'begin'#10'end;']);
  Check('D2 ...y un insert en esa unidad entra y compila (ROJO: EDIT-049)', not Fallo(RLeido) and
    TalCual(F).Contains('procedure Nueva;') and Compila(P).Algo, Copy(RLeido, 1, 400));
  // D4
  var Nada2: string;
  Proyecto(D, P, Nada2, 'PCom');
  var Dpr := D + '\PCom.dpr';
  var X := StringReplace(TalCual(Dpr), 'program PCom;', 'program PCom; { My app'#10'  version 2 }', []);
  EscribeCrudo(Dpr, AUtf8(X.Replace(#13#10, #10).Replace(#10, #13#10)));
  EscribeCrudo(D + '\a.txt', 'hola');
  Antes := Compila(P);
  RLeido := Llama('delphi_config', ['command', 'add-resource', 'project', P, 'path', D + '\a.txt']);
  X := TalCual(Dpr);
  Check('D4 add-resource con un comentario de dos lineas en la cabecera: la directiva, detras, y compila (ROJO)',
    Antes.Algo and not Fallo(RLeido) and (X.IndexOf('version 2 }') < X.IndexOf('{$R *.dres}')) and Compila(P).Algo,
    Dice([Antes.Txt, Copy(RLeido, 1, 300), Copy(X, 1, 200)]));
  // ...y con un LF suelto tras la cabecera en un .dpr de CRLF: la directiva en su linea, no dentro de la siguiente
  Proyecto(D, P, Nada2, 'PMix');
  Dpr := D + '\PMix.dpr';
  var Trozos := EnDos(TalCual(Dpr).Replace(#13#10, #10), 'program PMix;');
  EscribeCrudo(Dpr, AUtf8(Trozos[0].Replace(#10, #13#10) + 'program PMix;'#10 + Trozos[1].TrimLeft.Replace(#10, #13#10)));
  EscribeCrudo(D + '\a.txt', 'hola');
  Antes := Compila(P);
  RLeido := Llama('delphi_config', ['command', 'add-resource', 'project', P, 'path', D + '\a.txt']);
  Check('D4 control: saltos de linea mezclados en la cabecera, y compila', Antes.Algo and not Fallo(RLeido) and
    Compila(P).Algo, Dice([Antes.Txt, Copy(RLeido, 1, 300), Copy(TalCual(Dpr), 1, 200)]));
  // A2
  Git(['init', '-q', '-b', 'main']);
  var X_2 := R + '\vendor\X.pas';
  var A_2 := R + '\a.pas';
  for var Q in [X_2, A_2] do
    EscribeCrudo(Q, 'uno'#10);
  Git(['add', '.']);
  Git(['commit', '-qm', 'uno']);
  Git(['worktree', 'add', '-q', WT, '-b', 'rama']);
  EscribeCrudo(X_2, 'DE LA PERSONA'#10);
  EscribeCrudo(A_2, 'del agente'#10);
  RLeido := Llama('delphi_git', ['repo', R, 'command', 'stash']);
  Check('A2 stash con un cambio ajeno en un ReadOnlyPaths: GIT-065 y el cambio sigue ahi (ROJO: se lo llevaba)',
    Abre(RLeido, SR_GIT_REESCRIBE_PROTEGIDO_FMT) and RLeido.Contains('vendor/X.pas') and
    TalCual(X_2).Contains('DE LA PERSONA'), Dice([Copy(RLeido, 1, 300), TalCual(X_2)]));
  RLeido := Llama('delphi_git', ['repo', R, 'command', 'stash', 'paths', Lista(['.'])]);
  Check('A2 ...y con paths ["."] igual', Abre(RLeido, SR_GIT_REESCRIBE_PROTEGIDO_FMT) and
    TalCual(X_2).Contains('DE LA PERSONA'), Copy(RLeido, 1, 300));
  RLeido := Llama('delphi_git', ['repo', R, 'command', 'stash', 'paths', Lista(['a.pas'])]);
  Check('A2 control: el stash de lo que si es suyo entra, y lo de la persona ni se toca', not Fallo(RLeido) and
    (TalCual(A_2).Trim = 'uno') and TalCual(X_2).Contains('DE LA PERSONA'), Dice([Copy(RLeido, 1, 300), TalCual(A_2)]));
  // A1
  RLeido := Llama('delphi_git', ['repo', R, 'command', 'worktree', 'action', 'remove', 'path', WT]);
  Check('A1 worktree remove de un arbol que contiene un ReadOnlyPaths: MOVE-001 y sigue ahi (ROJO: lo borraba)',
    Abre(RLeido, SR_MUDANZA_PROTEGIDA_FMT) and Existe(WT + '\vendor\X.pas'), Copy(RLeido, 1, 300));
end;

initialization
  Apunta('paisaje_137', '1.37.0: la pasada del paisaje sobre todo src', TPaisaje137);

end.
