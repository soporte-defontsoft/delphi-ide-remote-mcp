unit Bat.OrdenPropiedad1221;

{ Donde escribe el servidor una propiedad del .dproj: como el IDE (1.22.1).

  Medido el 22-oct-2026 con el IDE de David (Project Options sobre un proyecto nuevo): una
  propiedad NUEVA entra al FINAL de su grupo, en el orden en que se rellena (cinco opciones
  quedaron detras de VerInfo_Keys); una que ya esta no se mueve. El servidor la ponia al
  PRINCIPIO, y al cambiar una existente la quitaba y la volvia a poner arriba. msbuild evalua
  en orden de documento: DCC_UnitSearchPath=$(MiRuta) creada despues de MiRuta quedaba
  ENCIMA y la veia vacia (F2613, medido en vivo). EL sitio: Lsp.Dproj.AnadeAlGrupo, para
  set-property (PonPropiedadDelBuild), set-output (FijaPropiedadParaTodos) y add-searchpath.

  Fixture: un proyecto de consola (delphi_create) y lib\ULibOrden.pas, que el .dpr usa y que
  solo se encuentra por el search path.

    O1 set-property MiRuta=lib y despues DCC_UnitSearchPath=$(MiRuta);...: las dos al final
       del grupo base, en ese orden
    O2 ...y msbuild la lee: compila (la 1.22.0: F2613)
    O3 cambiar la que ya estaba (DCC_UnitSearchPath, otro valor): se queda en su sitio, detras
       de MiRuta, y sigue compilando (la 1.22.0 la subia encima de MiRuta: F2613)
    O4 add-searchpath para Win64, cuyo grupo no lo lleva: entra al final de ese grupo
    O5 set-output con DCC_ExeOutput quitado del grupo base: entra al final del grupo base
    O6 el .dproj escrito lo carga MSXML6, el juez del IDE (si pywin32 esta; si no, no se mide)

  De tests\python\test_orden_propiedad_1221.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba;

const
  BASE_G = '''$(Base)''!=''''';
  WIN64_G = '''$(Base_Win64)''!=''''';

type
  TOrdenPropiedad1221 = class(TPrueba)
  strict private
    Dproj: string;
    function Config(const Comando: string; const Campos: array of const): string;
    procedure Compila(out ASale1: Boolean; out ASale2: string);
    function Hijos(const Condicion: string): TArray<string>;
  public
    procedure Mide; override;
  end;

function TOrdenPropiedad1221.Config(const Comando: string; const Campos: array of const): string;
begin
  var Args := Obj(['project', Dproj, 'command', Comando]);
  Anade(Args, Campos);
  Result := Llama('delphi_config', Args);
end;

procedure TOrdenPropiedad1221.Compila(out ASale1: Boolean; out ASale2: string);
begin
  var R := Llama('delphi_build', ['project', Dproj, 'platform', 'Win64', 'config', 'Debug'], 600);
  ASale1 := TJson.De(R)['success'].Si;
  ASale2 := (if TJson.De(R)['firstError'].Algo then TJson.De(R)['firstError'].Txt else Copy(R, 1, 300));
end;

{ Los nombres de las propiedades del PropertyGroup con esa Condition, en orden. }
function TOrdenPropiedad1221.Hijos(const Condicion: string): TArray<string>;
begin
  Result := GrupoDelDproj(TalCual(Dproj), Condicion).Textos;
end;

procedure TOrdenPropiedad1221.Mide;
begin
  Arranca(['DELPHI_MCP_ROOTS=' + Base], 600);
  var ProyDIR := Base + '\p';
  Dproj := ProyDIR + '\Orden.dproj';
  var DPR := ProyDIR + '\Orden.dpr';
  var R := Llama('delphi_create', ['kind', 'project-console', 'name', 'Orden', 'dir', ProyDIR], 120);
  Llama('delphi_create', ['kind', 'unit', 'name', 'ULibOrden', 'dir', ProyDIR + '\lib', 'content',
    'unit ULibOrden;'#13#10#13#10'interface'#13#10#13#10'function Triple(A: Integer): ' +
        'Integer;'#13#10#13#10'implementation'#13#10#13#10'function Triple(A: Integer): Integer;'#13#10'begin'#13#10'  ' +
        'Result := A * 3;'#13#10'end;'#13#10#13#10'end.']);
  Llama('delphi_edit', ['path', DPR, 'old', '  System.SysUtils;', 'new', '  System.SysUtils,'#13#10'  ULibOrden;']);
  Check('fixture: el proyecto, lib\ULibOrden.pas y el .dpr que la usa', TFile.Exists(Dproj) and
    TFile.Exists(ProyDIR + '\lib\ULibOrden.pas') and TalCual(DPR).Contains('ULibOrden') and
    not MatchStr('DCC_UnitSearchPath', Hijos(BASE_G)), Copy(R, 1, 200));
  var Antes := Hijos(BASE_G);
  Config('set-property', ['name', 'MiRuta', 'value', 'lib']);
  Config('set-property', ['name', 'DCC_UnitSearchPath', 'value', '$(MiRuta);$(DCC_UnitSearchPath)']);
  var H := Hijos(BASE_G);
  Check('O1 set-property MiRuta y despues DCC_UnitSearchPath: las dos al FINAL del grupo base, en ese orden',
    Iguales(Copy(H, 0, Length(Antes)), Antes) and Iguales(Copy(H, Length(Antes), MaxInt), ['MiRuta', 'DCC_UnitSearchPath']),
    Junta(H));
  var Ok: Boolean;
  var Det: string;
  Compila(Ok, Det);
  Check('O2 ...y msbuild la lee: compila, encuentra ULibOrden por $(MiRuta)', Ok, Det);
  Config('set-property', ['name', 'DCC_UnitSearchPath', 'value', '$(MiRuta);.;$(DCC_UnitSearchPath)']);
  H := Hijos(BASE_G);
  Compila(Ok, Det);
  Check('O3 cambiar la que ya estaba: se queda en su sitio, detras de MiRuta, y sigue compilando',
    Iguales(Copy(H, Length(Antes), MaxInt), ['MiRuta', 'DCC_UnitSearchPath']) and Ok, Dice([Junta(H), Det]));
  // ...y la que NO es la ultima: DCC_UnitSearchPath ya lo era, y "quitar y anadir al final" la dejaba igual (revisor de
  // baterias de la 1.27). MiRuta movida al final quedaria DETRAS de quien la usa, y msbuild la veria vacia (F2613)
  Config('set-property', ['name', 'MiRuta', 'value', 'lib;.']);
  H := Hijos(BASE_G);
  Compila(Ok, Det);
  Check('O3b cambiar MiRuta, que no es la ultima: se queda delante de DCC_UnitSearchPath, y sigue compilando',
    Iguales(Copy(H, Length(Antes), MaxInt), ['MiRuta', 'DCC_UnitSearchPath']) and Ok, Dice([Junta(H), Det]));
  var Antes64 := Hijos(WIN64_G);
  R := Config('add-searchpath', ['path', 'lib', 'platform', 'Win64']);
  H := Hijos(WIN64_G);
  Check('O4 add-searchpath para Win64, cuyo grupo no lo lleva: entra al FINAL de ese grupo', (Antes64 <> nil) and
    not MatchStr('DCC_UnitSearchPath', Antes64) and Iguales(H, Antes64 + ['DCC_UnitSearchPath']),
    Dice([Junta(Antes64), Junta(H), Copy(R, 1, 200)]));
  Config('remove-property', ['name', 'DCC_ExeOutput']);
  Antes := Hijos(BASE_G);
  R := Config('set-output', []);
  H := Hijos(BASE_G);
  Check('O5 set-output con DCC_ExeOutput quitado del grupo base: entra al FINAL del grupo base',
    not MatchStr('DCC_ExeOutput', Antes) and Iguales(H, Antes + ['DCC_ExeOutput']),
    Dice([Junta(Antes), Junta(H), Copy(R, 1, 200)]));
  Check('O6 el .dproj escrito lo carga MSXML6 (el juez del IDE)', XmlBienFormado(Dproj));
end;

initialization
  Apunta('orden_propiedad_1221', 'orden de las propiedades como el IDE 1.22.1', TOrdenPropiedad1221);

end.
