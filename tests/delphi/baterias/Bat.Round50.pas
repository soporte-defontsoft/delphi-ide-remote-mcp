unit Bat.Round50;

{ Round 50: la estructura de carpetas de un proyecto la decide el programador.

  Lo que enseno el sandbox el 2026-09-21, en diez minutos de usar las tools como
  un agente cualquiera, y que ninguna de las 69 baterias veia:

    D  delphi_create ignoraba "dir" en silencio para todo lo que no fuese un
       proyecto: la unit caia junto al .dpr y la respuesta decia que bien.
    P  el buscador de proyectos de una unit solo subia UN nivel: una unit a tres
       carpetas de su .dpr no tenia proyecto.
    M  mover una CARPETA entera dejaba el .dpr/.dproj apuntando a donde ya no
       habia nada, con respuesta de exito.
    B  borrar una CARPETA entera, lo mismo: el proyecto dejaba de compilar.

  Desde V19 (1.23) move y delete son los del operador y no re-apuntan nada: P, M
  y B miden la NOTA (el proyecto, a tres carpetas, con la cuenta de lo que lista)
  y el camino del agente para arreglarlo - fix-references tras mover, remove-unit
  tras borrar -, hasta que compila.

  "dir" es una subcarpeta RELATIVA al proyecto y pasa por la misma lista blanca
  que set-output (ValidOutputFolder): ni absolutas, ni unidad, ni "..".

  (La negativa de "out" de delphi_adb_linux - el "File name is empty" - solo se
  puede medir con un nodo Linux vivo; se probo contra el Fedora y no tiene
  bateria.)

  De tests\python\test_round50.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  TOK = 'r50';

type
  TRound50 = class(TPrueba)
  strict private
    DPR: string;
    Dproj: string;
    procedure Proyecto(out ASale1: string; out ASale2: string);
    function ProyectoTodo: TArray<string>;
    function RechazoDir(const R: string; const Malo: string = ''): Boolean;
    function RechazoJaula(const R: string): Boolean;
    procedure Compila(out ASale1: Boolean; out ASale2: string);
  public
    procedure Mide; override;
  end;

procedure TRound50.Proyecto(out ASale1: string; out ASale2: string);
begin
  ASale1 := TextoUtf8(DPR);
  ASale2 := TextoUtf8(Dproj);
end;

function TRound50.ProyectoTodo: TArray<string>;
begin
  var V1: string;
  var V2: string;
  Proyecto(V1, V2);
  Result := [V1, V2];
end;

{ La negativa CONCRETA de la lista blanca de "dir" (ValidOutputFolder), que repite la "dir" rechazada: tal cual si es relativa; con unidad, sale enmascarada y solo se mira que la nombre. }
function TRound50.RechazoDir(const R: string; const Malo: string = ''): Boolean;
begin
  var Eco := IfThen((Malo <> '') and not EsAbsoluta(Malo), Format('"dir"="%s"', [Malo]), '"dir"="');
  Result := Rechazado(R) and R.Contains(Eco) and Es(R, SR_CREATE_SUBDIR_REL_FMT);
end;

function TRound50.RechazoJaula(const R: string): Boolean;
begin
  Result := Rechazado(R) and Es(R, SR_JAIL_FMT);
end;

procedure TRound50.Compila(out ASale1: Boolean; out ASale2: string);
begin
  var B := Llama('delphi_build', ['project', Dproj]);
  ASale1 := B.Replace(' ', '').Contains('"success":true');
  ASale2 := Copy(B, 1, 300);
end;

procedure TRound50.Mide;
var
  Malo: string;
begin
  var Exedir := Base + '\srv';
  var Fuera := Base + '\fuera';
  for var D in [Exedir, Jaula, Fuera] do
    CreaCarpeta(D);
  var Port := PuertoLibre;
  EscribeDos(Exedir + '\settings.ini', string.Join(#10,
    ['[Server]', 'BindIP=127.0.0.1', '', '[Workspace.R50]', Format('Token=%s', [TOK]), Format('Roots=%s', [Jaula]), '']));
  var Proc := ArrancaHttp(Port);
  // sin texto, el mensaje entero en el detalle (como siempre en esta bateria)
  var Cli: TCliente := Cliente(Port, TOK, 120, 'r50');
  var Proy := Jaula + '\Tienda';
  DPR := Proy + '\Tienda.dpr';
  Dproj := Proy + '\Tienda.dproj';
  var SEP: string := #92;
  var R := Llama('delphi_create', ['kind', 'project-console', 'name', 'Tienda', 'dir', Proy]);
  Check('D0 proyecto creado', Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 160));
  // D
  R := Llama('delphi_create', ['kind', 'unit', 'name', 'UCliente', 'project', DPR, 'dir',
    string.Join(SEP, ['Nucleo', 'Modelos', 'Dto']), 'content',
    'unit UCliente;'#13#10#13#10'interface'#13#10#13#10'type'#13#10'  TCliente = class'#13#10'  ' +
        'end;'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10]);
  var Donde := Proy + '\Nucleo\Modelos\Dto\UCliente.pas';
  var Rel := string.Join(SEP, ['Nucleo', 'Modelos', 'Dto', 'UCliente.pas']);
  var DprLeido: string;
  var DprojLeido: string;
  Proyecto(DprLeido, DprojLeido);
  Check('D1 "dir" crea la unit en la subcarpeta, tan honda como se pida', Existe(Donde) and not Existe(Proy + '\UCliente.pas'),
    Copy(R, 1, 200));
  Check('D2 ...y la registra con su ruta RELATIVA en el .dpr y en el .dproj', DprLeido.Contains(Rel) and
    DprojLeido.Contains(Format('Include="%s"', [Rel])), Copy(DprLeido, 1, 300));
  var Filas1: TArray<TArray<string>> := [
    [string.Join(SEP, ['C:', 'Windows', 'Temp']), 'absoluta'],
    [string.Join(SEP, ['..', 'fuera']), 'con ..'],
    ['Nucleo' + SEP + '..' + SEP + '..' + SEP + 'x', 'con .. en medio'],
    ['a"b', 'con comillas (inyeccion en el .dproj)'],
    [Fuera, 'absoluta fuera de la jaula']];
  for var Fila in Filas1 do
  begin
    Malo := Fila[0];
    var Nombre := Fila[1];
    R := Llama('delphi_create', ['kind', 'unit', 'name', 'UMala', 'project', DPR, 'dir', Malo]);
    // la lista blanca; una absoluta de FUERA la para antes la jaula. Antes valia "RECHAZAD" o un "error" en los 30 primeros
    // caracteres: una negativa por otro motivo, o un error del protocolo, pasaban.
    Check(Format('D3 una "dir" %s se rechaza', [Nombre]), RechazoDir(R, Malo) or (EsAbsoluta(Malo) and RechazoJaula(R)),
      Copy(R, 1, 160));
  end;
  var Hay := LosQue(Debajo(Base), function(const Ruta: string): Boolean
begin
  Result := (ExtractFileName(Ruta).ToLower = 'umala.pas');
end);
  Check('D4 ...y ninguna de las cinco ha dejado un UMala.pas en ningun sitio', (Hay = nil) and
    not ProyectoTodo[0].Contains('UMala'), Junta(Hay));
  // Las dos absolutas de D3 estan FUERA de la jaula, asi que las para la jaula y no la regla "sin ruta absoluta" de la lista
  // blanca. Desde la 1.32 una absoluta DENTRO del proyecto es esa carpeta dicha de otra forma y vale su parte relativa (arnes
  // de Hermes con qwen3.8-flash-next, 5-dic-2026: 8 de 92 mandaron la carpeta del proyecto entera); esa parte pasa por la
  // MISMA lista blanca, que es lo que esta comprobacion mide: D3c.
  R := Llama('delphi_create', ['kind', 'unit', 'name', 'UAbsDentro', 'project', DPR, 'dir', Proy + '\Abs']);
  Check('D3b una "dir" absoluta DENTRO del proyecto se toma por su parte relativa: Abs\UAbsDentro.pas', not Fallo(R) and
    TFile.Exists(Proy + '\Abs\UAbsDentro.pas') and ProyectoTodo[0].Contains(Format('in ''Abs%sUAbsDentro.pas''', [SEP])),
    Copy(R, 1, 160));
  R := Llama('delphi_create', ['kind', 'unit', 'name', 'UAbsMala', 'project', DPR, 'dir', Proy + '\a+b']);
  Check('D3c ...y esa parte relativa pasa por la lista blanca: "a+b" dentro del proyecto se rechaza', RechazoDir(R) and
    not Existe(Proy + '\a+b'), Copy(R, 1, 160));
  R := Llama('delphi_create', ['kind', 'unit', 'name', 'UProducto', 'project', DPR, 'dir', 'Nucleo/Modelos', 'content',
    'unit UProducto;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  UCliente;'#13#10#13#10'type'#13#10'  TProducto = ' +
        'class'#13#10'    Comprador: TCliente;'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10]);
  Check('D5 la barra normal tambien vale como separador', Existe(Proy + '\Nucleo\Modelos\UProducto.pas'), Copy(R, 1, 200));
  // B6 (revisor del paisaje de la 1.29): una letra de otro alfabeto es una letra; la lista blanca era solo ASCII y "Modulos"
  // con su acento se negaba (CREATE-001). Lo que el XML no admite (U+FFFE) o no se ve (un espacio duro) sigue fuera. D6,
  // detras, compila el proyecto con ellas dentro.
  var Filas2: TArray<TArray<string>> := [
    ['M' + #243 + 'dulos', 'UModulo'],
    [#1052 + #1086 + #1076, 'UCirilica']];
  for var Fila in Filas2 do
  begin
    var Dir := Fila[0];
    var Unidad := Fila[1];
    R := Llama('delphi_create', ['kind', 'unit', 'name', Unidad, 'project', DPR, 'dir', Dir]);
    Proyecto(DprLeido, DprojLeido);
    Check(Format('D5b B6 "dir"=%s: la unit se crea y se registra con su carpeta',
      [Dir]), Existe(Proy + '\' + Dir + '\' + Unidad + '.pas') and
      DprLeido.Contains(Dir + SEP + Unidad + '.pas') and
      DprojLeido.Contains(Format('Include="%s"', [Dir + SEP + Unidad + '.pas'])), Copy(R, 1, 200));
  end;
  for Malo in ['a' + #65534 + 'b', 'a' + #160 + 'b'] do
  begin
    R := Llama('delphi_create', ['kind', 'unit', 'name', 'UMalaB6', 'project', DPR, 'dir', Malo]);
    Check(Format('D5c B6 "dir" con %s: negada por la lista blanca', [Malo]),
      Rechazado(R) and Es(R, SR_CREATE_SUBDIR_REL_FMT) and not Existe(Proy + '\' + Malo), Copy(R, 1, 160));
  end;
  var Ok: Boolean;
  var Det: string;
  Compila(Ok, Det);
  Check('D6 y el proyecto COMPILA con las units repartidas en carpetas', Ok, Det);
  // P
  var Dto := Proy + '\Nucleo\Modelos\Dto';
  var Antes := ProyectoTodo;
  R := Llama('delphi_move', ['path', Dto + '\UCliente.pas', 'dest', Dto + '\UClienteDto.pas']);
  Check('P1 renombrar una unit a TRES carpetas del .dpr: la nota encuentra su proyecto, sin tocarlo',
    Es(R, SN_REFERENCIAS_CRUZAN_FMT) and R.Contains(Format('Tienda.dpr (1 %s)', [SF_CRUZA_UNITS])) and
    Iguales(ProyectoTodo, Antes), Cola(R, 500));
  Llama('delphi_move', ['path', Dto + '\UClienteDto.pas', 'dest', Dto + '\UCliente.pas']);
  Compila(Ok, Det);
  Check('P2 ...y de vuelta a su nombre, compila', Ok, Det);
  // M
  Antes := ProyectoTodo;
  R := Llama('delphi_move', ['path', Proy + '\Nucleo', 'dest', Proy + '\Dominio']);
  Check('M1 mover una CARPETA: el proyecto sin tocar y la nota con las DOS units que lista', Iguales(ProyectoTodo, Antes) and
    Es(R, SN_REFERENCIAS_CRUZAN_FMT) and R.Contains(Format('Tienda.dpr (2 %s)', [SF_CRUZA_UNITS])), Cola(R, 500));
  R := Llama('delphi_config', ['command', 'fix-references', 'project', Dproj]);
  Proyecto(DprLeido, DprojLeido);
  Check('M2 ...fix-references las re-apunta por su nombre (.dpr y .dproj)',
    DprLeido.Contains(string.Join(SEP, ['Dominio', 'Modelos', 'Dto', 'UCliente.pas'])) and
    DprojLeido.Contains(Format('Include="%s"', [string.Join(SEP, ['Dominio', 'Modelos', 'UProducto.pas'])])) and
    not DprLeido.Contains('Nucleo' + SEP) and not DprojLeido.Contains('Nucleo' + SEP), Copy(R, 1, 300));
  Compila(Ok, Det);
  Check('M3 ...y el proyecto compila', Ok, Det);
  // B
  Antes := ProyectoTodo;
  R := Llama('delphi_delete', ['path', Proy + '\Dominio']);
  Check('B1 borrar una CARPETA: el proyecto sin tocar y la nota (FILE-046) con las DOS units',
    Iguales(ProyectoTodo, Antes) and Es(R, SN_REFERENCIAS_A_LO_BORRADO_FMT) and
    R.Contains(Format('Tienda.dpr (2 %s)', [SF_CRUZA_UNITS])), Cola(R, 500));
  for var U in [string.Join(SEP, ['Dominio', 'Modelos', 'Dto', 'UCliente.pas']),
    string.Join(SEP, ['Dominio', 'Modelos', 'UProducto.pas'])] do
    R := Llama('delphi_config', ['command', 'remove-unit', 'project', Dproj, 'path', Proy + '\' + U]);
  Proyecto(DprLeido, DprojLeido);
  Check('B2 ...remove-unit las saca del .dpr y del .dproj', not DprLeido.Contains('UCliente') and
    not DprLeido.Contains('UProducto') and not DprojLeido.Contains('UCliente') and not DprojLeido.Contains('UProducto'),
    Copy(R, 1, 300));
  Compila(Ok, Det);
  Check('B3 ...y el proyecto compila', Ok, Det);
end;

initialization
  Apunta('round50', 'test_round50', TRound50);

end.
