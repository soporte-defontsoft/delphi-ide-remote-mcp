unit Bat.RemoveAlias83135;

{ 1.35, hallado al pasar baterias sin el TEMP largo (18-dic-2026): un remove-* de delphi_config con el
  ALIAS 8.3 de lo que add-* escribio en largo no encontraba su entrada. remove-deployfile decia CFG-031 y
  remove-searchpath CFG-022 de una entrada que estaba (test_contratos_1222 DF7/DF9, test_v012, test_round8
  #19, test_auditoria_1201 D4f y test_mudanza X7b, con %TEMP% en 8.3).

  CAUSA MEDIDA: desde P3/A3 de la 1.35 la entrada (AlargaRutas) no alargaba NINGUN path de un remove-*
  - es lo que el proyecto DICE, y alargarlo abria SMB hacia un UNC ajeno -, y lo de dentro contaba con
  la forma larga: SameDeployFile y EsEntradaPedida comparaban TEXTO con lo que add-* escribio en largo,
  y remove-unit sacaba el nombre de la unit del alias (UALIAS~1). La 1.34.0 pasa esas baterias con el
  TEMP corto; 023be608 no. Arreglo: (1) la entrada deja sin alargar solo la que no se toca
  (RutaSinTocarElDisco: un UNC ajeno o un prefijo de dispositivo); (2) UN juez para los search path y
  las entradas de despliegue, MismoSitioEscrito (Mcp.Tools.Config): igual escrita o, las dos completas y
  sin macros, igual por NormPath, como MismoInclude - una entrada ESCRITA en 8.3 sigue casando.

  Las rutas 8.3 se piden a Windows (mc.corta), no al TEMP: la bateria mide lo mismo con el TEMP largo.

    D1 add-deployfile con la ruta larga y remove-deployfile con su alias 8.3: fuera del .dproj y del
       .deployproj (CFG-030). ROJA contra 023be608: CFG-031.
    S1 add-searchpath con la larga y remove-searchpath con su alias: quitada (CFG-021). ROJA: CFG-022.
    S2 remove-searchpath paths=[alias de A, LibZ]: REMOVED 1 y "Not in it" nombra solo LibZ, B se queda.
       ROJA: CFG-022 de las dos.
    S3 una entrada ESCRITA en 8.3 en el .dproj (como la deja otra herramienta) y add-searchpath de su
       forma larga: CFG-020, ya estaba, y el .dproj igual. ROJA contra 023be608: se anadia otra vez.
    S4 control (P3/A3, lo que ya funcionaba): remove-searchpath con el 8.3 tal como esta escrito la quita.
    S5 ...y con la forma larga tambien.
    U1 remove-unit con el alias 8.3 de una unidad listada en largo: fuera del .dpr y del .dproj. ROJA
       contra 023be608: "REMOVED unit UALIAS~1" y la unidad seguia listada.
    U2 la barrera de P3/A3: remove-unit de una entrada UNC ajena con un '~' (\\192.0.2.1\s\ABCDEF~1\...),
       tal como la escribe el proyecto: quitada y sin esperar a SMB (alargarla iria a ese host).

  Si el volumen no da nombres 8.3, no se mide (NOTA).

  De tests\python\test_remove_alias83_135.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  TITULO = '1.35: un remove-* de delphi_config con el alias 8.3 de su entrada';

type
  TRemoveAlias83135 = class(TPrueba)
  strict private
    Cortas: TJson;
    Dproj: string;
    Libb: string;
    function LeeUno(const Path: string): string;
    procedure Guarda(const Path: string; const ElTexto: string);
    procedure PlantaBCorta;
  public
    procedure Mide; override;
  end;

function TRemoveAlias83135.LeeUno(const Path: string): string;
begin
  Exit(TextoUtf8(Path));
end;

procedure TRemoveAlias83135.Guarda(const Path: string; const ElTexto: string);
begin
  EscribeCrudo(Path, #$EF#$BB#$BF + AUtf8(ElTexto));
end;

procedure TRemoveAlias83135.PlantaBCorta;
begin
  var T := LeeUno(Dproj);
  if not T.Contains(Libb) then
  begin
    var R := Llama('delphi_config', ['project', Dproj, 'command', 'add-searchpath', 'path', Libb]);
    Exige(Es(R, SN_CONFIG_PATH_ADDED_FMT), Copy(R, 1, 400));
    T := LeeUno(Dproj);
  end;
  Exige(Veces(Libb, T) = 1, Cola(T, 1500));
  Guarda(Dproj, T.Replace(Libb, Cortas.Debe(Libb).Txt));
  Exige(LeeUno(Dproj).Contains(Cortas.Debe(Libb).Txt) and not LeeUno(Dproj).Contains('Biblioteca Larga B'),
    'CORTAS[LIBB] in lee(DPROJ) and ''Biblioteca Larga B'' not in lee(DPROJ)');
end;

procedure TRemoveAlias83135.Mide;
begin
  var LA_BASE := Larga(OtraCarpeta('remove-alias83-135'));
  var APP := LA_BASE + '\app';
  var Liba := APP + '\Biblioteca Larga A';
  Libb := APP + '\Biblioteca Larga B';
  var Datos := APP + '\Datos Del Despliegue\fichero de datos.txt';
  var Udir := APP + '\Unidades Del Proyecto';
  var Upas := Udir + '\UAliasLarga.pas';
  for var D in [Liba, Libb, ExtractFileDir(Datos), Udir] do
    CreaCarpeta(D);
  EscribeDos(Datos, 'dato'#10);
  Escribe(Upas, 'unit UAliasLarga;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10);
  Cortas := DicDe([Liba, Libb, Datos, Upas], function(P: string): string
begin
  Result := Corta(P);
end);
  var SIN83 := LosQue(Cortas.Textos, function(const P: string): Boolean
begin
  Result := not Cortas.Debe(P).Algo or (Cortas.Debe(P).Txt.ToLower = P.ToLower);
end);
  if SIN83 <> nil then
  begin
    NoMide(Format('el volumen no da nombres 8.3 a %s: no hay alias que medir', [SIN83[0]]));
    Exit;;
  end;
  Arranca(['DELPHI_MCP_ROOTS=' + APP], 300);
  var R := Llama('delphi_create', ['kind', 'project-vcl', 'name', 'Pa', 'dir', APP]);
  Exige(not Fallo(R), Copy(R, 1, 400));
  Dproj := APP + '\Pa.dproj';
  var DPR := APP + '\Pa.dpr';
  var Mani := APP + '\Pa.deployproj';
  // D1
  R := Llama('delphi_config', ['project', Dproj, 'command', 'add-deployfile', 'platform', 'Win64', 'path', Datos], 240);
  Exige(Es(R, SN_CONFIG_DEPLOY_ADDED_FMT), Copy(R, 1, 400));
  Exige(LeeUno(Dproj).Contains('fichero de datos.txt') and LeeUno(Mani).Contains('fichero de datos.txt'),
    '''fichero de datos.txt'' in lee(DPROJ) and ''fichero de datos.txt'' in lee(MANI)');
  R := Llama('delphi_config', ['project', Dproj, 'command', 'remove-deployfile', 'platform', 'Win64', 'path',
    Cortas.Debe(Datos).Copia], 240);
  Check(Format('D1 remove-deployfile con el alias 8.3 (%s) de la entrada escrita en largo: fuera del .dproj y del ' +
      '.deployproj (ROJA contra 023be608: CFG-031)', [ExtractFileName(Cortas.Debe(Datos).Txt)]),
    Es(R, SN_CONFIG_DEPLOY_REMOVED_FMT) and not LeeUno(Dproj).Contains('fichero de datos.txt') and
    not LeeUno(Mani).Contains('fichero de datos.txt'), Copy(R, 1, 400));
  // S1
  R := Llama('delphi_config', ['project', Dproj, 'command', 'add-searchpath', 'path', Liba]);
  Exige(Es(R, SN_CONFIG_PATH_ADDED_FMT) and LeeUno(Dproj).Contains('Biblioteca Larga A'), Copy(R, 1, 400));
  R := Llama('delphi_config', ['project', Dproj, 'command', 'remove-searchpath', 'path', Cortas.Debe(Liba).Copia]);
  Check('S1 remove-searchpath con el alias 8.3 de la carpeta escrita en largo: quitada (ROJA: CFG-022)',
    Es(R, SN_CONFIG_PATH_REMOVED_FMT) and not LeeUno(Dproj).Contains('Biblioteca Larga A'), Copy(R, 1, 400));
  // S2
  R := Llama('delphi_config', ['project', Dproj, 'command', 'add-searchpath', 'paths', Lista([Liba, Libb])]);
  Exige(Es(R, SN_CONFIG_PATHS_ADDED_FMT), Copy(R, 1, 400));
  R := Llama('delphi_config', ['project', Dproj, 'command', 'remove-searchpath', 'paths',
    Lista([Cortas.Debe(Liba).Copia, 'LibZ'])]);
  var Resto: string;
  if R.Contains('Not in it') then
    Resto := R.Split(['Not in it'])[High(R.Split(['Not in it']))]
  else
    Resto := '';
  var T := LeeUno(Dproj);
  Check('S2 remove-searchpath paths=[alias de A, LibZ]: REMOVED 1, "Not in it" nombra solo LibZ, B se queda (ROJA: ' +
      'CFG-022 de las dos)', Es(R, SN_CONFIG_PATHS_REMOVED_FMT) and R.Contains('REMOVED 1') and Resto.Contains('LibZ') and
    not Resto.ToLower.Contains(ExtractFileName(Cortas.Debe(Liba).Txt).ToLower) and not T.Contains('Biblioteca Larga A') and
    T.Contains('Biblioteca Larga B'), Copy(R, 1, 400));
  // S3: la entrada de B escrita en 8.3, como la deja otra herramienta
  PlantaBCorta;
  var Antes := Crudo(Dproj);
  R := Llama('delphi_config', ['project', Dproj, 'command', 'add-searchpath', 'path', Libb]);
  Check('S3 add-searchpath de la forma larga de una entrada escrita en 8.3: CFG-020, ya estaba, y el .dproj igual (ROJA ' +
      'contra 023be608: se anadia otra vez)', Es(R, SN_CONFIG_PATH_PRESENT_FMT) and (Crudo(Dproj) = Antes), Copy(R, 1, 400));
  // S4: control P3/A3, el 8.3 tal como esta escrito
  R := Llama('delphi_config', ['project', Dproj, 'command', 'remove-searchpath', 'path', Cortas.Debe(Libb).Copia]);
  Check('S4 control: remove-searchpath con el 8.3 tal como lo escribe el proyecto: quitada',
    Es(R, SN_CONFIG_PATH_REMOVED_FMT) and not LeeUno(Dproj).Contains(Cortas.Debe(Libb).Txt), Copy(R, 1, 400));
  // S5: la entrada en 8.3 y el agente con la larga
  PlantaBCorta;
  R := Llama('delphi_config', ['project', Dproj, 'command', 'remove-searchpath', 'path', Libb]);
  Check('S5 ...y con la forma larga de esa entrada en 8.3: quitada', Es(R, SN_CONFIG_PATH_REMOVED_FMT) and
    not LeeUno(Dproj).Contains(Cortas.Debe(Libb).Txt), Copy(R, 1, 400));
  // U1: control, remove-unit ya comparaba por la forma larga (MismoInclude)
  R := Llama('delphi_config', ['project', Dproj, 'command', 'add-unit', 'path', Upas]);
  Exige(not Fallo(R) and LeeUno(DPR).Contains('UAliasLarga'), Copy(R, 1, 400));
  R := Llama('delphi_config', ['project', Dproj, 'command', 'remove-unit', 'path', Cortas.Debe(Upas).Copia]);
  Check('U1 remove-unit con el alias 8.3 de una unidad listada en largo: fuera del .dpr y del .dproj (ROJA contra ' +
      '023be608: "REMOVED unit UALIAS~1" y seguia listada)', not Fallo(R) and not LeeUno(DPR).Contains('UAliasLarga') and
    not LeeUno(Dproj).Contains('UAliasLarga'), Copy(R, 1, 400));
  // U2: la barrera de P3/A3 sigue: un UNC ajeno con '~' no se alarga (seria SMB hacia ese host) un host que ninguna bateria ha
  // usado, y la tabla TCP en vez del reloj: Windows recuerda uno que fallo y contesta al momento, sin red (revisor de baterias
  // de la 1.38)
  var Host := HostTestnetNuevo;
  var Unc := Format('\\%s\s\ABCDEF~1\UOtraUnc.pas', [Host]);
  var Src := LeeUno(DPR);
  var Src2 := Sustituye(Src, '(\buses\s*\r?\n)', function(M: TMatch): string
begin
  Result := M.Groups[1].Value + Format('  UOtraUnc in ''%s'','#13#10, [Unc]);
end, 1);
  Exige(Src2 <> Src, Copy(Src, 1, 300));
  Guarda(DPR, Src2);
  Guarda(Dproj, StringReplace(LeeUno(Dproj), '<ItemGroup>',
    Format('<ItemGroup>'#13#10'        <DCCReference Include="%s"/>', [Unc]), []));
  var Red := RedDurante(Host,
    procedure
    begin
      R := Llama('delphi_config', ['project', Dproj, 'command', 'remove-unit', 'path', Unc]);
    end);
  Check('U2 remove-unit de una entrada UNC ajena con "~", tal como la escribe el proyecto: quitada (CFG-125) y sin ' +
      'conectar con su host', Es(R, SN_UNIT_REMOVED_FUERA_FMT) and not LeeUno(DPR).Contains('UOtraUnc') and
    not LeeUno(Dproj).Contains('UOtraUnc') and (Red = nil), Dice([Junta(Red), Copy(R, 1, 400)]));
end;

initialization
  Apunta('remove_alias83_135', '1.35: un remove-* de delphi_config con el alias 8.3 de su entrada', TRemoveAlias83135);

end.
