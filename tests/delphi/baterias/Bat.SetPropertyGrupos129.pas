unit Bat.SetPropertyGrupos129;

{ 1.29 (A15, medido al medir la escala de la preview): delphi_config set-property sin platform ni config escribe
  el grupo base, como el IDE con "All configurations - All platforms", y contestaba "SET ... for all platforms"
  aunque los grupos de cada configuracion y plataforma ponen la misma propiedad y, para sus builds, ganan: el build
  de Win64 Release seguia leyendo PerMonitorV2 (medido con get-property). El IDE tampoco toca esos grupos; la
  respuesta tiene que decirlo.

    G1 set-property AppDPIAwarenessMode sin build en un proyecto VCL nuevo (sus grupos lo ponen): la respuesta dice
       que otros grupos lo ponen y ganan. ROJO contra 6fd7d045
    G2 ...y es verdad: get-property del build de Win64 Release sigue dando el valor de su grupo
    G3 control: con platform y config no sale esa nota

  De tests\python\test_set_property_grupos_129.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TSetPropertyGrupos129 = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure TSetPropertyGrupos129.Mide;
begin
  Arranca([], 60);
  // el trozo fijo de la nota, del catalogo (no escrito a mano)
  var Otros := TrozoDeFormato(SF_CFG_PROPERTY_OTROS_GRUPOS_FMT, 0).Trim;
  var P := Jaula + '\Dpi';
  Llama('delphi_create', ['kind', 'project-vcl', 'name', 'Dpi', 'dir', P]);
  var Dproj := P + '\Dpi.dproj';
  var Antes := Llama('delphi_config', ['command', 'get-property', 'project', Dproj, 'name', 'AppDPIAwarenessMode', 'platform',
    'Win64', 'config', 'Release']);
  Check('preparacion: el proyecto nuevo pone AppDPIAwarenessMode en sus grupos', Antes.Contains('PerMonitorV2'),
    Copy(Antes, 1, 300));
  var R := Llama('delphi_config', ['command', 'set-property', 'project', Dproj, 'name', 'AppDPIAwarenessMode', 'value',
    'none']);
  Check('G1 sin build: la respuesta dice que otros grupos lo ponen y ganan para sus builds. ROJO contra 6fd7d045',
    R.Contains(Otros), Copy(R, 1, 400));
  var G := Llama('delphi_config', ['command', 'get-property', 'project', Dproj, 'name', 'AppDPIAwarenessMode', 'platform',
    'Win64', 'config', 'Release']);
  Check('G2 ...y es verdad: Win64 Release sigue leyendo PerMonitorV2', G.Contains('= PerMonitorV2'), Copy(G, 1, 300));
  R := Llama('delphi_config', ['command', 'set-property', 'project', Dproj, 'name', 'AppDPIAwarenessMode', 'value', 'none',
    'platform', 'Win64', 'config', 'Release']);
  Check('G3 control: con platform y config no sale esa nota', Es(R, SN_CFG_PROPERTY_PUESTA_FMT) and not R.Contains(Otros),
    Copy(R, 1, 300));
end;

initialization
  Apunta('set_property_grupos_129', 'set-property sin build y los grupos que lo pisan (1.29)', TSetPropertyGrupos129);

end.
