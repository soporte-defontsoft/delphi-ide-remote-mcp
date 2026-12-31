unit Lsp.EnCurso;

{ R3 de A22 (1.29.1): las operaciones LARGAS que escriben y siguen en marcha.
  Medido el 7-nov-2026 (opencode, el informe de un agente): mientras
  un delphi_move copy de ~5.000 ficheros seguia en el servidor, delphi_list de
  su destino decia WS-008 "does not exist", y repetir un borrado ya hecho
  SYS-012 NOT_FOUND; el agente lo tomo por fallido y lo repitio encima. El
  latido (Lsp.Progreso) evita casi todos los cortes, pero Hermes corta a los
  300 s pase lo que pase y un agente puede lanzar llamadas en paralelo sobre
  la misma carpeta.

  UN registro para todo el proceso. La llamada larga que ESCRIBE se apunta al
  pasar la puerta (EmpiezaLlamada) con sus rutas (RutasDeLaLlamada: las de la
  puerta), su agente, su tool, su huella (tool + argumentos) y cuando empezo,
  y se borra al acabar (TerminaLlamada, en el finally del gestor de tools:
  pase lo que pase con la tool). Lo que dice el registro a OTRA llamada:
  - la MISMA (el mismo agente CON NOMBRE y la misma huella) mientras sigue:
    se niega (SYS-042); su respuesta va a la llamada que la empezo, o al
    buzon de ese agente si su cliente se fue (Lsp.Progreso). Sin nombre no
    hay "el mismo agente": su repetida la juzga el cruce de rutas;
  - una que ESCRIBE en sus rutas (dentro, o la carpeta que las contiene): se
    niega (SYS-043), diciendo cual sigue y desde cuando; salvo un build o
    un test sobre otro build o test (EN_LA_FILA_DEL_BUILD): esos ya esperan
    su turno solos; y salvo preguntar por un trabajo del destino, o pararlo,
    mientras un remote-run lo espera (DEL_TRABAJO_DEL_DESTINO);
  - una que LEE sus rutas: contesta como siempre y lleva SYS-044: lo que ve
    puede estar a medias.
  Que operaciones son LARGAS es una regla de la casa sin juez (cuanto tarda
  algo no lo dice nadie antes de hacerlo): UNA lista con nombre,
  OPERACIONES_LARGAS, vigilada por test_paisaje. Una escritura corta (una
  edicion) no se apunta: va en fila por el cerrojo de escritura. Un escritor
  cuyas rutas no ve la puerta (delphi_changeset commit: van en sus
  operaciones, no en sus argumentos) pregunta a EscrituraEnCurso. Una
  negativa no lleva la nota SYS-044. }

interface

uses
  System.JSON;

{ Al pasar la puerta: '' si la llamada sigue (y queda apuntada si es larga y
  escribe), o la negativa SYS-042 / SYS-043. Guarda en el hilo las rutas de
  la llamada para NotaDeLaLlamada. }
function EmpiezaLlamada(const AToolName: string; const AArguments: TJSONObject): string;

{ La nota SYS-044 para la respuesta de esta llamada si alguna de sus rutas la
  esta cambiando OTRA llamada larga; '' si no. }
function NotaDeLaLlamada: string;

{ Para un escritor cuyas rutas no ve la puerta (delphi_changeset commit): la
  negativa SYS-043 si una operacion larga de otra llamada esta en alguna de
  ARutas; '' si no. }
function EscrituraEnCurso(const ARutas: TArray<string>): string;

{ Al acabar la llamada, pase lo que pase: la borra del registro y olvida sus
  rutas. }
procedure TerminaLlamada;

implementation

uses
  System.SysUtils, System.StrUtils, System.Classes, System.SyncObjs,
  System.Generics.Collections,
  Lsp.PuertaDeLaLlamada, // RutasDeLaLlamada y LlamadaLee: lo que la puerta ya sabe
  Lsp.Rutas,             // RutaDentroDe: EL juez de "esta dentro de"
  Lsp.Identidad,         // AgenteDeLaLlamada
  Lsp.DesignerForma,     // UnidadDeDesigner
  Lsp.Mascara,           // MaskDriveText: la nota sale con la ruta como la ve el agente
  Lsp.Texts,
  System.IOUtils;

const
  TOOL_DEL_DISENADOR = 'delphi_designer';
  TOOL_DEL_DESTINO = 'delphi_paserver';
  // las tools cuyas llamadas que ESCRIBEN se apuntan: las que recorren o
  // reescriben un arbol, o lanzan un build (las del 7-nov-2026 lo eran). Y las que
  // juzgan antes de escribir, el disenador y el rename: no rompian nada (DSGN-144; las
  // lineas ancladas), pero una edicion de otra llamada sobre lo mismo tiraba lo juzgado,
  // y con cuatro minutos (Lsp.MemoriaDeLaLlamada.EsperaDelCliente) y un cliente que pasa la llamada
  // a segundo plano, esa otra puede ser del MISMO agente (David, 26-dic-2026).
  // Gramatica de la casa, UNA (test_paisaje)
  OPERACIONES_LARGAS: array[0..8] of string = ('delphi_move', 'delphi_delete',
    'delphi_build', 'delphi_package', 'delphi_test', 'delphi_git', TOOL_DEL_DESTINO,
    TOOL_DEL_DISENADOR, 'delphi_rename_symbol');
  // ...y de esas dos, solo sobre SU fichero: no recorren un arbol. Una llamada que nombra la carpeta donde esta (un
  // delphi_create en el proyecto, un commit del repo) no le quita nada, y se negaba durante los minutos de un set de
  // otro agente (revisor de la 1.38)
  SOLO_SU_FICHERO: array[0..1] of string = (TOOL_DEL_DISENADOR, 'delphi_rename_symbol');
  // ...salvo las que se llevan la carpeta entera, con el fichero dentro: la edicion en curso acababa en un error interno
  // (revisor de la 1.38, medido)
  SE_LLEVAN_LA_CARPETA: array[0..1] of string = ('delphi_move', 'delphi_delete');
  // las que ya se ponen en fila SOLAS: compilan por RunMsBuild, que no deja
  // correr dos msbuild a la vez (GBuildLock, Lsp.BuildRunner), y cada test
  // corre en su contenedor. Dos de ellas sobre el mismo proyecto esperan su
  // turno, como antes de R3: negar la segunda quitaba a dos agentes probar
  // el mismo proyecto a la vez (medido el 9-nov-2026 por
  // test_delphi_test_servicio, S5-S7). Gramatica de la casa, UNA (test_paisaje)
  EN_LA_FILA_DEL_BUILD: array[0..1] of string = ('delphi_build', 'delphi_test');

  // las de delphi_paserver que van a un trabajo del destino por su numero: del proyecto solo cogen el nombre, y no
  // escriben en su carpeta. kill es lo que para un trabajo, y se negaba (SYS-043) mientras el remote-run que lo
  // lanzo seguia esperandolo, hasta 300 s (V19 de la 1.41, medido). Gramatica de la casa, UNA (test_paisaje)
  DEL_TRABAJO_DEL_DESTINO: array[0..2] of string = ('jobs', 'output', 'kill');

type
  TOperacion = record
    Hilo: TThreadID;
    Agente, Tool, Huella: string;
    Rutas: TArray<string>;
    Inicio: TDateTime;
  end;

var
  GLock: TCriticalSection = nil;
  GOps: TList<TOperacion> = nil;

threadvar
  // las rutas de la llamada en curso de este hilo; un tipo gestionado en un
  // threadvar no se libera solo: TerminaLlamada lo vacia
  TRutas: TArray<string>;

{ Una ruta de la llamada y una de la operacion se tocan si una esta dentro de
  la otra (o son la misma): ARuta, la de la operacion. Con AOp de las de SOLO_SU_FICHERO, la llamada (de AToolName) que
  nombra una carpeta que la contiene no la toca, si no se la lleva. }
function SeTocan(const ALlamada: TArray<string>; const AToolName: string; const AOp: TOperacion;
  out ARuta: string): Boolean;

  // como la normaliza Windows, sin tocar el disco: llegan tal cual las escribio el
  // agente, y un D:\R\x\..\w no tocaba a D:\R\w (revisor de la jaula de la 1.35)
  function Normal(const ARutaEscrita: string): string;
  begin
    try
      Result := TPath.GetFullPath(ARutaEscrita);
    except
      Result := ARutaEscrita; // una que no se normaliza se compara como llega
    end;
  end;

  // cada ruta normalizada UNA vez, no cuatro por cada par: se compara con el cerrojo global
  // tomado (L13 de la revision 3 de la 1.35)
  function Normales(const ARutas: TArray<string>): TArray<string>;
  begin
    SetLength(Result, Length(ARutas));
    for var I := 0 to High(ARutas) do
      Result[I] := Normal(ARutas[I]);
  end;

begin
  var L := Normales(ALlamada);
  var O := Normales(AOp.Rutas);
  var SoloElSuyo := MatchText(AOp.Tool, SOLO_SU_FICHERO) and not MatchText(AToolName, SE_LLEVAN_LA_CARPETA);
  for var I := 0 to High(L) do
    for var J := 0 to High(O) do
      if RutaDentroDe(O[J], L[I]) or (RutaDentroDe(L[I], O[J]) and not SoloElSuyo) then
      begin
        ARuta := AOp.Rutas[J];
        Exit(True);
      end;
  Result := False;
end;

function Desde(const AOp: TOperacion): string;
begin
  Result := FechaParaAgente(AOp.Inicio, FORMATO_HORA);
end;

function Segundos(const AOp: TOperacion): Integer;
begin
  Result := Round((Now - AOp.Inicio) * SecsPerDay);
end;

{ La negativa SYS-043 si alguna de ARutas la tiene una operacion larga de
  OTRA llamada; salvo un build o un test (AToolName) sobre otro build o test,
  que esperan su turno solos; y salvo ADelTrabajo (DEL_TRABAJO_DEL_DESTINO) sobre otra
  de delphi_paserver. Con el cerrojo tomado. }
function CruceConOtra(const ARutas: TArray<string>; const AToolName: string; ADelTrabajo: Boolean = False): string;
var
  Ruta: string;
begin
  Result := '';
  for var Op in GOps do
    if (Op.Hilo <> TThread.CurrentThread.ThreadID) and SeTocan(ARutas, AToolName, Op, Ruta) and
       not (MatchText(AToolName, EN_LA_FILA_DEL_BUILD) and MatchText(Op.Tool, EN_LA_FILA_DEL_BUILD)) and
       not (ADelTrabajo and SameText(Op.Tool, TOOL_DEL_DESTINO)) then
      Exit(MsgFmt(SR_SYS_OPERACION_EN_CURSO_FMT, [Ruta, Op.Tool, Desde(Op), Segundos(Op)]));
end;

{ Las de ESTE hilo fuera: una llamada nueva en un hilo que Indy reutiliza no
  hereda lo de la anterior, aunque algo se saltara su TerminaLlamada. Con el
  cerrojo tomado. }
procedure QuitaLasDelHilo;
begin
  for var I := GOps.Count - 1 downto 0 do
    if GOps[I].Hilo = TThread.CurrentThread.ThreadID then
      GOps.Delete(I);
end;

function EmpiezaLlamada(const AToolName: string; const AArguments: TJSONObject): string;
var
  Rutas: TArray<string>;
  Que, Agente, Huella: string;
  Larga: Boolean;
  Op: TOperacion;
begin
  Result := '';
  Rutas := RutasDeLaLlamada(AToolName, AArguments);
  TRutas := Rutas;
  // lo que LEE no se niega ni se apunta: si toca algo en curso lo dice su nota
  if LlamadaLee(AToolName, AArguments, Que) then
    Exit;
  var DelTrabajo := SameText(AToolName, TOOL_DEL_DESTINO) and Assigned(AArguments) and
    MatchText(AArguments.GetValue<string>('command', '').Trim, DEL_TRABAJO_DEL_DESTINO);
  // (preguntar por un trabajo tampoco se apunta: no le cambia nada a nadie)
  Larga := MatchText(AToolName, OPERACIONES_LARGAS) and not DelTrabajo;
  Agente := AgenteDeLaLlamada('');
  // la huella: la tool y sus argumentos tal como pasaron la entrada (rutas ya
  // traducidas y alargadas: la misma llamada da la misma huella)
  Huella := LowerCase(AToolName) + #0;
  if Assigned(AArguments) then
    Huella := Huella + AArguments.ToJSON;
  GLock.Enter;
  try
    QuitaLasDelHilo;
    // la MISMA llamada: el mismo agente y la misma huella. AgenteDeLaLlamada
    // da '' a todo cliente sin nombre: dos de ellos no son "el mismo", y su
    // repetida va al cruce de rutas como cualquier otra (hallazgo 4 del
    // revisor de la 1.29.1)
    if Larga and (Agente <> '') then
      for Op in GOps do
        if (Op.Agente = Agente) and (Op.Huella = Huella) then
        begin
          TRutas := nil; // una negativa no lleva la nota SYS-044
          Exit(MsgFmt(SR_SYS_OPERACION_REPETIDA_FMT, [Op.Tool, Desde(Op), Segundos(Op)]));
        end;
    Result := CruceConOtra(Rutas, AToolName, DelTrabajo);
    if Result <> '' then
    begin
      TRutas := nil;
      Exit;
    end;
    if Larga then
    begin
      Op.Hilo := TThread.CurrentThread.ThreadID;
      Op.Agente := Agente;
      Op.Tool := AToolName;
      Op.Huella := Huella;
      Op.Rutas := Rutas;
      // el disenador escribe tambien la unidad del form que nombra
      if SameText(AToolName, TOOL_DEL_DISENADOR) then
        for var R in Rutas do
          Op.Rutas := Op.Rutas + [UnidadDeDesigner(R)];
      Op.Inicio := Now;
      GOps.Add(Op);
    end;
  finally
    GLock.Leave;
  end;
end;

function NotaDeLaLlamada: string;
var
  Ruta: string;
begin
  Result := '';
  if Length(TRutas) = 0 then
    Exit;
  GLock.Enter;
  try
    for var Op in GOps do
      if (Op.Hilo <> TThread.CurrentThread.ThreadID) and SeTocan(TRutas, '', Op, Ruta) then
        // la ruta enmascarada aqui, como la nota de las copias (Lsp.Papelera): la
        // respuesta se enmascara antes de llevar sus notas, y la de una tool de eco
        // (delphi_read) no se enmascaraba nunca: salia la letra de verdad (revisores
        // de la jaula y del motor de la 1.35)
        Exit(MsgFmt(SN_SYS_OPERACION_EN_CURSO_FMT, [MaskDriveText('', Ruta), Op.Tool, Desde(Op), Segundos(Op)]));
  finally
    GLock.Leave;
  end;
end;

function EscrituraEnCurso(const ARutas: TArray<string>): string;
begin
  GLock.Enter;
  try
    Result := CruceConOtra(ARutas, '');
  finally
    GLock.Leave;
  end;
end;

procedure TerminaLlamada;
begin
  TRutas := nil;
  GLock.Enter;
  try
    QuitaLasDelHilo;
  finally
    GLock.Leave;
  end;
end;

initialization
  GLock := TCriticalSection.Create;
  GOps := TList<TOperacion>.Create;

finalization
  FreeAndNil(GOps);
  FreeAndNil(GLock);

end.
