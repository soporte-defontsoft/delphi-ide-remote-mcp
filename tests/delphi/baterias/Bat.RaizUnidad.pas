unit Bat.RaizUnidad;

{ Una raiz que es la UNIDAD ENTERA (Roots=N:\), a fondo (1.9.0).

  Con "un sitio se declara con su letra", la raiz natural de un recurso de red
  dedicado al codigo es la unidad entera. El servidor guarda sus sitios con la
  barra final y, para compararlos y ensenarlos, se la quitaba: de "N:\" quedaba
  "N:", que para Windows no es la raiz sino la carpeta ACTUAL de esa unidad.
  Encontrado el 1-oct-2026 en produccion: delphi_workspace ensenaba la raiz como
  "srvn:" y eso, devuelto, era GUARD-021 ("is a RELATIVE path").

  El banco: unidades de prueba hechas con subst sobre carpetas temporales (se
  quitan al acabar, y las de una pasada anterior, al empezar). El servidor corre
  DESDE la unidad que es su raiz, con su carpeta actual en una subcarpeta: es el
  caso en que "Q:" deja de coincidir con "Q:\" (un servidor instalado en la
  misma unidad que tiene entera por raiz). Una unidad de subst no es un volumen:
  su ruta real es la carpeta de debajo; lo que es propio de la raiz de un
  volumen de verdad no se mide aqui.

    D1  delphi_workspace ensena la raiz, la referencia y el vault con su barra
        (srvq:\), y lo que ensena se puede devolver
    D2  listar, leer y buscar en la raiz ven la UNIDAD, no la carpeta actual
    D3  crear, editar, mover y borrar en la raiz: el fichero, su copia y la
        papelera caen donde toca
    D4  la raiz misma no se borra ni se mueve, y lo dice con su barra
    D5  fuera sigue fuera, y la negativa nombra las raices con su barra; la
        unidad a secas (srvq:) no es la raiz: se niega, diciendo cual es
    D6  una REFERENCIA que es una unidad entera: se lee y no se escribe
    D7  un ReadOnlyPaths relativo bajo la raiz-unidad: se lee y no se escribe
    D8  un VAULT que es una unidad entera: las tools del vault lo leen y las de
        codigo no entran
    D9  (no se mide: git nombra una unidad de subst por la carpeta de debajo)
    D10 un proyecto en la raiz-unidad: se crea, el motor contesta y compila
    D11 la carpeta temporal no cae en la carpeta actual; un png con forma de
        captura en <unidad>:\__delphi-temp no es nuestro (las capturas viven en
        la casa del servidor desde la 1.18.2): se lee y no se borra; y
        delphi_package de la raiz sin outfile dice que hace falta (una unidad
        no tiene "al lado")
    D12 una raiz escrita como la unidad a secas (Roots=Q:) es la raiz de la
        unidad, no la carpeta desde la que corre el servidor; y un ReadOnlyPaths
        escrito igual protege la unidad, no esa carpeta
    D13 cada workspace, con SUS letras: la primera llamada al servidor la hace
        otro workspace, con su raiz en otra unidad, y todo lo de arriba sigue
        valiendo (las letras servidas se calculaban una vez por proceso, con el
        de la primera llamada: a este le salia su raiz como srv0:\)
    D14 purgar la ULTIMA copia de una papelera no deja sus carpetas vacias en
        la raiz (deleted, la del dia, __delphi-patch): se vieron en la raiz de
        un NAS
    D15 un enlace borrado va a la papelera como enlace: purgar un fichero A
        TRAVES de el no borra el fichero vivo de detras (se borraba para siempre)
    y, en el codigo: la barra final de una ruta solo la quitan las dos
        funciones de Lsp.NetDrives

  De tests\python\test_raiz_unidad.py. }

interface

implementation

uses
  Bat.Paisaje.Buscador, System.SysUtils, System.JSON, Lsp.Papelera, Bat.Ide, System.IOUtils, System.StrUtils, System.RegularExpressions, Bat.Arnes,
    Bat.Prueba, Lsp.Texts;


type
  { Lo que contesta una tool: su texto, sus campos y si fue bien. }
  TContesta = record
    T: string;
    Sc: TJson;
    Bien: Boolean;
  end;
  TRaizUnidad = class(TPrueba)
  strict private
    Unidad, Referencia, Boveda, Fuera, Aqui: string; // las carpetas de verdad: tres de ellas son unidades
    Q, R, V, VQ, VR, VV: string;                     // 'Q:', y como las ensena el servidor: 'srvq:\'
    function Pide(ACliente: TCliente; const ATool: string; const AArgs: array of const; APlazo: Integer = 300): TContesta;
    function Llama_(const ATool: string; const AArgs: array of const; APlazo: Integer = 300): TContesta;
    procedure Monta;
    procedure LoQueEnsena;
    procedure LeeYEscribe;
    procedure LaRaizMisma;
    procedure LaReferencia;
    procedure ElVault;
    procedure UnProyecto;
    procedure LaUnidadASecas(APuerto: Integer);
    procedure LaTemporal;
    procedure LaPapelera(ACliente: TCliente);
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function TRaizUnidad.SitioDelExe: string;
begin
  Result := 'unidad\srv'; // el servidor vive EN la raiz-unidad
end;

function TRaizUnidad.Pide(ACliente: TCliente; const ATool: string; const AArgs: array of const; APlazo: Integer): TContesta;
begin
  var M := TJson.De(ACliente.Entera('tools/call', Obj(['name', ATool, 'arguments', Obj(AArgs)]), APlazo));
  Result.Sc := M['result']['structuredContent'];
  Result.T := UnoUOtro(TextoDe(M), Result.Sc.Txt);
  Result.Bien := not M['result']['isError'].Si and not Fallo(Result.T);
end;

function TRaizUnidad.Llama_(const ATool: string; const AArgs: array of const; APlazo: Integer): TContesta;
begin
  Result := Pide(Srv, ATool, AArgs, APlazo);
end;

{ Tres carpetas que son unidades (subst), y los ficheros de cada una. }
procedure TRaizUnidad.Monta;
begin
  Referencia := Base + '\referencia';
  Boveda := Base + '\vault';
  Fuera := Base + '\fuera';
  Aqui := Unidad + '\srv\aqui';
  for var D in [Referencia, Boveda, Fuera, Aqui, Unidad + '\vendor', Unidad + '\sub'] do
    CreaCarpeta(D);
  EscribeDos(Unidad + '\raiz.txt', 'en la raiz de la unidad AGUJA-RU'#10);
  EscribeDos(Unidad + '\vendor\v.txt', 'de terceros'#10);
  EscribeDos(Referencia + '\ref.txt', 'de referencia'#10);
  EscribeDos(Boveda + '\AGENTS-VAULT.md', '# reglas del vault RU'#10);
  EscribeDos(Boveda + '\nota.md', '# nota'#10'uno'#10);
  EscribeDos(Fuera + '\victima.txt', 'no me toques'#10);
  Q := MontaUnidad(Unidad);
  R := MontaUnidad(Referencia);
  V := MontaUnidad(Boveda);
  VQ := 'srv' + Q.ToLower + '\';
  VR := 'srv' + R.ToLower + '\';
  VV := 'srv' + V.ToLower + '\';
end;

procedure TRaizUnidad.LoQueEnsena;
begin
  // D1 lo que ensena, y que se puede devolver (y D13: con SUS letras)
  var S := Llama_('delphi_workspace', []).Sc;
  Check(Format('D1 delphi_workspace ensena la raiz-unidad con su barra (%s)', [VQ]), Iguales(S['roots'].Textos, [VQ]), S['roots'].Txt);
  Check(Format('D1 ...y la referencia-unidad (%s)', [VR]), Iguales(S['readOnlyRoots'].Textos, [VR]), S['readOnlyRoots'].Txt);
  var L := Llama_('delphi_list', ['root', UnoUOtro(S['roots[0]'].Txt, VQ), 'dirs', True]);
  var Dirs := Cada(DeCadaGrupo(L.Sc, 'folders', 'dirs'), function(const F: TJson): string
    begin
      Result := F['path'].Txt.ToLower;
    end);
  Check('D1 ...y la raiz, devuelta tal cual, se lista: las carpetas de la UNIDAD', L.Bien and (Length(Comunes(Dirs, [VQ + 'sub', VQ + 'srv', VQ +
    'vendor'])) = 3), Copy(L.T, 1, 300));
  // el dir TAL CUAL llega, con su barra: una raiz-unidad sin ella (srvq:) es la carpeta actual para Windows (GUARD-021), y componiendo la
  // ruta por el servidor el lector la tapaba (revisor de baterias de la 1.15.0)
  Check(Format('D1 ...y la carpeta del organizador es la raiz con su barra (%s), no %s', [VQ, VQ.TrimRight(['\'])]),
    Iguales(L.Sc['folders'].TextosDe(['dir']), [VQ]), L.Sc['folders'].Txt);
end;

procedure TRaizUnidad.LeeYEscribe;
begin
  // D2 leer y buscar
  var X := Llama_('delphi_read', ['path', VQ + 'raiz.txt']);
  Check('D2 leer un fichero de la raiz', X.Bien and X.T.Contains('AGUJA-RU'), Copy(X.T, 1, 200));
  X := Llama_('delphi_search', ['root', VQ, 'query', 'AGUJA-RU', 'pattern', '*.txt']);
  Check('D2 buscar desde la raiz encuentra lo de la UNIDAD', X.Bien and Alguno(Aciertos(X.Sc), function(const H: TJson): Boolean
    begin
      Result := H['path'].Txt.Contains('raiz.txt');
    end), Copy(X.T, 1, 300));
  X := Llama_('delphi_list', ['root', VQ, 'pattern', '*.txt']);
  Check('D2 listar ficheros desde la raiz: con su unidad y su barra', X.Bien and Alguno(DeCadaGrupo(X.Sc), function(const F: TJson): Boolean
    begin
      Result := SameText(F['path'].Txt, VQ + 'raiz.txt');
    end) and MatchStr(VQ, X.Sc['folders'].TextosDe(['dir'])), Copy(X.T, 1, 300));
  // D3 escribir: crear, editar, mover, borrar
  X := Llama_('delphi_textedit', ['path', VQ + 'nuevo.txt', 'create', True, 'content', 'uno'#10'dos'#10]);
  Check('D3 crear en la raiz: el fichero cae en la raiz de la unidad', X.Bien and TFile.Exists(Unidad + '\nuevo.txt') and
    not Existe(Aqui + '\nuevo.txt'), Copy(X.T, 1, 300));
  X := Llama_('delphi_textedit', ['path', VQ + 'nuevo.txt', 'old', 'uno', 'new', 'UNO']);
  Check('D3 editarlo: su copia, en la papelera de la raiz', X.Bien and Crudo(Unidad + '\nuevo.txt').StartsWith('UNO') and
    TDirectory.Exists(Unidad + '\' + PAPELERA) and not Existe(Aqui + '\' + PAPELERA), Copy(X.T, 1, 300));
  X := Llama_('delphi_move', ['path', VQ + 'nuevo.txt', 'dest', VQ + 'sub\movido.txt']);
  Check('D3 moverlo a una carpeta de la raiz', X.Bien and TFile.Exists(Unidad + '\sub\movido.txt') and not Existe(Unidad + '\nuevo.txt'),
    Copy(X.T, 1, 300));
  X := Llama_('delphi_move', ['path', VQ + 'sub\movido.txt', 'dest', VQ + 'vuelta.txt']);
  Check('D3 ...y de vuelta a la raiz misma', X.Bien and TFile.Exists(Unidad + '\vuelta.txt'), Copy(X.T, 1, 300));
  X := Llama_('delphi_delete', ['path', VQ + 'vuelta.txt']);
  Check('D3 borrarlo: a la papelera de la raiz', X.Bien and not Existe(Unidad + '\vuelta.txt') and ContainsText(X.T, VQ) and
    X.T.Contains(PAPELERA), Copy(X.T, 1, 300));
end;

procedure TRaizUnidad.LaRaizMisma;
begin
  // D4 la raiz misma
  var X := Llama_('delphi_delete', ['path', VQ]);
  Check('D4 la raiz-unidad no se borra, y lo dice con su barra', Abre(X.T, SR_ROOT_ITSELF_FMT) and X.T.Contains('"' + VQ + '"') and
    TFile.Exists(Unidad + '\raiz.txt'), Copy(X.T, 1, 300));
  X := Llama_('delphi_move', ['path', VQ, 'dest', VQ + 'sub\otra']);
  Check('D4 ...ni se mueve, con la misma negativa', Abre(X.T, SR_ROOT_ITSELF_FMT) and X.T.Contains('"' + VQ + '"') and
    TFile.Exists(Unidad + '\raiz.txt'), Copy(X.T, 1, 300));
  // D5 fuera, y la unidad a secas
  X := Llama_('delphi_read', ['path', Fuera + '\victima.txt']);
  Check('D5 fuera sigue fuera, y la negativa nombra la raiz con su barra', Abre(X.T, SR_JAIL_FMT) and X.T.Contains(VQ), Copy(X.T, 1, 300));
  var ASecas := VQ.TrimRight(['\']);
  X := Llama_('delphi_list', ['root', ASecas, 'dirs', True]);
  // la lista es la de GUARD-002 (1.22.2): la raiz con su barra, y detras la de referencia, marcada
  Check(Format('D5 la unidad a secas (%s) no es la raiz: se niega, y la negativa ensena la raiz con su barra', [ASecas]), Abre(X.T,
    SR_GUARD_RUTA_RELATIVA_FMT) and X.T.Contains('(' + VQ + ',') and X.T.Contains(VR + ' (read-only)'), Copy(X.T, 1, 300));
end;

procedure TRaizUnidad.LaReferencia;
begin
  // D6 la referencia-unidad
  var X := Llama_('delphi_read', ['path', VR + 'ref.txt']);
  Check('D6 una referencia que es una unidad entera se lee', X.Bien and X.T.Contains('de referencia'), Copy(X.T, 1, 200));
  X := Llama_('delphi_textedit', ['path', VR + 'x.txt', 'create', True, 'content', 'x'#10]);
  Check('D6 ...y no se escribe, y la negativa la nombra con su barra', Abre(X.T, SR_REFERENCE_ROOT_FMT) and (Veces(VR, X.T) >= 2) and
    not Existe(Referencia + '\x.txt'), Copy(X.T, 1, 300));
  X := Llama_('delphi_list', ['root', VR, 'pattern', '*.txt']);
  Check('D6 ...y se lista desde su raiz', X.Bien and Alguno(DeCadaGrupo(X.Sc), function(const F: TJson): Boolean
    begin
      Result := F['path'].Txt.Contains('ref.txt');
    end), Copy(X.T, 1, 300));
  // D7 ReadOnlyPaths relativo bajo la raiz-unidad
  X := Llama_('delphi_read', ['path', VQ + 'vendor\v.txt']);
  var SeLee := X.Bien and X.T.Contains('de terceros');
  X := Llama_('delphi_textedit', ['path', VQ + 'vendor\v.txt', 'old', 'de terceros', 'new', 'mio']);
  Check('D7 un ReadOnlyPaths relativo bajo la raiz-unidad: se lee y no se escribe', SeLee and Abre(X.T, SR_READONLY_PATH_FMT) and
    Crudo(Unidad + '\vendor\v.txt').Contains('de terceros'), Copy(X.T, 1, 300));
end;

procedure TRaizUnidad.ElVault;
begin
  // D8 el vault-unidad
  var X := Llama_('vault_read', ['path', 'nota.md']);
  Check('D8 un vault que es una unidad entera: vault_read lee su nota', X.Bien and X.T.Contains('2|uno'), Copy(X.T, 1, 300));
  X := Llama_('delphi_read', ['path', VV + 'nota.md']);
  Check('D8 ...y las tools de codigo no entran en el: es el vault, no "fuera"', Abre(X.T, SR_VAULT_NOT_CODE) and not X.T.Contains('uno'),
    Copy(X.T, 1, 300));
  X := Llama_('vault_create', ['path', 'nueva.md', 'content', '# nueva'#10]);
  Check('D8 ...y vault_create escribe en su raiz', X.Bien and TFile.Exists(Boveda + '\nueva.md'), Copy(X.T, 1, 300));
  // D9 git NO se mide aqui: para git una unidad de subst es la carpeta de debajo, la nombra por ella y la jaula, que juzga por lo declarado,
  // la niega (GIT-041; es lo que docs/CONFIGURATION.md dice de una letra de subst desde la 1.8.2). Con una letra de RED que es la raiz
  // entera, la regla que traduce lo que contesta git la miden las unitarias (LspTests.Rutas, LaRaizDeLaUnidadLlevaSuBarra)
  Writeln('NOTA D9: git sobre una raiz-unidad no se mide con una unidad de subst (git la nombra por la carpeta de debajo: GIT-041, como dice ' +
    'docs/CONFIGURATION.md de una letra de subst)');
end;

procedure TRaizUnidad.UnProyecto;
begin
  // D10 un proyecto
  var X := Llama_('delphi_create', ['kind', 'project-console', 'name', 'RU', 'dir', VQ + 'proyecto']);
  Check('D10 un proyecto en la raiz-unidad se crea', X.Bien and TFile.Exists(Unidad + '\proyecto\RU.dproj'), Copy(X.T, 1, 300));
  X := Llama_('delphi_projects', ['root', VQ]);
  Check('D10 ...delphi_projects lo encuentra desde la raiz', X.Bien and X.T.Contains('RU.dproj'), Copy(X.T, 1, 300));
  X := Llama_('delphi_symbols', ['path', VQ + 'proyecto\RU.dpr']);
  Check('D10 ...el motor contesta (symbols)', X.Bien, Copy(X.T, 1, 300));
  X := Llama_('delphi_build', ['project', VQ + 'proyecto\RU.dproj', 'platform', 'Win64'], 600);
  Check('D10 ...y compila', X.Bien and X.Sc['success'].Si, Copy(X.T, 1, 400));
end;

procedure TRaizUnidad.LaUnidadASecas(APuerto: Integer);
begin
  // D12 la raiz escrita como la unidad a secas
  var C2: TCliente := Cliente(APuerto, 'ru2', 180, 'raiz-unidad-2');
  var Suyas := Pide(C2, 'delphi_workspace', [], 120).Sc['roots'];
  var X := Pide(C2, 'delphi_read', ['path', VQ + 'raiz.txt'], 120);
  Check(Format('D12 una raiz escrita como la unidad a secas (Roots=%s) es la raiz de la unidad', [Q]), Iguales(Suyas.Textos, [VQ]) and
    X.T.Contains('AGUJA-RU'), Dice([Suyas.Txt, Copy(X.T, 1, 200)]));
  var C3: TCliente := Cliente(APuerto, 'ru3', 180, 'raiz-unidad-3');
  X := Pide(C3, 'delphi_textedit', ['path', VQ + 'ro3.txt', 'create', True, 'content', 'x'#10], 120);
  Check(Format('D12 ...y un ReadOnlyPaths escrito asi (ReadOnlyPaths=%s) protege la unidad entera', [Q]), Abre(X.T, SR_READONLY_PATH_FMT) and
    not Existe(Unidad + '\ro3.txt'), Copy(X.T, 1, 300));
end;

procedure TRaizUnidad.LaTemporal;
begin
  // D11 la temporal
  var X := Llama_('delphi_package', ['dir', VQ + 'sub', 'outfile', VQ + 'sub.zip']);
  // (revisor de baterias, 18-oct-2026) desde 2af de la 1.18.2 el servidor no deja temporales en las raices: "aqui vacia" queda de guarda; lo
  // que mide es que el zip va DONDE se pidio en la unidad y nada cae en su carpeta actual
  Check('D11 el zip va donde se pidio en la unidad y nada cae en la carpeta actual del servidor', X.Bien and TFile.Exists(Unidad + '\sub.zip') and
    (Nombres(Aqui) = nil), Dice([Copy(X.T, 1, 200), Junta(Nombres(Aqui))]));
  // Las capturas viven en la casa del SERVIDOR, no en una raiz (2af de la 1.18.2). Un png con forma de captura plantado en la raiz-unidad NO
  // es nuestro: se lee y no se borra
  var Cap := Unidad + '\' + TEMPORALES + '\desktop\cap.png';
  CreaCarpeta(ExtractFileDir(Cap));
  EscribeCrudo(Cap, #$0089'PNG'#13#10#26#10 + StringOfChar('0', 64));
  X := Llama_('delphi_fetch', ['path', VQ + TEMPORALES + '\desktop\cap.png', 'offset', 0]);
  var J := TJson.De(X.T);
  Check('D11 ...y un png con forma de captura en la raiz-unidad se lee, pero no es nuestro y no se borra', (J['bytes'].Num > 0) and
    not J['consumedOnServer'].Si and TFile.Exists(Cap), Copy(X.T, 1, 300));
end;

procedure TRaizUnidad.LaPapelera(ACliente: TCliente);

  function EnBorrados(const AMasca: string; ACarpetas: Boolean): TArray<string>;
  begin
    Result := nil;
    for var Dia in Nombres(Fuera + '\' + PAPELERA) do
      Result := Result + LosQue(Entradas(Fuera + '\' + PAPELERA + '\' + Dia + '\' + CAJON_BORRADOS, AMasca), function(const P: string): Boolean
        begin
          Result := TDirectory.Exists(P) = ACarpetas;
        end);
  end;

begin
  // D14 la papelera de una raiz, vacia otra vez: no quedan sus carpetas
  Pide(ACliente, 'delphi_textedit', ['path', Fuera + '\d14.txt', 'create', True, 'content', 'x'#10], 120);
  Pide(ACliente, 'delphi_delete', ['path', Fuera + '\d14.txt'], 120);
  var Copias_ := LosQue(EnBorrados('*', False), function(const P: string): Boolean
    begin
      Result := not EsMarcaDeDueno(ExtractFileName(P));
    end);
  var T := if Copias_ <> nil then Pide(ACliente, 'delphi_delete', ['path', Copias_[0], 'purge', True], 120).T else '(sin copia)';
  Check('D14 purgar la ultima copia de la papelera no deja sus carpetas vacias en la raiz', (Length(Copias_) = 1) and not Fallo(T) and
    not Existe(Fuera + '\' + PAPELERA), Dice([Junta(Copias_), Copy(T, 1, 160)]));
  // D15 la purga, por donde esta de verdad lo que le nombran
  var Vivo := Fuera + '\vivo';
  CreaCarpeta(Vivo);
  EscribeDos(Vivo + '\dato.txt', 'vivo'#10);
  Junction(Fuera + '\lnk', Vivo);
  Pide(ACliente, 'delphi_delete', ['path', Fuera + '\lnk'], 120);
  var Enl := EnBorrados('lnk*', True);
  T := if Enl <> nil then Pide(ACliente, 'delphi_delete', ['path', Enl[0] + '\dato.txt', 'purge', True], 120).T else
    '(el enlace no esta en la papelera)';
  Check('D15 purgar un fichero a traves de un enlace que esta en la papelera no borra el fichero vivo de detras', (Length(Enl) = 1) and Abre(T,
    SR_FILE_PURGE_ONLY_TRASH) and TFile.Exists(Vivo + '\dato.txt'), Dice([Copy(T, 1, 200), TFile.Exists(Vivo + '\dato.txt')]));
  for var P in Enl do
    if EsEnlace(P) then
      QuitaCarpeta(P); // quita el enlace de la papelera, nunca lo de detras
end;

procedure TRaizUnidad.Mide;
begin
  Unidad := Base + '\unidad'; // sera la raiz
  try
    Monta;
    EscribeDos(Unidad + '\srv\settings.ini', Format('[Server]'#10'BindIP=127.0.0.1'#10#10 +
      '[Workspace.RU]'#10'Token=ru'#10'Roots=%s\'#10'ReadOnlyRoots=%s\'#10'ReadOnlyPaths=vendor'#10'VaultPath=%s\'#10'VaultReadOnly=0'#10#10,
      [Q, R, V]) +
      // la unidad A SECAS es su raiz: con el servidor en esa unidad, GetFullPath("Q:") era la carpeta desde la que corre
      Format('[Workspace.RU2]'#10'Token=ru2'#10'Roots=%s'#10#10, [Q]) +
      // ...y lo mismo en un ReadOnlyPaths: protege la unidad, no esa carpeta
      Format('[Workspace.RU3]'#10'Token=ru3'#10'Roots=%s\'#10'ReadOnlyPaths=%s'#10#10, [Q, Q]) +
      // el de la PRIMERA llamada, con su raiz en otra unidad (D13)
      Format('[Workspace.RU0]'#10'Token=ru0'#10'Roots=%s'#10#10, [Fuera]));
    var Puerto := PuertoLibre;
    // la carpeta ACTUAL del servidor, una subcarpeta de la unidad que es su raiz
    var Proc := ArrancaHttp(Puerto, nil, Q + '\srv\' + ExtractFileName(Exe), False, Base + '\arranque.txt', Q + '\srv\aqui');
    // D13: la primera llamada, de OTRO workspace con su raiz en otra unidad
    var C0: TCliente := Cliente(Puerto, 'ru0', 180, 'raiz-unidad-0');
    var Primera := Pide(C0, 'delphi_workspace', [], 120).Sc['roots'];
    Srv := Cliente(Puerto, 'ru', 180, 'raiz-unidad');
    Check(Format('D13 (control) la primera llamada al servidor la hizo otro workspace, con su raiz en %s:', [Fuera[1]]),
      Iguales(Primera.Textos, [Virtual(Fuera)]), Primera.Txt);
    LoQueEnsena;
    LeeYEscribe;
    LaRaizMisma;
    LaReferencia;
    ElVault;
    UnProyecto;
    LaUnidadASecas(Puerto);
    LaTemporal;
    LaPapelera(C0);
    var X := Llama_('delphi_package', ['dir', VQ]);
    Check('D11 delphi_package de la raiz-unidad sin outfile: dice que hace falta (PKG-004), no "ruta relativa"', Abre(X.T,
      SR_PACKAGE_RAIZ_SIN_OUTFILE_FMT) and X.T.Contains('(' + VQ + ')'), Copy(X.T, 1, 300));
    Para(Proc);
  finally
    for var U in [Q, R, V] do
      if U <> '' then
        DesmontaUnidad(U);
  end;
  var Quedan := LosQue([Q, R, V], function(const U: string): Boolean
    begin
      Result := TDirectory.Exists(U + '\');
    end);
  Check('las unidades de prueba se han quitado', Quedan = nil, Junta(Quedan));
  // La regla, en el codigo: la barra final solo la quitan las dos funciones de Lsp.NetDrives (SinBarraFinal para usar o ensenar una ruta,
  // PrefijoSinBarra para hacer cuentas con su texto). Una llamada suelta a la de la RTL es por donde una raiz-unidad vuelve a quedarse en "N:"
  if SinFuentes('quien quita la barra final') then
    Exit;
  var Fuentes := Ficheros(Repo + '\src\Server', '*.pas');
  var Sueltos := SoloNombres(LosQue(Fuentes, function(const F: string): Boolean
    begin
      Result := not SameText(ExtractFileName(F), 'Lsp.NetDrives.pas') and
        TRegEx.IsMatch(SinComentarios(TextoUtf8(F)), '\bExcludeTrailingPathDelimiter\b');
    end));
  Check('nadie quita la barra final por su cuenta (solo Lsp.NetDrives llama a la de la RTL)', (Length(Fuentes) > 30) and (Sueltos = nil),
    Junta(Sueltos));
end;

initialization
  Apunta('raiz_unidad', 'raiz-unidad battery', TRaizUnidad);

end.
