unit Bat.VistasUnidadJaulaV165;

{ V165 (1.23.1): a unit's "view" (VistasDeUnidad, V122) is a bare name, not a
  path.

  A ($R *.<X>.fmx) directive declares a companion form. VistasDeUnidad composed
  Base + '.' + Resto with Resto taken from the directive text, and a Resto with
  path separators ('*.\..\..\fuera\x.fmx') built a path OUTSIDE the unit's
  folder. The consumers (AvisosDelPar on delete/move, InspectUnit, Patch,
  DesignerBinding, Config) then TFile.Exists it and name it: an oracle of
  existence for a .fmx outside the jail. Now a view is kept only when
  ExtractFileName(Resto) = Resto (a bare name, no separators, no '..').

  The unit root (X:\) is OUTSIDE the jail (X:\proj) and INSIDE the battery
  folder: a subst unit over a temp folder, so nothing is written outside it.

    V1 a .pas with ($R *.\..\..\Evil.fmx) and Evil.fmx planted OUTSIDE the
       jail: delete it; the companion note does NOT name the outside .fmx (RED
       against 06f59ce: it names Evil.fmx, the path-traversed view)
    V2 (control) a legit ($R *.Windows.fmx) companion inside the jail is still
       named on delete
    V3 (V165b) the same traversal with '/' (($R *./../../Evil.fmx)): not named
       either. The first judge, ExtractFileName(Resto) = Resto, only splits on
       '\' and ':' on Windows, and '/' named Evil.fmx (RED against 13f78f3);
       the judge is Windows now (the composed view resolves in the unit's folder)

  De tests\python\test_vistas_unidad_jaula_v165.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TVistasUnidadJaulaV165 = class(TPrueba)
  strict private
    J: string;
    function Unidad(const Nombre: string; const Resto: string): string;
  public
    procedure Mide; override;
  end;

function TVistasUnidadJaulaV165.Unidad(const Nombre: string; const Resto: string): string;
begin
  var P := J + '\' + Nombre + '.pas';
  EscribeDos(P, Format('unit %s;'#13#10'interface'#13#10'implementation'#13#10'{$R *.%s}'#13#10'end.'#13#10, [Nombre, Resto]));
  Result := P;
end;

procedure TVistasUnidadJaulaV165.Mide;
begin
  var UNI := Base + '\unidad';
  CreaCarpeta(UNI);
  var X := MontaUnidad(UNI);
  // la jaula; X:\ (la raiz) queda FUERA
  J := X + '\proj';
  CreaCarpeta(J);
  // un .fmx FUERA de la jaula, al que apunta la travesia (X:\proj\UMain + .\..\..\ = X:\)
  EscribeDos(X + '\Evil.fmx', 'object Evil: TForm'#13#10'end'#13#10);
  Arranca(['DELPHI_MCP_ROOTS=' + J], 300);
  try
    // V1: la travesia a un .fmx de fuera
    var P1 := Unidad('UMain', '\..\..\Evil.fmx');
    var RLeido := Llama('delphi_delete', ['path', P1]);
    // sobre el borrado que OCURRIO (como V3): una negativa tampoco nombraba el .fmx (revisor de baterias de la 1.27)
    Check('V1 borrar un .pas con {$R *.\..\..\Evil.fmx}: el aviso de pareja NO nombra el .fmx de fuera',
      not RLeido.Contains('Evil') and not RLeido.Contains('Evil.fmx') and Abre(RLeido, SK_FILE_BORRADO_PAPELERA_FMT),
      Copy(RLeido, 1, 300));
    // V2 control: una vista legitima dentro de la jaula sigue avisandose V3 (V165b): la misma travesia con '/', que Windows
    // resuelve y ExtractFileName no veia
    var P3 := Unidad('UBarra', '/../../Evil.fmx');
    var R3 := Llama('delphi_delete', ['path', P3]);
    Check('V3 borrar un .pas con {$R *./../../Evil.fmx}: el aviso de pareja NO nombra el .fmx de fuera',
      not R3.Contains('Evil') and Abre(R3, SK_FILE_BORRADO_PAPELERA_FMT), Copy(R3, 1, 300));
    var P2 := Unidad('UOtra', 'Windows.fmx');
    EscribeDos(J + '\UOtra.Windows.fmx', 'object W: TForm'#13#10'end'#13#10);
    var R2 := Llama('delphi_delete', ['path', P2]);
    Check('V2 control: una vista legitima (UOtra.Windows.fmx) dentro de la jaula si se nombra al borrar',
      R2.Contains('UOtra.Windows.fmx'), Copy(R2, 1, 300));
  finally
    Cierra(Srv);
    DesmontaUnidad(X);
  end;
end;

initialization
  Apunta('vistas_unidad_jaula_v165', 'V165 vistas de unidad jail battery', TVistasUnidadJaulaV165);

end.
