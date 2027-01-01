unit Bat.BuscadorProyectos1302;

{ Quien busca los proyectos que listan una unidad baja lo mismo que la mudanza (1.31.0).

  Habia dos recorredores de "quien referencia esto" con alcances distintos: el de los proyectos que listan una unidad
  (Lsp.ProjectUnits: ProjectsUsingUnit y WorkspacePackagesWithUnit) miraba cada carpeta de la subida y UN nivel por
  debajo; el de la mudanza (Lsp.Mudanzas) baja NIVELES_BAJO_EL_COMUN (3), lo medido el 2-dic-2026 en 8.173
  referencias reales de 787 proyectos (147 a 2 niveles de la carpeta comun y 16 a 3, que el primero no veia). Hermes lo
  encontro en el test completo de la 1.30.1. Ahora es UN recorredor (FicherosBajo, el de la mudanza) con la profundidad
  medida. Se mide por la sugerencia de paquetes de un build (W1033 -> requiresSuggested), que pregunta a
  WorkspacePackagesWithUnit:

    B1 (guarda) el .dpk HERMANO, a 1 nivel de la carpeta comun, se sugiere (como siempre)
    B2 el que esta a 2 niveles se sugiere (ROJO contra 1.30.1)
    B3 el que esta a 3 niveles se sugiere (ROJO contra 1.30.1)
    B4 (guarda) el que esta a 4 niveles NO: la banda medida acaba en 3

  De tests\python\test_buscador_proyectos_1302.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TBuscadorProyectos1302 = class(TPrueba)
  strict private
    Mine: string;
    procedure Guarda(const Ruta: string; const ElTexto: string; Bom: Boolean = False);
    procedure PaqueteConComun(const Dir: string; const Nombre: string);
  public
    procedure Mide; override;
  end;

procedure TBuscadorProyectos1302.Guarda(const Ruta: string; const ElTexto: string; Bom: Boolean = False);
begin
  var Suyo := AUtf8(Crlf(ElTexto));
  if Bom then
    Suyo := #$EF#$BB#$BF + Suyo;
  EscribeCrudo(Ruta, Suyo);
end;

{ Un .dpk en carpeta (relativa a MINE) que contiene UComun, con su ruta relativa de verdad. }
procedure TBuscadorProyectos1302.PaqueteConComun(const Dir: string; const Nombre: string);
begin
  var D := Mine + '\' + Dir;
  var Rel := ExtractRelativePath(D + '\', Mine + '\comun\UComun.pas');
  Guarda(D + '\' + Nombre + '.dpk', Format('package %s;'#10'requires'#10'  rtl;'#10'contains'#10'  UComun in ' +
      '''%s'';'#10'end.'#10, [Nombre, Rel]), True);
end;

procedure TBuscadorProyectos1302.Mide;
begin
  Mine := Base + '\mio';
  CreaCarpeta(Mine);
  Arranca(['DELPHI_MCP_ROOTS=' + Mine], 300);
  // el paquete que se compila: usa UComun sin contenerla ni requerir quien la contiene (W1033)
  var PKA := Mine + '\pkgA';
  var R := Llama('delphi_create', ['kind', 'project-package', 'dir', PKA, 'name', 'PkgA']);
  Check('fixture: paquete A creado', Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 200));
  Guarda(Mine + '\comun\UComun.pas', '''
    unit UComun;
    interface
    function Comun: Integer;
    implementation
    function Comun: Integer;
    begin
      Result := 1;
    end;
    end.

    ''');
  R := Llama('delphi_create', ['kind', 'unit', 'name', 'UA', 'project', PKA + '\PkgA.dpk', 'content',
    'unit UA;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  UComun;'#13#10#13#10'function A: ' +
        'Integer;'#13#10#13#10'implementation'#13#10#13#10'function A: Integer;'#13#10'begin'#13#10'  Result := ' +
        'Comun;'#13#10'end;'#13#10#13#10'end.'#13#10]);
  Check('fixture: la unit A usa UComun', Abre(R, SK_CREATE_CREADA_UNIT_LINEAS_FMT), Copy(R, 1, 200));
  R := Llama('delphi_config', ['project', PKA + '\PkgA.dproj', 'command', 'add-searchpath', 'path', Mine + '\comun']);
  Check('fixture: search path a comun', Abre(R, SN_CONFIG_PATH_ADDED_FMT), Copy(R, 1, 200));
  // los que contienen UComun, a 1, 2, 3 y 4 niveles de MINE (la carpeta comun con pkgA)
  PaqueteConComun('pkgS', 'PkgUno');
  PaqueteConComun('lib\x', 'PkgDos');
  PaqueteConComun('lib\x\y', 'PkgTres');
  PaqueteConComun('lib\x\y\z', 'PkgCuatro');
  R := Llama('delphi_build', ['project', PKA + '\PkgA.dproj', 'config', 'Debug', 'target', 'Build'], 600);
  var J := TJson.De(R);
  var Sug := J['requiresSuggested'];
  Check('fixture: UComun entra implicita (W1033)', J['implicitImports'].Trae('UComun'), Copy(R, 1, 400));
  Check('B1 (guarda) el .dpk hermano, a 1 nivel, se sugiere', Sug.Trae('PkgUno'), Sug.Txt);
  Check('B2 el de 2 niveles se sugiere (ROJO contra 1.30.1)', Sug.Trae('PkgDos'), Sug.Txt);
  Check('B3 el de 3 niveles se sugiere (ROJO contra 1.30.1)', Sug.Trae('PkgTres'), Sug.Txt);
  Check('B4 (guarda) el de 4 niveles no: la banda medida acaba en 3', not Sug.Trae('PkgCuatro'), Sug.Txt);
end;

initialization
  Apunta('buscador_proyectos_1302', '1.31.0: el buscador de proyectos baja lo que la mudanza', TBuscadorProyectos1302);

end.
