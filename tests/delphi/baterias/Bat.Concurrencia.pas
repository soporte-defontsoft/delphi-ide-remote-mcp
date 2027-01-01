unit Bat.Concurrencia;

{ E2E battery: what SEVERAL agents at once do to this server.

  Born from the code analysis of 2026-09-20. The HTTP host serves every request
  on its own Indy worker thread, so two agents with tokens - or one agent firing
  parallel tool calls - run tools CONCURRENTLY. Some paths are serialized on
  purpose (msbuild, the knowledge vault, delphi_edit); several are not. This
  battery MEASURES which of those actually break, instead of theorizing about
  them: every probe below names the finding it is aiming at.

    A  N writers on the SAME text file    -> the temp file of the atomic write
                                             carries a FIXED name (Lsp.Patch:323)
    B  N writers on N different files     -> control: this one must be green
    C  N delphi_create into the SAME .dpr -> lost update on the project file
    D  N delphi_report at once            -> the "look for a free name" TOCTOU
    E  a notice for everyone, two readers -> one copy per agent box, each read and deleted
    F  two delphi_package of one folder   -> deterministic zip name, no lock
    G  (retired in 1.0.16: the LOCAL desktop tool is gone, the desktop goes
       through a PAServer profile and needs a live target - not measured here)
    H  a build while its exe is running   -> the build lock ends with msbuild

  A probe whose environment is missing (no RAD Studio for H, no desktop node for
  G) prints SKIP and counts as neither pass nor fail: a test that quietly skips
  is a hole, one that fails for the environment is noise.

  NOT covered here, on purpose - each needs a PAServer target or the paclient
  stub with real profiles, and that is its own battery: the node deploy race in
  EnsureNodeCurrent, the machine-wide SDK folder of delphi_paserver get-sdk, and
  remote captures through delphi_adb_linux.

  De tests\python\test_concurrencia.py. }

interface

implementation

uses
  System.IOUtils, Bat.Maquina, System.SysUtils, System.JSON, Bat.Ide, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  TOKEN = 'conc-token';

type
  TConcurrencia = class(TPrueba)
  strict private
    Puerto: Integer;
    function Rafaga(ACuantos: Integer; AHace: TFunc<Integer, string>): TArray<string>;
    function Buenas(const A: TArray<string>): Integer;
    function LasMalas(const A: TArray<string>): string;
    procedure UnMismoFichero;
    procedure CadaUnoElSuyo;
    procedure ElMismoDpr;
    procedure LosInformes;
    procedure ElBuzon;
    procedure ElPaquete;
    procedure ConElExeCorriendo;
    procedure LasSesiones;
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

const
  N = 12; // los que disparan a la vez

function TConcurrencia.SitioDelExe: string;
begin
  Result := '';
end;

{ Una respuesta que NO es un exito: tambien lo que no llego, y la EXCEPCION de un hilo de la rafaga (la peticion ni salio o se corto).
  Medido en la puerta de la 1.10.1: '12 exitos, 11 en disco', y el log del servidor tenia 11 peticiones, no 12. }
function Mala(const R: string): Boolean;
begin
  Result := R.StartsWith('EXCEPCION ') or Fallo(R);
end;

{ Todos en el MISMO instante, y lo que ha recibido cada uno. }
function TConcurrencia.Rafaga(ACuantos: Integer; AHace: TFunc<Integer, string>): TArray<string>;
var
  Salen: TArray<string>;
begin
  SetLength(Salen, ACuantos);
  var Juntos_ := Barrera(ACuantos);
  var Hilos := EnHilos(ACuantos, procedure(I: Integer)
    begin
      Juntos_.Espera;
      try
        Salen[I] := AHace(I);
      except
        on E: Exception do // uno que revienta no tumba a los demas
          Salen[I] := 'EXCEPCION ' + E.ClassName + ': ' + E.Message;
      end;
    end);
  for var H in Hilos do
    H.Start;
  for var H in Hilos do
    H.Espera(600);
  Result := Salen;
end;

function TConcurrencia.Buenas(const A: TArray<string>): Integer;
begin
  Result := Length(A) - Length(LosQue(A, Mala));
end;

function TConcurrencia.LasMalas(const A: TArray<string>): string;
begin
  Result := Junta(Cada(LosQue(A, Mala), function(R: string): string
    begin
      Result := Copy(R, 1, 160);
    end));
end;

{ A: N escritores sobre el MISMO fichero, cada uno con su linea: nadie pisa el texto de nadie, solo compiten por la escritura. }
procedure TConcurrencia.UnMismoFichero;
begin
  var A := Jaula + '\a.txt';
  EscribeDos(A, string.Join(#10, CadaNumero(0, N - 1, function(I: Integer): string
    begin
      Result := Format('SLOT-%.2d pendiente', [I]);
    end)) + #10);
  var Ra := Rafaga(N, function(I: Integer): string
    begin
      Result := Llama('delphi_textedit', ['path', A, 'old', Format('SLOT-%.2d pendiente', [I]), 'new', Format('SLOT-%.2d HECHO', [I])]);
    end);
  var Disco := Crudo(A);
  var Perdidas := CadaNumero(0, N - 1, function(I: Integer): string
    begin
      Result := if Disco.Contains(Format('SLOT-%.2d HECHO', [I])) then '' else I.ToString;
    end);
  Perdidas := LosQue(Perdidas, function(const S: string): Boolean begin Result := S <> ''; end);
  var Hechas := N - Length(Perdidas);
  Check(Format('A mismo fichero: los %d escritores reportan exito', [N]), Buenas(Ra) = N, Dice([Buenas(Ra), LasMalas(Ra)]));
  Check(Format('A mismo fichero: las %d ediciones estan EN DISCO', [N]), Hechas = N, Format('%d/%d; perdidas: %s', [Hechas, N,
    Junta(Perdidas)]));
  Check('A mismo fichero: exitos reportados == ediciones en disco', Buenas(Ra) = Hechas, Format('reportados=%d disco=%d', [Buenas(Ra), Hechas]));
  var Quedan := Ficheros(Jaula, '*' + CadenaDelFuente('Server/Lsp.Puertas.pas', 'TEMPORAL_DE_SUSTITUCION_EXT'));
  Check('A mismo fichero: no queda temporal compartido', Quedan = nil, Junta(Quedan));
end;

{ B: el control: la misma rafaga, cada uno en su fichero. }
procedure TConcurrencia.CadaUnoElSuyo;
begin
  var Suyo: TFunc<Integer, string> := function(I: Integer): string
    begin
      Result := Format('%s\b%.2d.txt', [Jaula, I]);
    end;
  for var I := 0 to N - 1 do
    EscribeDos(Suyo(I), 'SLOT pendiente'#10);
  var Rb := Rafaga(N, function(I: Integer): string
    begin
      Result := Llama('delphi_textedit', ['path', Suyo(I), 'old', 'SLOT pendiente', 'new', Format('SLOT HECHO-%.2d', [I])]);
    end);
  var Hechas := 0;
  for var I := 0 to N - 1 do
    if Crudo(Suyo(I)).Contains(Format('HECHO-%.2d', [I])) then
      Inc(Hechas);
  Check(Format('B ficheros distintos: los %d exitos estan en disco (control)', [N]), (Buenas(Rb) = N) and (Hechas = N),
    Format('exitos=%d disco=%d', [Buenas(Rb), Hechas]));
end;

{ C: unidades al MISMO proyecto: cada llamada lee, cambia y escribe el .dpr. }
procedure TConcurrencia.ElMismoDpr;
const
  NU = 8;
begin
  var Dpr := Jaula + '\proj\Conc.dpr';
  var R := Llama('delphi_create', ['kind', 'project-console', 'dir', Jaula + '\proj', 'name', 'Conc']);
  // crear un proyecto console no necesita RAD Studio: si falla, es un FALLO del servidor, no algo que no se pudo medir (quinta revision)
  if not TFile.Exists(Dpr) then
  begin
    Check('C fixture: delphi_create project-console crea el proyecto', False, Copy(R, 1, 150));
    Exit;
  end;
  var Rc := Rafaga(NU, function(I: Integer): string
    begin
      Result := Llama('delphi_create', ['kind', 'unit', 'name', Format('UConc%.2d', [I]), 'project', Dpr]);
    end);
  var Texto_ := Crudo(Dpr);
  var EnElDpr := 0;
  var EnDisco := 0;
  for var I := 0 to NU - 1 do
  begin
    if Texto_.Contains(Format('UConc%.2d', [I])) then
      Inc(EnElDpr);
    if TFile.Exists(Format('%s\proj\UConc%.2d.pas', [Jaula, I])) then
      Inc(EnDisco);
  end;
  Check(Format('C mismo .dpr: las %d unidades se crean en disco', [NU]), EnDisco = NU, Format('%d/%d .pas', [EnDisco, NU]));
  Check(Format('C mismo .dpr: las %d unidades quedan registradas en el .dpr', [NU]), EnElDpr = NU, Format('%d/%d en uses', [EnElDpr, NU]));
  Check('C mismo .dpr: exitos reportados == registradas (sin falso exito)', Buenas(Rc) = EnElDpr, Format('reportados=%d en .dpr=%d', [
    Buenas(Rc), EnElDpr]));
end;

{ D: informes del mismo tipo y titulo en el mismo segundo: el servidor elige el nombre con un "existe? pues el siguiente". }
procedure TConcurrencia.LosInformes;
const
  NR = 8;
begin
  var Rd := Rafaga(NR, function(I: Integer): string
    begin
      Result := Llama('delphi_report', ['kind', 'question', 'title', 'concurrencia', 'message', Format('informe %.2d de la rafaga', [I])]);
    end);
  var Suyos := Ficheros(Buzon(Base + '\' + INFORMES, '', 'Bateria'), '*.md');
  Check(Format('D informes: los %d se escriben sin pisarse', [NR]), (Buenas(Rd) = NR) and (Length(Suyos) = NR),
    Format('exitos=%d ficheros=%d; los que no: %s', [Buenas(Rd), Length(Suyos), LasMalas(Rd)]));
end;

{ E: un aviso para todos es el MISMO mensaje dejado en el buzon de cada agente: no hay buzon "de todos" desde el 25-sep-2026 (David).
  Cada uno recibe su copia, y leerla la borra. }
procedure TConcurrencia.ElBuzon;
const
  AVISO = '\20260920-0900-aviso.md';
begin
  var Suyo := Buzon(Base + '\messages', '', 'Bateria');
  for var Quien in ['alice', 'bob'] do
  begin
    CreaCarpeta(Suyo + '\' + Quien);
    EscribeCrudo(Suyo + '\' + Quien + AVISO, 'AVISO-BROADCAST: parad todos y leed esto'#10);
  end;
  var Alice: TCliente := Cliente(Puerto, TOKEN, 180, 'alice');
  var Bob: TCliente := Cliente(Puerto, TOKEN, 180, 'bob');
  var Ea := Alice.Call('delphi_messages', ['command', 'read']);
  var Eb := Bob.Call('delphi_messages', ['command', 'read']);
  Check('E buzon: el primer agente recibe su copia del aviso', Ea.Contains('AVISO-BROADCAST'), Copy(Ea, 1, 150));
  Check('E buzon: el SEGUNDO agente tambien recibe la suya', Eb.Contains('AVISO-BROADCAST'), Copy(Eb, 1, 150));
  Check('E buzon: leidas, las dos copias se han borrado', not Existe(Suyo + '\alice' + AVISO) and not Existe(Suyo + '\bob' + AVISO),
    Junta(Debajo(Suyo)));
end;

{ F: dos paquetes de la misma carpeta a la vez: el nombre del zip sale de la carpeta, el viejo se borra antes, y nada los ponia en fila. }
procedure TConcurrencia.ElPaquete;
begin
  var Pack := Jaula + '\pack';
  CreaCarpeta(Pack);
  for var I := 0 to 2 do
    EscribeCrudo(Format('%s\f%d.bin', [Pack, I]), Azar(200000));
  var Rf := Rafaga(2, function(I: Integer): string
    begin
      Result := Llama('delphi_package', ['dir', Pack]);
    end);
  var Zip := Jaula + '\pack-deploy.zip';
  var Dentro_: TArray<string> := nil;
  var Roto := 'no existe ' + Zip;
  if TFile.Exists(Zip) then
  try
    Dentro_ := NombresDelZip(Zip);
    Roto := ZipRoto(Zip);
  except
    on E: Exception do
      Roto := E.Message;
  end;
  // 1.29.1 (R3 de A22): la misma llamada mientras la primera sigue se niega (no se repite encima): SYS-042 si el cliente tiene nombre,
  // SYS-043 (su ruta esta en uso) si no lo tiene. Si la primera ya acabo, la segunda corre
  var Repetida := Length(LosQue(Rf, function(const R: string): Boolean
    begin
      Result := Es(R, SR_SYS_OPERACION_REPETIDA_FMT) or Es(R, SR_SYS_OPERACION_EN_CURSO_FMT);
    end));
  Check('F package x2: las dos terminan bien, o una y la otra la niega (SYS-042 o SYS-043: la misma en curso)', (Buenas(Rf) = 2) or
    ((Buenas(Rf) = 1) and (Repetida = 1)), Junta(Rf));
  Check('F package x2: el zip resultante es valido y completo', (Roto = '') and (Length(Dentro_) = 3), Dice([Roto, Length(Dentro_)]));
end;

{ H: un build con el exe de ese mismo proyecto corriendo: el compilador encuentra cogido su propio fichero de salida. (G se retiro en la
  1.0.16: delphi_desktop ya no corre el nodo en local.) }
procedure TConcurrencia.ConElExeCorriendo;
var
  Dijo, B2: string;
begin
  var Suya := Jaula + '\runp';
  var R := Llama('delphi_create', ['kind', 'project-console', 'dir', Suya, 'name', 'ConcRun']);
  if not TFile.Exists(Suya + '\ConcRun.dpr') then
  begin
    Check('H fixture: delphi_create project-console crea el proyecto', False, Copy(R, 1, 150));
    Exit;
  end;
  // un programa que sigue vivo cuando empieza el segundo build
  EscribeDos(Suya + '\ConcRun.dpr', 'program ConcRun;'#10#10'{$APPTYPE CONSOLE}'#10#10'uses'#10'  System.SysUtils;'#10#10'begin'#10 +
    '  Writeln(''vivo'');'#10'  Sleep(8000);'#10'end.'#10);
  var B1 := Llama('delphi_build', ['project', Suya + '\ConcRun.dproj', 'config', 'Debug'], 600);
  var Suyo := Ficheros(Suya, 'ConcRun.exe', True);
  // con RAD Studio, un primer build que no sale es un fallo: se decia SKIP y la bateria quedaba en verde sin medir H (sexta revision)
  if not TJson.De(B1)['success'].Si or (Suyo = nil) then
  begin
    if B1.Contains(SE_BUILD_RAD_STUDIO_INSTALLATION_DISCOVERED) then
      Writeln('NOTA: H build con el exe corriendo: no hay RAD Studio en esta maquina')
    else
      Check('H fixture: el primer build sale', False, Copy(B1, 1, 200));
    Exit;
  end;
  var Corre := EnHilo(procedure
    begin
      Dijo := Ejecuta([Suyo[0]], Suya, nil, 300).Texto;
    end);
  var Compila := EnHilo(procedure
    begin
      Sleep(2000); // el programa ya corre
      B2 := Llama('delphi_build', ['project', Suya + '\ConcRun.dproj', 'config', 'Debug'], 600);
    end);
  Corre.Start;
  Compila.Start;
  Corre.Espera(300);
  Compila.Espera(700);
  Check('H build con el exe corriendo: el programa corre entero', Dijo.Contains('vivo'), Copy(Dijo, 1, 200));
  // (revisor de baterias, 18-oct-2026) si el build llega a enlazar cuando el programa ya termino no hay solape y "no falla" no mide nada:
  // la prueba del solape la da el servidor (lockedRetries, los reintentos ante F2039); sin ella, NOTA y no PASS
  var J := TJson.De(B2);
  if J['lockedRetries'].Num(0) >= 1 then
    Check('H build con el exe corriendo: el build NO falla por el exe en uso (hubo solape)', J['success'].Si, UnoUOtro(J['firstError'].Txt,
      Copy(B2, 1, 300)))
  else
    Writeln('NOTA: H sin solape (el build enlazo cuando el exe ya no corria): no se mide; success=' + J['success'].Txt);
end;

{ S: initialize a la vez -> ids DISTINTOS. El id vivia en UN campo del manager, compartido por los hilos de Indy: dos agentes se llevaban
  el mismo y uno leia (y borraba) el buzon del otro (sexta revision: 10 de 150 rondas con 4 a la vez, 36 de 40 con 32). Pasa tras cada
  despliegue, cuando todos los agentes vivos re-inicializan casi a la vez. }
procedure TConcurrencia.LasSesiones;
begin
  var Repes := 0;
  for var Ronda := 0 to 19 do
  begin
    var Suyas := Rafaga(8, function(I: Integer): string
      begin
        Result := Cliente(Puerto, TOKEN, 120, Format('s%d-%d', [Ronda, I])).Sesion;
      end);
    if (Length(SinRepetir(Suyas)) <> 8) or Alguno(Suyas, function(const S: string): Boolean
      begin
        Result := (S = '') or S.StartsWith('EXCEPCION');
      end) then
      Inc(Repes);
  end;
  Check('S initialize a la vez: cada sesion con SU id (20 rondas de 8)', Repes = 0, Format('%d rondas con un id repetido o vacio', [Repes]));
end;

procedure TConcurrencia.Mide;
begin
  EscribeDos(Base + '\settings.ini', Format('[Workspace.Bateria]'#10'Token=%s'#10'Roots=%s'#10'AllowTests=1'#10, [TOKEN, Jaula]));
  Puerto := PuertoLibre;
  var Proc := ArrancaHttp(Puerto, ['DELPHI_MCP_BIND_IP=127.0.0.1']);
  Srv := Cliente(Puerto, TOKEN, 180, SIN_NOMBRE); // sin nombre: no hay "el mismo agente"
  Check('arnes: la excepcion de un hilo cuenta como fallo, no como exito', Mala('EXCEPCION EIdConnClosedGracefully: reset') and
    not Mala('[TEXT-013] OK'));
  UnMismoFichero;
  CadaUnoElSuyo;
  ElMismoDpr;
  LosInformes;
  ElBuzon;
  ElPaquete;
  ConElExeCorriendo;
  LasSesiones;
  Para(Proc);
end;

initialization
  Apunta('concurrencia', 'bateria de concurrencia', TConcurrencia);

end.
