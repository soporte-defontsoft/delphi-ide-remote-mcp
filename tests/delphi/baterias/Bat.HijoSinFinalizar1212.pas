unit Bat.HijoSinFinalizar1212;

{ Un hijo de RunCore que acaba POR SU CUENTA sin finalizar (1.21.2). Hasta la
  1.21.1 el servidor limpiaba los atomos del RTL solo de lo que mataba el (su
  plazo); un renderizador que moria solo - su Job lo mata por una excepcion sin
  tratar (DIE_ON_UNHANDLED_EXCEPTION), un paquete de diseno que revienta - dejaba
  sus atomos y nadie los veia: 6 renderizadores VCL en la puerta de la 1.21.1
  (20-oct-2026), 2 en la pasada instrumentada, intermitentes. Y el juez del orden
  de un set lo tolera (orderNote), asi que la bateria salia verde.

    H1 el renderizador VCL muere desde fuera a media vida (matado por esta
       bateria: para RunCore es lo mismo que un reventon): la respuesta lo dice,
       el servidor limpia lo que dejo (0 atomos nuevos de proceso muerto) y lo
       apunta en su log con el codigo
    H2 control: el mismo preview intacto: imagen, 0 atomos y nada en el log
    H3 la ventana de aplicacion de FMX (TFMAppClass, la trae fmx<nnn>.bpl con los
       paquetes) no se ve en la barra ni un instante: el gancho CBT cambiaba el
       CREATESTRUCT, que Windows ignora (medido con una sonda), y nacia con
       WS_EX_APPWINDOW hasta que EscondeVentanaDeApp la escondia (3 muestras de
       4.043 en el corpus de la 1.21.1). Ahora el gancho cambia el estilo de la
       VENTANA al nacer. Se mira cada ~0,5 ms durante cinco renders con paquetes.

  H1 es ROJA contra 1.21.1 (5 atomos quedan, nada en el log). H3 solo A VECES:
  el parpadeo dura menos de un milisegundo y el muestreo lo pilla o no (contra
  1.21.1: 1 de 3 renders una pasada, '00040000' = WS_EX_APPWINDOW; 0 de 5 otra);
  con el arreglo no puede darse, y por eso aqui es 0 siempre.

  De tests\python\test_hijo_sin_finalizar_1212.py. }

interface

implementation

uses
  System.Generics.Collections, Bat.Atomos, Lsp.AtomosRtl, System.SysUtils, Winapi.Windows, Bat.Maquina, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  THijoSinFinalizar1212 = class(TPrueba)
  strict private
    Dfm, Errores: string;
    function RenderizadorVivo(AAtomos: Integer; out APid: Integer): Integer;
    function Pinta(out AHilo: IHilo): TFunc<string>;
    function LasDelLog: TArray<string>;
    function EsperaLog(const AAguja: string): Boolean;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function THijoSinFinalizar1212.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

{ El hilo principal del renderizador de este servidor, medido VIVO (muerto ya no se ve) y en cuanto lleve tantos atomos; 0 si no se
  vio en el plazo. }
function THijoSinFinalizar1212.RenderizadorVivo(AAtomos: Integer; out APid: Integer): Integer;
begin
  APid := 0;
  var Fin := Segundos + 20;
  while Segundos < Fin do
  begin
    if APid = 0 then
      APid := AyudanteNuevo(Srv);
    if APid <> 0 then
    begin
      Result := HiloPrincipal(APid);
      if (Result <> 0) and ((AAtomos = 0) or (Length(AtomosDe(APid, Result)) >= AAtomos)) then
        Exit;
    end;
    Sleep(5);
  end;
  Result := 0;
end;

{ Un preview en su hilo, ya en marcha; lo que devuelve da su respuesta. }
function THijoSinFinalizar1212.Pinta(out AHilo: IHilo): TFunc<string>;
var
  R: string;
begin
  R := '';
  AHilo := EnHilo(procedure
    begin
      R := Llama('delphi_designer', ['command', 'preview', 'path', Dfm], 120);
    end);
  AHilo.Start;
  Result := function: string
    begin
      Result := R;
    end;
end;

{ Lo que el servidor ha dicho por su salida de errores. }
function THijoSinFinalizar1212.LasDelLog: TArray<string>;
begin
  Result := Lineas(BytesDe(Errores));
end;

function THijoSinFinalizar1212.EsperaLog(const AAguja: string): Boolean;
begin
  var Fin := Segundos + 3;
  repeat
    Result := string.Join(#10, LasDelLog).Contains(AAguja);
    if not Result then
      Sleep(50);
  until Result or (Segundos > Fin);
end;

procedure THijoSinFinalizar1212.Mide;
var
  Rpid: Integer;
  Hilo: IHilo;
  Vistas: TArray<string>;
  Pids_: TArray<Integer>;
  Parar: Boolean;
begin
  // una form con una clase de un PAQUETE del IDE (FireDAC): el renderizador con --packages auto carga los paquetes, vive ~1 s y
  // lleva sus atomos todo ese tiempo
  EscribeDos(Jaula + '\UFd.pas', 'unit UFd;'#10#10'interface'#10#10'uses'#10'  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls,'#10 +
    '  FireDAC.Comp.Client;'#10#10'type'#10'  TForm1 = class(TForm)'#10'    Button1: TButton;'#10'    FDConnection1: TFDConnection;'#10 +
    '  end;'#10#10'var'#10'  Form1: TForm1;'#10#10'implementation'#10#10'{$R *.dfm}'#10#10'end.'#10);
  Dfm := Jaula + '\UFd.dfm';
  EscribeDos(Dfm, 'object Form1: TForm1'#10'  Left = 0'#10'  Top = 0'#10'  Caption = ''Form1'''#10'  ClientHeight = 200'#10 +
    '  ClientWidth = 300'#10'  object Button1: TButton'#10'    Left = 8'#10'    Top = 8'#10'    TabOrder = 0'#10'  end'#10 +
    '  object FDConnection1: TFDConnection'#10'    Left = 120'#10'    Top = 40'#10'  end'#10'end'#10);
  // lo que dicen la respuesta y el log, por sus formatos del catalogo
  var ColaSinFinalizar := TrozoDeFormato(SL_HIJO_SIN_FINALIZAR_FMT, 2);
  Errores := Base + '\errores.txt';
  Arranca([], 180, '', '', 'hijo-sin-finalizar', '', Errores);
  // la caja de paquetes hecha: al hacerla, el servidor corre ayudantes de vida corta que H1 tomaria por el renderizador (V65 de la
  // 1.24)
  var R := Llama('delphi_designer', ['command', 'preview', 'path', Dfm], 120);
  // dibuja = sin fallo y con su imagen: not rechazado dejaba pasar un DSGN-061 INTERNAL (revisor de baterias de la 1.27)
  Check('H1 preparacion: la caja de paquetes hecha, el primer preview dibuja', not Fallo(R) and TJson.De(R).Trae('inlineScale'),
    Copy(R, 1, 300));
  // H1: el renderizador muere a media vida, desde fuera. Hasta que lleve los suyos (los del exe y los de los paquetes: 4 o mas)
  var Antes := NombresDeAtomos;
  var Respuesta := Pinta(Hilo);
  var Tid := RenderizadorVivo(4, Rpid);
  var Suyos: TArray<string> := nil;
  if Tid <> 0 then
    Suyos := AtomosDe(Rpid, Tid);
  var Matado := False;
  if Rpid <> 0 then
  begin
    var H := OpenProcess(PROCESS_TERMINATE or SYNCHRONIZE, False, Rpid);
    if H <> 0 then
    begin
      Matado := TerminateProcess(H, 7);
      WaitForSingleObject(H, 5000);
      CloseHandle(H);
    end;
  end;
  Check('H1 preparacion: el renderizador VCL vive con sus atomos y se mata desde fuera a media vida', (Tid <> 0) and (Length(Suyos) >= 4) and
    Matado, Dice([Rpid, Tid, Junta(Suyos), Matado]));
  Hilo.Espera(120);
  R := Respuesta();
  Check('H1 la respuesta dice que el renderizador acabo mal (codigo 7, DSGN-061)', Es(R, SR_DESIGNER_RENDER_FALLO_FMT) and
    R.Contains(TrozoDeFormato(SF_DESIGNER_RENDER_SIN_RESPUESTA_FMT, 0, ['7'])), Copy(R, 1, 300));
  // solo los del renderizador MATADO (su pid y su hilo): la tabla de atomos es de toda la maquina, y cualquier proceso que muriera
  // entre medias (otra bateria) la ponia roja. Sin el renderizador medido no hay nada que mirar: no pasa en verde
  var Dej := LosQue(AtomosDejados(Antes), function(const N: string): Boolean
    begin
      Result := (Tid <> 0) and EsAtomoDe(N, Rpid, Tid);
    end);
  Check('H1 el servidor limpia lo que dejo: ningun atomo nuevo de proceso muerto', (Tid <> 0) and (Dej = nil), Dice([Junta(Dej), Junta(Suyos)]));
  Check('H1 ...y lo apunta en su log con el codigo (SL_HIJO_SIN_FINALIZAR)', EsperaLog(TrozoDeFormato(SL_HIJO_SIN_FINALIZAR_FMT, 1,
    ['00000007'])), Junta(LosQue(LasDelLog, function(const L: string): Boolean
    begin
      Result := L.Contains(ColaSinFinalizar);
    end)));
  // lo que la bateria dejara si el arreglo falta, no es de nadie mas: se recoge
  if Dej <> nil then
    BorraAtomosDeProceso(Rpid, Tid);
  // H2: control, el mismo preview intacto
  var NLog := Length(LasDelLog);
  Antes := NombresDeAtomos;
  Respuesta := Pinta(Hilo);
  Tid := RenderizadorVivo(0, Rpid);
  Hilo.Espera(120);
  R := Respuesta();
  Dej := LosQue(AtomosDejados(Antes), function(const N: string): Boolean
    begin
      Result := (Tid <> 0) and EsAtomoDe(N, Rpid, Tid);
    end);
  Check('H2 control: el mismo preview intacto da imagen y no deja atomos', (Tid <> 0) and not Fallo(R) and TJson.De(R).Trae('inlineScale') and
    (Dej = nil), Dice([Copy(R, 1, 200), Rpid, Tid, Junta(Dej)]));
  Sleep(500);
  Check('H2 ...y nada nuevo en el log de hijos sin finalizar', not string.Join(#10, Copy(LasDelLog, NLog, MaxInt)).Contains(ColaSinFinalizar),
    Junta(Copy(LasDelLog, NLog, 3)));
  // H3: la TFMAppClass no se ve en la barra ni un instante. Se miran todos los de este servidor: con un juez vivo libre (P3 de la
  // 1.32.0) el primero seria siempre el, y los de los previews no se mirarian
  Vistas := nil;
  Pids_ := nil;
  Parar := False;
  var Servidor := (Srv as TStdio).Pid;
  var Vigia := EnHilo(procedure
    begin
      while not Parar do
      begin
        for var Cual in RENDERIZADORES do
          for var P in HijosDe(Servidor, Cual) do
            if TArray.IndexOf<Integer>(Pids_, P) < 0 then
              Pids_ := Pids_ + [P];
        for var V in VentanasVisibles do
          if (TArray.IndexOf<Integer>(Pids_, V.Pid) >= 0) and (V.Estilo and WS_EX_APPWINDOW <> 0) then
            Vistas := Vistas + [Format('%d %s %.8x', [V.Pid, V.Clase, V.Estilo])];
        Sleep(1);
      end;
    end);
  Vigia.Start;
  for var I := 0 to 4 do
    Llama('delphi_designer', ['command', 'preview', 'path', Dfm, 'state', Format('Button1.Left=%d', [20 + I])], 120);
  Parar := True;
  Vigia.Espera(5);
  // con algun renderizador VISTO: sin pids, "ninguna ventana" pasaba sin mirar nada (revisor de baterias de la 1.27)
  Check('H3 ninguna ventana de aplicacion visible (WS_EX_APPWINDOW) del renderizador en cinco renders con paquetes', (Pids_ <> nil) and
    (Vistas = nil), Dice([Length(Vistas), Junta(Copy(Vistas, 0, 4)), Pids(Pids_)]));
end;

initialization
  Apunta('hijo_sin_finalizar_1212', 'hijo sin finalizar 1.21.2', THijoSinFinalizar1212);

end.
