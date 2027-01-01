unit Bat.Round47;

{ Round 47: dos de las tres medidas que la 1.0.13 dejo a deber.

  La auditoria del 21-sep arreglo tres cosas sin poder medirlas, y lo dijo en
  voz alta. Aqui se pagan dos:

    C  La caida CESU-8 del decodificador de hijos. Hacia falta "un hijo que
       emita esos bytes", y lo hay sin inventar nada: `git show HEAD:fichero`
       escupe el contenido CRUDO de un fichero (desde la 1.19.0, show con
       ref=HEAD:fichero). Se versiona uno con un par
       suplente en CESU-8 (ED A0 BD ED B8 80: bien FORMADO, que es lo que mira
       LooksUtf8, e INVALIDO para el decodificador estricto) y se pide por
       delphi_git. Antes del arreglo eso mataba la llamada con "No mapping for
       the Unicode character..."; ahora cae a la red y el ASCII llega entero.

    R  (AgentTempDir con la PRIMERA raiz declarada de solo lectura) ya no se
       mide aqui: desde la 1.18.2 (2af) las capturas viven en la casa del
       servidor y no en una raiz, y desde la 1.0.16 el escritorio pide un
       perfil, asi que R1/R2 no median nada. Lo mide test_desktop_casa_1182
       (D2, D5) contra el Zorin, y sin escritorio test_captura_puertas_1182.

  La tercera (la clave de cache entre workspaces solapados) se paga en
  test_round48: un servidor, dos tokens, y el exe de la 1.0.12 de control.

  De tests\python\test_round47.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba;

{$TEXTBLOCK LF}

const
  TOK = 'r47';

type
  TRound47 = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure TRound47.Mide;
begin
  var Exedir := Base + '\srv';
  // la PRIMERA raiz, de solo lectura
  var RO := Base + '\referencia';
  // la segunda, escribible
  var RW := Base + '\trabajo';
  CreaCarpeta(Exedir + '\node');
  CreaCarpeta(RO);
  CreaCarpeta(RW);
  var Port := PuertoLibre;
  EscribeDos(Exedir + '\settings.ini', string.Join(#10,
    ['[Server]', 'BindIP=127.0.0.1', '', '[Workspace.R47]', Format('Token=%s', [TOK]), Format('Roots=%s;%s', [RO, RW]),
    Format('ReadOnlyPaths=%s', [RO]), '']));
  ArrancaHttp(Port, nil);
  // sin texto, el mensaje entero en JSON: es lo que ensena el detalle de un FAIL
  Cliente(Port, TOK, 120, 'r47');
  // C El fichero lo planta la bateria A MANO: son bytes que ninguna tool de edicion escribiria. El par suplente en CESU-8 va
  // entre dos marcas ASCII.
  var ElRepo := RW + '\cesu';
  CreaCarpeta(ElRepo);
  var Veneno := 'MARCA-ANTES ' + #$00ED#$00A0#$00BD#$00ED#$00B8#$0080 + ' MARCA-DESPUES'#10;
  EscribeCrudo(ElRepo + '\cesu.txt', Veneno);
  Llama('delphi_git', ['repo', ElRepo, 'command', 'init']);
  // 1.19.0: sin args; cada comando con sus campos
  Llama('delphi_git', ['repo', ElRepo, 'command', 'config', 'name', 'user.name', 'message', 'r47']);
  Llama('delphi_git', ['repo', ElRepo, 'command', 'config', 'name', 'user.email', 'message', 'r47@example.invalid']);
  Llama('delphi_git', ['repo', ElRepo, 'command', 'add', 'paths', Lista(['cesu.txt'])]);
  var C := Llama('delphi_git', ['repo', ElRepo, 'command', 'commit', 'message', 'fichero con un par suplente CESU-8']);
  Check('C0 el fichero venenoso queda versionado', C.StartsWith('exit=0'), Copy(C, 1, 200));
  var S := Llama('delphi_git', ['repo', ElRepo, 'command', 'show', 'ref', 'HEAD:cesu.txt']);
  // la llamada VIVA: git contesto (exit=0) y su salida llego; no basta con que no diga "No mapping" (un timeout tampoco lo
  // dice)
  Check('C1 un hijo que emite CESU-8 ya no mata la llamada', S.StartsWith('exit=0') and not S.Contains('No mapping') and
    (Resultado(S) <> 'INTERNAL'), Copy(S, 1, 240));
  Check('C2 ...y el ASCII de los dos lados llega entero', S.Contains('MARCA-ANTES') and S.Contains('MARCA-DESPUES'),
    Copy(S, 1, 240));
  // S delphi_search filtra los artefactos como su gemela delphi_list: sobre la ruta RELATIVA a la raiz, y si nombras la
  // carpeta de compilacion es que la quieres ver. Filtraba la absoluta: buscar DENTRO de Win64\Release devolvia cero, en
  // silencio.
  var Salida := RW + '\proy\Win64\Release';
  CreaCarpeta(Salida);
  EscribeDos(Salida + '\Generado.pas', '''
    unit Generado;
    // agujaenelartefacto
    interface
    implementation
    end.

    ''');
  var A := Llama('delphi_search', ['root', RW + '\proy', 'query', 'agujaenelartefacto']);
  // una busqueda de VERDAD (su JSON con hits) que no trae el artefacto
  Check('S1 desde arriba, la carpeta de compilacion sigue oculta', TJson.De(A)['folders'].EsLista and
    not A.Contains('Generado.pas'), Copy(A, 1, 200));
  var B := Llama('delphi_search', ['root', Salida, 'query', 'agujaenelartefacto']);
  Check('S2 nombrada como raiz, se busca dentro (como hace delphi_list)', B.Contains('Generado.pas'), Copy(B, 1, 200));
  // P La papelera de una carpeta que NADIE edita ya se purga: el recorredor de delphi_list pasa por delante y tira lo caducado
  // (>15 dias). Antes la purga solo salia de BackupFile, asi que esas copias eran para siempre. Recorrer las raices al
  // arrancar se midio y se descarto (5,9 s).
  var Quieta := RW + '\quieta\' + PAPELERA;
  CreaCarpeta(Quieta + '\20200101');
  EscribeDos(Quieta + '\20200101\Vieja.pas', 'x');
  var Hoy := FormatDateTime('yyyymmdd', Date);
  CreaCarpeta(Quieta + '\' + Hoy);
  EscribeDos(Quieta + '\' + Hoy + '\Reciente.pas', 'x');
  // ...y la misma trampa bajo la raiz de SOLO LECTURA: ahi no se toca nada.
  var Intocable := RO + '\vendor\' + PAPELERA + '\20200101';
  CreaCarpeta(Intocable);
  EscribeDos(Intocable + '\Ajena.pas', 'x');
  Llama('delphi_list', ['root', RW]);
  var Lro := Llama('delphi_list', ['root', RO]);
  Check('P1 un listado que pasa por delante tira la carpeta de dia caducada', not Existe(Quieta + '\20200101'),
    Junta(Nombres(Quieta)));
  Check('P2 ...y deja en paz la reciente', Existe(Quieta + '\' + Hoy + '\Reciente.pas'), Junta(Nombres(Quieta)));
  // el listado de la referencia se HIZO (su JSON) y aun asi no purgo: si la llamada fallaba, "sigue ahi" pasaba sin que el
  // recorredor pasara
  Check('P3 bajo ReadOnlyPaths no se purga nada: se lee, no se toca', TJson.De(Lro)['folders'].EsLista and
    Existe(Intocable + '\Ajena.pas'), Dice([Intocable, Copy(Lro, 1, 160)]));
end;

initialization
  Apunta('round47', 'test_round47', TRound47);

end.
