unit Bat.CarpetaProyecto133;

{ E2E battery for 1.33 - a tool that takes a PROJECT names the projects it finds where the agent pointed.

  Measured in the description bench (9-dic-2026, qwen4-35b-a3b-nvfp4): given "<root>\Facturas", the model passed the
  FOLDER as delphi_config's project 22 times and got LSP-016 "use delphi_list"; it then spent 2 to 3 of its turns
  finding Facturas.dproj. And 11 times it passed "<root>\Facturas.dproj", which does not exist, with the project in
  "<root>\Facturas\". Lsp.Guard.CarpetaEnVezDeFichero / NoEsFichero take now the extensions the tool asks for: the
  LSP-016 of a folder names those files in it, and the "does not exist" of <dir>\X.ext names them in <dir>\X.
  delphi_config asks for PROJECT_EXTS (.dproj, .groupproj), delphi_build and delphi_paserver for .dproj (the last
  one is measured in test_remoterun, where its profile lives).

    C1 config view of the project's FOLDER: LSP-016 INVALID_PARAM names its .dproj and its .groupproj (srvX:)
    C2 build of the FOLDER: LSP-016 names the .dproj, not the .groupproj (build does not take one)
    C3 config view of <root>\Facturas.dproj (missing): CFG-094 NOT_FOUND + "in the folder of that name" + the .dproj
    C4 build of <root>\Facturas.dproj (missing): its NOT_FOUND + the same note
    C5 control: config of a folder with no project says LSP-016 as before (delphi_list), naming nothing
    C6 control: delphi_read of the project's folder keeps its LSP-016 (it does not take a project)
    C7 control: a missing .dproj with no folder of that name says NOT_FOUND alone, as before
    C8 delphi_styles view of a FOLDER with styles: STYLE-002 names its .style files and sends the folder to build
       for what an app embeds (same bench: "build the embedded version" of a folder, view on it, STYLE-002, never
       build; with "lint and build take the folder" the model chose lint)
    C9 control: view of a folder with no styles keeps its STYLE-002
    C12 add-unit and delphi_create kind=unit with the FOLDER as project: LSP-016 names its .dproj too - the naming
        reached only build, config and remote-run (D12 of the 1.33 reviewers; RED against the build of 10-dec 14:12)
    C11 that note names only what lint and build take: not the .bin.style build writes next to a style, nor a binary
        .style (D3 of the 1.33 reviewers; RED against the build of 10-dec 14:12)
    C10 delphi_help tasks says how a project is renamed: save-as, then delete the old (same bench: 0 of 5; the
       model read that table and found nothing)

  De tests\python\test_carpeta_proyecto_133.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TCarpetaProyecto133 = class(TPrueba)
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function TCarpetaProyecto133.SitioDelExe: string;
begin
  Result := '';
end;

procedure TCarpetaProyecto133.Mide;
var
  Nombre: string;
begin
  var Raiz := Base + '\raiz';
  var Fact := Raiz + '\Facturas';
  var Vacia := Raiz + '\Vacia';
  for var D in [Fact, Vacia] do
    CreaCarpeta(D);
  var Filas1: TArray<TArray<string>> := [
    ['Facturas.dproj', '<Project/>'],
    ['Facturas.dpr', '''
    program Facturas;
    begin
    end.

    '''],
    ['Grupo.groupproj', '<Project/>'],
    ['notas.txt', 'x']];
  for var Fila in Filas1 do
  begin
    Nombre := Fila[0];
    var Txt := Fila[1];
    Escribe(Fact + '\' + Nombre, Crlf(Txt));
  end;
  Escribe(Vacia + '\leeme.txt', Crlf('x'));
  var Estilos := Raiz + '\Styles';
  CreaCarpeta(Estilos);
  for Nombre in ['Claro.style', 'Oscuro.style', 'leeme.txt'] do
  begin
    Escribe(Estilos + '\' + Nombre, Crlf(IfThen(Nombre.EndsWith('.style'), 'object TStyleBook'#10'end'#10, 'x')));
  end;
  // lo que lint y build NO toman: el .bin.style que build deja al lado y uno binario (firma FMX_STYLE)
  EscribeCrudo(Estilos + '\Claro.bin.style', 'FMX_STYLE 2.5'#0#1#2);
  EscribeCrudo(Estilos + '\Binario.style', 'FMX_STYLE 2.5'#0#1#2);
  // lo que distingue el LSP-016 que nombra del de siempre (mismo codigo): su texto del catalogo los dos FRAGMENTOS (sin
  // etiqueta: el mensaje es el LSP-016 o el NOT_FOUND de siempre, test_catalogo C3) 'In it:'
  var ENElla := TrozoDeFormato(SF_LSP_IS_FOLDER_EN_ELLA_FMT, 0).Trim;
  // 'In the folder of that name:'
  var ENSUCarpeta := TrozoDeFormato(SF_NO_EXISTE_EN_SU_CARPETA_FMT, 0).Trim;
  // la letra de verdad: no puede salir
  var LaReal := Copy(Raiz, 1, 2);
  Arranca(['DELPHI_MCP_ROOTS=' + Raiz], 180);
  var R := Llama('delphi_config', ['command', 'view', 'project', Fact]);
  Check('C1 config de la CARPETA del proyecto: LSP-016 INVALID_PARAM que nombra su .dproj y su .groupproj',
    Abre(R, SR_LSP_IS_FOLDER_FMT) and (Resultado(R) = 'INVALID_PARAM') and R.Contains(ENElla) and
    R.Contains('Facturas.dproj') and R.Contains('Grupo.groupproj') and not R.Contains('notas.txt') and
    not R.Contains('Facturas.dpr,'), Copy(R, 1, 400));
  Check('C1 ...con las rutas como las ve el agente (srvX:), nunca la letra real', R.Contains('srv') and
    not R.Contains(LaReal + '\'), Copy(R, 1, 400));
  var Unidad := Raiz + '\UNueva133.pas';
  Escribe(Unidad, Crlf('''
    unit UNueva133;
    interface
    implementation
    end.

    '''));
  
  var Etiqueta_ := 'add-unit';
  var Tool := 'delphi_config';
  R := Llama(Tool, ['command', 'add-unit', 'project', Fact, 'path', Unidad]);
  Check(Format('C12 %s con la CARPETA como proyecto: LSP-016 nombra su .dproj (ROJO contra el build de las 14:12)',
    [Etiqueta_]), Abre(R, SR_LSP_IS_FOLDER_FMT) and R.Contains(ENElla) and R.Contains('Facturas.dproj'), Copy(R, 1, 400));
  Etiqueta_ := 'create unit';
  Tool := 'delphi_create';
  R := Llama(Tool, ['kind', 'unit', 'name', 'UOtra133', 'project', Fact]);
  Check(Format('C12 %s con la CARPETA como proyecto: LSP-016 nombra su .dproj (ROJO contra el build de las 14:12)',
    [Etiqueta_]), Abre(R, SR_LSP_IS_FOLDER_FMT) and R.Contains(ENElla) and R.Contains('Facturas.dproj'), Copy(R, 1, 400));
  R := Llama('delphi_build', ['project', Fact, 'platform', 'Win64']);
  Check('C2 build de la CARPETA: LSP-016 nombra el .dproj y no el .groupproj (build no lo toma)',
    Abre(R, SR_LSP_IS_FOLDER_FMT) and (Resultado(R) = 'INVALID_PARAM') and R.Contains(ENElla) and
    R.Contains('Facturas.dproj') and not R.Contains('Grupo.groupproj'), Copy(R, 1, 400));
  R := Llama('delphi_config', ['command', 'view', 'project', Raiz + '\Facturas.dproj']);
  Check('C3 config de <raiz>\Facturas.dproj, que no existe: CFG-094 NOT_FOUND + "en la carpeta de ese nombre"',
    Abre(R, SR_CFG_NO_EXISTE_PROYECTO_FMT) and (Resultado(R) = 'NOT_FOUND') and R.Contains(ENSUCarpeta) and
    R.Contains('Facturas\Facturas.dproj'), Copy(R, 1, 400));
  R := Llama('delphi_build', ['project', Raiz + '\Facturas.dproj', 'platform', 'Win64']);
  Check('C4 build de <raiz>\Facturas.dproj, que no existe: su NOT_FOUND + la misma nota',
    Abre(R, SR_BUILD_DPROJ_NO_EXISTE_FMT) and (Resultado(R) = 'NOT_FOUND') and R.Contains(ENSUCarpeta) and
    R.Contains('Facturas\Facturas.dproj'), Copy(R, 1, 400));
  R := Llama('delphi_config', ['command', 'view', 'project', Vacia]);
  Check('C5 control: config de una carpeta SIN proyecto dice el LSP-016 de siempre (delphi_list), sin nombrar',
    Abre(R, SR_LSP_IS_FOLDER_FMT) and R.Contains('delphi_list') and not R.Contains(ENElla) and not R.Contains('leeme'),
    Copy(R, 1, 400));
  R := Llama('delphi_read', ['path', Fact]);
  Check('C6 control: delphi_read de la carpeta del proyecto: el LSP-016 de siempre (no pide un proyecto)',
    Abre(R, SR_LSP_IS_FOLDER_FMT) and R.Contains('delphi_list') and not R.Contains(ENElla) and
    not R.Contains('Facturas.dproj'), Copy(R, 1, 400));
  // A5 del revisor del paisaje de la 1.35: delphi_read componia a mano "es carpeta o no existe" fuera de NoEsFichero
  // (unificado). MEDIDO: la teoria de que un fichero con BARRA FINAL decia "no existe" no se alcanza por la tool - la puerta
  // de la entrada ya lo niega con la barra final (verde tambien contra 78a0b9d2): esto es una GUARDA de que lo siga diciendo,
  // no una roja
  R := Llama('delphi_read', ['path', Fact + '\Facturas.dproj' + '\']);
  Check('C6b (guarda) delphi_read de un fichero con barra final: la negativa de la barra final, no "no existe"',
    Es(R, SR_GUARD_BARRA_FINAL_FMT) and not Es(R, SR_LSP_NO_FILE_FMT), Copy(R, 1, 400));
  R := Llama('delphi_config', ['command', 'view', 'project', Raiz + '\NoHay.dproj']);
  Check('C7 control: un .dproj que no esta y sin carpeta de ese nombre: NOT_FOUND a secas, como antes',
    Abre(R, SR_CFG_NO_EXISTE_PROYECTO_FMT) and not R.Contains(ENSUCarpeta) and
    not R.Contains(Copy(TrozoDeFormato(SF_GRUPO_COMO_NACE, 0).Trim, 1, 40)), Copy(R, 1, 400));
  // (1.38) un GRUPO que no esta, al anadirle un proyecto: CFG-094 lo trataba como un proyecto mal escrito, y los dos tests de
  // cliente tardaron seis llamadas en tener un grupo. Dice como nace uno (ROJO en la r14)
  R := Llama('delphi_config', ['command', 'add-project', 'project', Raiz + '\NoHay.groupproj', 'path', Fact +
    '\Facturas.dproj']);
  Check('C7b add-project sobre un .groupproj que no esta: CFG-094 NOT_FOUND, y como nace un grupo',
    Abre(R, SR_CFG_NO_EXISTE_PROYECTO_FMT) and (Resultado(R) = 'NOT_FOUND') and
    R.Contains(TrozoDeFormato(SF_GRUPO_COMO_NACE, 0).Trim) and not Existe(Raiz + '\NoHay.groupproj'), Copy(R, 1, 600));
  R := Llama('delphi_styles', ['command', 'view', 'path', Estilos]);
  Check('C8 styles view de una CARPETA con estilos: STYLE-002 los nombra y manda la carpeta a build (lo que se incrusta)',
    Abre(R, SR_STYLES_NEED_FILE) and (Resultado(R) = 'INVALID_PARAM') and R.Contains('Claro.style') and
    R.Contains('Oscuro.style') and not R.Contains('leeme') and R.Contains('goes to build') and R.Contains('.bin.style'),
    Copy(R, 1, 400));
  Check('C11 la nota nombra solo lo que toman lint y build: ni Claro.bin.style ni Binario.style (ROJO contra el build ' +
      'de las 14:12)', not R.Contains('Claro.bin.style') and not R.Contains('Binario.style'), Copy(R, 1, 400));
  R := Llama('delphi_styles', ['command', 'view', 'path', Vacia]);
  Check('C9 control: styles view de una carpeta SIN estilos: el STYLE-002 de siempre', Abre(R, SR_STYLES_NEED_FILE) and
    not R.Contains('goes to build'), Copy(R, 1, 400));
  R := Llama('delphi_help', ['command', 'tasks']);
  Check('C10 delphi_help tasks dice como se renombra un proyecto: save-as y borrar los viejos',
    R.Contains('rename a project') and R.Contains('save-as') and R.Contains('delphi_delete the old'), Copy(R, 1, 200));
end;

initialization
  Apunta('carpeta_proyecto_133', 'a tool that takes a project names the projects where the agent pointed 1.33',
    TCarpetaProyecto133);

end.
