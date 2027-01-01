unit Bat.AnuncioDestinos128;

{ B10 de la 1.28 (David, 4-nov: "solo lo quirurgico"): delphi_adb y delphi_desktop se anuncian en
  tools/list SOLO donde el workspace declara a donde ir - AdbAllowedDevices; DesktopAllowedHosts o
  DesktopViewHosts (aqui, el modo local: DELPHI_MCP_ADB_DEVICES, DELPHI_MCP_DESKTOP_HOSTS,
  DELPHI_MCP_DESKTOP_VIEW_HOSTS). Sin nada declarado toda llamada se niega, y las dos eran ~10 KB de
  cada tools/list (medido en superficie-tools-1-27). Como el vault: siguen llamables (la llamada dice
  que falta) y delphi_help dice que no estan y que clave las abre.

    D1 sin nada declarado: tools/list no anuncia delphi_adb ni delphi_desktop (ROJO en produccion)
    D2 ...delphi_help tasks dice cuales faltan y por que (ROJO en produccion)
    D3 ...delphi_help tool name=adb: HELP-010 con su clave (ROJO en produccion: la describia entera)
    D4 ...siguen llamables: la llamada contesta la tool (no "no existe")
    D5 solo DesktopViewHosts: se anuncia delphi_desktop y no delphi_adb (ROJO en produccion)
    D6 solo un dispositivo adb: se anuncia delphi_adb y no delphi_desktop (ROJO en produccion)
    D7 con los dos: las dos, y tasks no dice que falte nada

  De tests\python\test_anuncio_destinos_128.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TAnuncioDestinos128 = class(TPrueba)
  strict private
    function Anunciadas(const Srv_: TCliente): TArray<string>;
    function Servidor(const Extra: TArray<string>; const Nombre: string): TCliente;
  public
    procedure Mide; override;
  end;

function TAnuncioDestinos128.Anunciadas(const Srv_: TCliente): TArray<string>;
begin
  var R := TJson.De(Srv_.Entera('tools/list'));
  Result := Cada(R['result']['tools'].Lista, function(const T: TJson): string
begin
  Result := T.Debe('name').Txt;
end);
end;

function TAnuncioDestinos128.Servidor(const Extra: TArray<string>; const Nombre: string): TCliente;
begin
  Result := Arranca(Extra, 60, '', '', Nombre);
end;

procedure TAnuncioDestinos128.Mide;
begin
  var Srv_: TCliente := Servidor(nil, 'sin-destinos');
  var A := Anunciadas(Srv_);
  Check('D1 sin nada declarado: tools/list no anuncia delphi_adb ni delphi_desktop', MatchStr('delphi_help', A) and
    not MatchStr('delphi_adb', A) and not MatchStr('delphi_desktop', A), Junta(Ordena(A)));
  var T := Srv_.Call('delphi_help', ['command', 'tasks']);
  Check('D2 ...delphi_help tasks dice cuales faltan y la clave de cada una', T.Contains(SF_HELP_SIN_DESTINO_ADB) and
    T.Contains(SF_HELP_SIN_DESTINO_DESKTOP), Cola(T, 500));
  T := Srv_.Call('delphi_help', ['command', 'tool', 'name', 'adb']);
  Check('D3 ...delphi_help tool name=adb: HELP-010 con AdbAllowedDevices, no la tool entera',
    Abre(T, SR_HELP_TOOL_NO_DISPONIBLE_FMT) and T.Contains(SF_HELP_SIN_DESTINO_ADB), Copy(T, 1, 400));
  T := Srv_.Call('delphi_desktop', ['command', 'status', 'profile', 'no-existe-b10']);
  Check('D4 ...siguen llamables: delphi_desktop contesta (una negativa suya, no "esa tool no existe")',
    Abre(T, SR_PASERVER_RUN_DISABLED), Copy(T, 1, 300));
  Srv_ := Servidor(['DELPHI_MCP_DESKTOP_VIEW_HOSTS=baterias-sin-host'], 'solo-escritorio');
  A := Anunciadas(Srv_);
  Check('D5 solo DesktopViewHosts: delphi_desktop si, delphi_adb no', MatchStr('delphi_desktop', A) and
    not MatchStr('delphi_adb', A), Junta(Ordena(A)));
  Srv_ := Servidor(['DELPHI_MCP_ADB_DEVICES=baterias-sin-dispositivo'], 'solo-adb');
  A := Anunciadas(Srv_);
  Check('D6 solo un dispositivo adb: delphi_adb si, delphi_desktop no', MatchStr('delphi_adb', A) and
    not MatchStr('delphi_desktop', A), Junta(Ordena(A)));
  Srv_ := Servidor(DestinosDeclarados, 'los-dos');
  A := Anunciadas(Srv_);
  T := Srv_.Call('delphi_help', ['command', 'tasks']);
  Check('D7 con los dos: las dos anunciadas, y tasks no dice que falte ninguna', MatchStr('delphi_adb', A) and
    MatchStr('delphi_desktop', A) and not T.Contains(SF_HELP_SIN_DESTINO_ADB) and not T.Contains(SF_HELP_SIN_DESTINO_DESKTOP),
    Dice([Junta(Ordena(A)), Cola(T, 300)]));
  // C3 de cierre-final-1-29-1: las coordenadas y la cuenta de lineas, NUMEROS por contrato, se publican como number
  // ([NumeroComoTexto]): como string, un cliente que valida negaba 152 antes de llamar (Hermes, 9 veces); code sigue siendo
  // texto (en Windows es el NOMBRE de una tecla)
  // ...como INTEGER con minimum 0, lo que el binder acepta: "number" prometia 152.5 (revisor del paisaje de la 1.29.1)
  var Tl := PorClave(TJson.De(Srv_.Entera('tools/list'))['result']['tools'].Lista, 'name');
  var Malos: TArray<string> := nil;
  for var Cual in ['delphi_desktop.x', 'delphi_desktop.y', 'delphi_desktop.tox', 'delphi_desktop.toy', 'delphi_adb.x', 'delphi_adb.y',
    'delphi_adb.lines'] do
  begin
    var Suyo := Tl[Cual.Split(['.'])[0]]['inputSchema']['properties'][Cual.Split(['.'])[1]];
    if (Suyo['type'].Txt <> 'integer') or not Suyo.Trae('minimum') or (Suyo['minimum'].Num <> 0) then
      Malos := Malos + [Cual + ': ' + Copy(Suyo.Txt, 1, 200)];
  end;
  Check('D8 x, y, tox, toy y lines se publican como integer con minimum 0, code como texto (ROJO: number)', (Malos = nil) and
    (Tl['delphi_desktop']['inputSchema']['properties']['code']['type'].Txt = 'string'), Junta(Malos));
  var R := Srv_.Call('delphi_adb', ['command', 'tap', 'device', 'no-declarado', 'x', 152, 'y', 10]);
  var R2 := Srv_.Call('delphi_adb', ['command', 'tap', 'device', 'no-declarado', 'x', '152', 'y', '10']);
  Check('D8 ...y el servidor toma el numero y su texto igual: los dos llegan a juzgar el dispositivo (ADB-005)',
    Abre(R, SR_ADB_ALLOWLIST_FMT) and Abre(R2, SR_ADB_ALLOWLIST_FMT), Dice([Copy(R, 1, 200), Copy(R2, 1, 200)]));
end;

initialization
  Apunta('anuncio_destinos_128', 'adb y desktop, anunciados solo donde se declara a donde ir (B10 de la 1.28)',
    TAnuncioDestinos128);

end.
