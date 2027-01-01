unit Bat.Messages;

{ E2E battery for delphi_messages: the operator's mailbox (the way back of
  delphi_report). Messages are .md files in messages\<agent>\ next to the server
  exe - one box per agent, none "for everyone" (a notice for all goes into each
  agent's folder, 2026-09-25). While the caller's own mail waits EVERY tool
  answer ends with a PENDING MESSAGES line; read delivers it and DELETES it,
  like a capture: nothing is kept aside, nothing is purged later.

  De tests\python\test_messages.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TMessages = class(TPrueba)
  strict private
    function ConElTexto(const Raiz: string; const ElTexto: string): TArray<string>;
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function TMessages.SitioDelExe: string;
begin
  Result := '';
end;

function TMessages.ConElTexto(const Raiz: string; const ElTexto: string): TArray<string>;
begin
  var R: TArray<string> := nil;
  for var F in Debajo(Raiz) do
    if not F.Substring(Length(Raiz) + 1).ToLower.StartsWith('logs\') then
      try
        if Crudo(F).Contains(AUtf8(ElTexto)) then
          R := R + [F.Substring(Length(Raiz) + 1)];
      except
        on E: EInOutError do; // lo tiene abierto otro
      end;
  Result := R;
end;

procedure TMessages.Mide;
begin
  // el del proceso local: sin workspace
  var MSG := Base + '\messages\' + CadenaDelFuente('Server/Lsp.Casa.pas', 'BUZON_SIN_WORKSPACE');
  CreaCarpeta(MSG + '\dsh');
  Escribe(MSG + '\dsh\20260823-0100-deploy.md', Crlf('''
    # Reconecta y sigue con el Deploy

    El server se reinicio. Sigue con target=Deploy.

    '''));
  // el buzon de ESTE cliente (clientInfo.name = messages-battery)
  CreaCarpeta(MSG + '\messages-battery');
  Escribe(MSG + '\messages-battery\20260823-0102-propio.md', Crlf('''
    # Correo propio

    Para quien pregunta.

    '''));
  // un .md suelto en la raiz: antes era "para todos"; ya no es correo de nadie
  Escribe(MSG + '\20260823-0059-aviso.md', Crlf('''
    # Aviso general

    Ventana de mantenimiento a las 02:00.

    '''));
  // E3 de la 1.35: una carpeta que no es el SlugDeAgente de nadie ('mi agente', con espacio: el suyo seria mi-agente) no es un
  // buzon - nadie la lee - y contaba en la ficha del servidor (ROJA contra 78a0b9d2: 3)
  CreaCarpeta(MSG + '\mi agente');
  Escribe(MSG + '\mi agente\20260823-0103-nadie.md', Crlf('# De nadie'#10));
  Arranca(['DELPHI_MCP_ROOTS=' + Base], 120, '', '', 'messages-battery');
  Writeln('== messages battery ==');
  var T := Llama('delphi_workspace', []);
  // Desde 2026-09-25 no hay buzon "para todos" (un aviso general se deja en la carpeta de cada agente) y un mensaje leido se
  // BORRA, como una captura. El aviso al final de cada respuesta es el del correo PROPIO (la identidad del handshake): quien
  // lo ve puede leerlo y apagarlo. El de otros buzones no se nombra ni se cuenta ahi (v1.0.4-beta: seis mensajes ajenos
  // dejaban la linea clavada ~40 llamadas); ese recuento vive en la ficha de delphi_workspace.
  Check('aviso del correo PROPIO al final de cualquier tool', Es(T, SN_MESSAGES_PENDING_FMT) and
    T.Contains('PENDING MESSAGES: 1 in your mailbox (messages-battery)'), Cola(T, 200));
  Check('el aviso NO nombra el buzon de otro agente', not T.Contains('dsh'), Cola(T, 200));
  Check('un .md suelto en la raiz ya no es correo de nadie', (Veces(Etiqueta(SN_MESSAGES_PENDING_FMT), T) = 1) and
    not T.Contains('Aviso general'), Cola(T, 200));
  var W := TJson.Cargado(Llama('delphi_workspace', []));
  Check('la ficha del servidor cuenta el correo de los buzones (no el de una carpeta que no es de un agente: E3 de la ' +
      '1.35), sin decir de quien', (W['server']['mailboxes'].Num = 2) and not W.Txt.Contains('dsh'),
    Copy(W['server'].Txt, 1, 200));
  T := Llama('delphi_messages', ['command', 'check', 'agent', 'dsh']);
  Check('check lista sin consumir, solo su buzon', Es(T, SN_MESSAGES_CHECK_FMT) and T.Contains('Pending messages: 1') and
    T.Contains('Reconecta') and not T.Contains('Aviso general'), T);
  Check('check no borra', Existe(MSG + '\dsh\20260823-0100-deploy.md'));
  T := Llama('delphi_messages', ['agent', 'dsh']);
  Check('read entrega el suyo', T.Contains('MESSAGE 1/1') and T.Contains('Sigue con target=Deploy') and
    not T.Contains('Aviso general') and Es(T, SN_MESSAGES_DELIVERED), T);
  // (revisor de baterias, 18-oct-2026) "en ningun sitio" se mide en todo BASE (buzones, la casa del servidor, la papelera):
  // solo se miraba si existia una carpeta _entregados, y una copia con otro nombre pasaba. Menos en logs\: el log del operador
  // guarda cada respuesta entera, a proposito (Lsp.LogSink), y se escribe cada medio segundo: esto salia verde solo por mirar
  // antes (roja una vez el 22-dic-2026, y siempre esperando 1,5 s, tambien en la 1.36.2)
  var Propio := ConElTexto(Base, 'Para quien pregunta.');
  Check('control: el buscador encuentra un mensaje que sigue ahi (el propio, sin leer)',
    Iguales(Propio, [ExtractRelativePath(Base + '\', MSG) + '\messages-battery\20260823-0102-propio.md']), Junta(Propio));
  var LasCopias := ConElTexto(Base, 'Sigue con target=Deploy');
  Check('leido = BORRADO, y no queda copia en ningun sitio', not Existe(MSG + '\dsh\20260823-0100-deploy.md') and
    (LasCopias = nil), Junta(LasCopias));
  T := Llama('delphi_messages', ['agent', 'dsh']);
  Check('segunda lectura: nada', Abre(T, SN_MESSAGES_NONE_FMT) and T.Contains('dsh'), T);
  T := Llama('delphi_messages', []);
  Check('sin agent: la identidad del handshake lee SU buzon', T.Contains('MESSAGE 1/1') and T.Contains('Correo propio'), T);
  T := Llama('delphi_workspace', []);
  Check('leido: el aviso se apaga', not Es(T, SN_MESSAGES_PENDING_FMT) and
    not MatchStr(Resultado(T), ['INTERNAL', 'NO_ANSWER']), Cola(T, 120));
  Check('el .md de la raiz sigue ahi: ni se entrega ni se borra (es del operador)', Existe(MSG + '\20260823-0059-aviso.md'));
  T := Llama('delphi_messages', ['command', 'x']);
  Check('command invalido', MatchStr(Resultado(T), ['INVALID_PARAM', 'NOT_FOUND']) and Es(T, SR_MSGS_COMMAND_READ_CHECK), T);
  // the agent id is slugged like delphi_report: no path tricks
  Escribe(MSG + '\dsh\otro.md', Crlf('''
    # Otro

    hola

    '''));
  T := Llama('delphi_messages', ['agent', '..\dsh']);
  Check('agent se normaliza (sin ..)', T.Contains('MESSAGE 1/1') and T.Contains('hola'), T);
  T := Llama('delphi_messages', ['command', 'read', 'agent', 'dsh']);
  Check('tras leer, vacio', Abre(T, SN_MESSAGES_NONE_FMT), T);
  // Un buzon que es una UNION hacia una carpeta de FUERA (la victima): el buzon se lee por la puerta de leer, con la casa como
  // lugar y por la ruta REAL, asi que lo de detras ni se entrega ni se BORRA. Hasta 22c83e1 se leia por su cuenta: check lo
  // listaba y read lo entregaba y lo borraba - un borrado fuera de las raices por un enlace (bloque de las puertas de la
  // 1.18.0).
  var Victima := OtraCarpeta('messages-victima');
  var Secreto := Victima + '\20260823-0200-secreto.md';
  Escribe(Secreto, Crlf('''
    # Secreto de fuera

    no sale.

    '''));
  var Union := MSG + '\union';
  Check('la union del buzon se planta', Junction(Union, Victima), Union);
  try
    T := Llama('delphi_messages', ['command', 'check', 'agent', 'union']);
    Check('check de un buzon que es una union: GUARD-034 y nada de lo de detras', Rechazado(T) and
      Es(T, SR_GUARD_FUERA_DE_LUGARES_FMT) and not T.Contains('Secreto'), Copy(T, 1, 300));
    T := Llama('delphi_messages', ['agent', 'union']);
    Check('read de un buzon que es una union: GUARD-034, ni se entrega ni se borra', Rechazado(T) and
      Es(T, SR_GUARD_FUERA_DE_LUGARES_FMT) and not T.Contains('no sale') and Existe(Secreto), Copy(T, 1, 300));
  finally
    // la union como union: lo de detras no se toca
    Borra(Union);
  end;
  Cierra(Srv);
end;

initialization
  Apunta('messages', 'messages battery', TMessages);

end.
