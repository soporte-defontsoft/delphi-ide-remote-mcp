unit Bat.LectorCerrojo120;

{ El juicio del LECTOR del IDE tras escribir un form (DSGN-061 de la 1.20) va
  FUERA del cerrojo de escritura del servidor (EnterFileEdit, uno por proceso).

  El lector es un proceso que carga el form como el designer: un form real con
  paquetes de diseno tarda de 1 a 5 segundos (medido el 16-oct-2026 con una
  Sample de RAD Studio: 112 de 153 paquetes). La primera version lo pedia desde
  DesignerLint, que corre DENTRO del cerrojo de delphi_edit: una escritura de
  OTRO agente, en otro fichero, esperaba a que acabara. Es lo que ya paso con el
  juez del orden del disenador (revisor 5 de la noche, A3). Ahora lo piden las
  tools al volver (Lsp.JuicioDeForms.AvisosDelLector).

    K1 A edita un form y su lector se queda PARADO (suspendido, andamio); B
       escribe entonces un .txt en la misma jaula: B acaba, con A aun sin
       contestar (con el lector dentro del cerrojo, B esperaba a A)
    K2 y A trae el juicio del lector igual (lo pidio, fuera): el form carga, sin
       EDIT-127

  Media con un lector lento de verdad, el de una Sample de 2,5 MB. En cuanto el
  servidor fue mas rapido (0,81 s, el 30-dic-2026) no se distinguia esperar de no
  esperar y salia SIN_CHECKS; parado, la secuencia la pone la bateria. Sin la
  Sample sale SIN_CHECKS, no en falso verde.

  De tests\python\test_lector_cerrojo_120.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, System.Generics.Collections, Bat.Maquina, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  TOKEN = 'lector-cerrojo-token';
  // lo que se espera a B con el lector de A parado: el servidor da a A un minuto
  B_ESPERA = 15;

type
  TLectorCerrojo120 = class(TPrueba)
  protected
    function SitioDelExe: string; override;
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TLectorCerrojo120.SitioDelExe: string;
begin
  Result := '';
end;

function TLectorCerrojo120.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

procedure TLectorCerrojo120.Mide;
var
  Sample: string;
  R: string;
begin
  var LA_JAIL := Base + '\jaula';
  CreaCarpeta(LA_JAIL);
  EscribeDos(Base + '\settings.ini', Format('[Workspace.Bateria]'#10'Token=%s'#10'Roots=%s'#10, [TOKEN, LA_JAIL]));
  var Port := PuertoLibre;
  var Proc := ArrancaHttp(Port, ['DELPHI_MCP_BIND_IP=127.0.0.1']);
  // seguro entre hilos
  var Cli: TCliente := Cliente(Port, TOKEN, 300, 'lector-cerrojo');
  try
    // la Sample de RAD Studio de 2,5 MB con paquetes de diseno (LiveBindings, DB), donde la deja el IDE: su BDSCOMMONDIR
    // (r5-L4: se componia a mano, con la 37.0 escrita)
    Sample := VariableDeRsvars(Cli, 'BDSCOMMONDIR') + '\Samples\Object Pascal\LiveBindings\bindgridlink\vcl';
  except
    Para(Proc);
    raise;
  end;
  if not TFile.Exists(Sample + '\GridLinkFormUnit1.dfm') then
  begin
    Para(Proc);
    NoMide('no esta la Sample de RAD Studio (bindgridlink\vcl): no hay form pesado que medir');
  end;
  for var Ext in ['.pas', '.dfm'] do
    CopiaFichero(Sample + '\' + 'GridLinkFormUnit1' + Ext, LA_JAIL);
  EscribeCrudo(LA_JAIL + '\notas.txt', 'uno'#13#10'dos'#13#10);
  for var Fw in ['vcl', 'fmx'] do
  begin
    R := EsperaTabla(Cli, Fw);
    Check(Format('K0 la tabla %s esta lista', [Fw]), TablaLista(R), Copy(R, 1, 200));
  end;
  var Dfm := LA_JAIL + '\GridLinkFormUnit1.dfm';
  var Txt := LA_JAIL + '\notas.txt';
  // el lector en caliente (la primera carga de los paquetes, fria, no cuenta)
  Cli.Call('delphi_designer', ['path', Dfm, 'command', 'lint'], 300);
  // A edita, y sus ayudantes - el juez vivo que dejo el lint, o uno nuevo - se paran en cuanto se ven
  var RespA := '';
  var RespB := '';
  var Parados: TArray<Integer> := nil;
  var ParaLosQueHaya: TProc := procedure
    begin
      for var De in HijosDe(Proc.Pid, 'DelphiFormRenderVcl.exe') do
        if (TArray.IndexOf<Integer>(Parados, De) < 0) and Suspende(De) then
          Parados := Parados + [De];
    end;
  var Escrito: TFunc<Boolean> := function: Boolean
    begin
      Result := Crudo(Dfm).Contains('Left = 153');
    end;
  ParaLosQueHaya();
  var A := EnHilo(procedure
    begin
      RespA := Cli.Call('delphi_edit', ['path', Dfm, 'old', '    Left = 152', 'new', '    Left = 153'], 300);
    end);
  var B := EnHilo(procedure
    begin
      RespB := Cli.Call('delphi_textedit', ['path', Txt, 'old', 'dos', 'new', 'tres'], 300);
    end);
  var AEscribio, BAcabo, ASeguia: Boolean;
  try
    A.Start;
    var Fin := Segundos + 30;
    while A.Vivo and not Escrito() and (Segundos < Fin) do
    begin
      ParaLosQueHaya();
      Sleep(10);
    end;
    // escrito: lo que le queda a A es su lector
    AEscribio := Escrito();
    B.Start;
    Fin := Segundos + B_ESPERA;
    while B.Vivo and (Segundos < Fin) do
    begin
      ParaLosQueHaya();
      Sleep(10);
    end;
    BAcabo := not B.Vivo;
    ASeguia := A.Vivo;
  finally
    for var P in Parados do
      Reanuda(P);
  end;
  A.Espera(120);
  B.Espera(120);
  Check('K1 preparacion: A escribio (Left = 153) y su lector se quedo parado', AEscribio and (Parados <> nil),
    Dice([BoolToStr(AEscribio, True), Length(Parados), Copy(RespA, 1, 200)]));
  Check('K1 B (otro fichero) no espera al lector de A: acaba y escribe con A aun sin contestar',
    BAcabo and ASeguia and not Fallo(RespB) and Crudo(Txt).Contains('tres'),
    Dice([Format('B acabo=%s, A seguia=%s', [BoolToStr(BAcabo, True), BoolToStr(ASeguia, True)]), Copy(RespB, 1, 200)]));
  Check('K2 A escribio y trae el juicio del lector (el form carga: sin EDIT-127)', (RespA <> '') and not Fallo(RespA) and
    not Es(RespA, SN_EDIT_AVISO_LECTOR_FMT) and not Es(RespA, SN_EDIT_LECTOR_SIN_CONFIRMAR_FMT) and Escrito(), Cola(RespA, 400));
  // (revisor de baterias de la 1.27) el control de K2: en el MISMO form, un valor que el lector no carga (Left de
  // DataSource1, que TComponent guarda por codigo y las tablas no juzgan) SI trae EDIT-127; sin el, "sin EDIT-127" pasaba
  // tambien con un lector que nadie pedia
  R := Cli.Call('delphi_edit', ['path', Dfm, 'old', '    Left = 153', 'new', '    Left = ''x'''], 300);
  Check('K2 control: con un valor que el lector no carga, el mismo edit SI trae EDIT-127', not Fallo(R) and
    Es(R, SN_EDIT_AVISO_LECTOR_FMT), Cola(R, 400));
end;

initialization
  Apunta('lector_cerrojo_120', 'el lector fuera del cerrojo 120', TLectorCerrojo120);

end.
