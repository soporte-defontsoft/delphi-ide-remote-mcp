unit Bat.CorsV161V162;

{ V161/V162 (1.23.1): CORS read as the rest of the operator's config.

  V162 - [CORS] AllowedOrigins was split with TStringList.CommaText (comma AND
  whitespace, not ';') and matched with an exact SameText loop whose only wildcard
  was a lone exact '*': AllowedOrigins=http://a;http://b was ONE entry, so every
  Origin got 403. It now uses EntradasDeLista + NombreEnLaLista (the V128 reader),
  which split on ';'/',' and honour the '*' wildcard.

  V161 - [CORS] Enabled read an ILLEGIBLE value (a typo) as the OPEN side (off, no
  Origin validation), while V110 promises the closed side. The closed side of CORS
  is ON (validate the Origin); an illegible value now reads as True.

    C1 Enabled=1, AllowedOrigins=http://a;http://b, Origin http://b -> allowed
       (not 403). RED against 06f59ce (403: ';' not a separator)
    C2 (control) Enabled=1, same list, a foreign Origin -> 403
    C3 Enabled=ture (illegible), AllowedOrigins=http://localhost, foreign Origin
       -> 403 (illegible read as the closed side = validate). RED against 06f59ce
       (processed: illegible read as off)

  Each uses its OWN settings.ini in the battery folder; the production one is
  never touched.

  De tests\python\test_cors_v161_v162.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, Bat.Arnes, Bat.Prueba;

{$TEXTBLOCK LF}

const
  TOKEN = 'bateria-workspace';
  INIT = '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18","capabilities":{},' +
    '"clientInfo":{"name":"b","version":"1"}}}';

type
  TCorsV161V162 = class(TPrueba)
  strict private
    procedure Instancia(out ASale1: string; out ASale2: Integer; out ASale3: TServidorHttp; const Etiqueta_: string; const Cors: string);
    procedure PostOrigin(out ASale1: Integer; out ASale2: string; Port: Integer; const Origin: string);
  public
    procedure Mide; override;
  end;

procedure TCorsV161V162.Instancia(out ASale1: string; out ASale2: Integer; out ASale3: TServidorHttp; const Etiqueta_: string; const Cors: string);
begin
  var LaBase := OtraCarpeta('cors_v161_v162\' + Etiqueta_);
  var Exe_ := CopiaExe(LaBase, []);
  var Port := PuertoLibre;
  EscribeDos(LaBase + '\settings.ini', Format('[Workspace.Bateria]'#10'Token=%s'#10'Roots=%s'#10#10'%s',
    [TOKEN, LaBase, Cors]));
  var Proc := ArrancaHttp(Port, ['DELPHI_MCP_ROOTS=' + LaBase, 'DELPHI_MCP_BIND_IP=127.0.0.1'], Exe_);
  ASale1 := LaBase;
  ASale2 := Port;
  ASale3 := Proc;
end;

procedure TCorsV161V162.PostOrigin(out ASale1: Integer; out ASale2: string; Port: Integer; const Origin: string);
begin
  var R := PostSuelto(Format('http://127.0.0.1:%d/mcp', [Port]), INIT, TOKEN, '', 'application/json', 120, ['Origin: ' + Origin]);
  ASale1 := R.Codigo;
  ASale2 := R.Cuerpo;
end;

procedure TCorsV161V162.Mide;
begin
  // V162: AllowedOrigins separada por ';'
  var LaBase: string;
  var Port: Integer;
  var Proc: TServidorHttp;
  Instancia(LaBase, Port, Proc, 'v162', '''
    [CORS]
    Enabled=1
    AllowedOrigins=http://a;http://b

    ''');
  var Code: Integer;
  var Body: string;
  PostOrigin(Code, Body, Port, 'http://b');
  // (revisor de baterias de la 1.27) `code != 403` pasaba con un 500, un 401 o cualquier otra negativa: admitido es el
  // initialize contestado, 200 con su result
  Check('C1 (V162) AllowedOrigins con ; : un Origin de la lista (http://b) se admite, no 403', (Code = 200) and
    TJson.De(Body)['result'].Algo, Format('%d %s', [Code, Copy(Body, 1, 120)]));
  PostOrigin(Code, Body, Port, 'http://evil.example');
  Check('C2 control: un Origin que NO esta en la lista -> 403', Code = 403, Format('%d %s', [Code, Copy(Body, 1, 120)]));
  // V161: Enabled ilegible -> lado cerrado = validar
  Instancia(LaBase, Port, Proc, 'v161', '''
    [CORS]
    Enabled=ture
    AllowedOrigins=http://localhost

    ''');
  PostOrigin(Code, Body, Port, 'http://evil.example');
  Check('C3 (V161) [CORS] Enabled ilegible se lee CERRADO (valida el Origin): un Origin ajeno -> 403', Code = 403,
    Format('%d %s', [Code, Copy(Body, 1, 120)]));
  // (revisor de baterias de la 1.27) el control de C3: el 403 es la validacion del Origin, no un servidor que lo niega todo
  // con ese ini - el Origin de la lista SI entra
  PostOrigin(Code, Body, Port, 'http://localhost');
  Check('C3b control: con el mismo Enabled ilegible, el Origin de la lista (http://localhost) se admite', (Code = 200) and
    TJson.De(Body)['result'].Algo, Format('%d %s', [Code, Copy(Body, 1, 120)]));
end;

initialization
  Apunta('cors_v161_v162', 'V161/V162 CORS battery', TCorsV161V162);

end.
