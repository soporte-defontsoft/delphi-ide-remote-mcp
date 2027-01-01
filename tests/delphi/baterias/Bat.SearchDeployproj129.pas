unit Bat.SearchDeployproj129;

{ 1.29 (WATCH del 6-nov): delphi_search y delphi_list sin pattern miraban las fuentes, los designers y los
  .dproj/.groupproj, y no el manifiesto de despliegue del IDE (.deployproj), el otro fichero del proyecto: una
  busqueda de un RemoteDir escaneaba 2 de los 3 ficheros de un proyecto y no lo encontraba (medido).

    D1 delphi_search sin pattern encuentra un texto del .deployproj. ROJO contra 6fd7d045
    D2 delphi_list sin pattern lo lista. ROJO contra 6fd7d045
    D3 control: un .txt sigue fuera del conjunto por defecto

  De tests\python\test_search_deployproj_129.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba;

{$TEXTBLOCK LF}

type
  TSearchDeployproj129 = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure TSearchDeployproj129.Mide;
begin
  Arranca([], 60);
  var P := Jaula + '\Dep';
  Llama('delphi_create', ['kind', 'project-console', 'name', 'Dep', 'dir', P]);
  Escribe(P + '\Dep.deployproj', Crlf('''
    <Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">
        <ItemGroup Condition="'$(Platform)'=='Win64'">
            <DeployFile Include="Win64\Debug\Dep.exe" Condition="'$(Config)'=='Debug'">
                <RemoteDir>MarcaRemota129\</RemoteDir>
            </DeployFile>
        </ItemGroup>
    </Project>

    '''));
  EscribeDos(P + '\notas.txt', 'MarcaRemota129 en un txt'#10);
  var J := TJson.De(Llama('delphi_search', ['root', P, 'query', 'MarcaRemota129']));
  var LosFicheros := J.TextosDe(['folders', 'files', 'name']);
  Check('D1 delphi_search sin pattern encuentra el RemoteDir del .deployproj. ROJO contra 6fd7d045',
    MatchStr('Dep.deployproj', LosFicheros), Dice([Junta(LosFicheros), Copy(J.Txt, 1, 200)]));
  Check('D3 control: el .txt sigue fuera del conjunto por defecto', not MatchStr('notas.txt', LosFicheros), Junta(LosFicheros));
  var R := Llama('delphi_list', ['root', P]);
  Check('D2 delphi_list sin pattern lista el .deployproj. ROJO contra 6fd7d045', R.Contains('Dep.deployproj'), Copy(R, 1, 300));
end;

initialization
  Apunta('search_deployproj_129', 'el .deployproj en el conjunto por defecto de search y list (1.29)', TSearchDeployproj129);

end.
