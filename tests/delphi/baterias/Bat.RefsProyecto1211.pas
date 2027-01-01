unit Bat.RefsProyecto1211;

{ delphi_references y delphi_rename_symbol nombran el PROYECTO cuyos ajustes
  uso el motor (1.21.1). Decian el alcance (scope) y no de quien era: con dos
  copias del mismo proyecto en el workspace - lo normal - el agente no sabia
  con cual se habian buscado los usos. diagnostics ya lo decia (H7 de la
  1.19.1); los tres lo leen ahora por UN sitio (ProyectoDeLosAjustes).

    P1 references en el original: project = su .dproj
    P2 references en una COPIA al lado: project = el .dproj de la copia
    P3 rename_symbol preview en la copia: el mismo project
    P4 diagnostics en la copia sigue diciendo el de la copia (control: verde
       tambien contra 1.21.0)

  P1-P3 son ROJAS contra 1.21.0 (pasar su exe como argumento).

  De tests\python\test_refs_proyecto_1211.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TRefsProyecto1211 = class(TPrueba)
  strict private
    function Proyecto(const R: string): string;
    function EsUno(const P: string; const Dproj: string): Boolean;
  public
    procedure Mide; override;
  end;

{ El project de una respuesta, en su forma real y larga ('' si no lo trae). }
function TRefsProyecto1211.Proyecto(const R: string): string;
begin
  var P := TJson.De(R)['project'];
  if P.Algo then
    Result := Larga(RutaReal(P.Txt)).ToLower
  else
    Result := '';
end;

function TRefsProyecto1211.EsUno(const P: string; const Dproj: string): Boolean;
begin
  Result := (P = Larga(Dproj).ToLower);
end;

procedure TRefsProyecto1211.Mide;
begin
  var A := Jaula + '\lib_1_0';
  var B := Jaula + '\lib_2_0';
  Arranca([], 600);
  var R := Llama('delphi_create', ['kind', 'project-console', 'name', 'Lib', 'dir', A]);
  Check('preparacion: consola Lib', Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 200));
  var Ucalc := A + '\UCalc.pas';
  Escribe(Ucalc, Crlf('''
    unit UCalc;

    interface

    type
      TCalc = class
      public
        function Doble(A: Integer): Integer;
      end;

    implementation

    function TCalc.Doble(A: Integer): Integer;
    begin
        Result := A * 2;
    end;

    end.

    '''));
  R := Llama('delphi_config', ['project', A + '\Lib.dproj', 'command', 'add-unit', 'path', Ucalc]);
  Check('preparacion: UCalc en el proyecto', not Fallo(R), Copy(R, 1, 200));
  TDirectory.Copy(A, B);
  var UcalcB := B + '\UCalc.pas';
  // dentro de Doble, en su declaracion (0-based: linea 7; la palabra empieza en la 13)
  var POS := Dic(['line', 7, 'character', 14]);
  R := Llama('delphi_references', Con(POS, ['path', Ucalc]), 600);
  Check('P1 references en el original nombra su proyecto', EsUno(Proyecto(R), A + '\Lib.dproj'),
    Dice([Proyecto(R), Copy(R, 1, 300)]));
  R := Llama('delphi_references', Con(POS, ['path', UcalcB]), 600);
  Check('P2 references en la copia nombra el proyecto de la copia', EsUno(Proyecto(R), B + '\Lib.dproj'),
    Dice([Proyecto(R), Copy(R, 1, 300)]));
  R := Llama('delphi_rename_symbol', Con(POS, ['path', UcalcB, 'newname', 'Triple']), 600);
  Check('P3 rename preview en la copia: el mismo proyecto', EsUno(Proyecto(R), B + '\Lib.dproj'),
    Dice([Proyecto(R), Copy(R, 1, 300)]));
  Check('P3b ...y es un preview: la copia no cambia', TextoUtf8(UcalcB).Contains('Doble'));
  R := Llama('delphi_diagnostics', ['path', UcalcB], 600);
  Check('P4 diagnostics en la copia sigue diciendo el de la copia (control)', EsUno(Proyecto(R), B + '\Lib.dproj'),
    Dice([Proyecto(R), Copy(R, 1, 300)]));
end;

initialization
  Apunta('refs_proyecto_1211', 'refs proyecto 1.21.1', TRefsProyecto1211);

end.
