unit Bat.FicherosOperador1230;

{ move, copy y delete como un operador (V19 de la 1.23; plan en el vault:
  decisions/plan-v19-ficheros-operador). David, 17-oct-2026: "copiar, mover,
  borrar carpetas y su contenido o ficheros, punto, como haria el operador en su
  sistema operativo"; y "se copia TODO, git incluido, la historia sigue en ese
  proyecto, siempre y cuando su git este dentro de la carpeta del proyecto a
  copiar".

  Fase 2, la copia:
    G1  una carpeta con un PROYECTO se copia como cualquier carpeta (era MOVE-004,
        "un proyecto nunca vive en dos sitios", una regla de nuestro flujo)
    G2  ...y un .dproj suelto
    G3  un repo entero se copia con su git: la copia es un repo suyo (su
        toplevel es la copia) y el original, intacto
    G4  un worktree enlazado (su .git es un FICHERO que apunta a los metadatos de
        otro repo): MOVE-022, nada creado
    G5  un repo con core.worktree fuera (medido: git da esa raiz, exit 0):
        MOVE-022 (working tree), nada creado
    G6  un repo al que se llega por un ENLACE que la copia sigue: no esta dentro,
        MOVE-022, nada creado
    G7  control: una subcarpeta de un repo (sin su .git) se copia

  Mutante: produccion anterior (r1222cd): G1, G2 y G3 rojos (MOVE-004 y GUARD-033)
  y G4-G6 tambien (otra negativa, no la que dice por que).

  Fase 4, el comodin y los choques (la nota de la fase 3 la miden test_mudanza,
  test_contratos_1222, test_puerta_leer y test_resultados):
    W1  move *.pas a una carpeta que no existe: a.pas y b.pas, y b.pas2 se queda
        (casa como casa el sistema, por el nombre largo)
    W2  copy=true *.txt: copiados, y los de origen siguen
    W3  delete *.tmp: los dos a la papelera, lo demas sigue
    W4  nada casa: FILE-047, nada escrito
    W5  con comodin, dest es la CARPETA: un fichero, FILE-048
    W6  un comodin en una carpeta (de path o de dest): GUARD-024 en la entrada
        (FILE-049 es la segunda barrera, sin jaula)
    W7  un comodin en la papelera o con purge: FILE-050 (alli se nombra cada uno)
    C1  choques: FILE-025 con la LISTA de los que ya estan, y nada movido (tampoco
        el que no chocaba): todo o nada
    C2  una carpeta a otra que existe se MEZCLA en ella (subcarpetas incluidas) y
        la de origen se va
    C3  ...y con un fichero de dentro cogido: SYS-027 que lo nombra, y todo vuelve
    C4  renombrar cambiando solo las mayusculas, un fichero y una carpeta (r1222ce
        daba FILE-025, el destino "ya existia"; V19, MOVE-009); y uno con una
        letra acentuada (la ene con tilde): MOVED, que SameText no plegaba (H1)
    C5  MAX_PATH: GUARD-028 con la ruta mas larga que escribiria, y nada escrito
    C6  dos copias del mismo proyecto, y las dos compilan
    C7  la nota de una MEZCLA (move y copy) cuenta lo que entro y no lo que ya
        estaba: un .dproj del destino con una ruta que sale de el no se movio
        (salia en MOVE-023; medido el 25-oct-2026, sonda_mezcla_nota)
    C8  renombrar una unit cambiando solo las mayusculas, con su form al lado: el
        par no se parte y no hay FILE-051 (r1222cf decia que se iba sin su .dfm;
        medido en vivo el 26-oct-2026); otro nombre en la misma carpeta, si, y
        nombra el form como esta en el disco (UFicha.dfm, no UFICHA.dfm)

  Mutante: produccion r1222ce, 11 rojos: W1-W5 y W7 (GUARD-024 a todo comodin), C1
  (GUARD-024), C2-C4 (FILE-025: ni mezcla ni mayusculas) y C5 (MOVE-012 INTERNAL a
  mitad). W6 y C6 son guardas: GUARD-024 ya era asi, y la copia es de la fase 2.
  C8 y su control, rojos contra r1222cf: el FILE-051 de mas, y el form nombrado
  UFICHA.dfm, compuesto desde la unit (sonda_par_nombre). C4 con tilde (renombrar
  solo la caja de la ene con tilde), roja contra r1222ci: FILE-025, porque
  MismaEntrada con SameText no plegaba la acentuada (H1).

  De tests\python\test_ficheros_operador_1230.py. }

interface

implementation

uses
  System.SysUtils, Lsp.Papelera, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TFicherosOperador1230 = class(TPrueba)
  strict private
    function Git(const Args: TArray<string>; const Cwd: string = ''): TSalida;
    function ElRepo(const Path: string; const Fichero: string = 'a.txt'): string;
    function Nada(const P: string): Boolean;
    procedure Guarda(const P: string; const TLeido: string = 'x'#10);
    function Arbol(const D: string): TArray<string>;
  public
    procedure Mide; override;
  end;

function TFicherosOperador1230.Git(const Args: TArray<string>; const Cwd: string = ''): TSalida;
begin
  Result := Ejecuta(['git', '-c', 'user.name=bateria', '-c', 'user.email=b@t'] + Args, Cwd);
end;

function TFicherosOperador1230.ElRepo(const Path: string; const Fichero: string = 'a.txt'): string;
begin
  CreaCarpeta(Path);
  Git(['init', '-q', Path]);
  EscribeDos(Path + '\' + Fichero, 'uno'#10);
  Git(['add', '-A'], Path);
  Git(['commit', '-q', '-m', 'uno'], Path);
  Result := Path;
end;

function TFicherosOperador1230.Nada(const P: string): Boolean;
begin
  Result := not Existe(P);
end;

procedure TFicherosOperador1230.Guarda(const P: string; const TLeido: string = 'x'#10);
begin
  CreaCarpeta(ExtractFileDir(P));
  EscribeDos(P, TLeido);
end;

function TFicherosOperador1230.Arbol(const D: string): TArray<string>;
begin
  Result := Ordena(Cada(LosQue(Debajo(D), function(const Ruta: string): Boolean
begin
  Result := not ExtractFileDir(Ruta).Contains(PAPELERA);
end), function(Ruta: string): string
begin
  Result := ExtractRelativePath(D + '\', Ruta);
end));
end;

procedure TFicherosOperador1230.Mide;
var
  N: string;
begin
  Arranca([], 300);
  // G1, G2: un proyecto se copia
  var Pdir := Jaula + '\proy';
  Llama('delphi_create', ['kind', 'project-console', 'name', 'Pr', 'dir', Pdir]);
  var R := Llama('delphi_move', ['path', Pdir, 'dest', Jaula + '\proy2', 'copy', True]);
  Check('G1 una carpeta con un proyecto se copia como cualquier carpeta (era MOVE-004)', Abre(R, SK_MOVE_COPIADO_FMT) and
    TFile.Exists(Jaula + '\proy2\Pr.dproj') and TFile.Exists(Pdir + '\Pr.dproj'), Copy(R, 1, 300));
  R := Llama('delphi_move', ['path', Pdir + '\Pr.dproj', 'dest', Jaula + '\Suelto.dproj', 'copy', True]);
  Check('G2 un .dproj suelto se copia', Abre(R, SK_MOVE_COPIADO_FMT) and TFile.Exists(Jaula + '\Suelto.dproj'),
    Copy(R, 1, 300));
  // G3: un repo entero, con su git
  var R_2 := ElRepo(Jaula + '\repo');
  var Copia := Jaula + '\repo-copia';
  R := Llama('delphi_move', ['path', R_2, 'dest', Copia, 'copy', True]);
  var Top: string;
  if TDirectory.Exists(Copia) then
    Top := Git(['rev-parse', '--show-toplevel'], Copia).Texto.Trim
  else
    Top := '';
  Check('G3 un repo entero se copia con su git: la copia es un repo suyo y el original sigue',
    Abre(R, SK_MOVE_COPIADO_FMT) and TFile.Exists(Copia + '\.git\HEAD') and
    (ExpandFileName(Top).ToLower = Larga(Copia).ToLower) and (Git(['log', '--oneline'], Copia).Texto.Trim <> '') and
    TFile.Exists(R_2 + '\.git\HEAD'), Dice([Copy(R, 1, 300), Top]));
  // G4: un worktree enlazado
  var W := Jaula + '\wt';
  Git(['worktree', 'add', '-q', W, '-b', 'rama-wt'], R_2);
  Check('G4 previo: el worktree tiene un .git FICHERO', TFile.Exists(W + '\.git'));
  R := Llama('delphi_move', ['path', W, 'dest', Jaula + '\wt-copia', 'copy', True]);
  Check('G4 un worktree enlazado no se copia: MOVE-022 (su git esta en otro repo), nada creado',
    Abre(R, SR_MOVE_COPIA_GIT_FUERA_FMT) and Nada(Jaula + '\wt-copia'), Copy(R, 1, 300));
  // G5: core.worktree fuera de lo que se copia
  var C := ElRepo(Jaula + '\conarbol');
  var T := Jaula + '\arbolfuera';
  CreaCarpeta(T);
  Git(['config', 'core.worktree', T], C);
  R := Llama('delphi_move', ['path', C, 'dest', Jaula + '\conarbol-copia', 'copy', True]);
  Check('G5 un repo con core.worktree fuera no se copia: MOVE-022 (working tree), nada creado',
    Abre(R, SR_MOVE_COPIA_GIT_FUERA_FMT) and R.Contains(SF_MOVE_GIT_ARBOL) and Nada(Jaula + '\conarbol-copia'),
    Copy(R, 1, 300));
  // G6: un repo detras de un enlace que la copia sigue
  var E := Jaula + '\conenlace';
  CreaCarpeta(E);
  EscribeDos(E + '\propio.txt', 'mio'#10);
  if Junction(E + '\lib', R_2) then
  begin
    R := Llama('delphi_move', ['path', E, 'dest', Jaula + '\conenlace-copia', 'copy', True]);
    Check('G6 un repo al que se llega por un enlace que la copia sigue no esta dentro: MOVE-022, nada creado',
      Abre(R, SR_MOVE_COPIA_GIT_FUERA_FMT) and R.Contains(SF_MOVE_GIT_DETRAS_DE_ENLACE) and Nada(Jaula + '\conenlace-copia'),
      Copy(R, 1, 300));
    // el enlace, no lo de detras
    QuitaCarpeta(E + '\lib');
  end
  else
    Check('G6 el junction de la prueba se crea', False);
  // G7: control, una subcarpeta de un repo sin su .git
  CreaCarpeta(R_2 + '\sub');
  EscribeDos(R_2 + '\sub\b.txt', 'dos'#10);
  R := Llama('delphi_move', ['path', R_2 + '\sub', 'dest', Jaula + '\sub-copia', 'copy', True]);
  Check('G7 control: una subcarpeta de un repo (sin su .git) se copia', Abre(R, SK_MOVE_COPIADO_FMT) and
    TFile.Exists(Jaula + '\sub-copia\b.txt'), Copy(R, 1, 300));
  // fase 4: el comodin
  W := Jaula + '\w';
  for N in ['a.pas', 'b.pas', 'b.pas2', 'c.txt', 'd.txt', 'e.tmp', 'f.tmp'] do
    Guarda(W + '\' + N);
  R := Llama('delphi_move', ['path', W + '\*.pas', 'dest', W + '\pas']);
  Check('W1 move *.pas a una carpeta que no existe: a.pas y b.pas, y b.pas2 se queda',
    (Veces(Etiqueta(SK_MOVE_MOVIDO_FMT), R) = 2) and
    Iguales(Arbol(W), ['b.pas2', 'c.txt', 'd.txt', 'e.tmp', 'f.tmp', 'pas\a.pas', 'pas\b.pas']),
    Dice([Copy(R, 1, 300), Junta(Arbol(W))]));
  R := Llama('delphi_move', ['path', W + '\*.txt', 'dest', W + '\txt', 'copy', True]);
  Check('W2 copy=true *.txt: copiados, y los de origen siguen', (Veces(Etiqueta(SK_MOVE_COPIADO_FMT), R) = 2) and
    Todos(['c.txt', 'd.txt', 'txt\c.txt', 'txt\d.txt'],
    function(const P: string): Boolean
begin
  Result := TFile.Exists(W + '\' + P);
end), Dice([Copy(R, 1, 300), Junta(Arbol(W))]));
  R := Llama('delphi_delete', ['path', W + '\*.tmp']);
  Check('W3 delete *.tmp: los dos a la papelera, lo demas sigue', (Veces(Etiqueta(SK_FILE_BORRADO_PAPELERA_FMT), R) = 2) and
    (Copias(W, 'e.tmp', CAJON_BORRADOS) <> nil) and (Copias(W, 'f.tmp', CAJON_BORRADOS) <> nil) and
    not Existe(W + '\e.tmp') and TFile.Exists(W + '\b.pas2'), Copy(R, 1, 300));
  var Antes := Arbol(W);
  R := Llama('delphi_move', ['path', W + '\*.zzz', 'dest', W + '\z']);
  Check('W4 nada casa: FILE-047 y nada escrito', Abre(R, SR_FILE_COMODIN_NADA_FMT) and Iguales(Arbol(W), Antes),
    Copy(R, 1, 300));
  R := Llama('delphi_move', ['path', W + '\*.txt', 'dest', W + '\c.txt']);
  Check('W5 con comodin dest es la CARPETA: un fichero, FILE-048', Abre(R, SR_FILE_COMODIN_DEST_FICHERO_FMT) and
    Iguales(Arbol(W), Antes), Copy(R, 1, 300));
  R := Llama('delphi_move', ['path', W + '\p*\a.pas', 'dest', W + '\otra']);
  var R2 := Llama('delphi_move', ['path', W + '\c.txt', 'dest', W + '\x*\c.txt']);
  Check('W6 un comodin en una carpeta, de path o de dest: GUARD-024 en la entrada', Abre(R, SR_GUARD_COMODIN_FMT) and
    Abre(R2, SR_GUARD_COMODIN_FMT) and Iguales(Arbol(W), Antes), Dice([Copy(R, 1, 200), Copy(R2, 1, 200)]));
  var Cajon: string;
  if Copias(W, 'e.tmp', CAJON_BORRADOS) <> nil then
    Cajon := ExtractFileDir(Copias(W, 'e.tmp', CAJON_BORRADOS)[0])
  else
    Cajon := W;
  R := Llama('delphi_delete', ['path', Cajon + '\*']);
  R2 := Llama('delphi_delete', ['path', W + '\*.txt', 'purge', True]);
  Check('W7 un comodin en la papelera o con purge: FILE-050, y la papelera y lo demas como estaban',
    Abre(R, SR_FILE_COMODIN_PAPELERA_FMT) and Abre(R2, SR_FILE_COMODIN_PAPELERA_FMT) and Iguales(Arbol(W), Antes) and
    (Length(Copias(W, '', CAJON_BORRADOS)) >= 2), Dice([Copy(R, 1, 200), Copy(R2, 1, 200)]));
  // fase 4: los choques y la mezcla
  C := Jaula + '\c';
  for N in ['u1.txt', 'u2.txt', 'u3.txt'] do
    Guarda(C + '\src\' + N, 'src'#10);
  Guarda(C + '\dst\u2.txt', 'dst'#10);
  Guarda(C + '\dst\u3.txt', 'dst'#10);
  Antes := Arbol(C);
  R := Llama('delphi_move', ['path', C + '\src\*.txt', 'dest', C + '\dst']);
  Check('C1 choques: FILE-025 con la LISTA (u2 y u3) y nada movido, tampoco u1', Abre(R, SR_FILE_DESTINO_YA_EXISTE_FMT) and
    R.Contains('u2.txt') and R.Contains('u3.txt') and not R.Contains('u1.txt') and Iguales(Arbol(C), Antes) and
    (Texto(C + '\dst\u2.txt') = 'dst'#10), Dice([Copy(R, 1, 400), Junta(Arbol(C))]));
  Guarda(C + '\m1\k\a.txt');
  Guarda(C + '\m1\k\sub\b.txt');
  Guarda(C + '\m2\k\c.txt');
  R := Llama('delphi_move', ['path', C + '\m1\k', 'dest', C + '\m2\k']);
  Check('C2 una carpeta a otra que existe se mezcla en ella (con su subcarpeta) y la de origen se va',
    Abre(R, SK_MOVE_MOVIDO_FMT) and not Existe(C + '\m1\k') and Iguales(Arbol(C + '\m2\k'), ['a.txt', 'c.txt', 'sub\b.txt']),
    Dice([Copy(R, 1, 300), Junta(Arbol(C))]));
  Guarda(C + '\n1\k\a.txt');
  Guarda(C + '\n1\k\b.txt');
  Guarda(C + '\n2\k\c.txt');
  // leer si; mover no
  var Preso3 := Cogido(C + '\n1\k\b.txt', True);
  try
    R := Llama('delphi_move', ['path', C + '\n1\k', 'dest', C + '\n2\k']);
  finally
    Preso3.Free;
  end;
  Check('C3 ...y con un fichero de dentro cogido: SYS-027 que lo nombra, y todo vuelve a su sitio',
    Abre(R, SR_FICHERO_OCUPADO_FMT) and R.Contains('b.txt') and Iguales(Arbol(C + '\n1\k'), ['a.txt', 'b.txt']) and
    Iguales(Arbol(C + '\n2\k'), ['c.txt']), Dice([Copy(R, 1, 300), Junta(Arbol(C))]));
  Guarda(C + '\may\abc.txt');
  Guarda(C + '\may\carpeta\dentro.txt');
  R := Llama('delphi_move', ['path', C + '\may\abc.txt', 'dest', C + '\may\ABC.txt']);
  R2 := Llama('delphi_move', ['path', C + '\may\carpeta', 'dest', C + '\may\CARPETA']);
  Check('C4 renombrar cambiando solo las mayusculas, un fichero y una carpeta (con lo de dentro)',
    Abre(R, SK_MOVE_MOVIDO_FMT) and Abre(R2, SK_MOVE_MOVIDO_FMT) and
    Iguales(Ordena(LosQue(Nombres(C + '\may'), function(const N: string): Boolean
begin
  Result := (N <> PAPELERA);
end)), ['ABC.txt', 'CARPETA']) and Iguales(Nombres(C + '\may\CARPETA'), ['dentro.txt']),
  Dice([Copy(R, 1, 200), Copy(R2, 1, 200)]));
  // (con escapes: el fichero sigue en ASCII)
  Guarda(C + '\may\niño.txt');
  var R3 := Llama('delphi_move', ['path', C + '\may\niño.txt', 'dest', C + '\may\NIÑO.txt']);
  Check('C4 con tilde: renombrar solo la caja de una letra acentuada (ene con tilde): MOVED, no FILE-025/MOVE-009 ' +
      '(SameText no plegaba la acentuada; ROJO contra r1222ci)', Abre(R3, SK_MOVE_MOVIDO_FMT) and
    MatchStr('NIÑO.txt', Nombres(C + '\may')), Copy(R3, 1, 300));
  Guarda(C + '\par\UFicha.pas', '''
    unit UFicha;
    interface
    implementation
    {$R *.dfm}
    end.

    ''');
  Guarda(C + '\par\UFicha.dfm', 'object FormUFicha: TFormUFicha'#10'end'#10);
  R := Llama('delphi_move', ['path', C + '\par\UFicha.pas', 'dest', C + '\par\UFICHA.pas']);
  Check('C8 renombrar una unit cambiando solo las mayusculas, con su form al lado: sin FILE-051',
    Abre(R, SK_MOVE_MOVIDO_FMT) and not Es(R, SN_FILE_PAR_PARTIDO_FMT) and
    Iguales(Ordena(LosQue(Nombres(C + '\par'), function(const N: string): Boolean
begin
  Result := (N <> PAPELERA);
end)), ['UFICHA.pas', 'UFicha.dfm']), Copy(R, 1, 600));
  R := Llama('delphi_move', ['path', C + '\par\UFICHA.pas', 'dest', C + '\par\UOtra.pas']);
  Check('C8 control: a otro nombre en la misma carpeta, el form se queda y FILE-051 lo dice', Abre(R, SK_MOVE_MOVIDO_FMT) and
    Es(R, SN_FILE_PAR_PARTIDO_FMT) and R.Contains('UFicha.dfm'), Copy(R, 1, 600));
  var Hondo := C + '\h\' + StringOfChar('x', 60) + '\' + StringOfChar('y', 60);
  Guarda(Hondo + '\' + StringOfChar('z', 40) + '.txt');
  var Largo_ := C + '\' + 'destino' + StringOfChar('q', 90);
  R := Llama('delphi_move', ['path', C + '\h', 'dest', Largo_]);
  Check('C5 MAX_PATH: GUARD-028 con la ruta mas larga que escribiria, y nada escrito', Abre(R, SR_GUARD_RUTA_LARGA_FMT) and
    R.Contains(StringOfChar('z', 40) + '.txt') and TFile.Exists(Hondo + '\' + StringOfChar('z', 40) + '.txt') and
    not Existe(Largo_), Copy(R, 1, 300));
  // C6: varias copias del mismo proyecto, y compilan
  for N in ['proyA', 'proyB'] do
    Llama('delphi_move', ['path', Pdir, 'dest', Jaula + '\' + N, 'copy', True]);
  var Oks: TArray<string> := nil;
  for N in ['proyA', 'proyB'] do
  begin
    var B := TJson.De(Llama('delphi_build', ['project', Jaula + '\' + N + '\Pr.dproj'], 600));
    Oks := Oks + [BoolToStr(B['success'].Si, True)];
  end;
  Check('C6 dos copias del mismo proyecto, y las dos compilan', Iguales(Oks, [BoolToStr(True, True), BoolToStr(True, True)]),
    Junta(Oks));
  // C7: la nota de una mezcla, solo de lo que entro
  for var Modo in ['move', 'copy'] do
  begin
    var D := C + '\' + 'nota-' + Modo;
    for var L in ['m1', 'm2'] do
      CreaCarpeta(D + '\' + L + '\lib');
    Llama('delphi_create', ['kind', 'project-console', 'name', 'Ya', 'dir', D + '\m2\k']);
    Llama('delphi_config', ['command', 'add-searchpath', 'path', '..\lib', 'project', D + '\m2\k\Ya.dproj']);
    Llama('delphi_create', ['kind', 'project-console', 'name', 'Llega', 'dir', D + '\m1\k\sub']);
    Llama('delphi_config', ['command', 'add-searchpath', 'path', '..\..\lib', 'project', D + '\m1\k\sub\Llega.dproj']);
    var Args := Obj(['path', D + '\m1\k', 'dest', D + '\m2\k']);
    if Modo = 'copy' then
      Anade(Args, ['copy', True]);
    R := Llama('delphi_move', Args);
    Check(Format('C7 la nota de una mezcla (%s) cuenta lo que entro (Llega.dproj) y no lo que ya estaba (Ya.dproj)', [Modo]),
      Es(R, SN_REFERENCIAS_CRUZAN_FMT) and R.Contains('Llega.dproj (') and not R.Contains('Ya.dproj (') and
      TFile.Exists(D + '\m2\k\sub\Llega.dproj'), Cola(R, 600));
  end;
end;

initialization
  Apunta('ficheros_operador_1230', 'ficheros como un operador 1230 (V19)', TFicherosOperador1230);

end.
