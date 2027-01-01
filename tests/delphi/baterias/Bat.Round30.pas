unit Bat.Round30;

{ Round 30 - delphi_adb_linux: el escritorio Linux de un target, como
  delphi_adb da el de un Android (v0.96, nacida la noche del 18-sep despues de
  construir y medir el nodo contra el Fedora real).

  Aqui se comprueba el CONTRATO, que es lo que un agente ve antes de tener
  target: que la tool existe, que su descripcion ENSENA el flujo (capturar,
  mirar, medir, pulsar), y que rechaza con motivo claro lo que no puede hacer.
  Lo que necesita maquina viva -capturar y pulsar de verdad- se prueba a mano
  contra el Fedora; aqui no se finge.

  De tests\python\test_round30.py. }

interface

implementation

uses
  System.SysUtils, System.JSON, Bat.Ide, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  LA_CRLF = #13#10;

type
  TRound30 = class(TPrueba)
  strict private
    function ToolInfo(const Nombre: string): TJson;
  public
    procedure Mide; override;
  end;

function TRound30.ToolInfo(const Nombre: string): TJson;
begin
  var R := TJson.De(Srv.Entera('tools/list', nil, 30));
  for var TLeido in R['result']['tools'].Lista do
  begin
    if TLeido.Debe('name').Txt = Nombre then
      Exit(TLeido);
  end;
  Result := TJson.De('');
end;

procedure TRound30.Mide;
begin
  // su carpeta: la jaula, su PROPIA copia del servidor (antes corria el compilado en su sitio) y el cebo de fuera de la jaula
  var DIR := Base + '\jail';
  CreaCarpeta(DIR);
  var LA_BASE := string.Join(LA_CRLF, ['unit Round30;', '', 'interface', '', 'type', '  TCosa = class', '  private',
    '    FValor: Integer;', '  public', '    procedure Existente;', '    procedure Preparada(Sender: TObject);', '  end;', '',
    'implementation', '', 'procedure TCosa.Existente;', 'begin', '  FValor := 1;', 'end;', '', 'end.', '']);
  var Env := TJSONObject.Create;
  Anade(Env, ['DELPHI_MCP_ROOTS', DIR]);
  // v0.98: delphi_adb_linux pasa por los MISMOS interruptores que remote-run
  Anade(Env, ['DELPHI_MCP_ALLOW_REMOTE_RUN', '1']);
  Anade(Env, ['DELPHI_MCP_REMOTE_RUN_PROJECTS', 'all']);
  Anade(Env, ['DELPHI_MCP_DESKTOP_HOSTS', '*']);
  // perfil FALSO 'x' (Linux64) en un APPDATA de prueba: la puerta ProfileHostDenido falla cerrado desde 1.15.1 (antes 'x'
  // inexistente pasaba). Las validaciones de argumentos (tap/type sin datos) ya se comprueban ANTES de la puerta; 'key' y la
  // captura necesitan el destino, por eso el perfil ha de EXISTIR. Linux64 para que los mensajes sean los de Linux, como
  // cuando 'x' no existia (EsWin=False).
  var Adx := AppdataPerfil(Base, 'x', '127.0.0.1', 'Linux64');
  var Hx := '127.0.0.1';
  Anade(Env, ['APPDATA', Adx]);
  Anade(Env, ['DELPHI_MCP_REMOTE_HOSTS', Hx]);
  Arranca(EntornoDe(Env));
  // 1.0.16: la tool es delphi_desktop (el destino es el perfil, Linux o Windows); delphi_adb_linux quedo un par de releases
  // como alias en desuso y ya no existe.
  var T := ToolInfo('delphi_desktop');
  Check('la tool existe', T.Hay, 'no aparece en tools/list');
  var A := ToolInfo('delphi_adb_linux');
  // ausente del censo que SI se leyo (delphi_desktop esta): un tools/list fallido tambien devolvia None para el alias
  Check('el alias delphi_adb_linux ya no esta registrado', T.Hay and not A.Hay, Copy(A['description'].Txt, 1, 120));
  // 1.13.0 (revisor de tokens): lo que el parametro command ya explica no se repite en la descripcion; el contrato es la
  // descripcion MAS sus parametros, y estos checks miran los dos
  var Desc := T['description'].Txt + ' ' + T['inputSchema']['properties']['command']['description'].Txt;
  Check('su descripcion ensena el flujo (captura -> mide -> pulsa)', Desc.Contains('screenshot') and
    Desc.ToLower.Contains('measured on'), Copy(Desc, 1, 200));
  Check('avisa de que la escala la convierte el nodo', Desc.Contains('node handles the screen scale'), Copy(Desc, 1, 200));
  Check('dice que el escritorio es del TARGET, no del agente', Desc.Contains('PAServer profile'), Copy(Desc, 1, 200));
  Check('cuenta como alcanzar una ventana tapada', Desc.ToLower.Contains('covers') or Desc.ToLower.Contains('covered'),
    Copy(Desc, 1, 240));
  var Props := T['inputSchema']['properties'];
  for var P in ['command', 'profile', 'project', 'x', 'y', 'code', 'text'] do
    Check(Format('el esquema declara "%s"', [P]), Props.Trae(P), Junta(Ordena(Props.Textos)));
  Check('el parametro x dice que se mide SOBRE la captura', Props['x']['description'].Txt.ToUpper.Contains('SCREENSHOT'),
    Props['x'].Txt);
  // (D19 de la 1.29.3: lo de "pulsa antes" lo decian la descripcion, command y text; para que scroll cupiera en el presupuesto
  // de tools/list se quedo en las dos primeras, que es donde se mira)
  Check('el contrato avisa de que type con x,y pulsa antes', Desc.Contains('presses there first'), Copy(Desc, 1, 300));
  Check('el command cuenta que type con x,y es UN solo viaje', Desc.Contains('in one trip'), Copy(Desc, 1, 300));
  Check('el parametro code avisa de que son codigos Linux, no X11', Props['code']['description'].Trae('X11'),
    Props['code'].Txt);
  var Proj := DIR + '\Nodo.dproj';
  Escribe(Proj, Crlf('<Project/>'));
  var R := Llama('delphi_desktop', ['command', 'bailar', 'profile', 'x', 'project', Proj]);
  Check('un command inventado se rechaza con la lista buena', Rechazado(R) and Es(R, SR_ADBLINUX_CMD), Copy(R, 1, 160));
  // 1.30.0: "windows" era el nombre viejo de overview, aceptado sin anunciarse; un agente que pedia la LISTA de ventanas abria
  // en Linux la vista de actividades (informe de Fable, 28-nov-2026). Fuera: un comando que no existe, rechazado antes de
  // llegar al destino, y la negativa dice donde esta la lista
  R := Llama('delphi_desktop', ['command', 'windows', 'profile', 'x', 'project', Proj]);
  Check('command=windows ya no es overview: DESK-011, y dice que la lista viene en "windows" de cada captura',
    Rechazado(R) and Es(R, SR_ADBLINUX_CMD) and R.Contains('with every capture'), Copy(R, 1, 300));
  R := Llama('delphi_desktop', ['command', 'tap', 'profile', 'x', 'project', Proj]);
  Check('tap sin coordenadas se rechaza diciendo de donde salen', Rechazado(R) and Es(R, SR_DESKTOP_NEEDXY_FMT) and
    R.Contains(TrozoDeFormato(SR_DESKTOP_NEEDXY_FMT, 0, ['tap'])), Copy(R, 1, 160));
  R := Llama('delphi_desktop', ['command', 'type', 'profile', 'x', 'project', Proj]);
  Check('type sin texto se rechaza y explica el gesto de un solo viaje', Rechazado(R) and Es(R, SR_ADBLINUX_NEEDTEXT),
    Copy(R, 1, 200));
  R := Llama('delphi_desktop', ['command', 'key', 'profile', 'x', 'project', Proj]);
  Check('key sin codigo se rechaza con ejemplos', Rechazado(R) and Es(R, SR_ADBLINUX_NEEDCODE), Copy(R, 1, 160));
  // El cebo va en una carpeta PROPIA y se recoge. Estaba suelto en la raiz de %TEMP% y ahi se quedaba: un .dproj de 10 bytes
  // llamado literalmente "fuera-de-la-jaula" que el 2026-09-21 resulto ser el proyecto que adoptaban las units de OTRAS
  // baterias, porque la busqueda de configuracion subia ocho niveles sin mirar la jaula. Tres baterias pasaban en verde
  // apoyadas en la basura de esta. Una bateria no deja nada en la maquina, y menos fuera de una jaula. Ahora vive en la
  // carpeta de ESTA bateria, al lado de la jaula (no por encima: la subida no la cruza), y se recoge igual.
  var Cebo := Base + '\fuera';
  CreaCarpeta(Cebo);
  var Fuera := Cebo + '\fuera-de-la-jaula.dproj';
  Escribe(Fuera, Crlf('<Project/>'));
  try
    R := Llama('delphi_desktop', ['command', 'screenshot', 'profile', 'x', 'project', Fuera]);
    // por la JAULA, no por cualquier cosa (el perfil "x" tampoco existe)
    Check('un proyecto fuera de la jaula se rechaza', Rechazado(R) and Es(R, SR_JAIL_FMT), Copy(R, 1, 160));
  finally
    Borra(Cebo);
  end;
  Writeln;
  // 1.0.18: key takes modifiers by name on both targets; an unknown one is refused naming the valid four, before anything
  // travels to any target
  R := Llama('delphi_desktop', ['command', 'key', 'profile', 'x', 'code', '37', 'modifiers', 'hyper']);
  Check('key modifiers=hyper rechazado nombrando los validos', Rechazado(R) and Es(R, SR_ADBLINUX_MODIFIERS_BAD_FMT) and
    R.Contains('hyper'), Copy(R, 1, 200));
  Cierra(Srv);
end;

initialization
  Apunta('round30', 'round30', TRound30);

end.
