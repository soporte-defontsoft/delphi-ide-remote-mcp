unit Bat.Documentos;

{ Lo que la documentacion dice del servidor y se saca de el mismo, ESCRITO: docs\TOOLS.md (el contrato de cada tool y la lista de alias) y
  docs\CAPABILITIES.json. Lo que hacen scripts\tools_md.py y scripts\gen-capabilities.py. Va como una bateria escondida (no sale en la lista ni en una
  pasada): su copia del servidor, su carpeta y lo que diga son los de cualquiera. La que comprueba que esos documentos estan al dia es
  docs_consistency. }

interface

const
  OPCION_DOCUMENTOS = '--documentos'; // Baterias --documentos [<servidor>]
  SU_BATERIA = '_documentos';

implementation

uses
  System.SysUtils, System.JSON, Bat.Arnes, Bat.Prueba, Bat.ToolsMd;

type
  TDocumentos = class(TPrueba)
  strict private
    FTools: TArray<TJson>;
    procedure ToolsMd;
    procedure Manifiesto(const AVersion: string);
    procedure Guarda(const AFichero, ATexto: string);
  public
    procedure Mide; override;
  end;

{ Con los saltos que tenia, y solo si dice otra cosa. }
procedure TDocumentos.Guarda(const AFichero, ATexto: string);
begin
  var Ruta := Repo + '\docs\' + AFichero;
  if ATexto = TextoUtf8(Ruta) then
  begin
    Writeln('ya estaba al dia: ', AFichero);
    Exit;
  end;
  EscribeCrudo(Ruta, AUtf8(if Crudo(Ruta).Contains(#13#10) then Crlf(ATexto) else ATexto));
  Writeln('escrito: ', AFichero);
end;

procedure TDocumentos.ToolsMd;
var
  SinSeccion: TArray<string>;
begin
  var Doc := DocAlDia(TextoUtf8(Repo + '\docs\TOOLS.md'), FTools, SinSeccion);
  Check('TOOLS.md: cada tool tiene su seccion "### `tool`" (se escribe a mano)', SinSeccion = nil, Junta(SinSeccion));
  Check('TOOLS.md: tiene las marcas del bloque de alias (se ponen a mano una vez)', AliasEnElDoc(Doc) <> '');
  Check('TOOLS.md: ningun grupo "(read-write only)" lleva una tool que no lo es', GruposQueMienten(Doc, FTools) = nil,
    Junta(GruposQueMienten(Doc, FTools)));
  Guarda('TOOLS.md', Doc);
end;

{ Lo que sale del servidor; lo demas del manifiesto (los motores, la seguridad) es prosa y se queda como esta. }
procedure TDocumentos.Manifiesto(const AVersion: string);
var
  J: TJSONObject;

  procedure Pon(const AClave: string; AValor: TJSONValue);
  begin
    var Par := J.Get(AClave);
    Exige(Par <> nil, 'CAPABILITIES.json no lleva ' + AClave);
    Par.JsonValue := AValor;
  end;

begin
  var Nombres_ := Ordena(Cada(FTools, function(const T: TJson): string
    begin
      Result := T['name'].Txt;
    end));
  var DelVault := LosQue(Nombres_, function(const N: string): Boolean
    begin
      Result := N.StartsWith('vault_');
    end);
  J := TJSONObject.ParseJSONValue(TextoUtf8(Repo + '\docs\CAPABILITIES.json')) as TJSONObject;
  try
    Pon('version', TJSONString.Create(AVersion));
    Pon('tools', TJSONNumber.Create(Length(Nombres_)));
    Pon('coreTools', TJSONNumber.Create(Length(Nombres_) - Length(DelVault)));
    Pon('optionalTools', TJSONNumber.Create(Length(DelVault)));
    Pon('toolNames', ListaDe(Nombres_));
    Pon('optionalToolNames', ListaDe(DelVault));
    var Acceso := TJSONObject.Create;
    for var N in Nombres_ do
      Acceso.AddPair(N, PorClave(FTools, 'name')[N]['_meta']['access'].Txt);
    Pon('access', Acceso);
    Guarda('CAPABILITIES.json', J.Format(2).Replace(#13#10, #10) + #10);
  finally
    J.Free;
  end;
end;

procedure TDocumentos.Mide;
begin
  var Vault := Base + '\vault';
  CreaCarpeta(Vault);
  EscribeDos(Vault + '\MEMORY.md', '# MEMORY'#10);
  // la superficie ENTERA, como docs_consistency
  Arranca(['DELPHI_MCP_VAULT_PATH=' + Vault, 'DELPHI_MCP_VAULT_READONLY=0'] + DestinosDeclarados, 60, '', '', 'documentos');
  var Version := TJson.De(Srv.Inicio)['result']['serverInfo']['version'].Txt;
  FTools := TJson.De(Srv.Entera('tools/list'))['result']['tools'].Lista;
  Exige((FTools <> nil) and (Version <> ''), 'el servidor no dice sus tools');
  Check('el servidor dice su version y sus tools', True);
  ToolsMd;
  Manifiesto(Version);
end;

initialization
  Apunta(SU_BATERIA, 'los documentos que salen del servidor', TDocumentos, True);

end.
