unit Bat.EnCurso1291;

{ Las operaciones largas en curso: lo que dicen a las demas llamadas (R3 de A22, 1.29.1).

  Medido el 7-nov-2026 (opencode): mientras un delphi_move copy seguia en el servidor, delphi_list de su
  destino decia WS-008 "does not exist" y repetir un borrado ya hecho SYS-012 NOT_FOUND; el agente lo
  repitio encima. Desde la 1.29.1 una llamada LARGA que escribe (Lsp.EnCurso.OPERACIONES_LARGAS) queda
  apuntada mientras dura, con sus rutas, y el registro dice a las demas:

    E1 la MISMA llamada (el mismo agente, los mismos argumentos) mientras sigue: SYS-042, nada se hace
    E2 una escritura de OTRO agente sobre su ruta: SYS-043, nada se hace
    E3 una lectura de su ruta: contesta como siempre y lleva SYS-044
    E3b si esa respuesta es JSON, sigue siendolo: la nota va en su campo inProgressNote (ConNota)
    E4 un test de OTRO agente sobre el mismo proyecto: NO se niega (build y test ya esperan su turno
       solos, EN_LA_FILA_DEL_BUILD); corre en su contenedor y pasa. Hasta el 9-nov se negaba con
       SYS-043 y test_delphi_test_servicio (dos agentes, un proyecto) lo cazo
    E5 una escritura en otro sitio: como siempre, sin nota
    E6 al acabar, el registro se suelta: la escritura de E2 ya pasa y la lectura no lleva nota
    E7 y la llamada larga misma contesta lo de siempre (el test pasa)
    E8 las negativas (SYS-042, SYS-043) no llevan la nota SYS-044 (hallazgo 7 del revisor de la 1.29.1)
    E9 el commit de un delphi_changeset sobre su ruta: SYS-043 y nada se mueve; sus rutas van en las
       operaciones, no en los argumentos, y la puerta no las veia (hallazgo 2)
    E10 dos clientes SIN nombre con la misma llamada no son "el mismo agente": la segunda no es SYS-042
       (un test sobre otro espera su turno y corre); hasta el hallazgo 4 lo era

  La llamada larga: delphi_test de un proyecto DUnitX de la jaula cuyo test espera 15 s (build + run). Por
  HTTP, dos agentes (clientInfo agente-a / agente-b) a la vez.

  De tests\python\test_en_curso_1291.py. }

interface

implementation

uses
  Bat.Ide, System.SysUtils, System.JSON, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  TITULO = 'las operaciones largas en curso (1.29.1)';
  TOKEN = 'en-curso-1291-0123456789abcdef';

type
  TEnCurso1291 = class(TPrueba)
  strict private
    Cli: TCliente;
    function Llama_(const Agente, Tool: string; const Args: array of const): string; overload;
    function Llama_(const Agente, Tool: string; const Args: TJson): string; overload;
  public
    procedure Mide; override;
  end;

function TEnCurso1291.Llama_(const Agente, Tool: string; const Args: array of const): string;
begin
  // sin respuesta, la marca y no '': una comprobacion solo negativa daba por buena una que no contesto (revisor del arnes de la
  // 1.35)
  Result := LlamaModerna(Cli, Agente, Tool, Obj(Args), 300);
end;

function TEnCurso1291.Llama_(const Agente, Tool: string; const Args: TJson): string;
begin
  Result := LlamaModerna(Cli, Agente, Tool, Con(Args, []), 300);
end;

procedure TEnCurso1291.Mide;
var
  J3b: TJson;
begin
  var SRV_ := ExtractFileDir(Exe);
  Escribe(SRV_ + '\settings.ini', Crlf(Format('[Workspace.P]'#10'Token=%s'#10'Roots=%s'#10'AllowTests=1'#10, [TOKEN, Jaula])));
  var Proy := Jaula + '\Lento';
  var Dproj := Proy + '\Lento.dproj';
  var Puerto := PuertoLibre;
  ArrancaHttp(Puerto, ['DELPHI_MCP_BIND_IP=127.0.0.1']);
  Cli := Cliente(Puerto, TOKEN, 300);
  var R := Llama_('agente-a', 'delphi_create', ['kind', 'project-test', 'name', 'Lento', 'dir', Proy]);
  var Unidad := Proy + '\ULento.pas';
  var Fuente := TextoUtf8(Unidad);
  Fuente := StringReplace(Fuente, 'DUnitX.TestFramework;', 'System.SysUtils, DUnitX.TestFramework;', []);
  Fuente := StringReplace(Fuente, '  Assert.AreEqual(4, 2 + 2', '  Sleep(15000);'#10'  Assert.AreEqual(4, 2 + 2', []);
  EscribeCrudo(Unidad, #$EF#$BB#$BF + AUtf8(Crlf(Fuente)));
  // E9: el changeset se prepara ANTES de la llamada larga (un stage durante ella lo niega ya la puerta: su path va en los
  // argumentos) y su commit, que solo lleva el id, se intenta DURANTE
  var Movido := Proy + '\LentoMovido.dproj';
  var Rb := Llama_('agente-b', 'delphi_changeset', ['command', 'begin']);
  var Cid := string.Join('', Copy(Todas(Rb, 'CHANGESET (\S+) opened'), 0, 1));
  var Rs := Llama_('agente-b', 'delphi_changeset',
    ['command', 'stage', 'id', Cid, 'kind', 'move', 'path', Dproj, 'dest', Movido]);
  var Rp := Llama_('agente-b', 'delphi_changeset', ['command', 'preview', 'id', Cid]);
  var R7 := '';
  var RUN := Dic(['command', 'run', 'project', Dproj]);
  var Hilo := EnHilo(procedure
begin
  R7 := Llama_('agente-a', 'delphi_test', RUN);
end);
  Hilo.Start;
  // ya paso la puerta y esta apuntada (compila y luego espera 15 s)
  Sleep(3000);
  var R1 := Llama_('agente-a', 'delphi_test', RUN);
  Check('E1 la misma llamada del mismo agente mientras sigue: SYS-042', Es(R1, SR_SYS_OPERACION_REPETIDA_FMT),
    Copy(R1, 1, 300));
  var Antes := TextoUtf8(Dproj);
  var R2 := Llama_('agente-b', 'delphi_config', ['command', 'set-version', 'project', Dproj, 'version', '1.2.3.4']);
  Check('E2 una escritura de otro agente sobre su ruta: SYS-043 y nada cambia', Es(R2, SR_SYS_OPERACION_EN_CURSO_FMT) and
    (TextoUtf8(Dproj) = Antes), Copy(R2, 1, 300));
  var R3 := Llama_('agente-b', 'delphi_read', ['path', Dproj, 'toline', 2]);
  Check('E3 una lectura de su ruta contesta y lleva SYS-044', Es(R3, SN_SYS_OPERACION_EN_CURSO_FMT) and
    R3.Contains('<Project'), Cola(R3, 400));
  // la nota nombra la ruta de la OTRA operacion: enmascarada, como todo lo que sale. delphi_read es una tool de eco y su
  // respuesta no se enmascaraba: salia la letra de verdad (revisores de la jaula y del motor de la 1.35; ROJO contra la 1.34)
  Check('E3c ...y su nota no ensena la letra de verdad', FugaDeLetra(R3) = nil, Dice([Junta(FugaDeLetra(R3)), Cola(R3, 300)]));
  var R3b := Llama_('agente-b', 'delphi_list', ['root', Proy]);
  try
    J3b := TJson.Cargado(R3b);
  except
    J3b := TJson.De('{}');
  end;
  Check('E3b una respuesta JSON con la nota sigue siendo JSON, con la nota en inProgressNote',
    Es(J3b['inProgressNote'].Txt, SN_SYS_OPERACION_EN_CURSO_FMT) and J3b['folders'].Algo, Cola(R3b, 400));
  Check('E8 las negativas (SYS-042, SYS-043) no llevan la nota SYS-044', not Es(R1, SN_SYS_OPERACION_EN_CURSO_FMT) and
    not Es(R2, SN_SYS_OPERACION_EN_CURSO_FMT), Dice([Cola(R1, 200), Cola(R2, 200)]));
  var R9 := Llama_('agente-b', 'delphi_changeset', ['command', 'commit', 'id', Cid]);
  Check('E9 el commit de un changeset sobre su ruta: SYS-043 y nada se mueve', Es(R9, SR_SYS_OPERACION_EN_CURSO_FMT) and
    TFile.Exists(Dproj) and not Existe(Movido), Dice([Copy(Rs, 1, 120), Copy(Rp, 1, 120), Copy(R9, 1, 300)]));
  Llama_('agente-b', 'delphi_changeset', ['command', 'rollback', 'id', Cid]);
  // (antes que E4, que corre el mismo test de 15 s y espera a que acabe: detras, la larga ya habia acabado y no habia ninguna
  // operacion en curso delante; revisor de baterias de la 1.38)
  var R5 := Llama_('agente-b', 'delphi_textedit', ['path', Jaula + '\otro.txt', 'create', True, 'content', 'hola']);
  Check('E5 una escritura en otro sitio: como siempre, sin nota', Hilo.Vivo and TFile.Exists(Jaula + '\otro.txt') and
    not Es(R5, SN_SYS_OPERACION_EN_CURSO_FMT) and not Es(R5, SR_SYS_OPERACION_EN_CURSO_FMT), Copy(R5, 1, 300));
  // sin compilar, como test_delphi_test_servicio: su build pisaria el .exe que el de agente-a esta ejecutando (eso es cosa del
  // build, F2039), y aqui se mide que el registro no lo niega
  var R4 := Llama_('agente-b', 'delphi_test', Dic(['command', 'run', 'project', Dproj, 'nobuild', True]));
  Check('E4 un test de otro agente sobre el mismo proyecto no se niega: corre y pasa',
    not Es(R4, SR_SYS_OPERACION_EN_CURSO_FMT) and not Es(R4, SR_SYS_OPERACION_REPETIDA_FMT) and
    R4.Replace(' ', '').Contains('"result":"pass"'), Copy(R4, 1, 400));
  Hilo.Espera(240);
  Check('E7 la llamada larga contesta lo de siempre (el test pasa)', R7.Replace(' ', '').Contains('"result":"pass"'),
    Copy(R7, 1, 400));
  var Despues := Proy + '\despues.txt';
  var R6a := Llama_('agente-b', 'delphi_textedit', ['path', Despues, 'create', True, 'content', 'suelto']);
  var R6b := Llama_('agente-b', 'delphi_read', ['path', Dproj, 'toline', 2]);
  Check('E6 al acabar se suelta: la escritura en su carpeta PASA (el fichero esta) y la lectura trae el .dproj sin nota',
    not Fallo(R6a) and TFile.Exists(Despues) and not Es(R6a, SR_SYS_OPERACION_EN_CURSO_FMT) and R6b.Contains('<Project') and
    not Es(R6b, SN_SYS_OPERACION_EN_CURSO_FMT), Dice([Copy(R6a, 1, 200), Cola(R6b, 200)]));
  var RUNNB := Dic(['command', 'run', 'project', Dproj, 'nobuild', True]);
  var Otra_ := '';
  var Hilo2 := EnHilo(procedure
begin
  Otra_ := Llama_('', 'delphi_test', RUNNB);
end);
  Hilo2.Start;
  Sleep(3000);
  var R10 := Llama_('', 'delphi_test', RUNNB);
  Hilo2.Espera(120);
  Check('E10 la misma llamada de dos clientes sin nombre: no es SYS-042, y las dos corren',
    not Es(R10, SR_SYS_OPERACION_REPETIDA_FMT) and R10.Replace(' ', '').Contains('"result":"pass"') and
    Otra_.Replace(' ', '').Contains('"result":"pass"'), Dice([Copy(R10, 1, 300), Copy(Otra_, 1, 200)]));
end;

initialization
  Apunta('en_curso_1291', 'las operaciones largas en curso (1.29.1)', TEnCurso1291);

end.
