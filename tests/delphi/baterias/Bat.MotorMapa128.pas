unit Bat.MotorMapa128;

{ El motor de un proyecto ve el in '...' de su fuente principal como esta AHORA (C32 de la 1.28).

  DelphiLSP fija a que fichero va cada unidad del proyecto al CARGARLO y no lo vuelve a mirar: medido con
  el motor a pelo el 5-nov (sonda_c32): ni los mismos ajustes otra vez, ni unos que cambian, ni
  didChangeWatchedFiles del .dpr, ni el .dpr abierto como documento; solo un motor nuevo. Tras un
  remove-unit/add-unit que lleva una unidad a otro fichero, definition, references y el juez de rename
  contestaban con el mapa viejo. El servidor rehace el motor de un proyecto cuyo mapa cambio.

    M1 Tres lista UCalc in '..\UCalc.pas': definition del UCalc del uses de su UUsa = la del padre
    M2 remove-unit + add-unit de la copia de su carpeta: definition = la copia (ROJA contra la 1.27.1: la
       del padre, la vista vieja)
    M3 ...y el log del servidor dice que rehizo el motor por eso, una vez
    M4 un cambio del .dpr que no toca el mapa (un comentario) no rehace el motor: la misma respuesta y
       ninguna linea mas en el log

  De tests\python\test_motor_mapa_128.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba;

{$TEXTBLOCK LF}

const
  CALC = '''
    unit UCalc;

    interface

    function Doble(X: Integer): Integer;

    implementation

    function Doble(X: Integer): Integer;
    begin
      Result := X * %d;
    end;

    end.

    ''';
  USA = '''
    unit UUsa;

    interface

    implementation

    uses
      UCalc;

    end.

    ''';

type
  TMotorMapa128 = class(TPrueba)
  strict private
    LOGS: string;
    PASUSA: string;
    function Donde: string;
    function Rehechos(Minimo: Integer = 0; Segundos_: Integer = 8): TArray<string>;
  public
    procedure Mide; override;
  end;

{ A que UCalc lleva el del uses de UUsa: 'tres' (la copia), 'padre' o lo que conteste. }
function TMotorMapa128.Donde: string;
begin
  var J := TJson.De('{}');
  // el motor recien nacido contesta null mientras indexa
  for var X := 0 to 3 do
  begin
    J := TJson.De(Llama('delphi_definition', ['path', PASUSA, 'line', 7, 'character', 3], 300));
    if J['path'].Algo then
      Break;
    Sleep(2000);
  end;
  var P := J['path'].Txt.ToLower;
  if P.EndsWith('\tres\ucalc.pas') then
    Result := 'tres'
  else
    if P.EndsWith('\h\ucalc.pas') then
      Result := 'padre'
    else
      Result := Copy(J.Txt, 1, 300);
end;

{ Las lineas del log que dicen que un motor se rehizo porque cambio el in '...' (se vuelca cada medio segundo: se esperan hasta ese tope las que tiene que haber). }
function TMotorMapa128.Rehechos(Minimo: Integer = 0; Segundos_: Integer = 8): TArray<string>;
var
  R: TArray<string>;
begin
  var T0 := Segundos;
  while True do
  begin
    R := LosQue(Lineas(RegistroDelServidor(LOGS)), function(const L: string): Boolean
      begin
        Result := L.Contains('lsp: ENGINE') and L.Contains('by in');
      end);
    if (Length(R) >= Minimo) or (Segundos - T0 > Segundos_) then
      Exit(R);
    Sleep(500);
  end;
end;

procedure TMotorMapa128.Mide;
begin
  var Srvdir := Base + '\srv';
  LOGS := Srvdir + '\logs';
  Arranca([], 300);
  // UCalc en la linea 7
  var H := Jaula + '\h';
  Llama('delphi_create', ['kind', 'unit', 'name', 'UCalc', 'dir', H, 'content', Format(CALC, [2])]);
  var Tres := H + '\Tres';
  Llama('delphi_create', ['kind', 'project-console', 'name', 'Tres', 'dir', Tres]);
  var Dproj := Tres + '\Tres.dproj';
  var DPR := Tres + '\Tres.dpr';
  Llama('delphi_create', ['kind', 'unit', 'name', 'UCalc', 'dir', Tres, 'content', Format(CALC, [3])]);
  Llama('delphi_create', ['kind', 'unit', 'name', 'UUsa', 'project', Dproj, 'content', USA]);
  PASUSA := Tres + '\UUsa.pas';
  Llama('delphi_config', ['command', 'add-unit', 'project', Dproj, 'path', H + '\UCalc.pas']);
  Check('M1 Tres lista la UCalc del padre: definition del uses la da', Donde = 'padre', Donde);
  Llama('delphi_config', ['command', 'remove-unit', 'project', Dproj, 'path', '..\UCalc.pas']);
  Llama('delphi_config', ['command', 'add-unit', 'project', Dproj, 'path', Tres + '\UCalc.pas']);
  var D := Donde;
  Check('M2 tras remove-unit + add-unit de la copia de su carpeta, definition da la copia (el mapa de AHORA)', D = 'tres',
    Dice([D, TextoUtf8(DPR)]));
  var R := Rehechos(1);
  Check('M3 el log dice que el motor se rehizo porque cambio el in, una vez', Length(R) = 1, Junta(R));
  var ElTexto := Lineas(TextoUtf8(DPR));
  Llama('delphi_edit', ['path', DPR, 'old', ElTexto[0], 'new', ElTexto[0] + #10'// sin tocar el mapa']);
  D := Donde;
  R := Rehechos(2, 4);
  Check('M4 un cambio del .dpr que no toca el mapa no rehace el motor: la misma respuesta, ninguna linea mas',
    TextoUtf8(DPR).Contains('// sin tocar el mapa') and (D = 'tres') and (Length(R) = 1), Dice([D, Junta(R)]));
end;

initialization
  Apunta('motor_mapa_128', 'el motor ve el in de su fuente principal como esta ahora 1.28 (C32)', TMotorMapa128);

end.
