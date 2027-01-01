unit Bat.NodoTeclas;

{ Las teclas que el nodo de escritorio de Windows conoce (6-oct-2026).

  delphi_desktop key en un target Windows manda la tecla por su NOMBRE y el
  nodo la traduce (Mld.Win.TeclaPorNombre). Hasta hoy no conocia las letras:
  Ctrl+S o Ctrl+A contestaban "Unknown key" (NODE-010), y la descripcion
  llego a ofrecer Ctrl+K como ejemplo.

  Se mide SIN PULSAR NADA en el escritorio de quien corre la bateria: el nodo
  se lanza en un escritorio de Windows APARTE, que no es el de entrada, y alli
  SendInput no entrega ni una tecla (medido: "accepted 0 of 2 inputs"). La
  salida distingue lo que se mide:
    NODE-010  la tecla no tiene nombre en el nodo
    NODE-011  el nombre se resolvio y el envio quedo bloqueado
    NODE-044  la tecla SE ENVIO - si sale con la de control, el escritorio
              aparte no aisla y la bateria se para ANTES de mandar letras

    K1  control: shift sola en el escritorio aparte se bloquea (NODE-011)
    K2  ctrl k, ctrl s, ctrl a: las letras se resuelven (NODE-011, no 010)
    K3  f4 y alt+tab siguen como antes (NODE-011)
    K4  un nombre que no existe sigue diciendo NODE-010
    K5  la lectura comun de los dos nodos (TeclasPedidas, N1 de la 1.31) no cambia
        Windows: un codigo de dos cifras se resuelve (NODE-011), '0x1b' no es un
        codigo (StrToIntDef lo aceptaria) y una desconocida tras un modificador
        dice NODE-010 con su nombre; un codigo que no cabe en el de Windows (65537)
        es NODE-010 (se truncaba a 1, un boton del raton: ROJO contra e109b1cd)

  De tests\python\test_nodo_teclas.py. }

interface

implementation

uses
  System.IOUtils, System.SysUtils, System.RegularExpressions, Bat.Arnes, Bat.Maquina, Bat.Prueba;

const
  { NODE_KEY: la clave que el servidor le pasa al nodo, compilada aqui como en ellos dos (donde corra puede no haber repo). Nunca se dice. }
  {$I NodeKey.inc}

type
  TNodoTeclas = class(TPrueba)
  strict private
    Nodo: string;
    Llamadas: Integer;
    function EnEscritorioAparte(const AOrden: string): string;
    function Tecla(const ANombres: string): string;
    function Codigo(const ASalida: string): string;
  public
    procedure Mide; override;
  end;

{ El nodo con esa orden en un escritorio de WinSta0 que nadie activa; lo que dice, por un fichero. NADA de aqui actua en el de verdad:
  y si el control no lo demuestra, no se teclea nada mas (Mide). }
function TNodoTeclas.EnEscritorioAparte(const AOrden: string): string;
begin
  var Aparte := TEscritorioAparte.Create('mcp-bateria-teclas');
  try
    // un fichero por llamada: uno que quedase escribiendo no pisa al siguiente
    Inc(Llamadas);
    var Sale := Base + Format('\salida-%d.txt', [Llamadas]);
    var P := TPrograma.Create(Format('cmd.exe /c ""%s" %s %s > "%s" 2>&1"', [Nodo, NODE_KEY, AOrden, Sale]), Base, nil, Aparte.Nombre);
    try
      if P.Espera(30) = -1 then
      begin
        // agotado: el arbol entero (cmd y lo que lanzo) fuera, y se dice
        Ejecuta(['taskkill', '/PID', IntToStr(P.Pid), '/T', '/F']);
        Exit('TIMEOUT: el nodo no acabo en 30 s');
      end;
    finally
      P.Free;
    end;
    Result := DeUtf8(BytesDe(Sale));
  finally
    Aparte.Free;
  end;
end;

function TNodoTeclas.Tecla(const ANombres: string): string;
begin
  Result := EnEscritorioAparte('tecla ' + ANombres);
end;

function TNodoTeclas.Codigo(const ASalida: string): string;
begin
  Result := string.Join('', Copy(Todas(ASalida, '(NODE-0(?:10|11|44))\b'), 0, 1));
end;

procedure TNodoTeclas.Mide;
begin
  var Origen := BinarioDelNodo('McpDesktopNode.exe');
  if not TFile.Exists(Origen) then
    NoMide('no hay node/McpDesktopNode.exe (BuildGroup lo deja ahi)');
  Nodo := Base + '\McpDesktopNode.exe';
  CopiaFichero(Origen, Nodo);
  var Control := Tecla('shift');
  Check('K1 control: shift en el escritorio aparte se BLOQUEA (NODE-011)', Codigo(Control) = 'NODE-011', Cola(Control, 300));
  if Codigo(Control) <> 'NODE-011' then
  begin
    // Solo con el bloqueo MEDIDO se mandan letras: si el escritorio aparte dejo pasar la tecla (NODE-044), o si no hubo salida, o
    // salio otra cosa (otro exe, un tiempo agotado), seguir podria teclear en el de verdad (revision del 6-oct-2026: solo paraba
    // con NODE-044)
    Writeln(Format('NOTA: el control no dio NODE-011 (dio "%s"); K2-K4 no se miden.', [Codigo(Control)]));
    Exit;
  end;
  for var Combo in ['ctrl k', 'ctrl s', 'ctrl a'] do
  begin
    var S := Tecla(Combo);
    Check(Format('K2 %s: la letra se resuelve (NODE-011, no "Unknown key")', [Combo.Replace(' ', '+')]), Codigo(S) = 'NODE-011',
      Cola(S, 300));
  end;
  for var Combo in ['f4', 'alt tab'] do
  begin
    var S := Tecla(Combo);
    Check(Format('K3 %s: sigue resolviendose', [Combo.Replace(' ', '+')]), Codigo(S) = 'NODE-011', Cola(S, 300));
  end;
  var S := Tecla('xx');
  Check('K4 un nombre que no existe: NODE-010', Codigo(S) = 'NODE-010', Cola(S, 300));
  S := Tecla('27');
  Check('K5 un codigo de dos cifras (27, Escape) se resuelve: NODE-011', Codigo(S) = 'NODE-011', Cola(S, 300));
  S := Tecla('0x1b');
  Check('K5 0x1b no es un codigo: NODE-010', (Codigo(S) = 'NODE-010') and S.Contains('Unknown key 0x1b'), Cola(S, 300));
  S := Tecla('ctrl xx');
  Check('K5 ctrl xx: NODE-010 con la tecla que no conoce', (Codigo(S) = 'NODE-010') and S.Contains('Unknown key xx'), Cola(S, 300));
  S := Tecla('65537');
  Check('K5 65537 no cabe en un codigo de Windows: NODE-010 (se truncaba a 1)', Codigo(S) = 'NODE-010', Cola(S, 300));
end;

initialization
  Apunta('nodo_teclas', 'teclas del nodo', TNodoTeclas);

end.
