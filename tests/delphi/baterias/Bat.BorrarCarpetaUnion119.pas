unit Bat.BorrarCarpetaUnion119;

{ delphi_delete de una CARPETA con una junction dentro (2h de la 1.18.4): una
  GUARDA. Al borrar una carpeta, las units de dentro se quitan de sus proyectos
  (los de fuera de la carpeta), y esa lista se hace con GetFiles(soAllDirectories),
  que CRUZA una junction. La teoria era que una union dentro de la carpeta a una
  carpeta hermana con una unit haria que la unit se quitara de su proyecto sin
  borrarse (la union se quita como enlace; lo de detras no se toca). MEDIDO el
  14-oct-2026 contra df060cc: NO pasa, el .dpr sigue listando la unit. El codigo
  no se toca sin una causa medida; esta bateria vigila que siga asi.

    B1 la unit detras de la union sigue en el disco y la union se fue
    B2 la nota del borrado (FILE-046, lo que referencia a lo borrado) no nombra la unit: el
       recorrido no cruzo la union. Era "el .dpr sigue listandola", que desde V19 (delete no
       toca el .dpr) no podia fallar (revisor de baterias de la 1.27)

  De tests\python\test_borrar_carpeta_union_119.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TBorrarCarpetaUnion119 = class(TPrueba)
  strict private
    Proy: string;
    function DprLista(const Unidad: string): Boolean;
  public
    procedure Mide; override;
  end;

function TBorrarCarpetaUnion119.DprLista(const Unidad: string): Boolean;
begin
  Result := TextoUtf8(Proy + '\P.dpr').Contains(Unidad);
end;

procedure TBorrarCarpetaUnion119.Mide;
begin
  var LIB := Jaula + '\Lib';
  Proy := Jaula + '\P';
  var TMP := Jaula + '\Tmp';
  for var D in [LIB, Proy, TMP] do
    CreaCarpeta(D);
  Arranca([], 180);
  var R := Llama('delphi_create', ['kind', 'project-console', 'dir', Proy, 'name', 'P'], 120);
  Check('fixture proyecto P', not Fallo(R), Copy(R, 1, 200));
  var U := LIB + '\ULib.pas';
  EscribeCrudo(U, #$EF#$BB#$BF + AUtf8(Crlf('''
    unit ULib;
    interface
    procedure Saludo;
    implementation
    procedure Saludo; begin end;
    end.

    ''')));
  R := Llama('delphi_config', ['command', 'add-unit', 'project', Proy + '\P.dproj', 'path', U]);
  Check('fixture ULib registrada en P', not Fallo(R) and DprLista('ULib'), Copy(R, 1, 200));
  var Enlace := TMP + '\enlace';
  Check('fixture junction Tmp\enlace -> Lib', Junction(Enlace, LIB));
  R := Llama('delphi_delete', ['path', TMP]);
  Check('delete de Tmp va', not Fallo(R), Copy(R, 1, 300));
  Check('B1 la unit detras de la union sigue en el disco y la union se fue', TFile.Exists(U) and not EstaElNombre(Enlace),
    Dice([TFile.Exists(U), EstaElNombre(Enlace)]));
  Check('B2 la nota del borrado no nombra ULib: el recorrido no cruzo la union (y el .dpr sigue igual)',
    not (Es(R, SN_REFERENCIAS_A_LO_BORRADO_FMT) and R.Contains('ULib')) and DprLista('ULib'), Copy(R, 1, 300));
end;

initialization
  Apunta('borrar_carpeta_union_119', 'borrar carpeta con union 1.19.0', TBorrarCarpetaUnion119);

end.
