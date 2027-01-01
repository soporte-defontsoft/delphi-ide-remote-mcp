unit Bat.ServiceSmoke;

{ Humo del modo SERVICIO: el unico de los tres modos que no tenia ni una prueba.

  El repo publica tres formas de correr el servidor - consola, bandeja y servicio
  de Windows - y produccion ES un servicio. Medido el 2026-09-20: stdio 39
  baterias, --http 12, bandeja 0, servicio 0.

  Instalar un servicio pide elevacion y una bateria no la tiene, asi que esta NO
  instala nada: mide el servicio que YA esta instalado en la maquina
  (DelphiLspMcp). Donde no lo hay, lo DICE y no cuenta como fallo - las baterias
  tienen que poder correr en cualquier maquina.

  Ojo con lo que mide: el exe DESPLEGADO, no el que se acaba de compilar. Es una
  prueba del despliegue, no del build; la version que contesta sale en una NOTA.

    Sin token (siempre que haya servicio):
      V1 el SCM lo da por RUNNING
      V2 contesta por HTTP en su puerto
      V3 y a un anonimo le cierra la puerta (ni initialize sin Bearer)
    Con token (variable de entorno DELPHI_MCP_TOKEN; nunca se imprime):
      V4 initialize + delphi_workspace dice mode=servicio, transport=http
      V5 dice con que CUENTA corre, y no es LocalSystem (el IDE guarda su
         configuracion en HKCU: como LocalSystem todo "funciona" y no ve nada)
      V5b dice en que MAQUINA corre (host = COMPUTERNAME de aqui): dos servidores
          del mismo nombre y version no se distinguian por nada (28-sep-2026)
      V6 una lectura de verdad de CADA raiz (delphi_list): una en una letra de
         red solo se lee si el servicio la conecto el mismo al arrancar (1.9.0)
      V7 una escritura de verdad, y su limpieza (delphi_textedit create + delete),
         SOLO en la carpeta que nombra DELPHI_MCP_SMOKE_DIR (dentro de una raiz);
         sin ella, una NOTA y no se mide

  De tests\python\test_service_smoke.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  SERVICIO = 'DelphiLspMcp';

type
  TServiceSmoke = class(TPrueba)
  strict private
    TOK: string;
    URL: string;
    Rid: Integer;
    Sid: string;
    procedure Post(out ASale1: Integer; out ASale2: string; out ASale3: string; const Body: TJson; const TokLeido: string = ''; const Sid: string = '');
    function Call(const Tool: string; const Args: array of const): string;
  public
    procedure Mide; override;
  end;

procedure TServiceSmoke.Post(out ASale1: Integer; out ASale2: string; out ASale3: string; const Body: TJson; const TokLeido: string = ''; const Sid: string = '');
var
  H: TRespuestaHttp;
  Raw: string;
  St: Integer;
begin
  // (status, texto, session-id); status 0 si ni conecta: V2 mira eso, y mc.post lanza en ese caso (solo un 4xx/5xx es una
  // respuesta)
  try
    var Resp1 := PostSuelto(URL, Body.Txt, TokLeido, Sid, ACEPTA_STREAMABLE, 60);
    St := Resp1.Codigo;
    H := Resp1;
    Raw := Resp1.Cuerpo;
  except
    on E: Exception do
    begin
      ASale1 := 0;
      ASale2 := E.Message;
      ASale3 := '';
      Exit;
    end;
  end;
  ASale1 := St;
  ASale2 := Raw;
  ASale3 := (if (200 <= St) and (St < 300) then H.Cabecera('Mcp-Session-Id') else '');
end;

function TServiceSmoke.Call(const Tool: string; const Args: array of const): string;
begin
  Inc(Rid);
  var Nada0: Integer;
  var Raw: string;
  var Nada2: string;
  Post(Nada0, Raw, Nada2, Dic(['jsonrpc', '2.0', 'id', Rid, 'method', 'tools/call', 'params',
    Obj(['name', Tool, 'arguments', Obj(Args)])]), TOK, Sid);
  for var L in Lineas(Raw) do
  begin
    if L.StartsWith('data:') then
      Raw := L.Substring(5).Trim;
  end;
  try
    Exit(TJson.Cargado(Raw).Debe('result').Debe('content').Debe('[0]').Debe('text').Txt);
  except
    Exit(Copy(Raw, 1, 400));
  end;
end;

procedure TServiceSmoke.Mide;
var
  J: TJson;
  Raiz: TJson;
  Ver: TArray<string>;
begin
  URL := UnoUOtro(GetEnvironmentVariable('DELPHI_MCP_URL'), 'http://127.0.0.1:3131/mcp');
  TOK := GetEnvironmentVariable('DELPHI_MCP_TOKEN');
  var Q := Ejecuta(['sc.exe', 'query', SERVICIO]);
  // 1060 = el servicio no existe: solo eso es "aqui no se mide". Otro fallo del SCM (5 acceso denegado, 1722...) salia verde
  // como si no hubiera servicio.
  if Q.Codigo = 1060 then
  begin
    Writeln(Format('NOTA: en esta maquina no hay servicio %s instalado; el modo servicio no se mide aqui.', [SERVICIO]));
    NoMide(Format('no hay servicio %s en esta maquina', [SERVICIO]));
    Exit;
  end;
  Check('V0 el SCM contesta por el servicio (sc query)', Q.Codigo = 0, Copy(Q.Texto.Trim, 1, 200));
  Check('V1 el SCM da el servicio por RUNNING', Q.Texto.Contains('RUNNING'), Copy(Q.Texto.Trim, 1, 200));
  var Init := Dic(['jsonrpc', '2.0', 'id', 1, 'method', 'initialize', 'params',
    Obj(['protocolVersion', '2025-06-18', 'capabilities', Obj([]), 'clientInfo',
    Obj(['name', 'humo-servicio', 'version', '1'])])]);
  var St: Integer;
  var Raw: string;
  var Nada2: string;
  Post(St, Raw, Nada2, Init);
  Check('V2 contesta por HTTP en su puerto', St <> 0, Copy(Raw, 1, 200));
  Check('V3 ...y a un anonimo le cierra la puerta', MatchStr(IntToStr(St), [IntToStr(401), IntToStr(403)]) or
    (Raw.Contains('"error"') and not Raw.Contains('"result"')), Format('status=%s %s', [IntToStr(St), Copy(Raw, 1, 160)]));
  if TOK = '' then
    Writeln('NOTA: sin DELPHI_MCP_TOKEN en el entorno solo se mide desde fuera (V1-V3). Con el, tambien identidad, ' +
        'lectura y escritura (V4-V7).')
  else
  begin
    Post(St, Raw, Sid, Init, TOK);
    var Sobra7: Integer;
    var Sobra8: string;
    var Sobra9: string;
    Post(Sobra7, Sobra8, Sobra9, Dic(['jsonrpc', '2.0', 'method', 'notifications/initialized']), TOK, Sid);
    Rid := 10;
    var W := Call('delphi_workspace', []);
    try
      J := TJson.Cargado(W);
    except
      J := TJson.De('{}');
    end;
    var Srv_ := J['server'];
    Writeln(Format('NOTA: contesta la version %s (pid %s).', [Srv_['version'].Txt, Srv_['pid'].Txt]));
    Check('V4 delphi_workspace dice mode=service, transport=http', (Srv_['mode'].Txt = 'service') and
      (Srv_['transport'].Txt = 'http'), Copy(Srv_.Txt, 1, 240));
    if not Srv_.Trae('account') then
      Writeln('NOTA: el servidor desplegado es anterior a "account"; V5 no se mide hasta desplegar este build.')
    else
      Check('V5 dice con que cuenta corre, y NO es LocalSystem', Srv_['account'].Algo and not Srv_.Trae('accountWarning'),
        Copy(Srv_.Txt, 1, 240));
    // "host" nacio en la 1.7.7: de ahi en adelante su FALTA es un fallo, no una nota. La nota por la ausencia del campo no
    // podia salir roja nunca, y con una respuesta que no se deja leer decia "el servidor es anterior" (revision de la 1.7.7).
    // Se decide por la VERSION que contesta.
    try
      Ver := Cada(Copy(Srv_['version'].Txt.Split(['.']), 0, 3), function(XLeido: string): string
begin
  Result := IntToStr(StrToInt(XLeido));
end);
    except
      Ver := nil;
    end;
    if (Length(Ver) = 3) and
      (StrToInt(Ver[0]) * 1000000 + StrToInt(Ver[1]) * 1000 + StrToInt(Ver[2]) < 1007007) and not Srv_.Trae('host') then
      Writeln(Format('NOTA: el servidor desplegado (%s) es anterior a "host" (1.7.7); V5b no se mide hasta desplegar ' +
          'este build.', [Srv_['version'].Txt]))
    else
      Check('V5b dice en que MAQUINA corre (host = COMPUTERNAME de aqui)', EsEstaMaquina(Srv_['host'].Txt),
        Copy(Srv_.Txt, 1, 240));
    var Roots := J['roots'];
    var Escribible := (J['access'].Txt = 'read-write');
    if Roots.Algo then
    begin
      var Malas: TArray<string> := nil;
      for Raiz in Roots.Lista do
      begin
        var L := Call('delphi_list', ['root', Raiz.Copia, 'dirs', True]);
        if Fallo(L) or not TJson.De(L).Trae('total') then
          Malas := Malas + [Format('%s: %s', [Raiz.Txt, Copy(L, 1, 120)])];
      end;
      Check(Format('V6 una lectura de verdad de CADA raiz (delphi_list de las %d)', [Length(Roots.Lista)]), Malas = nil,
        Junta(Malas));
    end;
    // la escritura, SOLO donde se le diga: escribia en la ultima raiz que diera produccion, fuera cual fuera (podia ser el
    // repo de verdad). Una escritura en vivo va al sandbox, y su ruta no va en el repo publico: una variable (revisor de
    // baterias de la 1.27)
    var Humo := GetEnvironmentVariable('DELPHI_MCP_SMOKE_DIR').Trim;
    if Roots.Algo and Escribible and (Humo <> '') then
    begin
      // como la ensena el servidor (srvd:\...): asi la busca la copia de la papelera
      var LaRaiz := Virtual(Humo.TrimRight(['\']));
      var F := LaRaiz + '\__humo-servicio.txt';
      var C := Call('delphi_textedit', ['path', F, 'create', True, 'content', 'humo'#13#10]);
      var D := Call('delphi_delete', ['path', F]);
      // y la copia que delphi_delete deja en la papelera de esa raiz: se quedaba una por pasada en produccion (revision del
      // 26-sep-2026) la copia es la ruta que empieza por la raiz del fichero borrado: el DATO, no el rotulo que la presenta
      // (texto del catalogo, que se traduce)
      var M := TRegEx.Match(D, TRegEx.Escape(LaRaiz) + '\\[^\r\n]*__humo-servicio\.txt\S*');
      var Copia: string;
      if M.Success then
        Copia := M.Value
      else
        Copia := '';
      var Pu: string;
      if Copia <> '' then
        Pu := Call('delphi_delete', ['path', Copia, 'purge', True])
      else
        Pu := '(sin copia)';
      Check('V7 una escritura de verdad, y su limpieza (la copia de la papelera tambien)',
        Abre(C, SK_TEXT_CREADO_ENCODING_FINALES_FMT) and not Fallo(D) and (Copia <> '') and not Fallo(Pu),
        Copy(C, 1, 120) + ' | ' + Copy(D, 1, 120) + ' | ' + Copy(Pu, 1, 120));
    end
    else if Humo = '' then
      Writeln('NOTA: sin DELPHI_MCP_SMOKE_DIR (una carpeta de una raiz donde escribir) V7 no se mide: produccion no se ' +
          'escribe en un sitio que nadie eligio.')
    else
      Writeln('NOTA: token de solo lectura; V7 no se mide.');
  end;
end;

initialization
  Apunta('service_smoke', 'test_service_smoke', TServiceSmoke);

end.
