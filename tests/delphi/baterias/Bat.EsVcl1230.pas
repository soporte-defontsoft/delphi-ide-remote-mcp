unit Bat.EsVcl1230;

{ A13 de la 1.23: de que marco es un designer lo dice EsDesignerFmx (un .fmx, o
  un .dfm cuya unidad lleva el CLASSGROUP de FMX: un modulo de datos de un
  proyecto FMX vive en un .dfm, como lo escribe el IDE). layout lo preguntaba por
  la extension: un .dfm de FMX se media con la tabla de la VCL.

    V1 layout de un .dfm de FMX (CLASSGROUP 'FMX.Controls.TControl'): DSGN de
       "layout no mide FMX", no una medida de la VCL (ROJO hasta la 1.23)
    V2 (guarda) el mismo modulo sin CLASSGROUP es de la VCL: layout lo mide

  De tests\python\test_es_vcl_1230.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  PAS = 'unit {u};'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  System.SysUtils, ' +
      'System.Classes;'#13#10#13#10'type'#13#10'  T{n} = class(TDataModule)'#13#10'  private'#13#10'  public'#13#10'  ' +
      'end;'#13#10#13#10'var'#13#10'  {n}: T{n};'#13#10#13#10'implementation'#13#10#13#10'{grupo}{{$R ' +
      '*.dfm}}'#13#10#13#10'end.'#13#10;
  DFM = 'object {n}: T{n}'#13#10'  Height = 150'#13#10'  Width = 215'#13#10'end'#13#10;

type
  TEsVcl1230 = class(TPrueba)
  strict private
    function Modulo(const Unidad: string; const Nombre: string; Fmx: Boolean): string;
  public
    procedure Mide; override;
  end;

function TEsVcl1230.Modulo(const Unidad: string; const Nombre: string; Fmx: Boolean): string;
begin
  var Grupo := IfThen(Fmx, '{%CLASSGROUP ''FMX.Controls.TControl''}'#13#10#13#10, '');
  EscribeCrudo(Jaula + '\' + Unidad + '.pas', #$EF#$BB#$BF + AUtf8(Rellena(PAS, ['u', Unidad, 'n', Nombre, 'grupo', Grupo])));
  var Ruta := Jaula + '\' + Unidad + '.dfm';
  Escribe(Ruta, Rellena(DFM, ['n', Nombre]));
  Result := Ruta;
end;

procedure TEsVcl1230.Mide;
begin
  Arranca([], 300);
  var Fmx := Modulo('UDatosFmx', 'DatosFmx', True);
  var Vcl := Modulo('UDatosVcl', 'DatosVcl', False);
  var R := Llama('delphi_designer', ['command', 'layout', 'path', Fmx], 120);
  Check('V1 layout de un .dfm de FMX (CLASSGROUP de FMX): lo que dice FMX, no una medida de la VCL; sin renderizador, ' +
      'DSGN-027', Es(R, SR_DESIGNER_LAYOUT_FMX_FMT), Copy(R, 1, 300));
  R := Llama('delphi_designer', ['command', 'layout', 'path', Vcl], 120);
  // "lo mide" se mira: una medida sin error, con su veredicto (clean); solo las dos ausencias dejaban pasar un INTERNAL o
  // cualquier otra negativa (revisor de baterias de la 1.27)
  Check('V2 (guarda) el mismo modulo sin CLASSGROUP es de la VCL: layout lo mide', not Fallo(R) and
    TJson.De(R).Trae('clean') and not Es(R, SR_DESIGNER_LAYOUT_FMX_FMT) and not Es(R, SR_DESIGNER_NOT_FORM), Copy(R, 1, 300));
end;

initialization
  Apunta('es_vcl_1230', 'de que marco es un designer, A13 de la 1.23', TEsVcl1230);

end.
