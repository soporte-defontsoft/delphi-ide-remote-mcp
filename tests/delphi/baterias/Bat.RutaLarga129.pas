unit Bat.RutaLarga129;

{ Una ruta mas larga de lo que Windows abre a este servidor se dice, no "no existe" (A24 de la 1.29).

  Medido el 8-nov-2026: la maquina tiene LongPathsEnabled=1 (python escribe esas
  rutas) y el exe del servidor no declara longPathAware. Hasta 259 caracteres lee;
  desde 260 cada tool contestaba "does not exist" (LSP-011 delphi_read, SYS-012 el
  lint) con el fichero en el disco. Ahora lo dice la puerta de la llamada, sobre lo
  que nombra el agente (GUARD-046).

    L1 (guarda) 259 caracteres: delphi_read lo lee
    L2 260: delphi_read dice GUARD-046 (ROJO hasta la 1.29: LSP-011 "does not exist")
    L3 270: el lint de un .dfm dice GUARD-046 (ROJO hasta la 1.29: SYS-012)
    L4 270: una escritura tambien (delphi_textedit create), sin crear nada
    L5 (guarda) 240: una escritura sigue diciendo GUARD-028, su tope de siempre
    L6 (guarda) delphi_list de la carpeta del fichero de 260 (la carpeta es mas corta)
       contesta como antes: no es una ruta que el agente nombre

  De tests\python\test_ruta_larga_129.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TRutaLarga129 = class(TPrueba)
  strict private
    function RutaDe(N: Integer; const Nombre: string): string;
    procedure Planta(const P: string; const Datos: string);
  public
    procedure Mide; override;
  end;

{ Una ruta de n caracteres exactos que acaba en nombre, bajo la jaula. }
function TRutaLarga129.RutaDe(N: Integer; const Nombre: string): string;
begin
  var Pref := Jaula + '\' + Format('d%d_', [N]);
  var D := Pref + StringOfChar('x', ((N - Length(Pref)) - Length(Nombre)) - 1);
  var P := D + '\' + Nombre;
  Exige(Length(P) = N, Dice([Length(P), N]));
  Result := P;
end;

procedure TRutaLarga129.Planta(const P: string; const Datos: string);
begin
  CreaCarpeta(ExtractFileDir(P));
  EscribeCrudo(P, Datos);
end;

procedure TRutaLarga129.Mide;
begin
  // en su forma LARGA: la que mide el servidor (alarga lo que nombra el agente), y la del %TEMP% en 8.3 tiene un caracter
  // menos (la carpeta del usuario va en su nombre corto): la de "259" medía 260
  Jaula := Larga(Jaula);
  var Unit_ := 'unit U;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10;
  var P259 := RutaDe(259, 'U.pas');
  var P260 := RutaDe(260, 'U.pas');
  var P270 := RutaDe(270, 'F.dfm');
  Planta(P259, Unit_);
  Planta(P260, Unit_);
  Planta(P270, 'object Form1: TForm1'#13#10'  Caption = ''x'''#13#10'end'#13#10);
  var N270 := RutaDe(270, 'N.txt');
  var N240 := RutaDe(240, 'N.txt');
  CreaCarpeta(ExtractFileDir(N270));
  CreaCarpeta(ExtractFileDir(N240));
  Arranca([], 120);
  var R := Llama('delphi_read', ['path', P259]);
  Check('L1 (guarda) 259 caracteres: delphi_read lo lee', R.StartsWith('[READ-005') and R.Contains('unit U;'), Copy(R, 1, 160));
  R := Llama('delphi_read', ['path', P260]);
  Check('L2 260: delphi_read dice que Windows no la abre (GUARD-046)', Rechazado(R) and
    Es(R, SR_GUARD_RUTA_QUE_WINDOWS_NO_ABRE_FMT), Copy(R, 1, 200));
  R := Llama('delphi_designer', ['command', 'lint', 'path', P270]);
  Check('L3 270: el lint de un .dfm tambien (GUARD-046)', Rechazado(R) and Es(R, SR_GUARD_RUTA_QUE_WINDOWS_NO_ABRE_FMT),
    Copy(R, 1, 200));
  R := Llama('delphi_textedit', ['path', N270, 'create', True, 'content', 'hola'#13#10]);
  Check('L4 270: una escritura tambien, y no crea nada', Rechazado(R) and Es(R, SR_GUARD_RUTA_QUE_WINDOWS_NO_ABRE_FMT) and
    not Existe(N270), Copy(R, 1, 200));
  R := Llama('delphi_textedit', ['path', N240, 'create', True, 'content', 'hola'#13#10]);
  Check('L5 (guarda) 240: una escritura sigue diciendo GUARD-028', Rechazado(R) and Es(R, SR_GUARD_RUTA_LARGA_FMT) and
    not Existe(N240), Copy(R, 1, 200));
  R := Llama('delphi_list', ['path', ExtractFileDir(P260)]);
  Check('L6 (guarda) delphi_list de la carpeta del de 260 contesta, no niega', not Fallo(R) and (TJson.De(R)['total'].Num = 1),
    Copy(R, 1, 200));
  Writeln('L6 dijo: ' + Copy(R, 1, 300).Replace(#10, ' '));
end;

initialization
  Apunta('ruta_larga_129', 'una ruta que Windows no abre se dice, A24 de la 1.29', TRutaLarga129);

end.
