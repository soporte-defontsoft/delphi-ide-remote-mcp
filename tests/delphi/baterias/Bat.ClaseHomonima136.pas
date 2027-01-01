unit Bat.ClaseHomonima136;

{ F24 de la auditoria externa de la 1.35 (GPT Astra 6.3), medido el 20-dic-2026: delphi_designer set ClassName
  decidia "ya lo era" por el NOMBRE CORTO. Con dos TColumn instaladas (la de FMX.Grid y la de TeeGrid,
  Tee.Grid.Columns), set ClassName=Tee.Grid.Columns.TColumn sobre un FMX.Grid.TColumn contestaba
  "[DSGN-259] Column1 is already a TColumn: nothing to change". Ahora se compara la identidad de las dos por la tabla.

  Necesita TeeGrid instalado (el "hecho X" de DSGN-056): sin el, la bateria lo dice y no mide. Y "sin el" lo dice
  info con DSGN-015 (la clase no esta en la tabla) o DSGN-218 (la unidad de delante no la declara): un timeout o un
  INTERNAL de info no son eso (D11 de la auditoria diferencial de la 1.36.0: cualquier fallo de info saltaba la
  bateria como "TeeGrid no esta instalado").

    H0b la rama de lo que contesta una maquina sin TeeGrid (DSGN-218: la unidad de delante no declara la clase, que
        esta en otra) contesta 218, medido con una clase que no depende de lo instalado (Zzz.NoExiste.TButton). Con
        TColumn la respuesta dependia de la tabla: 015 si se perdia la rama, 056 si la tabla trae la X de TColumn (K06
        de la auditoria diferencial de la 1.36.2; ROJO contra la 1.36.1)
    H0 info de Tee.Grid.Columns.TColumn contesta: la clase, o DSGN-015 / DSGN-218 y se salta
    H1 set ClassName=Tee.Grid.Columns.TColumn sobre un FMX.Grid.TColumn: el diagnostico de la instalacion (DSGN-268,
       o DSGN-276 si el form no dice cual de las dos es) y nada escrito (ROJO contra la 1.35.0: DSGN-259). Pedia solo
       "un fallo" y no DSGN-259: un timeout o un INTERNAL tambien pasaban (D11, medido por el auditor)
    H1b (D11) el juez de H1, el del salto y el de H2/H3 no aceptan un timeout, un INTERNAL ni un error que cite su
        etiqueta (H2/H3 aceptaban un INTERNAL que citara DSGN-259: K06 de la auditoria diferencial de la 1.36.2)
    H1c el juez del salto acepta DSGN-015 y DSGN-218, los del catalogo, y no DSGN-056 (la tabla con la X no es "no
        instalado"), y el de H2/H3 acepta DSGN-259 (K06)
    H2 (guarda) la misma, con su unidad delante (FMX.Grid.TColumn): sigue siendo "ya lo era", nada escrito
    H3 (guarda) sin unidad (TColumn): "ya lo era"

  De tests\python\test_clase_homonima_136.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TClaseHomonima136 = class(TPrueba)
  strict private
    FMX: string;
    PAS: string;
    function BytesDe: string;
    function NoInstalado(const I: string): Boolean;
    function YaLoEra(const R: string): Boolean;
    function DiagnosticoDeH1(const R: string): Boolean;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TClaseHomonima136.Ayudantes: TArray<string>;
begin
  Result := [CONVERSOR];
end;

function TClaseHomonima136.BytesDe: string;
begin
  Result := Crudo(FMX) + #0 + Crudo(PAS);
end;

{ La evidencia POSITIVA de que TeeGrid no esta: info CONTESTA que la clase no esta en la tabla - DSGN-015, o DSGN-218 (Tee.Grid.Columns no declara TColumn, que esta en FMX.Grid), que es lo que contesta una maquina sin TeeGrid: con solo DSGN-015, la bateria salia roja alli en vez de saltarse (H6 del revisor de la 1.36.2). }
function TClaseHomonima136.NoInstalado(const I: string): Boolean;
begin
  Result := Abre(I, SR_DESIGNER_CLASS_FMT) or Abre(I, SR_DESIGNER_CLASE_OTRA_UNIDAD_FMT);
end;

{ H2/H3: "ya lo era" ABRE la respuesta (DSGN-259); con mc.es valia un INTERNAL que lo citara (K06 de la auditoria diferencial de la 1.36.2). }
function TClaseHomonima136.YaLoEra(const R: string): Boolean;
begin
  Result := Abre(R, SN_DESIGNER_YA_ES_DE_CLASE_FMT);
end;

{ Lo que promete el CHANGELOG de la 1.36.0 (F24): DSGN-268, o DSGN-276 cuando el form no dice cual es. }
function TClaseHomonima136.DiagnosticoDeH1(const R: string): Boolean;
begin
  Result := Abre(R, SR_DESIGNER_CLASE_OTRA_LINEA_FMT) or Abre(R, SR_DESIGNER_CLASE_DEL_OBJETO_AMBIGUA_FMT);
end;

procedure TClaseHomonima136.Mide;
begin
  FMX := Jaula + '\Unit1.fmx';
  PAS := Jaula + '\Unit1.pas';
  Escribe(FMX, 'object Form1: TForm1'#13#10'  Left = 0'#13#10'  Top = 0'#13#10'  Caption = ''Form1'''#13#10'  ' +
      'ClientHeight = 480'#13#10'  ClientWidth = 640'#13#10'  FormFactor.Width = 320'#13#10'  FormFactor.Height = ' +
      '480'#13#10'  FormFactor.Devices = [Desktop]'#13#10'  DesignerMasterStyle = 0'#13#10'  object Grid1: ' +
      'TGrid'#13#10'    CanFocus = True'#13#10'    ClipChildren = True'#13#10'    Position.X = ' +
      '16.000000000000000000'#13#10'    Position.Y = 16.000000000000000000'#13#10'    Size.Width = ' +
      '400.000000000000000000'#13#10'    Size.Height = 200.000000000000000000'#13#10'    Size.PlatformDefault = ' +
      'False'#13#10'    TabOrder = 0'#13#10'    Viewport.Width = 396.000000000000000000'#13#10'    Viewport.Height = ' +
      '175.000000000000000000'#13#10'    object Column1: TColumn'#13#10'    end'#13#10'  end'#13#10'end'#13#10);
  Escribe(PAS, 'unit Unit1;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  System.SysUtils, System.Types, ' +
      'System.UITypes, System.Classes, System.Variants,'#13#10'  FMX.Types, FMX.Controls, FMX.Forms, FMX.Graphics, ' +
      'FMX.Dialogs, System.Rtti,'#13#10'  FMX.Grid.Style, FMX.Grid, FMX.ScrollBox, ' +
      'FMX.Controls.Presentation;'#13#10#13#10'type'#13#10'  TForm1 = class(TForm)'#13#10'    Grid1: TGrid;'#13#10'    ' +
      'Column1: TColumn;'#13#10'  private'#13#10'  public'#13#10'  end;'#13#10#13#10'var'#13#10'  Form1: ' +
      'TForm1;'#13#10#13#10'implementation'#13#10#13#10'{$R *.fmx}'#13#10#13#10'end.'#13#10);
  // ...ni otro error que CITE su etiqueta en el detalle: el diagnostico tiene que ABRIR la respuesta (E02 de la auditoria
  // diferencial de la 1.36.1; ROJO contra la 1.36.1, que lo buscaba en cualquier parte con mc.es)
  var Citan := Cada([SR_DESIGNER_CLASS_FMT, SR_DESIGNER_CLASE_OTRA_UNIDAD_FMT, SR_DESIGNER_CLASE_OTRA_LINEA_FMT,
    SR_DESIGNER_CLASE_DEL_OBJETO_AMBIGUA_FMT, SN_DESIGNER_YA_ES_DE_CLASE_FMT], function(N: string): string
begin
  Result := Format('[SYS-001 INTERNAL] detalle: [%s] citado', [Etiqueta(N)]);
end);
  Check('H1b (D11) el juez de H1, el del salto y el de H2/H3 no aceptan un timeout, un INTERNAL ni un error que cite su ' +
      'etiqueta (los casos del auditor de la 1.36.0, de la 1.36.1 y de la 1.36.2)',
    not Alguno(TArray<string>.Create('(timeout)', '[SYS-001 INTERNAL] Access violation at address 0000000000000000') + Citan,
    function(const X: string): Boolean
begin
  Result := DiagnosticoDeH1(X) or NoInstalado(X) or YaLoEra(X);
end), '');
  Check('H1c (K06) el juez del salto acepta DSGN-015 y DSGN-218 del catalogo y no DSGN-056 (la tabla con la X de una ' +
      'clase no es "no instalado"); el de H2/H3 acepta DSGN-259', NoInstalado(SR_DESIGNER_CLASS_FMT) and
    NoInstalado(SR_DESIGNER_CLASE_OTRA_UNIDAD_FMT) and not NoInstalado(SR_DESIGNER_CLASE_AMBIGUA_FMT) and
    YaLoEra(SN_DESIGNER_YA_ES_DE_CLASE_FMT), '');
  Arranca([], 300);
  // la rama de lo que contesta una maquina SIN TeeGrid (Lsp.DesignerMeta.ClaseQueNoEsta: la unidad de delante no la declara y
  // la clase esta en otra), medida con una clase cuya respuesta no depende de lo instalado: con TColumn salia 015 si la rama
  // se perdia, y 056 con la X de TColumn en la tabla (K06 de la auditoria diferencial de la 1.36.2)
  var O := Llama('delphi_designer', ['command', 'info', 'classname', 'Zzz.NoExiste.TButton', 'framework', 'fmx'], 300);
  Check('H0b la rama de una maquina sin TeeGrid contesta DSGN-218: la unidad de delante no declara TButton, que esta en ' +
      'otra (ROJO contra la 1.36.1: solo DSGN-015 saltaba, y sin TeeGrid la bateria salia roja en H0 - H6 del revisor ' +
      'del paisaje de la 1.36.2)', Abre(O, SR_DESIGNER_CLASE_OTRA_UNIDAD_FMT), Copy(O, 1, 300));
  var I := Llama('delphi_designer', ['command', 'info', 'classname', 'Tee.Grid.Columns.TColumn', 'framework', 'fmx'], 300);
  if NoInstalado(I) then
  begin
    NoMide('TeeGrid no esta instalado: Tee.Grid.Columns.TColumn no esta en la tabla FMX de esta maquina (' + Copy(I, 1, 120) + ')');
  end;
  Check('H0 info de Tee.Grid.Columns.TColumn contesta con la clase', not Fallo(I) and (TJson.De(I)['class'].Txt = 'TColumn'), Copy(I, 1, 300));
  var Antes := BytesDe;
  var R := Llama('delphi_designer', ['command', 'set', 'path', FMX, 'component', 'Column1', 'prop', 'ClassName', 'value',
    'Tee.Grid.Columns.TColumn'], 300);
  Check('H1 Tee.Grid.Columns.TColumn sobre un FMX.Grid.TColumn: DSGN-268 o DSGN-276, no "ya lo era", y nada ' +
      'escrito (ROJO contra la 1.35.0: DSGN-259)', DiagnosticoDeH1(R) and not Es(R, SN_DESIGNER_YA_ES_DE_CLASE_FMT) and
    (BytesDe = Antes), Copy(R, 1, 400));
  R := Llama('delphi_designer', ['command', 'set', 'path', FMX, 'component', 'Column1', 'prop', 'ClassName', 'value',
    'FMX.Grid.TColumn'], 300);
  Check('H2 (guarda) la misma con su unidad (FMX.Grid.TColumn): "ya lo era" y nada escrito', YaLoEra(R) and (BytesDe = Antes),
    Copy(R, 1, 300));
  R := Llama('delphi_designer', ['command', 'set', 'path', FMX, 'component', 'Column1', 'prop', 'ClassName', 'value',
    'TColumn'], 300);
  Check('H3 (guarda) sin unidad (TColumn): "ya lo era"', YaLoEra(R) and (BytesDe = Antes), Copy(R, 1, 300));
end;

initialization
  Apunta('clase_homonima_136', 'set ClassName no confunde dos clases homonimas (F24 de la auditoria externa de la 1.35)',
    TClaseHomonima136);

end.
