unit Bat.ClavesRuta1231;

{ V82 de la 1.23.1: la clave de "ya visto" de una ruta, por el pliegue del disco.

  Los recorredores de Lsp.Guard (WalkFiles, CopiaArbol, EnlaceAjenoEn) guardaban
  las rutas reales ya recorridas en un TStringList ordenado y sin mayusculas, que
  compara con AnsiCompareText: el locale da por IGUALES 22 pares de nombres que
  NTFS separa (medido el 27-oct-2026 contra CompareStringOrdinal): ss y la eszett,
  k y el signo Kelvin. Con dos enlaces a dos carpetas asi, el recorrido se saltaba
  la segunda EN SILENCIO: delphi_list y delphi_search no la veian, y delphi_move
  copy=true contestaba COPIED sin copiarla. Ahora la clave es ClaveDeRuta (Lsp.Rutas:
  las mayusculas invariantes, que juntan lo que junta el disco) comparada exacta.

    R1 list por cuatro enlaces (a ss, eszett, k y Kelvin): los cuatro ficheros
       (ROJO contra 1.23.x: faltaban los de la eszett y Kelvin)
    R2 ...search entra en los cuatro (ROJO contra 1.23.x)
    R3 ...y copy=true los copia los cuatro (ROJO contra 1.23.x: COPIED sin dos)
    C1 control: NTFS tiene las cuatro carpetas a la vez (son cuatro entradas)
    C2 control: un enlace dos veces a la MISMA carpeta se recorre una vez (el
       corte de ciclos sigue: la clave junta lo que el disco junta)

  De tests\python\test_claves_ruta_1231.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, Bat.Arnes, Bat.Prueba;

type
  TClavesRuta1231 = class(TPrueba)
  strict private
    Todos_: TArray<string>;
    function Nombrados(const R: string): TArray<string>;
  public
    procedure Mide; override;
  end;

{ El enlace, la carpeta y el fichero de cada una. }
const
  PARES: TArray<TArray<string>> = [['j1', 'ss', 'EnSs.pas'], ['j2', 'ß', 'EnEszett.pas'], ['j3', 'k', 'EnK.pas'], ['j4', #$212A, 'EnKelvin.pas']];

function TClavesRuta1231.Nombrados(const R: string): TArray<string>;
begin
  Result := LosQue(Todos_, function(const N: string): Boolean
begin
  Result := R.Contains(N);
end);
end;

procedure TClavesRuta1231.Mide;
begin
  var Real_ := Jaula + '\real';
  var Paseo := Jaula + '\paseo';
  Todos_ := nil;
  for var Par in PARES do
    Todos_ := Todos_ + [Par[2]];
  Todos_ := Ordena(Todos_);
  CreaCarpeta(Paseo);
  var Filas1: TArray<TArray<string>> := [
    ['j1', 'ss', 'EnSs.pas'],
    ['j2', 'ß', 'EnEszett.pas'],
    ['j3', 'k', 'EnK.pas'],
    ['j4', 'K', 'EnKelvin.pas']];
  for var Fila in Filas1 do
  begin
    var J := Fila[0];
    var D := Fila[1];
    var F := Fila[2];
    CreaCarpeta(Real_ + '\' + D);
    Escribe(Real_ + '\' + D + '\' + F, Crlf(Format('unit %s;'#10'interface'#10'implementation'#10'end.'#10,
      [F.Substring(0, Length(F) - 4)])));
    Junction(Paseo + '\' + J, Real_ + '\' + D);
  end;
  Arranca;
  Check('C1 control: NTFS tiene las cuatro carpetas a la vez',
    Iguales(Nombres(Real_), Ordena([PARES[0][1], PARES[1][1], PARES[2][1], PARES[3][1]])), Junta(Nombres(Real_)));
  var R := Llama('delphi_list', ['root', Paseo]);
  Check('R1 list por enlaces a ss, eszett, k y Kelvin: los cuatro ficheros (ROJO contra 1.23.x)', Iguales(Nombrados(R), Todos_),
    Dice([Junta(Nombrados(R)), Copy(R, 1, 400)]));
  R := Llama('delphi_search', ['root', Paseo, 'query', 'implementation']);
  Check('R2 ...search entra en los cuatro (ROJO contra 1.23.x)', Iguales(Nombrados(R), Todos_), Dice([Junta(Nombrados(R)), Copy(R, 1, 400)]));
  var Copia := Jaula + '\copia';
  R := Llama('delphi_move', ['path', Paseo, 'dest', Copia, 'copy', True]);
  var Copiados: TArray<string> := nil;
  for var Par in PARES do
    if TFile.Exists(Copia + '\' + Par[0] + '\' + Par[2]) then
      Copiados := Copiados + [Par[2]];
  Copiados := Ordena(Copiados);
  Check('R3 ...y copy=true los copia los cuatro (ROJO contra 1.23.x: COPIED sin dos)', not Fallo(R) and Iguales(Copiados, Todos_),
    Dice([Junta(Copiados), Copy(R, 1, 300)]));
  // el corte de ciclos sigue: dos enlaces a la MISMA carpeta, una sola vez
  var Doble := Jaula + '\doble';
  CreaCarpeta(Doble);
  Junction(Doble + '\a', Real_ + '\ss');
  Junction(Doble + '\b', Real_ + '\SS');
  R := Llama('delphi_list', ['root', Doble]);
  Check('C2 control: dos enlaces a la misma carpeta (ss y SS) se recorren una vez', Veces('EnSs.pas', R) = 1, Copy(R, 1, 400));
end;

initialization
  Apunta('claves_ruta_1231', 'la clave de una ruta, por el pliegue del disco 1.23.1 (V82)', TClavesRuta1231);

end.
