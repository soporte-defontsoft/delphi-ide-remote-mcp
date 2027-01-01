unit Bat.OtraUnidad1231;

{ Una ruta que solo se equivoca de UNIDAD (V92, 1.23.1). Hermes escribio
  srvn:\Program Files (x86)\Embarcadero\Studio\ComponentesDX13.2\Steema
  Software (sus raices estan en srvn:) cuando delphi_workspace le daba esa
  carpeta en srvc:; la negativa (GUARD-002 y READ-003) explicaba la zona en
  general y no nombraba la buena. Ahora, si la misma ruta bajo otra unidad cae en
  un sitio que esta sesion lee, se dice cual. Solo con los sitios que
  delphi_workspace ya lista: no pregunta al disco (no es un oraculo).

    O1 delphi_read de C:\<repo>\tests\python\mcp_cliente.py con la carpeta tests de D:
       como raiz de solo lectura: negado, y la negativa nombra la de D:
    O2 una ruta cuya cola no esta en ningun sitio: la negativa de siempre, sin pista
    O3 una raiz que es una unidad ENTERA contiene por texto cualquier ruta (medido
       en vivo: la pista nombraba srvn:\Program Files... que no existe): la pista
       nombra la que EXISTE

  De tests\python\test_otra_unidad_1231.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TOtraUnidad1231 = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure TOtraUnidad1231.Mide;
begin
  // otra raiz que la sesion lee, con un fichero (la de Python es su carpeta tests, y aqui no la hay)
  var Tests := OtraCarpeta('otra_unidad_1231-tests');
  EscribeDos(Tests + '\mcp_cliente.py', 'uno'#10'dos'#10'tres'#10);
  var Unidad := ExtractFileDrive(Tests);
  // OTRA unidad que de verdad existe en esta maquina (mc.unidades_fijas, las fijas que dice Windows), no C: o D: dados por
  // hechos: O3 la pone ENTERA de raiz y con una que no existe no mediria nada
  var Otras := LosQue(UnidadesFijas, function(const L: string): Boolean
begin
  Result := L <> Unidad.ToUpper;
end);
  if Otras = nil then
  begin
    Writeln(Format('NOTA: no se mide: esta maquina no tiene otra unidad de disco fija que la de las baterias (%s)', [Unidad]));
    NoMide(Format('sin otra unidad de disco fija que %s', [Unidad]));
  end;
  var Otra := Otras[0];
  Arranca(['DELPHI_MCP_READONLY_ROOTS=' + Tests]);
  var Mala := Otra + (Tests + '\mcp_cliente.py').Substring(Length(ExtractFileDrive(Tests + '\mcp_cliente.py')));
  var Buena := 'srv' + Copy(Unidad, 1, 1).ToLower + ':' +
    (Tests + '\mcp_cliente.py').Substring(Length(ExtractFileDrive(Tests + '\mcp_cliente.py')));
  var R := Llama('delphi_read', ['path', Mala, 'toline', 2]);
  Check(Format('O1 la misma ruta en otra unidad: negada, y la negativa nombra la que se lee (%s)', [Buena]),
    Abre(R, SR_JAIL_FMT) and Es(R, SN_READ_OTRA_UNIDAD_FMT) and R.Contains(Buena), Copy(R, 1, 700));
  R := Llama('delphi_read', ['path', Otra + '\NoEstaEnNingunSitio\x.pas']);
  Check('O2 una ruta que no esta en ningun sitio: la negativa de siempre, sin pista de otra unidad', Abre(R, SR_JAIL_FMT) and
    not Es(R, SN_READ_OTRA_UNIDAD_FMT), Copy(R, 1, 500));
  // O3: la OTRA unidad entera (de solo lectura) DELANTE de la carpeta tests: por texto la ruta cabe en las dos, y solo existe
  // en la de tests
  var Libre := LetrasLibres(1)[0] + ':';
  Arranca(['DELPHI_MCP_READONLY_ROOTS=' + Otra + '\;' + Tests]);
  var LaCola := (Tests + '\mcp_cliente.py').Substring(Length(ExtractFileDrive(Tests + '\mcp_cliente.py')));
  R := Llama('delphi_read', ['path', Libre + LaCola, 'toline', 2]);
  Check(Format('O3 con una unidad entera de raiz, la pista nombra la ruta que EXISTE (%s), no la de %s', [Buena, Otra]),
    Abre(R, SR_JAIL_FMT) and R.Contains(Buena) and not R.Contains(Virtual(Otra + LaCola)), Copy(R, 1, 900));
end;

initialization
  Apunta('otra_unidad_1231', 'la ruta en otra unidad 1.23.1 (V92)', TOtraUnidad1231);

end.
