unit Bat.RequiresDproj129;

{ El requires de un paquete tambien en su .dproj, como lo escribe el IDE (B7 de la 1.29).

  Medido el 8-nov-2026 en los 17 paquetes de los Samples de la 37.0: cada .dproj de
  paquete lleva una <DCCReference Include="<paquete>.dcp"/> por cada requires de su
  .dpk, la primera justo tras </DelphiCompile> y todas delante de las units. El
  servidor no las escribia: add-requires tocaba solo el .dpk y project-package hacia
  nacer el .dproj sin la de rtl, que su .dpk si pide.

    Q1 project-package: el .dproj nace con la de rtl.dcp, tras </DelphiCompile>
       (ROJO hasta la 1.29)
    Q2 add-requires vcl;dbrtl en un paquete con una unit: las dos en el .dproj, tras
       rtl.dcp y DELANTE de la unit, en la forma del IDE, y la respuesta dice lo que
       recibio el .dproj (CFG-154, visto en vivo el 8-nov) (ROJO hasta la 1.29)
    Q3 un paquete que ya pide vcl en su .dpk y no lo tiene en el .dproj: add-requires
       vcl se lo pone y lo dice (CFG-153; ROJO hasta la 1.29: CFG-052 y nada)
    Q4 (guarda) otra vez lo mismo: CFG-052 y el .dpk y el .dproj byte a byte
    Q5 un .dproj en LF sigue en LF (el salto de su fichero, como add-unit)
    Q6 TODO O NADA: con el .dproj de solo lectura el .dpk tampoco cambia (ROJO
       hasta la 1.29: el .dpk se escribia y el .dproj no se miraba)
    Q7 (guarda) el paquete con sus requires en el .dproj COMPILA
    Q8 un paquete sin .dproj: CFG-053 y la nota CFG-048 nombra el .dpk, que es lo que
       se escribio (ROJO hasta la 1.29: decia ".dpr"), y no nace un .dproj
    Q9 el otro llamador de CFG-048: add-unit en ese paquete sin .dproj tambien nombra
       el .dpk (rigor 7: cada camino del texto cambiado)

  De tests\python\test_requires_dproj_129.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TRequiresDproj129 = class(TPrueba)
  strict private
    function LeeUno(const P: string): string;
    function Refs(const Dproj: string): TArray<string>;
    function TrasCompile(const Dproj: string; const Include: string): Boolean;
  public
    procedure Mide; override;
  end;

function TRequiresDproj129.LeeUno(const P: string): string;
begin
  Result := TalCual(P);
end;

{ Los Include de sus DCCReference, en orden de documento. }
function TRequiresDproj129.Refs(const Dproj: string): TArray<string>;
begin
  Result := Todas(LeeUno(Dproj), '<DCCReference\s+Include="([^"]*)"');
end;

{ La DCCReference de include es lo primero tras </DelphiCompile>. }
function TRequiresDproj129.TrasCompile(const Dproj: string; const Include: string): Boolean;
begin
  var T := LeeUno(Dproj);
  var I := T.IndexOf('</DelphiCompile>');
  Result := (I >= 0) and TRegEx.Match(T.Substring(I), '\A' +
    Format('</DelphiCompile>\r?\n\s*<DCCReference Include="%s"/>', [TRegEx.Escape(Include)])).Success;
end;

procedure TRequiresDproj129.Mide;
var
  R: string;
begin
  Arranca([], 300);
  for var N in ['PaqQ1', 'PaqQ3', 'PaqQ5', 'PaqQ6', 'PaqQ8'] do
  begin
    R := Llama('delphi_create', ['kind', 'project-package', 'name', N, 'dir', Jaula + '\' + N], 120);
    Exige(Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 300));
  end;
  var D1 := Jaula + '\PaqQ1\PaqQ1.dproj';
  Check('Q1 project-package: el .dproj nace con la de rtl.dcp, tras </DelphiCompile>', Iguales(Refs(D1), ['rtl.dcp']) and
    TrasCompile(D1, 'rtl.dcp'), Junta(Refs(D1)));
  R := Llama('delphi_create', ['kind', 'unit', 'name', 'UQ1', 'project', Jaula + '\PaqQ1\PaqQ1.dpk']);
  Exige(not Fallo(R), Copy(R, 1, 300));
  R := Llama('delphi_config', ['command', 'add-requires', 'project', D1, 'requires', 'vcl;dbrtl']);
  var T := LeeUno(D1);
  Check('Q2 add-requires vcl;dbrtl: en el .dproj tras rtl.dcp y delante de la unit, en la forma del IDE',
    Abre(R, SN_REQUIRES_ADDED_FMT) and Iguales(Refs(D1), ['rtl.dcp', 'vcl.dcp', 'dbrtl.dcp', 'UQ1.pas']) and
    Es(R, SN_REQUIRES_DPROJ_TAMBIEN_FMT) and R.Contains('vcl.dcp, dbrtl.dcp') and
    T.Contains(#13#10'        <DCCReference Include="vcl.dcp"/>'#13#10), Dice([Copy(R, 1, 200), Junta(Refs(D1))]));
  // Q3: el .dpk ya pide vcl (escrito a mano, como lo deja otra herramienta) y el .dproj no
  var K3 := Jaula + '\PaqQ3\PaqQ3.dpk';
  var D3 := Jaula + '\PaqQ3\PaqQ3.dproj';
  // leido ANTES de abrirlo para escribir: open(..., 'wb') lo trunca, y en la misma expresion lee() leia un fichero vacio
  var T3 := LeeUno(K3).Replace('  rtl;', '  rtl,'#13#10'  vcl;');
  EscribeCrudo(K3, AUtf8(T3));
  R := Llama('delphi_config', ['command', 'add-requires', 'project', D3, 'requires', 'vcl']);
  Check('Q3 ya en el requires y no en el .dproj: add-requires se lo pone y lo dice (CFG-153)',
    Abre(R, SN_REQUIRES_EN_DPROJ_FMT) and Iguales(Refs(D3), ['rtl.dcp', 'vcl.dcp']), Dice([Copy(R, 1, 200), Junta(Refs(D3))]));
  var AK := Crudo(K3);
  var AD := Crudo(D3);
  R := Llama('delphi_config', ['command', 'add-requires', 'project', D3, 'requires', 'vcl;rtl']);
  Check('Q4 (guarda) otra vez: CFG-052 y el .dpk y el .dproj byte a byte', Abre(R, SN_REQUIRES_PRESENT_FMT) and
    (Crudo(K3) = AK) and (Crudo(D3) = AD), Copy(R, 1, 200));
  var D5 := Jaula + '\PaqQ5\PaqQ5.dproj';
  var B5 := Crudo(D5).Replace(#13#10, #10);
  EscribeCrudo(D5, B5);
  R := Llama('delphi_config', ['command', 'add-requires', 'project', D5, 'requires', 'vcl']);
  B5 := Crudo(D5);
  Check('Q5 un .dproj en LF sigue en LF', Abre(R, SN_REQUIRES_ADDED_FMT) and not B5.Contains(#13) and
    B5.Contains('Include="vcl.dcp"'), Copy(R, 1, 200));
  var K6 := Jaula + '\PaqQ6\PaqQ6.dpk';
  var D6 := Jaula + '\PaqQ6\PaqQ6.dproj';
  AK := Crudo(K6);
  SoloLectura(D6, True);
  try
    R := Llama('delphi_config', ['command', 'add-requires', 'project', D6, 'requires', 'vcl']);
  finally
    SoloLectura(D6, False);
  end;
  Check('Q6 TODO O NADA: con el .dproj de solo lectura el .dpk tampoco cambia', Rechazado(R) and (Crudo(K6) = AK) and
    not LeeUno(D6).Contains('vcl.dcp'), Copy(R, 1, 300));
  R := Llama('delphi_build', ['project', D1, 'platform', 'Win64', 'config', 'Debug', 'target', 'Build'], 600);
  Check('Q7 (guarda) el paquete con sus requires en el .dproj COMPILA', R.Replace(' ', '').Contains('"success":true'),
    Copy(R, 1, 300));
  var K8 := Jaula + '\PaqQ8\PaqQ8.dpk';
  var D8 := Jaula + '\PaqQ8\PaqQ8.dproj';
  Borra(D8);
  R := Llama('delphi_config', ['command', 'add-requires', 'project', K8, 'requires', 'vcl']);
  var Nota := LosQue(Lineas(R), function(const L: string): Boolean
begin
  Result := L.Contains(Etiqueta(SN_UNIT_NO_DPROJ_FMT));
end);
  Check('Q8 sin .dproj: CFG-053, la nota CFG-048 nombra el .dpk y no nace un .dproj', Abre(R, SN_REQUIRES_ADDED_FMT) and
    Es(R, SN_UNIT_NO_DPROJ_FMT) and (Length(Nota) = 1) and Nota[0].Contains('PaqQ8.dpk') and not Nota[0].Contains('.dpr ') and
    LeeUno(K8).Contains('vcl') and not Existe(D8), Copy(R, 1, 300));
  var U9 := Jaula + '\PaqQ8\UQ9.pas';
  EscribeCrudo(U9, 'unit UQ9;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10);
  R := Llama('delphi_config', ['command', 'add-unit', 'project', K8, 'path', U9]);
  Nota := LosQue(Lineas(R.Replace('. [', '.'#10'[')), function(const L: string): Boolean
begin
  Result := L.Contains(Etiqueta(SN_UNIT_NO_DPROJ_FMT));
end);
  Check('Q9 add-unit en el paquete sin .dproj: la nota CFG-048 tambien nombra el .dpk', not Fallo(R) and
    (Length(Nota) = 1) and Nota[0].Contains('PaqQ8.dpk') and LeeUno(K8).Contains('UQ9') and not Existe(D8), Copy(R, 1, 400));
end;

initialization
  Apunta('requires_dproj_129', 'el requires de un paquete tambien en su .dproj, B7 de la 1.29', TRequiresDproj129);

end.
