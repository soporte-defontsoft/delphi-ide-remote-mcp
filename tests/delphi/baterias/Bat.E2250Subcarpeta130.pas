unit Bat.E2250Subcarpeta130;

{ 1.30, E2250 caso A (medido con el motor solo el 30-nov-2026): delphi_diagnostics de una unidad de DEBAJO de la
  carpeta de su proyecto (Sub\UTrabajoSub.pas) que usa otra que el .dpr nombra con su ruta (UProvSub in
  'Sub2\UProvSub.pas'), con una copia VIEJA de esa unidad junto al proyecto o junto a la propia unidad.

  El lint de una unidad de debajo va con ajustes sinteticos (V61 de la 1.25: con los del proyecto el motor no publica
  sus avisos ni sus pistas), y su "project" no existe: el motor no tiene el mapa in '...' del .dpr, la copia vieja
  gana y salen errores que el build no da (E2003 'Nuevo'). El motor con los ajustes REALES aplica el mapa y publica los
  errores de esa unidad. Desde la 1.30 los errores salen de ese (uno por subcarpeta) y los avisos y las pistas, del
  sintetico, como antes.

    A1 la copia vieja junto al proyecto: 0 errores (ROJO contra la 1.29.3: E2003)
    A2 la copia vieja junto a la propia unidad (Sub\): 0 errores (ROJO antes)
    Lo que ya funcionaba:
    C1 sin copia vieja: 0 errores, y su W1036 y su H2077 siguen saliendo (del sintetico), con "project"
    C2 un error de verdad en la unidad de debajo: se dice (E2003 'NoExiste')
    C3 la unidad de la raiz que usa la misma (URaizUsaSub), con la copia vieja junto al proyecto: 0 errores
    C4 la unidad usada se rompe en su interface: la primera vez, la de debajo Y la de la raiz traen su E2250,
       en el orden que sea (F4 de la medida: compartiendo motor, la segunda daba 0 - por eso se retiro el 26-nov)
    C5 nada nuestro en la carpeta de la unidad ni en la respuesta, y la carpeta se borra despues

  De tests\python\test_e2250_subcarpeta_130.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.StrUtils, Bat.Arnes, Bat.Prueba;

const
  DPR = 'program {n};'#13#10#13#10'{{$APPTYPE CONSOLE}}'#13#10#13#10'{{$R *.res}}'#13#10#13#10'uses'#13#10'  ' +
      'System.SysUtils,'#13#10'  UProvSub in ''Sub2\UProvSub.pas'','#13#10'  UTrabajoSub in ' +
      '''Sub\UTrabajoSub.pas'','#13#10'  URaizUsaSub in ''URaizUsaSub.pas'';'#13#10#13#10'begin'#13#10'  ' +
      'Writeln(''E2250'');'#13#10'end.'#13#10;
  PROV = 'unit UProvSub;'#13#10#13#10'interface'#13#10#13#10'function Viejo: Integer;'#13#10'function Nuevo: ' +
      'Integer;'#13#10#13#10'implementation'#13#10#13#10'function Viejo: Integer;'#13#10'begin'#13#10'  Result := ' +
      '1;'#13#10'end;'#13#10#13#10'function Nuevo: Integer;'#13#10'begin'#13#10'  Result := ' +
      '2;'#13#10'end;'#13#10#13#10'end.'#13#10;
  SOMBRA = 'unit UProvSub;'#13#10#13#10'interface'#13#10#13#10'function Viejo: ' +
      'Integer;'#13#10#13#10'implementation'#13#10#13#10'function Viejo: Integer;'#13#10'begin'#13#10'  Result := ' +
      '1;'#13#10'end;'#13#10#13#10'end.'#13#10;

type
  TE2250Subcarpeta130 = class(TPrueba)
  strict private
    function Usa(const Nombre: string; const Extra: string = ''): string;
    procedure Guarda(const Ruta: string; const ElTexto: string);
    function Proyecto(const Srv: TCliente; const Nombre: string; const SombraLeido: string = ''): string;
    procedure Diagnostics(out ASale1: string; out ASale2: TJson; const Srv: TCliente; const Pas: string);
    function Codigos(const J: TJson): TArray<string>;
  public
    procedure Mide; override;
  end;

{ Una unidad que usa Nuevo de UProvSub, con un W1036 (Sobra sin valor) y un H2077 (Result2 que nadie lee), y tambien desde dos metodos anonimos (TThread.ForceQueue, TTask.Run): con la usada rota en su interface es ahi donde el motor da E2250 (1.29.4); una llamada directa no da nada. }
function TE2250Subcarpeta130.Usa(const Nombre: string; const Extra: string = ''): string;
begin
  Result := Format('unit %s;'#13#10#13#10'interface'#13#10#13#10'function Prueba: Integer;'#13#10'procedure ' +
      'Trabaja;'#13#10#13#10'implementation'#13#10#13#10'uses'#13#10'  System.Classes, System.Threading, ' +
      'UProvSub;'#13#10#13#10'var'#13#10'  GContador: Integer;'#13#10#13#10'function Prueba: ' +
      'Integer;'#13#10'var'#13#10'  Result2: Integer;'#13#10'  Sobra: Integer;'#13#10'begin'#13#10'  Result2 := ' +
      '7;'#13#10'  Result := Nuevo + Sobra%s;'#13#10'end;'#13#10#13#10'procedure Trabaja;'#13#10'begin'#13#10'  ' +
      'TThread.ForceQueue(nil,'#13#10'    procedure'#13#10'    begin'#13#10'      GContador := Nuevo;'#13#10'    ' +
      'end);'#13#10'  TTask.Run('#13#10'    procedure'#13#10'    begin'#13#10'      GContador := Nuevo * 2;'#13#10'    ' +
      'end);'#13#10'end;'#13#10#13#10'end.'#13#10, [Nombre, Extra]);
end;

procedure TE2250Subcarpeta130.Guarda(const Ruta: string; const ElTexto: string);
begin
  CreaCarpeta(ExtractFileDir(Ruta));
  Escribe(Ruta, ElTexto);
end;

{ El proyecto de la medida, escrito a mano (delphi_create registraria las carpetas en el search path y el sintetico las encontraria sin el mapa). sombra: '' | 'proyecto' | 'unidad'. }
function TE2250Subcarpeta130.Proyecto(const Srv: TCliente; const Nombre: string; const SombraLeido: string = ''): string;
begin
  var D := Jaula + '\' + Nombre;
  var R := Srv.Call('delphi_create', ['kind', 'project-console', 'name', Nombre, 'dir', D], 120);
  Check(Format('preparacion %s: el proyecto', [Nombre]), not Fallo(R), Copy(R, 1, 200));
  Guarda(D + '\' + Nombre + '.dpr', Rellena(DPR, ['n', Nombre]));
  Guarda(D + '\Sub2\UProvSub.pas', PROV);
  Guarda(D + '\Sub\UTrabajoSub.pas', Usa('UTrabajoSub'));
  Guarda(D + '\URaizUsaSub.pas', Usa('URaizUsaSub'));
  if SombraLeido = 'proyecto' then
    Guarda(D + '\UProvSub.pas', SOMBRA)
  else if SombraLeido = 'unidad' then
    Guarda(D + '\Sub\UProvSub.pas', SOMBRA);
  var Dproj := TextoUtf8(D + '\' + Nombre + '.dproj');
  Check(Format('preparacion %s: ni Sub ni Sub2 en el .dproj (solo el mapa del .dpr las encuentra)', [Nombre]),
    not Dproj.Contains('\Sub') and not Dproj.Contains('Sub\') and not Dproj.Contains('Sub2') and
    not Dproj.Contains(';Sub') and not Dproj.Contains('>Sub'));
  Result := D;
end;

{ Un lint lento contesta "en curso": la misma llamada lo recoge. }
procedure TE2250Subcarpeta130.Diagnostics(out ASale1: string; out ASale2: TJson; const Srv: TCliente; const Pas: string);
var
  R: string;
begin
  for var X := 0 to 7 do
  begin
    R := Srv.Call('delphi_diagnostics', ['path', Pas], 240);
    if not R.Contains('"in-progress"') and not R.Contains('in progress') then
      Break;
  end;
  ASale1 := R;
  ASale2 := TJson.De(R);
end;

function TE2250Subcarpeta130.Codigos(const J: TJson): TArray<string>;
begin
  Result := Cada(LosQue(J['diagnostics'].Lista, function(const D: TJson): Boolean
begin
  Result := (D['severity'].Num = 1);
end), function(const D: TJson): string
begin
  Result := D['code'].Txt;
end);
end;

procedure TE2250Subcarpeta130.Mide;
begin
  // la copia VIEJA: sin Nuevo
  Arranca([], 400);
  var Limpio := Proyecto(Srv, 'PLimpio');
  var Junto := Proyecto(Srv, 'PJunto', 'proyecto');
  var EnSub := Proyecto(Srv, 'PDentro', 'unidad');
  var R: string;
  var J: TJson;
  Diagnostics(R, J, Srv, Junto + '\Sub\UTrabajoSub.pas');
  Check('A1 la copia vieja junto al proyecto: 0 errores (ROJO antes: E2003 Nuevo)', (J['errors'].Num = 0) and
    not R.Contains('E2003'), Dice([J['errors'].Txt, Junta(Codigos(J)), Copy(R, 1, 300)]));
  Diagnostics(R, J, Srv, EnSub + '\Sub\UTrabajoSub.pas');
  Check('A2 la copia vieja junto a la propia unidad: 0 errores (ROJO antes)', (J['errors'].Num = 0) and
    not R.Contains('E2003'), Dice([J['errors'].Txt, Junta(Codigos(J)), Copy(R, 1, 300)]));
  Diagnostics(R, J, Srv, Limpio + '\Sub\UTrabajoSub.pas');
  Check('C1 sin copia vieja: 0 errores, su W1036 y su H2077 (del sintetico) y el proyecto de verdad',
    (J['errors'].Num = 0) and R.Contains('W1036') and R.Contains('H2077') and J['project'].Trae('PLimpio.dproj'),
    Dice([J['errors'].Txt, J['warnings'].Txt, J['hints'].Txt, J['project'].Txt, Copy(R, 1, 300)]));
  Guarda(Limpio + '\Sub\UTrabajoSub.pas', Usa('UTrabajoSub', ' + NoExiste'));
  Diagnostics(R, J, Srv, Limpio + '\Sub\UTrabajoSub.pas');
  Check('C2 un error de verdad en la unidad de debajo: se dice (E2003)', (J['errors'].Num(0) >= 1) and
    MatchStr('E2003', Codigos(J)) and R.Contains('NoExiste'), Dice([Junta(Codigos(J)), Copy(R, 1, 400)]));
  Guarda(Limpio + '\Sub\UTrabajoSub.pas', Usa('UTrabajoSub'));
  Diagnostics(R, J, Srv, Junto + '\URaizUsaSub.pas');
  Check('C3 la unidad de la raiz, con la copia vieja junto al proyecto: 0 errores', J['errors'].Num = 0,
    Dice([Junta(Codigos(J)), Copy(R, 1, 300)]));
  // C4: la usada se rompe en su interface, con los motores de PLimpio ya calientes (C1, C2)
  Guarda(Limpio + '\Sub2\UProvSub.pas', StringReplace(PROV, 'function Nuevo: Integer;'#13#10#13#10'implementation',
    'function Nuevo: Integer;'#13#10'function Rota: TTipoQueNoExiste;'#13#10#13#10'implementation', []));
  var R1: string;
  var J1: TJson;
  Diagnostics(R1, J1, Srv, Limpio + '\Sub\UTrabajoSub.pas');
  var R2: string;
  var J2: TJson;
  Diagnostics(R2, J2, Srv, Limpio + '\URaizUsaSub.pas');
  Check('C4 la usada rota: la de debajo Y la de la raiz traen su E2250 la primera vez (motores aparte)',
    MatchStr('E2250', Codigos(J1)) and MatchStr('E2250', Codigos(J2)),
    Dice([Junta(Codigos(J1)), Junta(Codigos(J2)), Copy(R1, 1, 200), Copy(R2, 1, 200)]));
  var Sub := EnSub + '\Sub';
  Check('C5 nada nuestro en la carpeta de la unidad, ni __delphi-lint en las respuestas',
    Iguales(Nombres(Sub), ['UProvSub.pas', 'UTrabajoSub.pas']) and not (R + R1 + R2).Contains(ProyectoDeLint),
    Junta(Nombres(Sub)));
  var T := Llama('delphi_delete', ['path', Sub], 120);
  Check('C5 ...y la carpeta se borra despues de los dos lints (ningun motor se queda con ella)', not Fallo(T) and
    not Existe(Sub), Copy(T, 1, 300));
end;

initialization
  Apunta('e2250_subcarpeta_130', 'E2250 caso A: los errores de una unidad de debajo, con los ajustes reales 1.30',
    TE2250Subcarpeta130);

end.
