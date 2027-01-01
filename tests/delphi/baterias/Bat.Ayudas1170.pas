unit Bat.Ayudas1170;

{ Lo que confundio a Hermes en la validacion de la 1.16.0, contestado desde
  el servidor (David, 7-oct-2026: "analizar donde se confunde a ver si le
  podemos ayudar nosotros desde el server").

    H1  delphi_build de un .dpr compila por su .dproj (DprojDe), como resuelven
        delphi_config y delphi_test; antes BUILD-016 "no es un proyecto".
    H2  control: un fichero que no es un proyecto sigue siendo BUILD-016.
    H3  delphi_config view dice defaultPlatform, la MISMA que compila
        delphi_build sin platform= (summary y platforms).
    H4  un log search= vacio dice lo que recibio git (-S<texto>) y como
        comprobar el texto (GIT-058); el texto "Oben" del fichero de Hermes,
        buscado como "Open".
    H5  control: search= con el texto bien escrito encuentra su commit; otra
        consulta vacia (el rango ref=HEAD to=HEAD) repite lo que recibio git SIN
        la pista de search; una orden que escribe y calla no repite sus
        argumentos.
    H6  1.19.0: delphi_git no tiene args. El mensaje de un commit o un tag va
        en message= y los dos se hacen (args, GIT-068: test_git_argfilter).
    H7  worktree con una accion que no tiene -> GIT-014, que dice que path y
        ref van con action=add.
    H8  REPORT-005 dice cuantos caracteres guardo y como acaba (el informe
        final de Hermes llego cortado a 4.000 por su lado).
    H9  delphi_help tasks dice que faltan las vault_* y por que: sin vault (lo
        que vio Hermes: 37 tools donde la documentacion dice 42), con el vault
        de solo lectura; control: con vault de escritura, ninguna nota.
    H10 delphi_paserver se llama "profile" como delphi_build y delphi_desktop:
        tools/list lo anuncia asi, "name" sigue valiendo (alias, la misma
        respuesta) y PAS-051 nombra "profile".
    H11 reseat-sdk y remove-sdk toman solo "sdk": "name" valia de reserva y,
        llamado "profile", nombraria un SDK con un perfil -> PAS-051.
    H12 la puerta del nombre de un perfil (PAS-015) mira "profile" Y "name":
        leia la clave cruda "name", y al renombrar, un "bad name!" paso y se
        hizo un .profile de verdad en el APPDATA (test_paserver, 7-oct-2026). El
        host es uno que nadie permite: si la puerta fallara, add-profile se
        pararia en RemoteHosts y no crearia nada.

  De tests\python\test_ayudas_1170.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TAyudas1170 = class(TPrueba)
  strict private
    function J(const T: string): TJson;
    function Frase(const Nombre: string; N: Integer = 40): string;
  public
    procedure Mide; override;
  end;

function TAyudas1170.J(const T: string): TJson;
begin
  Result := TJson.De(T);
end;

{ El principio de un texto del catalogo que no lleva etiqueta. }
function TAyudas1170.Frase(const Nombre: string; N: Integer = 40): string;
begin
  Result := Copy((Nombre).Trim, 1, N);
end;

procedure TAyudas1170.Mide;
begin
  var Vault := Base + '\vault';
  for var D in [Jaula, Vault] do
    CreaCarpeta(D);
  EscribeDos(Vault + '\AGENTS-VAULT.md', '# reglas'#10);
  var Srv_: TCliente := Arranca([], 900);
  var Servidores: TArray<TCliente> := [Srv_];
  try
    // H1-H3: el proyecto por su .dpr, la plataforma por defecto
    Srv_.Call('delphi_create', ['kind', 'project-console', 'name', 'PC', 'dir', Jaula + '\PC']);
    var D_2 := Jaula + '\PC\PC.dproj';
    var Sale := Srv_.Call('delphi_build', ['project', Jaula + '\PC\PC.dpr'], 900);
    var Jb := J(Sale);
    Check('H1 delphi_build de un .dpr compila por su .dproj (antes BUILD-016)', Jb['success'].Si and
      not Es(Sale, SR_BUILD_NOT_A_PROJECT_FMT), Copy(Sale, 1, 300));
    var Md := Jaula + '\PC\NOTAS.md';
    EscribeDos(Md, '# notas'#10);
    Sale := Srv_.Call('delphi_build', ['project', Md], 120);
    Check('H2 control: lo que no es un proyecto sigue siendo BUILD-016', Es(Sale, SR_BUILD_NOT_A_PROJECT_FMT),
      Copy(Sale, 1, 200));
    var Vista := J(Srv_.Call('delphi_config', ['project', D_2]));
    var Plats := J(Srv_.Call('delphi_config', ['project', D_2, 'section', 'platforms']));
    Check('H3 view dice defaultPlatform, la que compila delphi_build sin platform= (summary y platforms)',
      Vista['defaultPlatform'].Algo and (Vista['defaultPlatform'].Txt = Jb['platform'].Txt) and
      (Plats['defaultPlatform'].Txt = Vista['defaultPlatform'].Txt),
      Format('%s / %s / build %s', [Vista['defaultPlatform'].Txt, Plats['defaultPlatform'].Txt, Jb['platform'].Txt]));
    // H4-H7: git
    var R := Jaula + '\repo';
    CreaCarpeta(R);
    Srv_.Call('delphi_git', ['repo', R, 'command', 'init']);
    Srv_.Call('delphi_git', ['repo', R, 'command', 'config', 'name', 'user.name', 'message', 'Bateria']);
    Srv_.Call('delphi_git', ['repo', R, 'command', 'config', 'name', 'user.email', 'message', 'b@x.local']);
    // la errata de Hermes
    EscribeDos(R + '\open.txt', 'Oben test 1.17.0'#10);
    Srv_.Call('delphi_git', ['repo', R, 'command', 'add', 'paths', Lista(['open.txt'])]);
    Srv_.Call('delphi_git', ['repo', R, 'command', 'commit', 'message', 'add open.txt']);
    // 1.19.0: el texto va en search= y el servidor compone -S<texto>
    Sale := Srv_.Call('delphi_git', ['repo', R, 'command', 'log', 'search', 'Open']);
    Check('H4 log search vacio: dice lo que recibio git (-SOpen) y como comprobar el texto (GIT-058)',
      Es(Sale, SN_GIT_CONSULTA_VACIA_FMT) and Sale.Contains('-SOpen') and Es(Sale, SN_GIT_PICKAXE_VACIO), Copy(Sale, 1, 300));
    Sale := Srv_.Call('delphi_git', ['repo', R, 'command', 'log', 'search', 'Oben']);
    // 1.19.0: sin --author; otra consulta vacia es el rango HEAD..HEAD
    var Vacia := Srv_.Call('delphi_git', ['repo', R, 'command', 'log', 'ref', 'HEAD', 'to', 'HEAD']);
    var Tag := Srv_.Call('delphi_git', ['repo', R, 'command', 'tag', 'name', 'ligero1170']);
    Check('H5 control: search bien escrito encuentra su commit; otra consulta vacia repite lo recibido sin la pista de ' +
        'search; una orden que escribe y calla no repite sus argumentos', Sale.Contains('add open.txt') and
      Vacia.Contains('HEAD..HEAD') and not Es(Vacia, SN_GIT_PICKAXE_VACIO) and Es(Vacia, SN_GIT_CONSULTA_VACIA_FMT) and
      not Es(Tag, SN_GIT_CONSULTA_VACIA_FMT) and Es(Tag, SN_GIT_SILENT_OK_FMT) and not Tag.Contains('ligero1170'),
      Format('%s | %s | %s', [Copy(Sale, 1, 120), Copy(Vacia, 1, 200), Copy(Tag, 1, 160)]));
    // el mensaje de un commit o un tag va en message= (la forma vieja, args, la mide UNA vez test_git_argfilter: GIT-068;
    // revisor de baterias de la 1.27)
    EscribeCrudo(R + '\open.txt', Crudo(R + '\open.txt') + 'cambio'#13#10);
    EscribeDos(R + '\nuevo.txt', 'nuevo'#10);
    Srv_.Call('delphi_git', ['repo', R, 'command', 'add', 'paths', Lista(['nuevo.txt'])]);
    var Antes := Srv_.Call('delphi_git', ['repo', R, 'command', 'log']);
    var T2 := Srv_.Call('delphi_git', ['repo', R, 'command', 'tag', 'name', 'v3', 'message', 'anotado']);
    var Tags2 := Srv_.Call('delphi_git', ['repo', R, 'command', 'tag']);
    Srv_.Call('delphi_git', ['repo', R, 'command', 'commit', 'message', 'control 1170']);
    var Control := Srv_.Call('delphi_git', ['repo', R, 'command', 'log']);
    Check('H6 el mensaje de un commit y de un tag anotado va en message=: los dos se hacen', Tags2.Contains('v3') and
      not Fallo(T2) and Control.Contains('control 1170') and not Antes.Contains('control 1170'),
      Format('%s | %s', [Copy(T2, 1, 120), Copy(Tags2, 1, 120)]));
    // una accion que worktree no tiene, GIT-014 con lo que si toma
    Sale := Srv_.Call('delphi_git', ['repo', R, 'command', 'worktree', 'action', 'otra']);
    Check('H7 worktree con una accion que no tiene -> GIT-014, que dice que path y ref van con action=add',
      Abre(Sale, SR_GIT_WORKTREE_ARGS) and Sale.Contains('action=add with path') and Sale.Contains('ref') and
      not Existe(R + '\otra'), Copy(Sale, 1, 300));
    // H8: lo que guardo un informe
    var Msg := StringOfChar('A', 100) + ' final FIN-1170';
    Sale := Srv_.Call('delphi_report', ['message', Msg + #10, 'agent', 'bateria', 'kind', 'question']);
    Check('H8 REPORT-005 dice cuantos caracteres guardo y como acaba', Es(Sale, SN_REPORT_OK_FMT) and
      Sale.Contains(Format('%d characters', [Length(Msg)])) and Sale.Contains('"...' + Cola(Msg, 60) + '"'),
      Copy(Sale, 1, 400));
    // H9: lo que tools/list no anuncia, y por que
    var Tareas := Srv_.Call('delphi_help', ['command', 'tasks']);
    var Sv: TCliente := Arranca(['DELPHI_MCP_VAULT_PATH=' + Vault, 'DELPHI_MCP_VAULT_READONLY=1'], 120, '',
      CopiaExe(Base + '\srv_ro', []));
    Servidores := Servidores + [Sv];
    var TareasRo := Sv.Call('delphi_help', ['command', 'tasks']);
    var Sw: TCliente := Arranca(['DELPHI_MCP_VAULT_PATH=' + Vault, 'DELPHI_MCP_VAULT_READONLY=0'], 120, '',
      CopiaExe(Base + '\srv_rw', []));
    Servidores := Servidores + [Sw];
    var TareasRw := Sw.Call('delphi_help', ['command', 'tasks']);
    var Sin := Frase(SF_HELP_TASKS_SIN_VAULT);
    var Lect := Frase(SF_HELP_TASKS_VAULT_LECTURA);
    Check('H9 help tasks dice que faltan las vault_* y por que (sin vault; vault de solo lectura); control: con vault ' +
        'de escritura, ninguna nota', Tareas.Contains(Sin) and not Tareas.Contains(Lect) and TareasRo.Contains(Lect) and
      not TareasRo.Contains(Sin) and not TareasRw.Contains(Sin) and not TareasRw.Contains(Lect),
      Format('%s... | %s...', [Cola(Tareas, 300), Cola(TareasRo, 200)]));
    // H10: "profile" en delphi_paserver
    var LaLista := TJson.De(Srv_.Entera('tools/list'));
    var Props := TJson.De('{}');
    for var T in LaLista['result']['tools'].Lista do
    begin
      if T['name'].Txt = 'delphi_paserver' then
        Props := T['inputSchema']['properties'];
    end;
    var ConProfile := Srv_.Call('delphi_paserver', ['command', 'test-connection', 'profile', 'noexiste1170']);
    var ConName := Srv_.Call('delphi_paserver', ['command', 'test-connection', 'name', 'noexiste1170']);
    var Sobra := Srv_.Call('delphi_paserver', ['command', 'platforms', 'profile', 'x']);
    Check('H10 delphi_paserver anuncia "profile" (no "name"); "name" sigue valiendo con la misma respuesta; PAS-051 ' +
        'nombra "profile"', Props.Trae('profile') and not Props.Trae('name') and (ConProfile = ConName) and
      not Es(ConProfile, SR_SYS_UNKNOWN_PARAM_FMT) and ConProfile.Contains('noexiste1170') and
      Es(Sobra, SR_PASERVER_NO_VA_CON_COMANDO_FMT) and Sobra.Contains('"profile"'),
      Format('%s | %s | %s | %s', [Junta(Ordena(Props.Textos)), Copy(ConProfile, 1, 150), Copy(ConName, 1, 150),
      Copy(Sobra, 1, 150)]));
    // un SDK que NO existe: el servidor de bateria usa el APPDATA real, y el mutante (el binario de antes) BORRO el
    // zorin18.sdk de verdad con 'zorin18' aqui (7-oct-2026, repuesto desde una copia de la bateria)
    var Q1 := Srv_.Call('delphi_paserver', ['command', 'remove-sdk', 'profile', 'noexiste1170']);
    var Q2 := Srv_.Call('delphi_paserver', ['command', 'reseat-sdk', 'name', 'noexiste1170']);
    // quien mando "name" lo lee nombrado asi y como se leyo (revision de la 1.17.0; desde la 1.32 lo dice ParametroQueNoVa
    // para todo alias: S2, test_alias_tecleado_132)
    Check('H11 reseat-sdk y remove-sdk toman solo "sdk": un perfil (o "name") ahi -> PAS-051 sin hacer nada',
      Todos(TArray<string>.Create(Q1, Q2), function(const Q: string): Boolean
begin
  Result := Es(Q, SR_PASERVER_NO_VA_CON_COMANDO_FMT) and Q.Contains('takes sdk');
end) and Q2.Contains('"name" does not go with') and Q2.Contains('("name" is read as "profile" here.)'),
  Format('%s | %s', [Copy(Q1, 1, 200), Copy(Q2, 1, 200)]));
    // en un comando que nunca tomo "name" no hay nota de "name", y uno sin parametros dice que no toma ninguno, no "takes ."
    // (segunda revision)
    var Q3 := Srv_.Call('delphi_paserver', ['command', 'platforms', 'profile', 'noexiste1170']);
    Check('H11 ...platforms con un perfil: PAS-051 "takes no parameters" y sin la nota de "name"',
      Es(Q3, SR_PASERVER_NO_VA_CON_COMANDO_FMT) and Q3.Contains('takes no parameters') and not Q3.Contains('is read as'),
      Copy(Q3, 1, 200));
    var Malos := Cada(['profile', 'name'], function(K: string): string
begin
  Result := Srv_.Call('delphi_paserver', ['command', 'add-profile', K, 'mal nombre!', 'host', '192.0.2.1', 'password', 'x']);
end);
    Malos := Malos + [Srv_.Call('delphi_paserver', ['command', 'test-connection', 'profile', 'mal nombre!'])];
    Check('H12 la puerta del nombre de un perfil mira "profile" y "name" (PAS-015), antes de todo',
      (Length(Malos) = 3) and Todos(Malos, function(const M: string): Boolean
begin
  Result := Abre(M, SR_PASERVER_NAME_FMT);
end), string.Join(' | ', Cada(Malos, function(M: string): string
begin
  Result := Copy(M, 1, 150);
end)));
  finally
    for var S in Servidores do
    begin
      var Uno := S;
      Cierra(Uno);
    end;
  end;
  // sys.exit: la carpeta se borra en el finally
end;

initialization
  Apunta('ayudas_1170', 'ayudas 1170 battery', TAyudas1170);

end.
