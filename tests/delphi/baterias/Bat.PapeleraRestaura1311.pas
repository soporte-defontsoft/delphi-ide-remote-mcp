unit Bat.PapeleraRestaura1311;

{ La papelera y el changeset (1.31.1): lo medido el 7-dic-2026 contra la 1.31.0.

  S1a - el move de un changeset que RESTAURA de la papelera dejaba la marca de dueno sola (delphi_move la quitaba):
    A1 restaurar por changeset no deja .by (ROJO contra 1.31.0: COMMIT COMPLETE y deleted\b.txt-NNN.by sola)
    A2 (guarda) restaurar con delphi_move tampoco (el mismo helper, SueltaMarcasDeLoRestaurado)
    A3 un rollback devuelve la copia CON su .by: la marca se quita solo cuando el lote ya no se deshace

  S1b - un lote que se deshace dejaba las copias que habia hecho, y SYS-045 las anunciaba:
    B1 [borrar c.txt, editar US1.pas quitando el end.]: el preview sale limpio, el commit se deshace (EDIT-133) y no
       queda ni c.txt-NNN, ni su .by, ni la copia diaria de US1.pas, ni la nota SYS-045 (ROJO contra 1.31.0)
    B2 (guarda) la copia diaria que YA existia antes de la llamada no es de esta llamada: se queda, con sus bytes
    B3 (guarda) un lote que se confirma deja su copia, con la marca de su dueno

  S1c - __history: delphi_delete lo borraba (y dejaba una papelera DENTRO de la carpeta muerta) y el changeset lo
  negaba con GUARD-005. UNA puerta del borrado (PuertaDelBorrado, Lsp.Guard):
    C1 delphi_delete de __history\UUsos.pas.~1~: GUARD-005, el fichero sigue y no nace __history\__delphi-patch
       (ROJO contra 1.31.0)
    C2 el delete de un changeset del mismo fichero: la MISMA respuesta (GUARD-005)
    C3 con un comodin (__history\*.~1~): GUARD-005 (ROJO contra 1.31.0)
    C4 a traves de una union a __history: GUARD-005 por las dos vias (delphi_delete ROJO contra 1.31.0)
    C5 (guarda) la carpeta __history ENTERA si se borra: la carpeta misma no es una copia muerta (EnCopiaDelIde)
    C6 (guarda) la purga no es un borrado de lo que nombra el agente: una copia de una papelera DENTRO de un
       __history (la que dejaba el fallo) se purga

  S1d - una copia de la papelera nombrada por un enlace que entra en ella no seguia sus reglas:
    D1 delete (la metia en otra papelera) y move (la sacaba sin mirar su dueno, marca huerfana): GUARD-048
       (EntradaDenegada, Lsp.Guard); el delete de un changeset ya daba GUARD-004 por la ruta real. La copia sigue con
       su marca (move ROJO contra la 1.32.0 de antes, medido con una sonda)
  Con identidad (HTTP, alice): sin agente no se escribe ninguna marca.

  De tests\python\test_papelera_restaura_1311.py. }

interface

implementation

uses
  System.SysUtils, Lsp.Papelera, Bat.Ide, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  UNIDAD = 'unit {0};'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'// uno'#13#10#13#10'end.'#13#10;
  HISTORIA = '__history';
  TOKEN = 'papelera-restaura-1311-0123456789';

type
  TPapeleraRestaura1311 = class(TPrueba)
  strict private
    Alice: TCliente;
    Cli: TCliente;
    procedure Guarda(const Ruta: string; const ElTexto: string);
    function DeAlice(const Copia: string): Boolean;
    function MarcasEn(const Dir: string): TArray<string>;
    function Diaria(const Ruta: string): string;
    function Call(const Tool: string; const Args: array of const): string;
    procedure Lote(out ASale1: string; out ASale2: string; const Ops: TArray<TJson>);
  public
    procedure Mide; override;
  end;

procedure TPapeleraRestaura1311.Guarda(const Ruta: string; const ElTexto: string);
begin
  CreaCarpeta(ExtractFileDir(Ruta));
  EscribeCrudo(Ruta, ElTexto);
end;

{ La copia lleva la marca de dueno de alice. }
function TPapeleraRestaura1311.DeAlice(const Copia: string): Boolean;
begin
  var M := MarcaDe(Copia);
  Result := TFile.Exists(M) and TextoUtf8(M).Trim.EndsWith('alice');
end;

{ Las marcas de dueno de la papelera de <carpeta>. }
function TPapeleraRestaura1311.MarcasEn(const Dir: string): TArray<string>;
begin
  var Pap := Dir + '\' + PAPELERA;
  Result := LosQue(Debajo(Pap), function(const Ruta: string): Boolean
begin
  Result := EsMarcaDeDueno(ExtractFileName(Ruta));
end);
end;

{ La copia diaria de <ruta> de hoy (CopiaDiariaDe: <carpeta>\__delphi-patch\<dia>\<nombre>). }
function TPapeleraRestaura1311.Diaria(const Ruta: string): string;
begin
  Result := ExtractFileDir(Ruta) + '\' + PAPELERA + '\' + FormatDateTime('yyyymmdd', Date) + '\' + ExtractFileName(Ruta);
end;

function TPapeleraRestaura1311.Call(const Tool: string; const Args: array of const): string;
begin
  Result := Alice.Call(Tool, Args);
end;

{ begin + stage + preview + commit: (preview, commit). }
procedure TPapeleraRestaura1311.Lote(out ASale1: string; out ASale2: string; const Ops: TArray<TJson>);
begin
  var Cid := IdDeChangeset(Call('delphi_changeset', ['command', 'begin']));
  Call('delphi_changeset', ['command', 'stage', 'id', Cid, 'ops', ListaJson(Cada(Ops, function(const O: TJson): string
begin
  Result := O.Txt;
end))]);
  ASale1 := Call('delphi_changeset', ['command', 'preview', 'id', Cid]);
  ASale2 := Call('delphi_changeset', ['command', 'commit', 'id', Cid]);
end;

procedure TPapeleraRestaura1311.Mide;
var
  R2: string;
begin
  Jaula := Larga(Jaula);
  // el nombre es del IDE (CARPETA_HISTORIA_DEL_IDE de Lsp.Guard), como en las demas baterias
  var SRV_ := ExtractFileDir(Exe);
  var Puerto := PuertoLibre;
  EscribeDos(SRV_ + '\settings.ini', Format('[Workspace.R]'#10'Token=%s'#10'Roots=%s'#10, [TOKEN, Jaula]));
  ArrancaHttp(Puerto, ['DELPHI_MCP_BIND_IP=127.0.0.1']);
  Cli := Cliente(Puerto, TOKEN, 120, 'alice');
  Alice := Cli;
  // S1a
  var P, R: string;
  var A1 := Jaula + '\a1';
  var B := A1 + '\b.txt';
  Guarda(B, 'b'#13#10);
  Call('delphi_delete', ['path', B]);
  var Cb := Copias(A1, 'b.txt', CAJON_BORRADOS);
  var MarcaAntes := (Cb <> nil) and DeAlice(Cb[0]);
  Lote(P, R, [Dic(['kind', 'move', 'path', (if (Cb <> nil) then Cb[0] else ''), 'dest', B])]);
  Check('A1 restaurar por changeset: COMMIT COMPLETE y la marca de la copia no se queda sola', MarcaAntes and
    Abre(R, SN_CHANGESET_COMMITTED_FMT) and TFile.Exists(B) and not Existe(Cb[0]) and (MarcasEn(A1) = nil),
    Dice([MarcaAntes, Junta(MarcasEn(A1)), Copy(R, 1, 300)]));
  var A2 := Jaula + '\a2';
  var B2 := A2 + '\b2.txt';
  Guarda(B2, 'b2'#13#10);
  Call('delphi_delete', ['path', B2]);
  var Cb2 := Copias(A2, 'b2.txt', CAJON_BORRADOS);
  R := Call('delphi_move', ['path', (if (Cb2 <> nil) then Cb2[0] else ''), 'dest', B2]);
  Check('A2 (guarda) restaurar con delphi_move: la marca no se queda sola', (Cb2 <> nil) and not Fallo(R) and
    TFile.Exists(B2) and (MarcasEn(A2) = nil), Dice([Junta(MarcasEn(A2)), Copy(R, 1, 300)]));
  var A3 := Jaula + '\a3';
  var B3 := A3 + '\b3.txt';
  var U3 := A3 + '\U3.pas';
  Guarda(B3, 'b3'#13#10);
  Guarda(U3, Formato(UNIDAD, ['U3']));
  Call('delphi_delete', ['path', B3]);
  var Cb3 := Copias(A3, 'b3.txt', CAJON_BORRADOS);
  Lote(P, R, [Dic(['kind', 'move', 'path', (if (Cb3 <> nil) then Cb3[0] else ''), 'dest', B3]),
    Dic(['kind', 'edit', 'path', U3, 'old', 'end.', 'new', ''])]);
  Check('A3 un rollback devuelve la copia de la papelera CON su marca', (Cb3 <> nil) and Fallo(R) and not Existe(B3) and
    TFile.Exists(Cb3[0]) and DeAlice(Cb3[0]), Dice([Copy(P, 1, 200), Copy(R, 1, 300)]));
  // S1b
  var B1 := Jaula + '\b1';
  var C := B1 + '\c.txt';
  var Us1 := B1 + '\US1.pas';
  Guarda(C, 'c'#13#10);
  Guarda(Us1, Formato(UNIDAD, ['US1']));
  Lote(P, R, [Dic(['kind', 'delete', 'path', C]),
    Dic(['kind', 'edit', 'path', Us1, 'old', 'end.', 'new', ''])]);
  Check('B1 preparacion: el preview sale limpio y el commit se deshace (EDIT-133)', not Fallo(P) and Fallo(R) and
    Es(R, SR_CHANGESET_ROLLED_BACK_FMT), Dice([Copy(P, 1, 200), Copy(R, 1, 300)]));
  Check('B1 el lote deshecho no deja copias: ni c.txt-NNN, ni su .by, ni la diaria de US1.pas, ni SYS-045',
    TFile.Exists(C) and (Copias(B1, 'c.txt') = nil) and (MarcasEn(B1) = nil) and not Existe(Diaria(Us1)) and
    not Es(R, SN_COPIAS_DE_LA_LLAMADA_FMT), Dice([Junta(Copias(B1, 'c.txt')), Junta(MarcasEn(B1)), Existe(Diaria(Us1)),
    Cola(R, 300)]));
  Check('B1 ...ni las carpetas que se crearon para ellas', not Existe(B1 + '\' + PAPELERA), Junta(Nombres(B1)));
  var B2d := Jaula + '\b2';
  var D := B2d + '\d.txt';
  var Us2 := B2d + '\US2.pas';
  Guarda(D, 'd'#13#10);
  Guarda(Us2, Formato(UNIDAD, ['US2']));
  var R0 := Call('delphi_edit', ['path', Us2, 'old', '// uno', 'new', '// dos']);
  var Antes: string;
  if TFile.Exists(Diaria(Us2)) then
    Antes := Crudo(Diaria(Us2))
  else
    Antes := '';
  Lote(P, R, [Dic(['kind', 'delete', 'path', D]),
    Dic(['kind', 'edit', 'path', Us2, 'old', 'end.', 'new', ''])]);
  var Despues: string;
  if TFile.Exists(Diaria(Us2)) then
    Despues := Crudo(Diaria(Us2))
  else
    Despues := '';
  Check('B2 (guarda) la copia diaria que ya existia antes de la llamada se queda, con sus bytes', (Antes <> '') and
    Fallo(R) and (Despues = Antes) and TFile.Exists(D), Dice([Copy(R0, 1, 150), Copy(R, 1, 200)]));
  Check('B2 ...y la de d.txt, que hizo esta llamada, no', Copias(B2d, 'd.txt') = nil, Junta(Copias(B2d, 'd.txt')));
  var B3d := Jaula + '\b3';
  var E := B3d + '\e.txt';
  Guarda(E, 'e'#13#10);
  Lote(P, R, [Dic(['kind', 'delete', 'path', E])]);
  var Ce := Copias(B3d, 'e.txt', CAJON_BORRADOS);
  Check('B3 (guarda) un lote que se confirma deja su copia, con la marca de su dueno', Abre(R, SN_CHANGESET_COMMITTED_FMT) and
    not Existe(E) and (Length(Ce) = 1) and DeAlice(Ce[0]), Copy(R, 1, 300));
  // S1c
  var C1 := Jaula + '\c1';
  var Hist := C1 + '\' + HISTORIA;
  var V1 := Hist + '\UUsos.pas.~1~';
  Guarda(V1, Formato(UNIDAD, ['UUsos']));
  var RDel := Call('delphi_delete', ['path', V1]);
  Check('C1 delphi_delete de __history\UUsos.pas.~1~: GUARD-005, sigue, y no nace una papelera dentro', Rechazado(RDel) and
    Abre(RDel, SR_GUARD_DEAD_IDE) and TFile.Exists(V1) and not Existe(Hist + '\' + PAPELERA), Copy(RDel, 1, 300));
  var Cid := IdDeChangeset(Call('delphi_changeset', ['command', 'begin']));
  var RCs := Call('delphi_changeset', ['command', 'stage', 'id', Cid, 'kind', 'delete', 'path', V1]);
  Call('delphi_changeset', ['command', 'rollback', 'id', Cid]);
  Check('C2 el delete de un changeset del mismo fichero: la MISMA respuesta (GUARD-005)', Rechazado(RCs) and
    Abre(RCs, SR_GUARD_DEAD_IDE) and Abre(RDel, SR_GUARD_DEAD_IDE), Dice([Copy(RDel, 1, 120), Copy(RCs, 1, 120)]));
  // cada via con el fichero en su sitio: contra la 1.31.0 el C1 ya lo habia borrado
  if not TFile.Exists(V1) then
    Guarda(V1, Formato(UNIDAD, ['UUsos']));
  R := Call('delphi_delete', ['path', Hist + '\*.~1~']);
  Check('C3 con un comodin en __history: GUARD-005 y sigue', Rechazado(R) and Es(R, SR_GUARD_DEAD_IDE) and
    TFile.Exists(V1) and not Existe(Hist + '\' + PAPELERA), Copy(R, 1, 300));
  var Union := Jaula + '\hj';
  if Junction(Union, Hist) then
  begin
    var PorUnion := Union + '\UUsos.pas.~1~';
    if not TFile.Exists(V1) then
      Guarda(V1, Formato(UNIDAD, ['UUsos']));
    R := Call('delphi_delete', ['path', PorUnion]);
    Cid := IdDeChangeset(Call('delphi_changeset', ['command', 'begin']));
    R2 := Call('delphi_changeset', ['command', 'stage', 'id', Cid, 'kind', 'delete', 'path', PorUnion]);
    Call('delphi_changeset', ['command', 'rollback', 'id', Cid]);
    Check('C4 a traves de una union a __history: GUARD-005 por las dos vias y sigue', Abre(R, SR_GUARD_DEAD_IDE) and
      Abre(R2, SR_GUARD_DEAD_IDE) and TFile.Exists(V1) and not Existe(Jaula + '\' + PAPELERA),
      Dice([Copy(R, 1, 200), Copy(R2, 1, 200)]));
    // el enlace, no lo de detras
    QuitaCarpeta(Union);
  end
  else
    Check('C4 fixture: la union a __history', False, 'mklink /J fallo');
  var C5 := Jaula + '\c5';
  var Hist5 := C5 + '\' + HISTORIA;
  Guarda(Hist5 + '\U5.pas.~1~', Formato(UNIDAD, ['U5']));
  R := Call('delphi_delete', ['path', Hist5]);
  Check('C5 (guarda) la carpeta __history entera si va a la papelera', not Fallo(R) and not Existe(Hist5) and
    (Length(Copias(C5, HISTORIA, CAJON_BORRADOS)) = 1), Copy(R, 1, 300));
  var Vieja := Hist + '\' + PAPELERA + '\' + FormatDateTime('yyyymmdd', Date) + '\' + CAJON_BORRADOS +
    '\UUsos.pas.~2~-123456789';
  Guarda(Vieja, 'vieja'#13#10);
  // con la marca de este agente (la de su copia de C5, que escribio el servidor): una copia sellada sin marca no la purga
  // ningun agente (K4 del cierre de la 1.32.0), y C6 mide la puerta del borrado, no eso
  var Reales5 := Copias(C5, HISTORIA, CAJON_BORRADOS);
  if Reales5 <> nil then
    MarcaComo(Reales5[0], Vieja);
  R := Call('delphi_delete', ['path', Vieja, 'purge', True]);
  Check('C6 (guarda) una copia de una papelera dentro de __history se purga', not Fallo(R) and not Existe(Vieja),
    Copy(R, 1, 300));
  // S1d
  var D1 := Jaula + '\d1';
  var Dfile := D1 + '\d.txt';
  Guarda(Dfile, 'd'#13#10);
  Call('delphi_delete', ['path', Dfile]);
  var Cd := Copias(D1, 'd.txt', CAJON_BORRADOS);
  var Lnk := Jaula + '\dj';
  if (Cd <> nil) and Junction(Lnk, ExtractFileDir(Cd[0])) then
  begin
    var PorEnlace := Lnk + '\' + ExtractFileName(Cd[0]);
    R := Call('delphi_delete', ['path', PorEnlace]);
    R2 := Call('delphi_move', ['path', PorEnlace, 'dest', Jaula + '\d2.txt']);
    Cid := IdDeChangeset(Call('delphi_changeset', ['command', 'begin']));
    var R3 := Call('delphi_changeset', ['command', 'stage', 'id', Cid, 'kind', 'delete', 'path', PorEnlace]);
    Call('delphi_changeset', ['command', 'rollback', 'id', Cid]);
    // el changeset ya lo negaba: su puerta de destino (WriteTargetDenied) mira la papelera tambien por la ruta REAL (V112 de
    // la 1.23.1), y dice lo mismo que por su texto (GUARD-004)
    Check('D1 (S1d) una copia de la papelera nombrada por un enlace que entra en ella: delete y move dan GUARD-048 ' +
        '(ROJO contra la 1.32.0 de antes: move la sacaba sin mirar su dueno y dejaba la marca sola), el delete de un ' +
        'changeset GUARD-004 como siempre, y la copia sigue con su marca', Abre(R, SR_ENTRADA_PAPELERA_POR_ENLACE_FMT) and
      Abre(R2, SR_ENTRADA_PAPELERA_POR_ENLACE_FMT) and Abre(R3, SR_GUARD_DEAD_TRASH) and Existe(Cd[0]) and DeAlice(Cd[0]) and
      not Existe(Jaula + '\d2.txt'), Dice([Copy(R3, 1, 300), Copy(R, 1, 120), Copy(R2, 1, 120)]));
    // el enlace, no lo de detras
    QuitaCarpeta(Lnk);
  end
  else
    Check('D1 fixture: la copia y la union a su cajon', False, Junta(Cd));
end;

initialization
  Apunta('papelera_restaura_1311', '1.31.1: la papelera y el changeset (S1a, S1b, S1c)', TPapeleraRestaura1311);

end.
