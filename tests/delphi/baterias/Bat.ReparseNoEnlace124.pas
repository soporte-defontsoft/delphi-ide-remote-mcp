unit Bat.ReparseNoEnlace124;

{ V126 de la 1.24: "es un enlace" era CUALQUIER punto de reparse. Un marcador de
  OneDrive o de dedup no apunta a otro nombre: es el contenido del propio fichero, y
  un proyecto en un Documentos de OneDrive era todo enlaces (no se listaba, no se
  recorria, no se purgaba). Aqui no hay OneDrive; el mismo caso, sin escribir nada,
  son los alias de WindowsApps (etiqueta 8000001B, atributo 00000420):

    (la etiqueta sin el bit de enlace la mide LspTests.Rutas; sin alias, no hay caso)
    R2 delphi_list lo enumera (ROJO en la 1.23.1: se saltaba como enlace)
    R3 una union de verdad sigue sin recorrerse: lo que hay detras no se lista

  Solo lee: la raiz de R2 es de la maquina y no se escribe en ella.

  De tests\python\test_reparse_no_enlace_124.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba;

const
  FILE_ATTRIBUTE_REPARSE_POINT = 1024;

type
  TReparseNoEnlace124 = class(TPrueba)
  strict private
    function EsReparse(const Ruta: string): Boolean;
  public
    procedure Mide; override;
  end;

function TReparseNoEnlace124.EsReparse(const Ruta: string): Boolean;
begin
  Result := EsEnlace(Ruta);
end;

procedure TReparseNoEnlace124.Mide;
var
  LosNombres: TArray<string>;
begin
  var Alias := GetEnvironmentVariable('LOCALAPPDATA') + '\Microsoft\WindowsApps';
  var AliasLeido := LosQue(Ficheros(Alias, '*.exe'), function(const F: string): Boolean
begin
  Result := EsReparse(F);
end);
  if AliasLeido = nil then
    NoMide('esta maquina no tiene alias en WindowsApps');
  var Fuera := Base + '\fuera';
  CreaCarpeta(Fuera);
  EscribeCrudo(Jaula + '\Normal.pas', 'unit Normal;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10);
  EscribeCrudo(Fuera + '\Oculto.pas', 'unit Oculto;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10);
  var Union := Junction(Jaula + '\union', Fuera);
  Arranca(['DELPHI_MCP_ROOTS=' + Jaula + ';' + Alias]);
  try
    var R := Llama('delphi_list', ['root', Alias, 'pattern', '*.exe']);
    try
      LosNombres := Cada(TJson.Cargado(R).Hondo(['folders', 'files']), function(const F: TJson): string
begin
  Result := F.Debe('name').Txt;
end);
    except
      LosNombres := nil;
    end;
    Check('R2 delphi_list enumera el alias: no es un enlace', MatchStr(ExtractFileName(AliasLeido[0]), LosNombres),
      Dice([ExtractFileName(AliasLeido[0]), Copy(R, 1, 300)]));
    R := Llama('delphi_list', ['root', Jaula, 'pattern', '*.pas']);
    Check('R3 una union sigue sin recorrerse: Normal.pas si, lo de detras no', Union and R.Contains('Normal.pas') and
      not R.Contains('Oculto.pas'), Copy(R, 1, 300));
  finally
    Cierra(Srv);
    // quita la union, nunca lo que hay detras
    QuitaCarpeta(Jaula + '\union');
  end;
end;

initialization
  Apunta('reparse_no_enlace_124', 'un punto de reparse no es un enlace (V126)', TReparseNoEnlace124);

end.
