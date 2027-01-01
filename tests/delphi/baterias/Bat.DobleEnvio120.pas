unit Bat.DobleEnvio120;

{ E2E battery for 1.20 - the double send (Hermes, 13-oct; measured 16-oct).

  A JSON answer travels twice: as text and as structuredContent. The spec asks
  the text to be the serialized structuredContent (the backwards-compatible
  copy), and a client that follows it drops one of the two: Hermes 0.22.2 does
  (_content_dual_emits_structured), comparing them as parsed JSON. Ours were
  never equal: the vendor (MCPServer.ToolsManager) added "ok" to
  structuredContent only, so EVERY JSON answer reached Hermes twice (measured
  on 16-oct: structuredContent = text + `,"ok":true`).

    D1  every JSON answer: its text parses to EXACTLY its structuredContent
        (Hermes' own rule), across the tools that answer JSON.
    D2  the text is still the tool's own text: what the vendor adds goes at the
        end of the object, and an accent reaches both channels intact. (The
        tools' own serializer writes it as \u00E9 in the text - measured on
        16-oct, not this battery's business.)
    D3  a prose answer still has no structuredContent.
    D4  a prose refusal keeps isError and its (text, ok:false, code).

  De tests\python\test_doble_envio_120.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Bat.Ide;

{$TEXTBLOCK LF}

type
  TDobleEnvio120 = class(TPrueba)
  strict private
    procedure Partes(out ASale1: TJson; out ASale2: TArray<string>; out ASale3: TJson; const Nombre: string; const Args: TJson);
    function Igual(const Textos: TArray<string>; const Sc: TJson): Boolean;
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function TDobleEnvio120.SitioDelExe: string;
begin
  Result := '';
end;

procedure TDobleEnvio120.Partes(out ASale1: TJson; out ASale2: TArray<string>; out ASale3: TJson; const Nombre: string; const Args: TJson);
begin
  var Res := TJson.De(Srv.Entera('tools/call', Obj(['name', Nombre, 'arguments', Con(Args, [])])))['result'];
  var Textos := Cada(LosQue(Res['content'].Lista, function(const B: TJson): Boolean
begin
  Result := (B['type'].Txt = 'text');
end), function(const B: TJson): string
begin
  Result := B['text'].Txt;
end);
  ASale1 := Res;
  ASale2 := Textos;
  ASale3 := Res['structuredContent'];
end;

function TDobleEnvio120.Igual(const Textos: TArray<string>; const Sc: TJson): Boolean;
begin
  for var T in Textos do
  begin
    try
      if TJson.Cargado(T).Txt = Sc.Txt then
        Exit(True);
    except
    end;
  end;
  Result := False;
end;

{ Una lista como la ensena Python: ['a', 'b']. }
function ReprDe(const A: TArray<string>): string;
begin
  Result := '';
  for var S in A do
    Result := Result + (if Result = '' then '' else ', ') + Repr(S);
  Result := '[' + Result + ']';
end;

{ El texto de cada acierto de una respuesta de delphi_search. }
function HitsDe(const AResp: string): TArray<string>;
begin
  Result := nil;
  for var F in DeCadaGrupo(TJson.De(AResp)) do
    Result := Result + F.TextosDe(['hits', 'text']);
end;

procedure TDobleEnvio120.Mide;
var
  Args: TJson;
  Nombre: string;
  Res: TJson;
  Sc: TJson;
  Textos: TArray<string>;
begin
  var PAS := Jaula + '\UProbe.pas';
  Escribe(PAS, Crlf('''
    unit UProbe;
    interface
    const Aguja = 1; // Café con acento
    implementation
    end.

    '''));
  var TXT := Jaula + '\notas.txt';
  Escribe(TXT, Crlf('uno'#10'dos'#10));
  Arranca([], 240);
  // D1: las que contestan JSON, la copia igual
  var LosNombre1: TArray<string> := ['delphi_workspace', 'delphi_installs', 'delphi_help', 'delphi_list', 'delphi_search',
    'delphi_search', 'delphi_symbols', 'delphi_projects', 'delphi_report', 'delphi_fetch', 'delphi_paserver', 'delphi_docs'];
  var LosArgs1: TArray<TJson> := [Dic([]), Dic([]), Dic(['command', 'tool', 'name', 'git']), Dic(['root', Jaula]),
    Dic(['root', Jaula, 'query', 'Aguja']), Dic(['root', Jaula, 'query', 'NoEstaEnNingunSitio']), Dic(['path', Jaula]),
    Dic(['root', Jaula]), Dic(['command', 'list']), Dic(['path', TXT]), Dic([]), Dic(['query', 'TStringList'])];
  for var N1 := 0 to 11 do
  begin
    Nombre := LosNombre1[N1];
    Args := LosArgs1[N1];
    Partes(Res, Textos, Sc, Nombre, Args);
    Check(Format('D1 %s %s: el texto ES su structuredContent (la regla de Hermes)', [Nombre, ReprDe(Ordena(Args.Textos))]),
      Sc.Hay and not (Res['isError'].Algo) and Igual(Textos, Sc),
      Format('struct=%s texto=%s', [(if Sc.Algo then Cola(Sc.Txt, 80) else ''),
      Cola((if (Textos <> nil) then Textos[0] else ''), 80)]));
  end;
  // D2: el texto de la tool, con lo del vendor al final y sin reserializar
  Partes(Res, Textos, Sc, 'delphi_search', Dic(['root', Jaula, 'query', 'Aguja']));
  var T: string;
  if Textos <> nil then
    T := Textos[0]
  else
    T := '';
  var Hits := HitsDe(T);
  Check('D2 el acento del fuente llega intacto por los dos canales',
    Iguales(Hits, ['const Aguja = 1; // Café con acento']) and Sc.Txt.Contains('Café con acento'), Copy(T, 1, 300));
  Check('D2 lo que anade el vendor va al final del objeto, nada mas', T.TrimRight.EndsWith(',"ok":true}'), Cola(T, 60));
  // D3: la prosa sigue sin structuredContent
  var LosNombre2: TArray<string> := ['delphi_read', 'delphi_help'];
  var LosArgs2: TArray<TJson> := [Dic(['path', PAS]), Dic(['command', 'tasks'])];
  for var N2 := 0 to 1 do
  begin
    Nombre := LosNombre2[N2];
    Args := LosArgs2[N2];
    Partes(Res, Textos, Sc, Nombre, Args);
    Check(Format('D3 %s contesta prosa, sin structuredContent', [Nombre]), not Sc.Hay and (Textos <> nil) and
      not (Textos[0].TrimLeft.StartsWith('{')), Copy(Res.Txt, 1, 200));
  end;
  // D4: una negativa en prosa, como siempre
  Partes(Res, Textos, Sc, 'delphi_read', Dic(['path', Jaula + '\NoExiste.pas']));
  Check('D4 una negativa en prosa: isError y {text, ok:false, code}', Res['isError'].Si and Sc.EsObjeto and
    Sc['ok'].No and Sc['code'].Algo and (Sc['text'].Txt = (if (Textos <> nil) then Textos[0] else '')), Copy(Res.Txt, 1, 300));
  Cierra(Srv);
end;

initialization
  Apunta('doble_envio_120', 'doble-envio battery', TDobleEnvio120);

end.
