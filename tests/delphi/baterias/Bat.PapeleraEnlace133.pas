unit Bat.PapeleraEnlace133;

{ J1 de los revisores de la 1.33: la copia del dia pregunta por su destino ENTERO, no solo por su carpeta.

  BackupFile (Lsp.Papelera) preguntaba a la puerta de escribir por la carpeta del dia y copiaba por el NOMBRE del
  fichero; TrashPathFor preguntaba por las dos. Medido el 10-dic-2026 (sonda en el scratchpad): CopyFileW sin
  sobrescribir NO sigue un enlace colgante (error 80, la victima no se crea): el agujero que proponia el revisor no
  existe. Pero un enlace en el sitio de la copia hacia un fichero de fuera que SI existe daba "ya existia" y la edicion
  seguia sin copia de seguridad. Ahora las dos preguntan por DestinoDePapeleraDenegado: su carpeta y el mismo, por la
  ruta real.

    E1 un enlace en el sitio de la copia del dia hacia un fichero de FUERA que existe: la edicion se niega, el fuente
       y la victima quedan como estaban (ROJO contra el build de las 14:12: "ya existia" y editaba sin copia)
    E2 el mismo enlace colgante (su destino no existe): se niega igual y la victima no se crea
    C1 control: sin enlace, la edicion se hace y deja su copia del dia

  De tests\python\test_papelera_enlace_133.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TPapeleraEnlace133 = class(TPrueba)
  strict private
    U: string;
    function Edita: string;
  public
    procedure Mide; override;
  end;

function TPapeleraEnlace133.Edita: string;
begin
  Result := Llama('delphi_edit', ['path', U, 'old', 'const A = 1;', 'new', 'const A = 2;']);
end;

procedure TPapeleraEnlace133.Mide;
begin
  var Fuera := Base + '\fuera';
  CreaCarpeta(Fuera);
  Arranca([], 120);
  U := Jaula + '\U133.pas';
  var DIA := Jaula + '\' + PAPELERA + '\' + FormatDateTime('yyyymmdd', Date);
  var Copia := DIA + '\U133.pas';
  var Victima := Fuera + '\x.txt';
  var Fuente := 'unit U133;'#13#10'interface'#13#10'const A = 1;'#13#10'implementation'#13#10'end.'#13#10;
  try
    // E1: el enlace hacia un fichero de fuera que existe
    EscribeCrudo(U, Fuente);
    EscribeCrudo(Victima, 'de otro'#13#10);
    CreaCarpeta(DIA);
    Exige(Symlink(Copia, Victima), 'el enlace simbolico');
    Check('E1 fixture: el enlace de la copia del dia apunta a la victima', EsEnlace(Copia), Copia);
    var R := Edita;
    Check('E1 enlace a un fichero de fuera en el sitio de la copia: se niega, fuente y victima como estaban (ROJO ' +
        'contra el build de las 14:12)', Abre(R, SR_JAIL_LINK_FMT) and (Crudo(U) = Fuente) and
      (Crudo(Victima) = 'de otro'#13#10), Copy(R, 1, 400));
    // E2: colgante (cada caso desde el mismo fuente: contra un build sin el arreglo, E1 lo cambia)
    EscribeCrudo(U, Fuente);
    Borra(Copia);
    Borra(Victima);
    Exige(Symlink(Copia, Victima), 'el enlace simbolico');
    R := Edita;
    Check('E2 el mismo enlace colgante: se niega y la victima no se crea', Abre(R, SR_JAIL_LINK_FMT) and
      (Crudo(U) = Fuente) and not Existe(Victima), Copy(R, 1, 400));
    Borra(Copia);
    // C1: sin enlace
    EscribeCrudo(U, Fuente);
    R := Edita;
    Check('C1 control: sin enlace, la edicion se hace y deja su copia del dia', not Fallo(R) and
      Crudo(U).Contains('const A = 2;') and TFile.Exists(Copia) and (Crudo(Copia) = Fuente), Copy(R, 1, 400));
  finally
    Cierra(Srv);
    if EsEnlace(Copia) then
      Borra(Copia);
  end;
  Check('fin: nada creado fuera salvo lo de la bateria', Nombres(Fuera) = nil, Junta(Nombres(Fuera)));
end;

initialization
  Apunta('papelera_enlace_133', 'la copia del dia pregunta por su destino entero (J1, 1.33)', TPapeleraEnlace133);

end.
