unit Bat.MascaraCasa1182;

{ La casa del servidor no sale en ninguna respuesta (1.18.2, punto 2ag).

  David, 12-oct-2026: "nuestros procesos internos y nuestro temp, los agentes
  no deben ni olerlo ni saber que existe"; 13-oct: el enmascarador de la casa
  va en el MISMO filtro de salida que la letra de unidad y cambia solo el
  prefijo de la casa por un nombre - <server> (la carpeta del exe) y
  <server-cache> (la cache, LOCALAPPDATA\DelphiLspMcp) -; lo de debajo se
  queda, y la salida cruda sigue diciendo que fichero fallo.

    C1  delphi_workspace: server.exe es <server>\DelphiLspMcp.exe, sin la
        carpeta real del servidor en ninguna forma (larga, 8.3, ni con su
        unidad virtual)
    C2  una negativa que nombraba la casa (preview sin los renderizadores,
        DSGN-060): desde d8b4afe no la nombra, ni como <server>. Ya NO mide el
        enmascarador (lo miden C1, C5 y C8): mide que esa negativa no la saca
        (revisor de baterias de la 1.27)
    C3  el CONTENIDO no se enmascara: un fichero del agente que cita la ruta
        real del servidor se lee tal cual (delphi_read)
    C5  la ruta de la casa que el agente nombra le vuelve con su nombre: una
        negativa de la jaula sobre la cache y sobre la carpeta del exe, en su
        forma larga y en la 8.3
    C10 la temporal del servidor sale como la casa, sin el nombre de su carpeta
        (J6 de la 1.27)
    C4  la casa DENTRO de una raiz que declaro el operador no se enmascara: es
        del agente ("si le das acceso, tu sabras"), y sale con su unidad
        virtual, que el agente puede devolver

  De tests\python\test_mascara_casa_1182.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TMascaraCasa1182 = class(TPrueba)
  strict private
    function Formas(const Ruta: string): TArray<string>;
    function Plano(const T: string): string;
    function Nombra(const T: string; const Ruta: string): TArray<string>;
    function RaicesDe(const Cli: TCliente): TJson;
  public
    procedure Mide; override;
  end;

{ Las formas en que puede salir una ruta (larga, 8.3, y las dos con su unidad virtual), en minusculas, para buscarlas en un texto ya aplanado. }
function TMascaraCasa1182.Formas(const Ruta: string): TArray<string>;
begin
  var R: TArray<string> := nil;
  for var F in [Larga(Ruta), IfThen(Corta(Ruta) <> '', Corta(Ruta), Larga(Ruta)), Ruta] do
    R := R + [F.ToLower, Virtual(F).ToLower];
  Result := R;
end;

function TMascaraCasa1182.Plano(const T: string): string;
begin
  // un JSON escribe cada barra doble
  Result := T.ToLower.Replace('\\', '\');
end;

function TMascaraCasa1182.Nombra(const T: string; const Ruta: string): TArray<string>;
begin
  Result := LosQue(Formas(Ruta), function(const F: string): Boolean
begin
  Result := Plano(T).Contains(F);
end);
end;

function TMascaraCasa1182.RaicesDe(const Cli: TCliente): TJson;
begin
  Result := TJson.De(Cli.Call('delphi_workspace', []))['roots'];
end;

procedure TMascaraCasa1182.Mide;
var
  Cli: TCliente;
  Forma: string;
  Nombre: string;
  Raiz: string;
begin
  var SRV_ := Base + '\srv';
  // sin renderizadores: C2 los echa en falta
  var Form := Jaula + '\Casa.dfm';
  EscribeDos(Form, '''
    object Casa: TForm
      Caption = 'c'
    end

    ''');
  // la cache del servidor de las baterias (LOCALAPPDATA\DelphiLspMcp): existe antes de arrancar, para que tenga su forma 8.3
  // (C5)
  var Cache := CacheDelServidor + '\DelphiLspMcp';
  CreaCarpeta(Cache);
  var Cita := Jaula + '\cita.txt';
  Escribe(Cita, Crlf(Format('el servidor vive en %s'#10, [Larga(SRV_)])));
  var Srv_Leido: TCliente := Arranca;
  var R := Srv_Leido.Call('delphi_workspace', []);
  var Exe_ := TJson.De(R)['server']['exe'];
  Check('C1 delphi_workspace: server.exe es <server>\DelphiLspMcp.exe, sin la carpeta del servidor en ninguna forma',
    (Exe_.Txt = '<server>\DelphiLspMcp.exe') and (Nombra(R, SRV_) = nil), Dice([Exe_.Txt, Junta(Nombra(R, SRV_))]));
  R := Srv_Leido.Call('delphi_designer', ['command', 'preview', 'path', Form]);
  Check('C2 DSGN-060 (sin los renderizadores): sin la carpeta del servidor, ni enmascarada',
    Es(R, SR_DESIGNER_SIN_RENDER_FMT) and not R.Contains('<server>') and (Nombra(R, SRV_) = nil),
    Dice([Copy(R, 1, 300), Junta(Nombra(R, SRV_))]));
  R := Srv_Leido.Call('delphi_read', ['path', Cita]);
  Check('C3 el contenido no se enmascara: la ruta real del servidor citada en un fichero sale tal cual',
    R.Contains(Larga(SRV_)) and not R.Contains('<server>'), Copy(R, 1, 300));
  // C5: una negativa de la jaula repite la ruta que se le dio: la de la cache (<server-cache>) y la del exe (<server>), en su
  // forma larga y en la 8.3 - las dos formas que el enmascarador conoce de cada casa
  var Filas1: TArray<TArray<string>> := [
    ['<server-cache>', Cache, 'x.txt'],
    ['<server>', SRV_, 'settings.ini']];
  for var Fila in Filas1 do
  begin
    Nombre := Fila[0];
    Raiz := Fila[1];
    var Sub := Fila[2];
    for Forma in [Larga(Raiz), IfThen(Corta(Raiz) <> '', Corta(Raiz), Larga(Raiz))] do
    begin
      R := Srv_Leido.Call('delphi_read', ['path', Forma + '\' + Sub]);
      Check(Format('C5 la jaula niega %s y la repite como %s\%s (forma %s)', [Sub, Nombre, Sub, Cola(Forma, 28)]),
        Rechazado(R) and R.Replace('\\', '\').Contains(Nombre + '\' + Sub) and (Nombra(R, Raiz) = nil),
        Dice([Copy(R, 1, 300), Junta(Nombra(R, Raiz))]));
    end;
  end;
  // C10: la temporal del servidor es la casa, sin su nombre: salia <server>\__delphi-temp\x por el filtro de salida y
  // (server)\x por los mensajes del renderizador (J6 de la 1.27: dos nombradores de la casa)
  var Temp := SRV_ + '\' + TEMPORALES;
  for Forma in [Larga(Temp), IfThen(Corta(Temp) <> '', Corta(Temp), Larga(Temp))] do
  begin
    R := Srv_Leido.Call('delphi_read', ['path', Forma + '\x.txt']);
    Check(Format('C10 la jaula niega x.txt de la temporal y la repite como <server>\x.txt, sin su carpeta (forma %s)',
      [Cola(Forma, 28)]), Rechazado(R) and R.Replace('\\', '\').Contains('<server>\x.txt') and not R.Contains(TEMPORALES) and
      (Nombra(R, SRV_) = nil), Dice([Copy(R, 1, 300), Junta(Nombra(R, SRV_))]));
  end;
  // C4: la casa dentro de una raiz del operador
  var Srv4 := Jaula + '\srvdentro';
  var Exe4 := CopiaExe(Srv4, []);
  var Srv4Leido: TCliente := Arranca([], 120, '', Exe4);
  R := Srv4Leido.Call('delphi_workspace', []);
  Exe_ := TJson.De(R)['server']['exe'];
  Check('C4 la casa dentro de una raiz no se enmascara: server.exe con su unidad virtual, que el agente puede devolver',
    EsVirtualDe(Exe_.Txt, Exe4) and not Exe_.Trae('<server>'), Exe_.Txt);
  // revisor del 2ag: raices que EMPIEZAN como la casa
  var Filas2: TArray<TArray<string>> := [
    ['C6', 'srvv', 'srvv x'],
    ['C7', 'srvd', 'srvd\ws']];
  for var Fila in Filas2 do
  begin
    var Clave := Fila[0];
    var NombreSrv := Fila[1];
    var NombreRaiz := Fila[2];
    var Srvdir := Base + '\' + NombreSrv;
    Raiz := Base + '\' + NombreRaiz;
    CreaCarpeta(Raiz);
    EscribeDos(Raiz + '\a.pas', '''
      unit a;
      interface
      implementation
      end.

      ''');
    var ExeR := CopiaExe(Srvdir, []);
    Cli := Arranca(['DELPHI_MCP_ROOTS=' + Raiz], 120, '', ExeR);
    var Rs := RaicesDe(Cli);
    R := Cli.Call('delphi_list', ['root', (if Rs.Algo then Rs.Debe('[0]').Txt else '')]);
    Check(Format('%s una raiz %s de la casa (%s): sale con su unidad virtual y el agente la puede devolver',
      [Clave, IfThen((Clave = 'C6'), 'VECINA con un espacio', 'DENTRO'), NombreRaiz]), (Length(Rs.Lista) = 1) and
      EsVirtualDe(Rs.Debe('[0]').Txt, Raiz) and not Rs.Debe('[0]').Trae('<server>') and R.Contains('a.pas') and not Fallo(R),
      Dice([Rs.Txt, Copy(R, 1, 300)]));
  end;
  // C8: una casa con letras que el JSON escribe como \uXXXX (un usuario Jose)
  var Srv8 := Base + '\srvñé';
  Cli := Arranca([], 120, '', CopiaExe(Srv8, []));
  R := Cli.Call('delphi_workspace', []);
  Exe_ := TJson.De(R)['server']['exe'];
  Check('C8 una casa con letras no ASCII (en el JSON, \u00f1) tambien es <server>',
    (Exe_.Txt = '<server>\DelphiLspMcp.exe') and not R.ToLower.Contains('srv\u00f1') and (Nombra(R, Srv8) = nil),
    Dice([Exe_.Txt, Copy(R, 1, 300)]));
  // C9: el nombre de vuelta como ruta: una negativa que lo dice, no "ruta relativa"
  Cli := Arranca;
  for Nombre in ['<server>', '<server-cache>'] do
  begin
    R := Cli.Call('delphi_read', ['path', Nombre + '\settings.ini']);
    Check(Format('C9 %s\settings.ini de vuelta: GUARD-039 (es un nombre, no una ruta), no GUARD-021', [Nombre]),
      Rechazado(R) and Es(R, SR_GUARD_CASA_DEL_SERVIDOR_FMT) and not Es(R, SR_GUARD_RUTA_RELATIVA_FMT), Copy(R, 1, 300));
  end;
end;

initialization
  Apunta('mascara_casa_1182', 'mascara de la casa 1182', TMascaraCasa1182);

end.
