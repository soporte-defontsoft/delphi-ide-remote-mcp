unit Bat.ProyectoRamas135;

{ 1.35 (revisor de baterias): el proyecto de una unidad con candidatos en ramas HERMANAS, y su huella.

  R1 de la 1.35: buscar el proyecto de una unidad (BuscaDproj) subia nivel a nivel y en cada uno recorria OTRA VEZ las
  carpetas de debajo, ya recorridas y con sus .dproj ya juzgados; ahora cada nivel se salta la carpeta del nivel
  anterior. Lo que eso no puede romper, medido por el proyecto con el que se lintea (delphi_diagnostics, "project"):

    R1 una unidad en comun\ y dos proyectos en ramas hermanas, el primero que se recorre (a_proj) no la lista y el
       segundo (z_otra) si: se elige z_otra
    R2 la misma, un nivel mas abajo (comun\sub\): el nivel de comun\ se salta sub\ (ya recorrida) y el de la raiz se
       salta comun\; sigue eligiendose z_otra
    R3 la huella vigila lo recorrido: z_otra deja de listarla y a_proj la lista -> se elige a_proj, no lo guardado

  De tests\python\test_proyecto_ramas_135.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba;

type
  TProyectoRamas135 = class(TPrueba)
  strict private
    function Unidad(const Nombre: string): string;
    procedure Proyecto(out ASale1: string; out ASale2: string; const Srv: TCliente; const Pas: string);
  public
    procedure Mide; override;
  end;

function TProyectoRamas135.Unidad(const Nombre: string): string;
begin
  Result := Format('unit %s;'#10#10'interface'#10#10'implementation'#10#10'end.'#10, [Nombre]);
end;

{ El "project" con el que se lintea pas (un lint lento contesta "en curso": la misma llamada lo recoge). }
procedure TProyectoRamas135.Proyecto(out ASale1: string; out ASale2: string; const Srv: TCliente; const Pas: string);
var
  R: string;
begin
  for var X := 0 to 5 do
  begin
    R := Srv.Call('delphi_diagnostics', ['path', Pas], 240);
    if not R.Contains('"in-progress"') and not R.Contains('in progress') then
      Break;
  end;
  ASale1 := ExtractFileName(TJson.De(R)['project'].Txt);
  ASale2 := R;
end;

procedure TProyectoRamas135.Mide;
begin
  // tambien si algo lanza a mitad (revisor de la 1.35)
  Arranca([], 300);
  for var Nombre in ['a_proj', 'z_otra'] do
    Llama('delphi_create', ['kind', 'project-console', 'name', Nombre.Split(['_'])[1].Substring(0, 1).ToUpper + Nombre.Split(['_'])[1].Substring(1).ToLower, 'dir', Jaula +
      '\' + Nombre], 120);
  var DPRA := Jaula + '\a_proj\Proj.dpr';
  var DPRZ := Jaula + '\z_otra\Otra.dpr';
  var Comun := Jaula + '\comun';
  Llama('delphi_create', ['kind', 'unit', 'name', 'UComun', 'dir', Comun, 'content', Unidad('UComun')], 120);
  Llama('delphi_create', ['kind', 'unit', 'name', 'UHonda', 'dir', Comun + '\sub', 'content', Unidad('UHonda')], 120);
  var U1 := Comun + '\UComun.pas';
  var U2 := Comun + '\sub\UHonda.pas';
  for var U in [U1, U2] do
    Llama('delphi_config', ['command', 'add-unit', 'project', DPRZ, 'path', U], 120);
  Check('fixture: dos proyectos en ramas hermanas y las unidades de comun\ en el de z_otra', Existe(DPRA) and
    TalCual(DPRZ).Contains('UComun') and TalCual(DPRZ).Contains('UHonda'), Copy(TalCual(DPRZ), 1, 300));
  // R1
  var P: string;
  var R: string;
  Proyecto(P, R, Srv, U1);
  Check('R1 candidatos en ramas hermanas, el primero no la lista: se elige el que la lista (Otra.dproj)', P = 'Otra.dproj',
    Copy(R, 1, 400));
  // R2
  Proyecto(P, R, Srv, U2);
  Check('R2 un nivel mas abajo (cada nivel se salta el de debajo, ya recorrido): sigue Otra.dproj', P = 'Otra.dproj',
    Copy(R, 1, 400));
  // R3
  Llama('delphi_config', ['command', 'remove-unit', 'project', DPRZ, 'path', U1], 120);
  Llama('delphi_config', ['command', 'add-unit', 'project', DPRA, 'path', U1], 120);
  Proyecto(P, R, Srv, U1);
  Check('R3 la huella vigila lo recorrido: Otra deja de listarla y Proj la lista -> Proj.dproj, no lo guardado',
    (P = 'Proj.dproj') and not TalCual(DPRZ).Contains('UComun'), Dice([Copy(R, 1, 400), Copy(TalCual(DPRZ), 1, 300)]));
end;

initialization
  Apunta('proyecto_ramas_135', '1.35: el proyecto de una unidad con candidatos en ramas hermanas', TProyectoRamas135);

end.
