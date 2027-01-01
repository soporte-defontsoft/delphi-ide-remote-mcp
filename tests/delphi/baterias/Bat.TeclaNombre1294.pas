unit Bat.TeclaNombre1294;

{ 1.29.4 (DK): delphi_desktop key en un destino Linux acepta la tecla por su NOMBRE, y el codigo solo en cifras.

  La misma tecla tenia dos contratos: en Windows por nombre (enter, f4) y en Linux por su codigo evdev, que el agente
  tenia que saber de memoria (Enter 28) y que no es el de X11 (Enter 36, que en evdev es la J: D22 de la 1.29.3). Desde
  la 1.29.4 el nombre vale en los dos; en Linux lo resuelve el nodo con el mapa de teclado del escritorio (el juez), y
  un nombre que el mapa no tiene no pulsa nada. El codigo en Linux se leia con StrToIntDef, que acepta signo, $ y x:
  '$1B' (el Escape de Windows) pulsaba la evdev 27, la "]".

    K1 el contrato: code, command y modifiers dicen que la tecla va por NOMBRE en los dos destinos, y en Linux tambien
       el codigo evdev (NOT X11)
    K2 Linux: un nombre (enter, Escape, f4, a, shift, k, Super_R, KP_Enter, ISO_Level3_Shift) pasa la puerta y llega a
       buscar el nodo, DESK-021 (ROJO contra la 1.29.3: DESK-014)
    K3 Linux (control): un codigo en cifras (28, 1, 0028) pasa igual
    K4 Linux: lo que no es ni cifras ni nombre se niega con DESK-014 sin llegar al nodo: '$1B' y '+5' (ROJO contra la
       1.29.3: pulsaban la 27 y la 5), '-1', '0', '00', '1a', '_a', 'Super-R', 'a b', 'a;b'
    K5 Windows (control): un nombre sigue pasando, y uno con guion bajo sigue negado (DESK-010): el guion bajo es de
       los nombres XKB de Linux
    K6 Linux con modifiers: code=k modifiers=ctrl pasa la puerta (DESK-021)

  Lo que hace el nodo con el nombre (resolverlo con el mapa del escritorio, y no pulsar nada, ni los modificadores, si
  no lo tiene) se mide en vivo contra un escritorio Linux: aqui no hay escritorio y no se finge. Sin node\ junto a la
  copia del servidor y con un paclient falso: nada se pulsa en ESTA maquina ni sale de ella.

  De tests\python\test_tecla_nombre_1294.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TTeclaNombre1294 = class(TPrueba)
  strict private
    function Tecla(const Perfil: string; const Code: string; const Extra: array of const): string;
  public
    procedure Mide; override;
  end;

function TTeclaNombre1294.Tecla(const Perfil: string; const Code: string; const Extra: array of const): string;
begin
  var Args := Obj(['command', 'key', 'profile', Perfil, 'code', Code]);
  Anade(Args, Extra);
  Result := Llama('delphi_desktop', Args, 120);
end;

procedure TTeclaNombre1294.Mide;
var
  R: string;
begin
  var Linux := 'perfil-linux';
  var WIN := 'perfil-win';
  var Appd := AppdataPerfil(Base, Linux, '192.0.2.1', 'Linux64');
  var Host := '192.0.2.1';
  AppdataPerfil(Base, WIN, '192.0.2.1', 'Win64');
  Arranca(['APPDATA=' + Appd, 'DELPHI_MCP_REMOTE_HOSTS=' + Host, 'DELPHI_MCP_ALLOW_REMOTE_RUN=1',
    'DELPHI_MCP_REMOTE_RUN_PROJECTS=all', 'DELPHI_MCP_DESKTOP_HOSTS=*', 'DELPHI_MCP_PACLIENT=' + PaclientFalso], 180);
  var Tools := TJson.De(Srv.Entera('tools/list', nil, 60))['result']['tools'];
  var T := Primero(Tools.Lista, function(const TLeido: TJson): Boolean
begin
  Result := (TLeido.Debe('name').Txt = 'delphi_desktop');
end);
  var Props := T['inputSchema']['properties'];
  var Code := Props['code']['description'];
  Check('K1 code: el NOMBRE en los dos destinos (la lista entera) y en Linux tambien el evdev, NOT X11', Code.Trae('NAME') and
    Code.Trae('f1..f12, a..z') and Code.Trae('evdev') and Code.Trae('X11') and not Code.Trae('The other kind is refused'),
    Code.Txt);
  var Cmd := Props['command']['description'];
  Check('K1 command: key por su NOMBRE (ya no "Linux code on a Linux target")', Cmd.Trae('key (one key by its NAME') and
    not Cmd.Trae('Linux code on a Linux target'), Cola(Cmd.Txt, 400));
  var Mods := Props['modifiers']['description'];
  Check('K1 modifiers: el ejemplo de Ctrl+K por nombre, el mismo en los dos', Mods.Trae('code=k modifiers=ctrl') and
    not Mods.Trae('code=37'), Mods.Txt);
  for var Nombre in ['enter', 'Escape', 'f4', 'a', 'shift', 'k', 'Super_R', 'KP_Enter', 'ISO_Level3_Shift'] do
  begin
    R := Tecla(Linux, Nombre, []);
    Check(Format('K2 Linux code=%s: pasa la puerta y llega a buscar el nodo (DESK-021) (ROJO contra la 1.29.3)', [Nombre]),
      Es(R, SR_ADBLINUX_NONODE) and not Es(R, SR_ADBLINUX_NEEDCODE), Copy(R, 1, 300));
  end;
  for var Cifras in ['28', '1', '0028'] do
  begin
    R := Tecla(Linux, Cifras, []);
    Check(Format('K3 control: Linux code=%s (cifras) sigue pasando (DESK-021)', [Cifras]), Es(R, SR_ADBLINUX_NONODE) and
      not Es(R, SR_ADBLINUX_NEEDCODE), Copy(R, 1, 300));
  end;
  for var Malo in ['$1B', '+5', '-1', '0', '00', '1a', '_a', 'Super-R', 'a b', 'a;b'] do
  begin
    R := Tecla(Linux, Malo, []);
    Check(Format('K4 Linux code=%s: DESK-014, sin llegar al nodo%s',
      [Repr(Malo), IfThen(MatchStr(Malo, ['$1B', '+5']), ' (ROJO contra la 1.29.3: lo leia StrToIntDef)', '')]),
      Rechazado(R) and Es(R, SR_ADBLINUX_NEEDCODE) and not Es(R, SR_ADBLINUX_NONODE), Copy(R, 1, 300));
  end;
  R := Tecla(WIN, 'enter', []);
  Check('K5 control: Windows code=enter sigue pasando (DESK-021)', Es(R, SR_ADBLINUX_NONODE) and
    not Es(R, SR_DESKTOP_NEEDCODE), Copy(R, 1, 300));
  R := Tecla(WIN, 'Super_R', []);
  Check('K5 control: Windows code=Super_R sigue negado (DESK-010): el guion bajo es de los nombres XKB', Rechazado(R) and
    Es(R, SR_DESKTOP_NEEDCODE), Copy(R, 1, 300));
  R := Tecla(Linux, 'k', ['modifiers', 'ctrl']);
  Check('K6 Linux code=k modifiers=ctrl: pasa la puerta (DESK-021)', Es(R, SR_ADBLINUX_NONODE) and
    not Es(R, SR_ADBLINUX_NEEDCODE), Copy(R, 1, 300));
end;

initialization
  Apunta('tecla_nombre_1294', 'la tecla por su nombre tambien en Linux 1.29.4 (DK)', TTeclaNombre1294);

end.
