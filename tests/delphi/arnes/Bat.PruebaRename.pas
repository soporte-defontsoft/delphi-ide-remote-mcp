unit Bat.PruebaRename;

{ Lo comun de las baterias que montan sus propios proyectos, renombran en ellos y miran que hacen despues: rename_compilador_138 y
  rename_revisores_138. Los proyectos, con lo del banco (Bat.BancoRename.Proyectos). }

interface

uses
  System.JSON, Bat.Arnes, Bat.Prueba;

const
  PROG = 'program %s;'#10'{$APPTYPE CONSOLE}'#10'uses'#10'  %s;'#10'begin'#10'%s'#10'end.'#10;
  UNI = 'unit %s;'#10'interface'#10'%s'#10'implementation'#10'%s'#10'end.'#10;

type
  TPruebaRename = class(TPrueba)
  strict protected
    { Lo que contesto el ultimo Renombra: entero, y como JSON. }
    R: string;
    JLeido: TJson;
    { El dcc64 de la instalacion activa, para el banco. }
    procedure PonElDcc(const ATitulo: string);
    { Un proyecto en la jaula: sus ficheros ('App/P.dpr', texto, ...) y el .dproj de cada programa; sin decirlo, App/P.dpr. Uno con su search
      path, 'Uno/P1.dpr|..\Comun'. Devuelve su carpeta. }
    function Proyecto(const ANombre: string; const AFicheros: TArray<string>; const AProgramas: TArray<string> = nil): string;
    { Renombra AIdent, el de la primera linea de ese fichero que lleva AAguja. AMas, otros argumentos: pasa a ser suyo. }
    procedure Renombra(const ABase, AFichero, AAguja, AIdent, ANuevo: string; const AModo: string = 'apply'; AMas: TJSONObject = nil);
    { Lo que escribe ese programa, compilado a pelo; o por que no compila. }
    function Sale(const ABase: string; const APrograma: string = 'App/P.dpr'; const ABusca: TArray<string> = nil): string;
  end;

implementation

uses
  System.SysUtils, System.IOUtils, Bat.Ide, Bat.BancoRename.Proyectos;

procedure TPruebaRename.PonElDcc(const ATitulo: string);
begin
  Dcc := RaizInstalada + '\bin\dcc64.exe';
  Check(ATitulo, TFile.Exists(Dcc), Dcc);
end;

function TPruebaRename.Proyecto(const ANombre: string; const AFicheros, AProgramas: TArray<string>): string;
begin
  Result := Jaula + '\' + ANombre;
  for var I := 0 to Length(AFicheros) div 2 - 1 do
    Esc(Result + '\' + AFicheros[I * 2].Replace('/', '\'), AFicheros[I * 2 + 1]);
  var Suyos := AProgramas;
  if Suyos = nil then
    Suyos := ['App/P.dpr'];
  for var P in Suyos do
  begin
    var Suyo := P.Split(['|']);
    EscribeElDproj(Result, Suyo[0], Copy(Suyo, 1));
  end;
end;

procedure TPruebaRename.Renombra(const ABase, AFichero, AAguja, AIdent, ANuevo, AModo: string; AMas: TJSONObject);
begin
  var Args := Con(DondeEsta(ABase, AFichero, AAguja, AIdent), ['newname', ANuevo, 'mode', AModo]);
  if AMas <> nil then
  begin
    for var Par in AMas do
      Args.AddPair(Par.JsonString.Value, Par.JsonValue.Clone as TJSONValue);
    AMas.Free;
  end;
  R := Llama('delphi_rename_symbol', Args, 200);
  JLeido := TJson.De(R);
end;

function TPruebaRename.Sale(const ABase, APrograma: string; const ABusca: TArray<string>): string;
begin
  Result := CompilaYCorre(ABase, APrograma, ABusca);
end;

end.
