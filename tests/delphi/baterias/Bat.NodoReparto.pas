unit Bat.NodoReparto;

{ El nodo de escritorio: una regla y un sitio para lo que hacen sus dos repartos, Windows y Linux. Mide el FUENTE del nodo, sin
  lanzarlo: lo que cambia solo se ve en Linux, con un escritorio y su mapa de teclado. De tests\python\test_nodo_reparto_1320.py.

  N1a la orden tecla se lee en UN sitio (TeclasPedidas), fuera de los dos repartos: Windows con su bucle y Linux con el suyo daban
      NODE-010 y NODE-011 para la misma tecla desconocida, y Linux leia '0x1B' como la evdev 27
  N1b esa lectura dice NODE-010, y los dos repartos la llaman
  N1c la pausa tras un gesto tiene UN nombre (PAUSA_TRAS_EL_GESTO, NodeMano.inc) y los dos la usan: eran 400 y 800 a mano
  N3a ningun Sleep del nodo lleva un numero a mano
  N3b las pausas de una mano se declaran solo en NodeMano.inc
  B2a ningun Writeln del nodo empieza por un texto a mano con letras: lo que dice, por el catalogo
  B2b ningun motivo (FError) lleva un texto a mano con letras (el [DISPLAY= XAUTHORITY=] que llegaba al agente)
  B2c el cgroup es una nota del catalogo y del arranque (NODO_RUTINA) }

interface

implementation

uses
  System.SysUtils, System.IOUtils, System.RegularExpressions, System.Generics.Collections, Bat.Arnes, Bat.Paisaje.Buscador;

const
  LOS_DOS: TArray<string> = ['Windows', 'Linux'];

type
  { Lo que le encuentra a un codigo. }
  TMira = function(const ACodigo: string): TArray<string>;

{ De la cabecera a la siguiente marca. }
function Cuerpo(const AFuente, ACabecera, AHasta: string): string;
begin
  var I := AFuente.IndexOf(ACabecera);
  if I < 0 then
    Exit('');
  var J := AFuente.IndexOf(AHasta, I + ACabecera.Length);
  if J < 0 then
    J := AFuente.Length;
  Result := AFuente.Substring(I, J - I);
end;

{ La rama de la orden tecla de un reparto: de su if a la siguiente orden. }
function OrdenTecla(const AReparto: string): string;
begin
  Result := Cuerpo(AReparto, 'Orden = NODO_ORDEN_TECLA', 'NODO_ORDEN_ARRASTRA');
end;

{ Los repartos que llevan ese trozo. }
function LosQue(const AWindows, ALinux, ATrozo: string): TArray<string>;
begin
  Result := nil;
  if AWindows.Contains(ATrozo) then
    Result := Result + ['Windows'];
  if ALinux.Contains(ATrozo) then
    Result := Result + ['Linux'];
end;

{ Las esperas con su numero a mano. }
function EsperasAMano(const ACodigo: string): TArray<string>;
begin
  Result := nil;
  for var M in TRegEx.Matches(ACodigo, '\bSleep\(\s*\d+\s*\)') do
    Result := Result + [M.Value];
end;

{ Los Writeln que empiezan por un literal con letras. }
function EscritosAMano(const ACodigo: string): TArray<string>;
begin
  Result := nil;
  for var M in TRegEx.Matches(ACodigo, '\bWriteln\(\s*''(?:[^'']|'''')*[A-Za-z](?:[^'']|'''')*''[^;]*') do
    Result := Result + [Copy(M.Value.Trim, 1, 90)];
end;

{ Los motivos (FError) con un literal con palabras tras ':=' o tras un '+'. Uno que es argumento (el nombre de una libreria en un
  MsgFmt) o un formato sin palabras ('%s: %s') no es un texto. }
function MotivosAMano(const ACodigo: string): TArray<string>;
begin
  Result := nil;
  for var S in TRegEx.Matches(ACodigo, '\bFError\s*:=[^;]*') do
    for var M in TRegEx.Matches(S.Value, '(?::=|\+)\s*''((?:[^'']|'''')*)''') do
      if TRegEx.IsMatch(string.Join('', TrozosDeFormato(M.Groups[1].Value.Replace('''''', ''''))), '[A-Za-z]') then
        Pon(Result, Copy(S.Value.Trim, 1, 110));
end;

procedure Bateria;
const
  BUCLE = '\bfor\b[^;]*\bto\s+Args\b';
var
  Fuentes: TObjectList<TFuente>;
  Dpr, Mano: TFuente;

  function Lee(const ANombre: string): string;
  begin
    Result := TFile.ReadAllText(Repo + '\src\DesktopNode\' + ANombre).Replace(#13#10, #10);
  end;

  { De cada fuente del nodo, lo que le encuentra AMira. }
  function EnElNodo(AMira: TMira): TArray<string>;
  begin
    Result := nil;
    for var F in Fuentes do
      if F <> Mano then
        for var S in AMira(F.Codigo) do
          Result := Result + [F.Nombre + ': ' + S];
  end;

  procedure Ninguno(const ANombre: string; const AHallados: TArray<string>);
  begin
    Check(ANombre, AHallados = nil, Junta(AHallados));
  end;

begin
  Fuentes := TObjectList<TFuente>.Create;
  try
    Dpr := nil;
    for var M in ['*.pas', '*.dpr'] do
      for var F in TDirectory.GetFiles(Repo + '\src\DesktopNode', M) do
        if TPath.GetFileName(F) <> 'Mld.Textos.pas' then
        begin
          Fuentes.Add(TFuente.Create(F, TFile.ReadAllText(F)));
          if Fuentes.Last.Nombre = 'McpDesktopNode.dpr' then
            Dpr := Fuentes.Last;
        end;
    Mano := TFuente.Create('NodeMano.inc', Lee('NodeMano.inc'));
    Fuentes.Add(Mano);
    var Textos := Lee('Mld.Textos.pas');

    var Win := Cuerpo(Dpr.Codigo, 'procedure EjecutarWindows;', 'function RecogerCaptura');
    var Linux := Cuerpo(Dpr.Codigo, 'procedure EjecutarLinux;', #10'begin'#10'  try');
    Check('los dos repartos se encuentran en el dpr', (Win <> '') and (Linux <> ''), Format('%d %d', [Length(Win), Length(Linux)]));
    var TW := OrdenTecla(Win);
    var TL := OrdenTecla(Linux);
    Check('la rama tecla de cada reparto se encuentra', (TW <> '') and (TL <> ''), Format('%d %d', [Length(TW), Length(TL)]));

    Check('N1a la orden tecla no se lee a mano en ningun reparto (ni un for ... to Args)',
      not TRegEx.IsMatch(TW, BUCLE) and not TRegEx.IsMatch(TL, BUCLE), TRegEx.Match(TW + TL, BUCLE).Value);
    var Lectores := TRegEx.Matches(Dpr.Codigo, '(?m)^function\s+TeclasPedidas\b').Count;
    Check('N1a ...sino en UNA funcion del dpr, comun a los dos (TeclasPedidas)', Lectores = 1, Lectores.ToString);

    var Lectura := Cuerpo(Dpr.Codigo, 'function TeclasPedidas', #10'end;');
    var Dicho := TRegEx.Match(Textos, 'SR_NODE_NO_CONOZCO_TECLA_FMT\s*=\s*''([^'']*)''').Value;
    Check('N1b la tecla desconocida es un parametro que no vale (INVALID_PARAM) en el catalogo', Dicho.Contains('INVALID_PARAM'), Dicho);
    Check('N1b ...y la dice la lectura comun', Lectura.Contains('SR_NODE_NO_CONOZCO_TECLA_FMT'), Copy(Lectura, 1, 200));
    Ninguno('N1b ...y ningun reparto la compone por su cuenta', LosQue(TW, TL, 'SR_NODE_NO_CONOZCO_TECLA_FMT'));
    Check('N1b los dos repartos leen la orden tecla por ella', Mismos(LosQue(TW, TL, 'TeclasPedidas('), LOS_DOS),
      Junta(LosQue(TW, TL, 'TeclasPedidas(')));
    Check('N1b un codigo se reconoce por SoloCifras (StrToIntDef acepta 0x y $)', Lectura.Contains('SoloCifras('), Copy(Lectura, 1, 300));

    Check('N1c PAUSA_TRAS_EL_GESTO se declara en NodeMano.inc', TRegEx.IsMatch(Mano.Codigo, '\bPAUSA_TRAS_EL_GESTO\s*='));
    Check('N1c ...y la usan los dos repartos', Mismos(LosQue(Win, Linux, 'Sleep(PAUSA_TRAS_EL_GESTO)'), LOS_DOS),
      Junta(LosQue(Win, Linux, 'Sleep(PAUSA_TRAS_EL_GESTO)')));

    Ninguno('N3a ningun Sleep del nodo lleva un numero a mano', EnElNodo(EsperasAMano));
    var Fuera: TArray<string> := nil;
    for var F in Fuentes do
      if F <> Mano then
        for var M in TRegEx.Matches(F.Codigo, '\b((?:PAUSA|ESPERA_DEL_TOOLTIP|SONDEOS?_DE_LA_SUBIDA)\w*)\s*=') do
          Fuera := Fuera + [F.Nombre + ': ' + M.Groups[1].Value];
    Ninguno('N3b las pausas de una mano se declaran solo en NodeMano.inc', Fuera);
    for var N in ['ESPERA_DEL_TOOLTIP_LINUX', 'PAUSA_ENTRE_MOVIMIENTOS', 'PAUSA_BOTON_PULSADO', 'PAUSA_ENTRE_TECLAS',
      'SONDEO_DE_LA_SUBIDA', 'SONDEOS_DE_LA_SUBIDA'] do
      Check(Format('N3b %s esta en NodeMano.inc', [N]), TRegEx.IsMatch(Mano.Codigo, '\b' + N + '\s*='));

    Ninguno('B2a ningun Writeln del nodo empieza por un texto a mano: por el catalogo', EnElNodo(EscritosAMano));
    Check('B2a ...y el comprobador sabe fallar', EscritosAMano('Writeln(''  cgroup: '', X);') <> nil);
    Ninguno('B2b ningun motivo (FError) lleva un texto a mano: por el catalogo', EnElNodo(MotivosAMano));
    Check('B2b ...y el comprobador sabe fallar (y no confunde un formato ni un argumento)',
      (MotivosAMano('FError := Diagnostico + '' [DISPLAY='' + X') <> nil) and
      (MotivosAMano('FError := Format(''%s: %s'', [A, B])') = nil) and (MotivosAMano('FError := MsgFmt(SF_X, [''libdbus'', E])') = nil));

    var Nota := TRegEx.Match(Textos, 'SN_NODE_CGROUP_FMT\s*=\s*''\s*\[(NODE-\d+)\]');
    Check('B2c el cgroup es una nota (SN_) con su etiqueta en el catalogo', Nota.Success);
    var Rutina := TRegEx.Match(Lee('NodeProtocolo.inc'), 'NODO_RUTINA\s*=((?:\s*''[^'']*''\s*\+?)+);').Value;
    Check('B2c ...y del arranque (NODO_RUTINA: fuera de la respuesta de un gesto que salio)',
      Nota.Success and TRegEx.IsMatch(Rutina, '\b' + Nota.Groups[1].Value + '\b'), Rutina);
    Check('B2c ...y el dpr la dice por el catalogo', Linux.Contains('SN_NODE_CGROUP_FMT'));
  finally
    Fuentes.Free;
  end;
end;

initialization
  Apunta('nodo_reparto_1320', 'el reparto del nodo (N1, N3, B2)', Bateria, True);

end.
