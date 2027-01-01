unit Bat.PropiedadEfectiva127;

{ EffectiveProperty, el lector de una propiedad del .dproj para UN build (H8 de la revision
  de la 1.22.0, aparcado desde la 1.23; get-property, la salida, el SDK, el perfil, los paquetes
  y los ajustes del motor lo usan). Tiene que dar el MISMO valor que la puerta del build: msbuild
  fija una propiedad EN EL PUNTO de su definicion -una referencia a otra definida DESPUES vale
  vacio, a una de antes su valor de entonces- y lo desconocido queda escrito como $(X). Hasta
  cfa6113, EffectiveProperty re-expandia el valor CRUDO con un expansor propio (solo la
  autorreferencia) y <X>a</X><P>$(X)</P><X>b</X> daba '$(X)' donde msbuild fija 'a'.

  CAUSA MEDIDA con el oraculo de msbuild (oraculo2.py, 4-nov-2026):
    ORA|E|ORA_PRE_DEF|[]      una referencia a una propiedad definida DESPUES vale vacio
    ORA|E|ORA_POST|[tarde]    la misma referencia, DESPUES de la definicion, vale el valor

  Casos (todos en el PropertyGroup incondicional, que se aplica a cualquier build -> vSi):
    P0 control: get-property de una propiedad que trae el proyecto (DCC_DcuOutput) la da
    P1 hacia atras (el caso del informe): <PG_Base>alfa</PG_Base><PG_Deriv>$(PG_Base)</PG_Deriv>
       <PG_Base>beta</PG_Base> -> get-property PG_Deriv = alfa (lo que msbuild fija en su punto).
       ROJA contra el build sin el arreglo: da '$(PG_Base)'.
    P2 hacia adelante: <PG_Ant>[$(PG_Tarde)]</PG_Ant><PG_Tarde>tarde</PG_Tarde> -> PG_Ant = []
       (PG_Tarde vale vacio en ese punto, como ORA_PRE_DEF). ROJA sin el arreglo: da
       '[$(PG_Tarde)]'.
    P3 control: PG_Base, dos veces, gana la ultima -> beta (igual con o sin el arreglo: que la
       cadena y el proyecto estan bien).

  De tests\python\test_propiedad_efectiva_127.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  BLOQUE = '        <PG_Base>alfa</PG_Base>'#13#10'        <PG_Deriv>$(PG_Base)</PG_Deriv>'#13#10'        ' +
      '<PG_Base>beta</PG_Base>'#13#10'        <PG_Ant>[$(PG_Tarde)]</PG_Ant>'#13#10'        <PG_Tarde>tarde</PG_Tarde>'#13#10;

type
  TPropiedadEfectiva127 = class(TPrueba)
  strict private
    function Config(const Proyecto: string; const Comando: string; const Campos: array of const): string;
  public
    procedure Mide; override;
  end;

function TPropiedadEfectiva127.Config(const Proyecto: string; const Comando: string; const Campos: array of const): string;
begin
  var Args := Obj(['project', Proyecto, 'command', Comando]);
  Anade(Args, Campos);
  Result := Llama('delphi_config', Args);
end;

procedure TPropiedadEfectiva127.Mide;
var
  Xml: string;
begin
  Arranca(['DELPHI_MCP_ROOTS=' + Base], 600);
  // los dos casos, en el PropertyGroup incondicional (tras el ProjectGuid): su orden entre si es el que mide -PG_Deriv ve a
  // PG_Base ya en 'alfa'; PG_Ant ve a PG_Tarde todavia sin definir-
  var Dir := Base + '\fixture';
  var Salida := Llama('delphi_create', ['kind', 'project-console', 'name', 'Fix', 'dir', Dir]);
  Check('fixture creada (delphi_create)', Abre(Salida, SK_CREATE_CREADO_PROYECTO_FMT), Copy(Salida, 1, 200));
  var Proyecto := Dir + '\Fix.dproj';
  Xml := TextoUtf8(Proyecto);
  Exige(Xml.Contains('</ProjectGuid>'), Copy(Xml, 1, 400));
  Xml := StringReplace(Xml, '</ProjectGuid>', '</ProjectGuid>'#13#10 + BLOQUE.TrimRight([#13, #10]), []);
  EscribeCrudo(Proyecto, #$EF#$BB#$BF + AUtf8(Xml));
  var R := Config(Proyecto, 'get-property', ['name', 'DCC_DcuOutput']);
  Check('P0 control: get-property de una propiedad del proyecto (DCC_DcuOutput) la da', Es(R, SN_CFG_PROPERTY_GET_FMT) and
    not R.Contains('not set'), Copy(R, 1, 300));
  R := Config(Proyecto, 'get-property', ['name', 'PG_Deriv']);
  // el valor efectivo es la parte "= X."; el "Set in:" repite el texto CRUDO (diagnostico), asi que la roja se mide en el
  // valor: el build sin el arreglo da "= $(PG_Base)."
  Check('P1 hacia atras: PG_Deriv = alfa (lo que msbuild fija en su punto), no $(PG_Base)', Es(R, SN_CFG_PROPERTY_GET_FMT) and
    R.Contains('= alfa.') and not R.Contains('= $(PG_Base).'), Copy(R, 1, 300));
  R := Config(Proyecto, 'get-property', ['name', 'PG_Ant']);
  Check('P2 hacia adelante: PG_Ant = [] (PG_Tarde vacio en ese punto), no [$(PG_Tarde)]', Es(R, SN_CFG_PROPERTY_GET_FMT) and
    R.Contains('= [].') and not R.Contains('= [$(PG_Tarde)].'), Copy(R, 1, 300));
  R := Config(Proyecto, 'get-property', ['name', 'PG_Base']);
  Check('P3 control: PG_Base, dos veces, gana la ultima = beta (igual con o sin el arreglo)',
    Es(R, SN_CFG_PROPERTY_GET_FMT) and R.Contains('= beta.'), Copy(R, 1, 300));
end;

initialization
  Apunta('propiedad_efectiva_127', 'propiedad efectiva 127 (H8)', TPropiedadEfectiva127);

end.
