unit Bat.LibraryPlataforma1231;

{ El Library Search Path del IDE de una plataforma cuya CLAVE del registro no es su nombre (V198 de la
  1.23.1, revisor del paisaje del 29-oct).

  El IDE guarda el Library de la plataforma Android (32 bits) bajo la clave Library\Android32; el .dproj,
  msbuild, los .sdk y la carpeta lib\android la llaman Android. El lector de esa lista
  (Lsp.Discovery.IdePlatformLibraryPaths) componia la clave con el nombre que le daban y ponia $(Platform) a
  ese nombre: preguntado por Android leia Library\Android (no existe: 0 carpetas), y preguntado por la
  clave expandia $(BDSLIB)\$(PLATFORM)\Release a lib\Android32\Release, que no existe. delphi_components
  platform=Android decia "0 registered folders" y listaba lo de Android32 como "NOT on Android". El juez es
  el registro del IDE (sus claves) y la regla, el lector que ya habia (PlataformaDeClaveLibrary) y su inversa.

    L1 platform=Android: tantas carpetas como trozos completos del Search Path de la clave Android32 del
       registro (ROJA contra 283f3f2: 0)
    L2 platform=Android: $(Platform) vale Android: sale lib\android\release y no lib\Android32 (ROJA)
    L3 platform=Android: ninguna carpeta "registered in: Android32" (lo de su propia clave no es de otra
       plataforma; ROJA)
    L4 la vista filter: las plataformas por su NOMBRE (Android), no por la clave (ROJA: Android32)
    L5 (control) platform=Win64: sus carpetas, con lib\Win64\Release

  Sin la clave Android32 en el registro de esta maquina no se mide (NOTA).

  De tests\python\test_library_plataforma_1231.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TLibraryPlataforma1231 = class(TPrueba)
  strict private
    function SearchPath(const Clave: string): string;
    function CarpetaDeLasDos: string;
    function Trozos(const Clave: string): TArray<string>;
  public
    procedure Mide; override;
  end;

{ El Search Path de Library\<clave> del IDE de este servidor ('' sin la clave): por EL lector de la clave del IDE (mc.valor_del_ide), de la version activa (era la 37.0 a mano). }
function TLibraryPlataforma1231.SearchPath(const Clave: string): string;
begin
  Result := ValorDelIde('Library\' + Clave, 'Search Path');
end;

{ El filtro de L4: el nombre de una biblioteca que el IDE registra IGUAL (la misma entrada) en las claves Android32 y Android64 de esta maquina, sin $(Platform) (la misma carpeta en las dos) y que no es del propio IDE ($(BDS...)): su carpeta en el CatalogRepository (GetIt), o la ultima de la ruta. '' si no hay ninguna (era 'LockBox' a mano). }
function TLibraryPlataforma1231.CarpetaDeLasDos: string;
begin
  var De64 := Cada(Trozos('Android64'), function(T: string): string
begin
  Result := T.ToLower;
end);
  var Comunes_ := LosQue(Trozos('Android32'), function(const T: string): Boolean
begin
  Result := MatchStr(T.ToLower, De64) and not T.ToLower.Contains('$(platform)') and
    not (T.ToLower.StartsWith('$(bds') and not T.ToLower.StartsWith('$(bdscatalogrepository'));
end);
  for var T in Comunes_ do
  begin
    if T.ToLower.StartsWith('$(bdscatalogrepository') and (Length(T.Split(['\'])) > 1) then
      Exit(T.Split(['\'])[1]);
  end;
  if Comunes_ <> nil then
    Result := Comunes_[0].Split(['\'])[High(Comunes_[0].Split(['\']))]
  else
    Result := '';
end;

function TLibraryPlataforma1231.Trozos(const Clave: string): TArray<string>;
begin
  Result := Cada(LosQue(SearchPath(Clave).Split([';']), function(const T: string): Boolean
begin
  Result := (T.Trim <> '');
end), function(T: string): string
begin
  Result := T.Trim.TrimRight(['\']);
end);
end;

procedure TLibraryPlataforma1231.Mide;
begin
  // el "(registered in: X)" de cada carpeta, leido con su formato del catalogo (la inversa del que lo compone,
  // SF_COMP_REGISTRADO_EN_FMT): la regex estaba a mano dos veces (revisor de baterias de la 1.27)
  var Registrado := TRegEx.Escape(TrozoDeFormato(SF_COMP_REGISTRADO_EN_FMT, 1)) + '([^)]*)' +
    TRegEx.Escape(TrozoDeFormato(SF_COMP_REGISTRADO_EN_FMT, 2));
  var Android32 := SearchPath('Android32');
  if Android32 = '' then
  begin
    // un salto que se dice: con sys.exit(0) y 0 checks, run_all la pintaba ROJA sin el motivo (revisor de baterias de la 1.27)
    NoMide('sin Library\Android32 en el registro de esta maquina');
  end;
  // los trozos que el lector da: los completos (sin un macro que el no conozca se quedan los demas)
  var Esperadas := Length(LosQue(Android32.Split([';']), function(const T: string): Boolean
begin
  Result := (T.Trim <> '');
end));
  Arranca([], 120);
  var R := Llama('delphi_components', ['platform', 'Android']);
  var Cab: string;
  if R <> '' then
    Cab := Lineas(R)[0]
  else
    Cab := '';
  var N: Integer;
  if Cab.Contains('registered folders') then
    N := StrToInt(Palabras(Cab.Split([':'])[High(Cab.Split([':']))])[0])
  else
    N := -1;
  Check(Format('L1 platform=Android: las carpetas de la clave Android32 del IDE (%d trozos en el registro)', [Esperadas]),
    Es(R, SN_COMPONENTS_PLATFORM_HEAD_FMT) and (0 < N) and (N <= Esperadas), Cab);
  Check('L2 platform=Android: $(Platform) vale Android (lib\android\release, ningun lib\Android32)',
    R.ToLower.Contains('lib\android\release') and not R.ToLower.Contains('\lib\android32'), Copy(R, 1, 600));
  Check('L3 platform=Android: nada de su propia clave sale como de otra plataforma (registered in: Android32)',
    not Alguno(Todas(R, Registrado), function(const E: string): Boolean
begin
  Result := E.Contains('Android32');
end), Copy(R, 1, 900));
  var Filtro := CarpetaDeLasDos;
  if Filtro <> '' then
  begin
    R := Llama('delphi_components', ['filter', Filtro]);
    Check(Format('L4 filter=%s: las plataformas por su nombre (Android), no por la clave del registro (Android32)', [Filtro]),
      R.Contains('Android64') and (Todas(R, Registrado) <> nil) and
      not Alguno(Todas(R, Registrado), function(const E: string): Boolean
begin
  Result := E.Contains('Android32');
end) and R.Replace('Android64', '').Contains('Android,'), Cola(R, 700));
  end
  else
    Writeln('NOTA: L4 no se mide: ninguna biblioteca esta registrada igual en Android32 y Android64 en esta maquina');
  R := Llama('delphi_components', ['platform', 'Win64']);
  Check('L5 control: platform=Win64 da sus carpetas, con lib\Win64\Release', Es(R, SN_COMPONENTS_PLATFORM_HEAD_FMT) and
    R.ToLower.Contains('lib\win64\release'), Copy(R, 1, 400));
end;

initialization
  Apunta('library_plataforma_1231', 'el Library del IDE de una plataforma cuya clave no es su nombre 1231 (V198)',
    TLibraryPlataforma1231);

end.
