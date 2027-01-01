unit Bat.MemoriaLlamadaStdio135;

{ 1.35 (revisor de baterias): lo que una llamada recuerda (Lsp.MemoriaDeLaLlamada) se olvida al acabarla, TAMBIEN
  por stdio.

  D6 de la 1.35 junto lo que recuerda una llamada en UNA unidad con UN olvido (OlvidaLaLlamada, al acabar cada llamada).
  Lo que recuerda el renombrado de un simbolo: los proyectos que compilan contra la carpeta de la unidad
  (ProjectsSearching: un proyecto de pruebas al lado con ..\lib en su search path). Si ese recuerdo pasara a la llamada
  siguiente, un proyecto NUEVO no se veria y el renombrado lo dejaria sin cambiar (y su build roto).

    M1 renombrado de Saluda -> Hola con solo el proyecto de la libreria: aplicado
    M2 nace un proyecto de pruebas con ..\lib en su search path que llama a Hola; renombrado Hola -> Adios: TAMBIEN
       su unidad cambia (lo recordado en M1, sin ese proyecto, no llego a M2)

  De tests\python\test_memoria_llamada_stdio_135.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, Bat.Arnes, Bat.Prueba;

{$TEXTBLOCK LF}

type
  TMemoriaLlamadaStdio135 = class(TPrueba)
  strict private
    Ulib: string;
    procedure Posicion(out ASale1: TJson; out ASale2: TJson; const Fichero: string; const ElTexto: string);
    function Renombra(const Viejo: string; const Nuevo: string): string;
  public
    procedure Mide; override;
  end;

{ La posicion 0-based de la primera aparicion de texto (la que toman las tools del motor). }
procedure TMemoriaLlamadaStdio135.Posicion(out ASale1: TJson; out ASale2: TJson; const Fichero: string; const ElTexto: string);
begin
  var J := TJson.De(Llama('delphi_search', ['root', Fichero, 'query', ElTexto, 'wholeword', True]));
  for var Dir in J['folders'].Lista do
  begin
    for var F in Dir['files'].Lista do
    begin
      for var H in F['hits'].Lista do
      begin
        ASale1 := H.Debe('line0');
        ASale2 := H.Debe('character0');
        Exit;
      end;
    end;
  end;
  ASale1 := TJson.De('');
  ASale2 := TJson.De('');
end;

function TMemoriaLlamadaStdio135.Renombra(const Viejo: string; const Nuevo: string): string;
begin
  var L: TJson;
  var C: TJson;
  Posicion(L, C, Ulib, Viejo);
  // (desde la 1.38 un rename alcanza a su proyecto y a los de su project group: lo que aqui se mide es lo recordado de los
  // DEMAS que compilan contra lib\, y van en un grupo con el)
  var R := Llama('delphi_rename_symbol', ['path', Ulib, 'line', L.Txt, 'character', C.Txt, 'newname', Nuevo, 'mode', 'apply'],
    300);
  Result := R;
end;

procedure TMemoriaLlamadaStdio135.Mide;
begin
  // tambien si algo lanza a mitad (revisor de la 1.35)
  CreaCarpeta(Base + '\jail');
  // la raiz en su forma LARGA, como en produccion: las baterias cuelgan de la ruta 8.3 del TEMP, y una raiz corta no casaba
  // con la ruta larga de la unidad (medido aqui el 16-dic-2026: '..\\lib' no se veia, la absoluta si)
  var LA_JAIL := Larga(Base + '\jail');
  var LIB := LA_JAIL + '\lib';
  var Pruebas := LA_JAIL + '\pruebas';
  Ulib := LIB + '\ULib.pas';
  var Uprueba := Pruebas + '\UPrueba.pas';
  Arranca(['DELPHI_MCP_ROOTS=' + LA_JAIL], 300);
  Llama('delphi_create', ['kind', 'project-console', 'name', 'Lib', 'dir', LIB], 120);
  Llama('delphi_create', ['kind', 'unit', 'name', 'ULib', 'dir', LIB, 'project', LIB + '\Lib.dpr', 'content', '''
    unit ULib;

    interface

    procedure Saluda;

    implementation

    procedure Saluda;
    begin
    end;

    end.

    '''], 120);
  // M1
  var R := Renombra('Saluda', 'Hola');
  Check('M1 renombrado Saluda -> Hola con solo la libreria: aplicado', TalCual(Ulib).Contains('procedure Hola;') and
    not TalCual(Ulib).Contains('Saluda'), Copy(R, 1, 400));
  // M2
  Llama('delphi_create', ['kind', 'project-console', 'name', 'Pruebas', 'dir', Pruebas], 120);
  Llama('delphi_create', ['kind', 'unit', 'name', 'UPrueba', 'dir', Pruebas, 'project', Pruebas + '\Pruebas.dpr', 'content', '''
    unit UPrueba;

    interface

    implementation

    uses
      ULib;

    procedure Prueba;
    begin
      Hola;
    end;

    end.

    '''], 120);
  var Rc := Llama('delphi_config', ['command', 'add-searchpath', 'project', Pruebas + '\Pruebas.dproj', 'path', '..\lib'], 120);
  Check('fixture: el proyecto de pruebas, con ..\lib en su search path y una llamada a Hola', not Fallo(Rc) and
    TalCual(Uprueba).Contains('Hola;'), Copy(Rc, 1, 300));
  var Rg := Agrupa(Srv, LA_JAIL + '\Los2.groupproj', [LIB + '\Lib.dproj', Pruebas + '\Pruebas.dproj']);
  Check('fixture: los dos proyectos, en un project group', not Fallo(Rg), Copy(Rg, 1, 300));
  R := Renombra('Hola', 'Adios');
  Check('M2 nace un proyecto de pruebas que compila contra lib\ y renombrado Hola -> Adios: su unidad TAMBIEN (lo ' +
      'recordado en M1 no paso a esta llamada)', TalCual(Ulib).Contains('procedure Adios;') and
    TalCual(Uprueba).Contains('  Adios;') and not TalCual(Uprueba).Contains('Hola'),
    Dice([Copy(R, 1, 500), Cola(TalCual(Uprueba), 120)]));
end;

initialization
  Apunta('memoria_llamada_stdio_135', '1.35: lo que recuerda una llamada se olvida al acabarla, por stdio',
    TMemoriaLlamadaStdio135);

end.
