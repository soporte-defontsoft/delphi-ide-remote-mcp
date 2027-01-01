unit Bat.MissingUnits;

{ E2E battery for v0.45.0-beta - the F2613 helper of delphi_build and
  delphi_components platform=X (the IDE's Library Search Path per platform).

  Field 2026-08-22: a Linux64 build needed two failed builds per component to
  locate by hand the Source folders OBR and Steema register only for Windows.
  Now a failed build says WHERE each missing unit's .pas lives in the library
  zone, and delphi_components platform=Linux64 lists the component roots other
  platforms register and this one does not.

  De tests\python\test_missing_units.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.IOUtils, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  MUESTRA = 'Tee.Grid';
  UNIDAD = '''
    unit UVendorX;

    interface

    function Dame: Integer;

    implementation

    function Dame: Integer;
    begin
      Result := 1;
    end;

    end.

    ''';

type
  TMissingUnits = class(TPrueba)
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function TMissingUnits.SitioDelExe: string;
begin
  Result := '';
end;

procedure TMissingUnits.Mide;
var
  J: TJson;
begin
  // plazo de 300 s: aqui se compila para Linux64
  Arranca(['DELPHI_MCP_ROOTS=' + Base], 300);
  // delphi_components platform=X
  var R := Llama('delphi_components', ['platform', 'Linux64']);
  Check('platform view header', Abre(R, SN_COMPONENTS_PLATFORM_HEAD_FMT) and (R.Split([#10])[0]).Contains('Linux64'), R);
  // enmascaradas en CUALQUIER unidad (daba por hecho que RAD Studio esta en C:)
  Check('platform view lists folders', Es(R, SN_COMPONENTS_PLATFORM_HEAD_FMT) and (RutaReal(R) <> R), R);
  Check('platform view names candidates or completeness', Es(R, SN_COMPONENTS_PLATFORM_MISSING_FMT) or
    Es(R, SN_COMPONENTS_PLATFORM_COMPLETE_FMT), R);
  // El trozo de una linea de candidato sale de SU plantilla del catalogo: con la frase espanola escrita a mano, tras traducir
  // la negativa ya no podia fallar. Y si hay candidatos, el trozo TIENE que verse: una negativa que no ve la forma que vigila
  // no vigila nada.
  var Cand := TrozoDeFormato(SF_COMP_REGISTRADO_EN_FMT, 1);
  // los arboles del propio IDE acaban en ...\Studio\<su version>: la de la instalacion activa (delphi_installs), no '37.0' a
  // mano
  var VER := InstalacionActiva(Srv)['version'];
  Check('platform view never shows the IDE own documents tree as a candidate', VER.Algo and
    not R.Contains('\Studio\' + VER.Txt + Cand) and (R.Contains(Cand) or not Es(R, SN_COMPONENTS_PLATFORM_MISSING_FMT)), R);
  // La unidad de muestra de missingUnits: Tee.Grid, de TeeChart, que compila para Linux64 desde su fuente. Se mide con ella
  // solo si ESTA maquina la tiene en una carpeta que otras plataformas registran y Linux64 no (una candidata de esta misma
  // vista); era TeeChart dado por instalado
  var TEE := Primero(Cada(LosQue(Lineas(R), function(const L: string): Boolean
begin
  Result := L.Contains(Cand);
end), function(L: string): string
begin
  Result := RutaReal((L.Split([Cand])[0]).Trim);
end), function(const D: string): Boolean
begin
  Result := TFile.Exists(D + '\' + MUESTRA + '.pas');
end);
  if TEE = '' then
    Writeln(Format('NOTA: missingUnits con carpeta candidata no se mide: %s.pas no esta en ninguna carpeta que otra ' +
        'plataforma registre y Linux64 no', [MUESTRA]));
  var Usadas := IfThen((TEE <> ''), MUESTRA + ', ', '') + 'NoSuchUnitXyz,';
  R := Llama('delphi_components', ['platform', 'Marte']);
  // LA negativa de toda tool (A36 de la 1.23)
  Check('unknown platform refused with the list', Es(R, SR_PLATAFORMA_NO_VALIDA_FMT) and R.Contains('Linux64'), R);
  R := Llama('delphi_components', ['platform', 'win64']);
  Check('platform is canonicalized (win64 -> Win64)', Abre(R, SN_COMPONENTS_PLATFORM_HEAD_FMT) and
    (R.Split([#10])[0]).Contains(' Win64 '), R);
  R := Llama('delphi_components', []);
  Check('no platform = packages list as before', Abre(R, SN_COMPONENTS_DESIGN_PACKAGES_FMT), R);
  // filter tambien en el Library Search Path (depuracion de la 1.23, David 23-oct-2026): una biblioteca sin paquete, solo
  // unidades, vive solo ahi, y filter contestaba COMP-005 "ningun paquete la tiene" de una que compila (superobject). La
  // carpeta sale del registro de ESTA maquina: una de Win64, fuera de los arboles del propio IDE (lib\Win64\release no es una
  // biblioteca), cuyo nombre no aparece en ningun paquete
  var Paquetes := R.ToLower;
  var Rw := Llama('delphi_components', ['platform', 'Win64']);
  var Libre: string := '';
  var LaHoja: string := '';
  for var L in Copy((Rw.Split([#10#10])[0]).Split([#10]), 1, MaxInt) do
  begin
    var D := L.Trim.Split(['  ('])[0];
    var Hoja := D.TrimRight(['\']).Split(['\'])[High(D.TrimRight(['\']).Split(['\']))];
    if (Length(Hoja) >= 5) and not Paquetes.Contains(Hoja.ToLower) and not D.ToLower.Contains('\studio\' + VER.Txt.ToLower) then
    begin
      Libre := D;
      LaHoja := Hoja;
      Break;
    end;
  end;
  Check('filter (preparacion): una carpeta del Library Search Path de Win64 que ningun paquete nombra', Libre <> '',
    Copy(Rw, 1, 300));
  if Libre <> '' then
  begin
    R := Llama('delphi_components', ['filter', LaHoja]);
    Check('filter la encuentra en el Library Search Path (COMP-012 con su carpeta y Win64, no COMP-005)',
      Abre(R, SN_COMPONENTS_PATH_HEAD_FMT) and R.Contains(Libre) and R.Contains('Win64'), Copy(R, 1, 300));
  end;
  R := Llama('delphi_components', ['filter', 'zz-no-existe-zz']);
  Check('filter sin nada ni en paquetes ni en el Library Search Path: COMP-005', Es(R, SN_COMPONENTS_NONE_FMT),
    Copy(R, 1, 300));
  // delphi_build: missingUnits
  R := Llama('delphi_create', ['kind', 'project-console', 'name', 'MissU', 'dir', Base]);
  Check('project created', Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), R);
  var Dprs := Ficheros(Base, 'MissU.dpr', True);
  Check('dpr on disk', Dprs <> nil);
  var Dpr := Dprs[0];
  var S := TextoUtf8(Dpr);
  S := StringReplace(S, 'uses', 'uses'#10'  ' + Usadas, []);
  Escribe(Dpr, Crlf(S));
  var Dproj := Dpr.Substring(0, Length(Dpr) - 4) + '.dproj';
  // 1.16.0: solo se compila una plataforma que el proyecto declara (BUILD-046)
  Llama('delphi_config', ['command', 'add-platform', 'platform', 'Linux64', 'project', Dproj]);
  R := Llama('delphi_build', ['project', Dproj, 'platform', 'Linux64', 'config', 'Debug']);
  try
    J := TJson.Cargado(R);
  except
    J := TJson.De('{}');
  end;
  Check('build fails', J['success'].No, R);
  var Mu := J['missingUnits'];
  Check('missingUnits present', Mu.Algo, R);
  var Names := Cada(Mu.Lista, function(const M: TJson): string
begin
  Result := M['unit'].Txt;
end);
  Check('first missing unit named', MatchStr(IfThen((TEE <> ''), MUESTRA, 'NoSuchUnitXyz'), Names), Junta(Names));
  var Tg := Primero(Mu.Lista, function(const M: TJson): Boolean
begin
  Result := (M['unit'].Txt = MUESTRA);
end);
  if TEE <> '' then
  begin
    Check(Format('%s source folder found in the library zone (%s)', [MUESTRA, TEE]),
      Alguno(Tg['sourceFolders'].Textos, function(const D: string): Boolean
begin
  Result := (RutaReal(D).TrimRight(['\']).ToLower = TEE.TrimRight(['\']).ToLower);
end), Tg.Txt);
    Check('folders come masked (srvc:)', Tg['sourceFolders'].Algo and
      Todos(Tg['sourceFolders'].Textos, function(const D: string): Boolean
begin
  Result := EsVirtual(D);
end), Tg.Txt);
    Check('note explains add-searchpath', Es(IfThen(J['missingUnitsNote'].Algo, J['missingUnitsNote'].Txt, ''),
      SN_BUILD_MISSING_UNITS_NOTE) and J['missingUnitsNote'].Trae('add-searchpath'), R);
  end
  else
  begin
    var Xyz := Primero(Mu.Lista, function(const M: TJson): Boolean
    begin
      Result := M['unit'].Txt = 'NoSuchUnitXyz';
    end);
    Check('NoSuchUnitXyz missing with no candidates', Xyz.Hay and not Xyz['sourceFolders'].Algo, R);
  end;
  // the suggested fix closes the loop: add-searchpath -> the unit resolves
  var Folder := Tg['sourceFolders[0]'];
  if Folder.Algo then
  begin
    R := Llama('delphi_config', ['command', 'add-searchpath', 'project', Dproj, 'platform', 'Linux64', 'path', Folder.Txt]);
    Check('add-searchpath accepted', not Fallo(R) and Abre(R, SN_CONFIG_PATH_ADDED_FMT), R);
    R := Llama('delphi_build', ['project', Dproj, 'platform', 'Linux64', 'config', 'Debug']);
    try
      J := TJson.Cargado(R);
    except
      J := TJson.De('{}');
    end;
    Mu := J['missingUnits'];
    Names := Cada(Mu.Lista, function(const M: TJson): string
begin
  Result := M['unit'].Txt;
end);
    Check(Format('%s resolved after add-searchpath', [MUESTRA]), not MatchStr(MUESTRA, Names), Junta(Names));
    Check('NoSuchUnitXyz still missing with no candidates', MatchStr('NoSuchUnitXyz', Names) and
      not (Primero(Mu.Lista, function(const M: TJson): Boolean
begin
  Result := (M['unit'].Txt = 'NoSuchUnitXyz');
end)['sourceFolders'].Algo), R);
  end;
  // a successful build carries no missingUnits
  S := TextoUtf8(Dpr).Replace('  ' + Usadas + #10, '');
  Escribe(Dpr, Crlf(S));
  R := Llama('delphi_build', ['project', Dproj, 'platform', 'Win64', 'config', 'Debug']);
  try
    J := TJson.Cargado(R);
  except
    J := TJson.De('{}');
  end;
  Check('clean build succeeds', J['success'].Si, Copy(R, 1, 300));
  R := Llama('delphi_build', ['project', Dproj, 'platform', 'Linux64', 'config', 'Debug']);
  try
    J := TJson.Cargado(R);
  except
    J := TJson.De('{}');
  end;
  Check('Linux64 clean build succeeds', J['success'].Si, Copy(R, 1, 300));
  var Sale := IfThen(J['output'].Algo, J['output'].Txt, '');
  Check('Linux64 build declares output (ELF without extension, v0.46)', Sale.EndsWith('\' + 'MissU') and
    Sale.Contains('Linux64'), Copy(R, 1, 300));
  Check('no missingUnits on success', not J.Trae('missingUnits'), Copy(R, 1, 300));
  // El temporal del enlazador (A1 de la 1.27): dcclinux64 graba en el ELF la ruta de su fichero temporal
  // (.embarcadero.linkinfo), y con el TEMP del servicio el binario del agente llevaba el perfil de su usuario (medido el
  // 3-nov-2026). El build le da un TEMP suyo, una carpeta __tmp- dentro de la de sus .dcu, y lo quita al acabar. (Aqui BASE
  // cuelga del %TEMP% de la bateria: lo que se mira es DONDE esta el temporal, no si la ruta nombra al usuario.)
  var Elf := RutaReal(Sale);
  var Datos: string;
  if TFile.Exists(Elf) then
    Datos := Crudo(Elf)
  else
    Datos := '';
  var Grabado := TRegEx.Match(Datos, '[ -~]{0,240}dtf[0-9A-Fa-f]+\.tmp');
  var Ruta: string;
  if Grabado.Success then
    Ruta := Grabado.Value
  else
    Ruta := '';
  var Dir := ExtractFileDir(Ruta);
  // lld, el enlazador de la 13.2, no graba ninguno (medido el 30-dic-2026)
  var NoLoGraba := (Ruta = '') and Datos.Contains('Linker: LLD');
  Check('el ELF graba como temporal una carpeta __tmp- del proyecto, no el TEMP del servidor', NoLoGraba or
    ExtractFileName(Dir).StartsWith(CadenaDelFuente('Server/Lsp.Casa.pas', 'DESCARGA_PREFIJO')) and
    Alguno(LosQue([Larga(Base), Corta(Base)], function(const B: string): Boolean
begin
  Result := (B <> '');
end), function(const B: string): Boolean
begin
  Result := Dir.ToLower.StartsWith(B.ToLower);
end), Ruta);
  var Quedan := Entradas(Base, CadenaDelFuente('Server/Lsp.Casa.pas', 'DESCARGA_PREFIJO') + '*');
  Check('...y esa carpeta no queda tras el build', Quedan = nil, Junta(Quedan));
  // BUILD-042: una unit del PROPIO workspace (3-oct-2026) solo se buscaba en la zona de biblioteca: una unit de una carpeta
  // vendor del proyecto (MCPServer.Types) salia sin ningun candidato. Y la copia de la papelera del servidor no es un
  // candidato
  var Vend := Base + '\vendor';
  CreaCarpeta(Vend);
  Escribe(Vend + '\UVendorX.pas', Crlf(UNIDAD));
  // (el dia de HOY, mc.dia_de_papelera: la fija '20261004' la purgaba al pasar el recorredor a los 15 dias - RETENTION_DAYS -
  // y la ausencia de abajo pasaba en verde por la purga, no por saltarse la papelera; 14-dic-2026)
  var Papelera_ := Base + '\' + PAPELERA + '\' + FormatDateTime('yyyymmdd', Date);
  CreaCarpeta(Papelera_);
  Escribe(Papelera_ + '\UVendorX.pas', Crlf(UNIDAD));
  S := TextoUtf8(Dpr);
  Escribe(Dpr, Crlf(StringReplace(S, 'uses', 'uses'#10'  UVendorX,', [])));
  R := Llama('delphi_build', ['project', Dproj, 'platform', 'Win64', 'config', 'Debug']);
  try
    J := TJson.Cargado(R);
  except
    J := TJson.De('{}');
  end;
  var Uv := Primero(J['missingUnits'].Lista, function(const M: TJson): Boolean
begin
  Result := (M['unit'].Txt = 'UVendorX');
end);
  Check('BUILD-042: la unit de una carpeta del workspace tiene su carpeta como candidata',
    Alguno(Uv['sourceFolders'].Textos, function(const D: string): Boolean
begin
  Result := D.TrimRight(['\']).ToLower.EndsWith('vendor');
end) and not Alguno(Uv['sourceFolders'].Textos, function(const D: string): Boolean
begin
  Result := D.Contains(PAPELERA);
end), Copy(Uv.Txt, 1, 300));
  Check('BUILD-042 ...y la copia de la papelera sigue en disco: su ausencia mide que se salta, no que se purgo',
    TFile.Exists(Papelera_ + '\UVendorX.pas'), Papelera_);
  // ...y el paseo por las raices no cruza a lo que no se puede leer: un junction del workspace a una carpeta de FUERA de la
  // jaula no da candidatas (la respuesta nombraria carpetas de fuera; el paseo de la RTL sigue enlaces)
  var Fuera := OtraCarpeta('missingunits-fuera');
  Escribe(Fuera + '\UFueraX.pas', Crlf(UNIDAD.Replace('UVendorX', 'UFueraX')));
  var Enlace := Base + '\enlace-fuera';
  if Junction(Enlace, Fuera) then
  begin
    S := TextoUtf8(Dpr);
    Escribe(Dpr, Crlf(StringReplace(S, 'uses', 'uses'#10'  UFueraX,', [])));
    R := Llama('delphi_build', ['project', Dproj, 'platform', 'Win64', 'config', 'Debug']);
    try
      J := TJson.Cargado(R);
    except
      J := TJson.De('{}');
    end;
    var Uf := Primero(J['missingUnits'].Lista, function(const M: TJson): Boolean
begin
  Result := (M['unit'].Txt = 'UFueraX');
end);
    // diagnostico: rojo una vez en una regresion entera (4-oct-2026) y verde suelto; si vuelve, que diga si en ESE momento la
    // puerta de lectura deja leer por el enlace (jaula) o no (el filtro de UnitSourceFolders)
    var Diag: string := '';
    if not Uf.Hay or Uf['sourceFolders'].Algo then
      Diag := ' | read por el enlace: ' + Copy(Llama('delphi_read', ['path', Enlace + '\UFueraX.pas']), 1, 160);
    Check('BUILD-042: un junction a una carpeta de fuera de la jaula no da candidatas', Uf.Hay and
      not (Uf['sourceFolders'].Algo), Copy(BoolToStr(Uf.Algo or J.Algo, True), 1, 300) + Diag);
    // el enlace, no lo de detras
    Borra(Enlace);
  end
  else
    Check('BUILD-042 (preparacion): el junction se pudo crear', False, Enlace);
  Cierra(Srv);
end;

initialization
  Apunta('missing_units', 'missing units battery', TMissingUnits);

end.
