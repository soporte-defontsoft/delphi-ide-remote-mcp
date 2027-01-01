unit Bat.Paisaje.Formas;

{ Las otras formas del mismo formato que una regla tiene que cazar, y las que se le parecen y no son: cada una entro por una
  copia que la regla no veia. }

interface

procedure MideLasFormas;

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Paisaje.Reglas, Bat.Paisaje.Buscador;

function LaRegla(const ANombre: string): TRegla;
begin
  for var R in ReglasDelPaisaje do
    if R.Nombre = ANombre then
      Exit(R);
  raise EBateria.Create('no hay ninguna regla que se llame: ' + ANombre);
end;

{ La regla caza ACuantas en ese fuente. }
procedure EnFuente(const AComprobacion, ARegla, AFichero, ATexto: string; ACuantas: Integer);
var
  Vacias: TArray<string>;
begin
  var R := LaRegla(ARegla);
  var F := TFuente.Create(AFichero, ATexto);
  try
    var Cazados := FueraDeCasa(R, Aciertos(R, [F]), Vacias);
    Check(AComprobacion, Length(Cazados) = ACuantas, string.Join(' || ', Cazados));
  finally
    F.Free;
  end;
end;

procedure Forma(const AComprobacion, ARegla, AForma: string; ACuantas: Integer);
begin
  EnFuente(AComprobacion, ARegla, 'Plantado.pas', 'unit Plantado;'#10'implementation'#10'procedure CopiaAMano;'#10'begin'#10 +
    AForma + #10'end;'#10'end.'#10, ACuantas);
end;

procedure Tambien(const ARegla, AForma: string);
begin
  Forma(Format('mutante "%s": tambien %s', [ARegla, AForma.Trim]), ARegla, AForma, 1);
end;

procedure Formas1;
begin
  // las otras dos formas de una linea de elemento a mano (V97): el AppendLine del .sdk de get-sdk y la <Key> de la
  // plantilla de Scaffold, hasta el 28-oct-2026
  Tambien('una linea de elemento XML a mano',
    '  Sb.AppendLine(''    '' + XmlElemento(''Profile_host'', H));');
  Tambien('una linea de elemento XML a mano',
    '    ''            <Key>'' + CFG_DEBUG + ''</Key>'' + CRLF +');
  // las formas de la extension con el locale con una constante de la casa (A6 del revisor de la 1.28): las de
  // Lsp.Extensiones.EsManifiesto y Lsp.Styles.LeeNombreDeCacheDelEstilo hasta el 7-nov-2026
  Tambien('una extension juzgada con el locale',
    '  Result := APath.Trim.EndsWith(EXT_MANIFIESTO, True);');
  Tambien('una extension juzgada con el locale',
    '  Result := N.EndsWith(EXT_CACHE_ESTILO, True);');
  // las clausulas nuevas de un paquete compuestas a mano (D9 del revisor de la 1.28): las de Lsp.ProjectUnits hasta
  // el 7-nov-2026
  Tambien('una clausula uses nueva compuesta a mano',
    '  T := ''contains'' + NL + ''  '' + Entrada + '';'';');
  Tambien('una clausula uses nueva compuesta a mano',
    '  C := ''requires'' + NL + ''  '' + string.Join('','' + NL + ''  '', E) + '';'';');
  // ...y la forma con SinMayusculas de cinco reglas (V108 de la 1.23.1): el pliegue de lo que no es una ruta cambio
  // de forma, y las reglas que buscaban .ToLower dejaron de ver su copia (la casa de ExecutePatch se quedo sin uso;
  // las otras cuatro, ciegas en silencio)
  Tambien('la seccion interface/implementation buscada a mano',
    '  if SinMayusculas(L.Trim) = ''implementation'' then');
  Tambien('un "dentro de" de dos rutas por texto',
    '  if SinMayusculas(Full).StartsWith(SinMayusculas(Base)) then X := 1;');
  Tambien('la clave de una ruta real a mano',
    '  Vistos.Add(SinMayusculas(RealPath(Sub)));');
  Tambien('una ruta con el pliegue del idioma',
    '  Clave := SinMayusculas(AFichero);');
  Tambien('la clave del nombre de un estilo',
    '  N := SinMayusculas(O.StyleName);');
  // ...y las formas que tres reglas no veian (C11 del revisor del paisaje del cierre de la 1.26): el agente a la
  // derecha, con <> o en otra variable; el IF y el ELSE solos; la caja y la fase del ayudante
  // las dos mitades de F4 de los revisores de la 1.33, que la regla no veia
  Tambien('el agente de la llamada comparado a mano',
    '  if Dueno = CurrentAgent then');
  Tambien('el agente de la llamada comparado a mano',
    '  if TCurrentAgent <> Dueno then');
  Tambien('el agente de la llamada comparado a mano',
    '  if SameText(Dueno, Who) then');
  Tambien('los nombres de los condicionales de Pascal a mano',
    '    else if D.Nombre = ''ELSE'' then');
  Tambien('los nombres de los condicionales de Pascal a mano',
    '    if D.Nombre = ''IF'' then');
  Tambien('una linea del pintado del ayudante a mano',
    '  Responde(FR_PHASE, ''form'');');
  Tambien('una linea del pintado del ayudante a mano',
    '  Responde(FR_BOX, R + ''|'' + C);');
  Tambien('el valor cabeza-y-partes del ayudante a mano',
    '  FIgnoradas.Add(Origen + FR_PARTES_SEP + Fichero + FR_PARTES_SEP + Message);');
  Tambien('el valor cabeza-y-partes del ayudante a mano',
    '    var Partes := S.Split([FR_PARTES_SEP], 3);');
  // el trozo de una ruta bajo una carpeta, en sus otras formas (V106 de la 1.23.1): el Copy de la carpeta mas uno,
  // una carpeta con nombre y su +1; el nombre de un COMPONENTE bajo su raiz (FormRender.Comun) no es una ruta y no
  // se confunde
  Forma('mutante "el trozo de una ruta bajo una carpeta a mano": caza Fuera.Add(Copy(F, Length(IncludeTrailin' +
    'gPathDelimiter(Folder)) + 1, MaxInt));',
    'el trozo de una ruta bajo una carpeta a mano',
    '  Fuera.Add(Copy(F, Length(IncludeTrailingPathDelimiter(Folder)) + 1, MaxInt));', 1);
  Forma('mutante "el trozo de una ruta bajo una carpeta a mano": caza D := Destino + E.Substring(Length(Orige' + 'n));',
    'el trozo de una ruta bajo una carpeta a mano',
    '  D := Destino + E.Substring(Length(Origen));', 1);
  Forma('mutante "el trozo de una ruta bajo una carpeta a mano": caza R := Common.Substring(Length(Shared) + ' + '1);',
    'el trozo de una ruta bajo una carpeta a mano',
    '  R := Common.Substring(Length(Shared) + 1);', 1);
  Forma('mutante "el trozo de una ruta bajo una carpeta a mano": caza Exit(Nuevos[K] + Full.Substring(Length(' +
    'Viejos[K])));',
    'el trozo de una ruta bajo una carpeta a mano',
    '  Exit(Nuevos[K] + Full.Substring(Length(Viejos[K])));', 1);
  Forma('mutante "el trozo de una ruta bajo una carpeta a mano": no confunde Result := FindNestedComponent(AR' +
    'aiz, ARuta.Substring(Length(ARaiz.Name) + 1));',
    'el trozo de una ruta bajo una carpeta a mano',
    '  Result := FindNestedComponent(ARaiz, ARuta.Substring(Length(ARaiz.Name) + 1));', 0);
  // la otra forma del filtro de un paseo (V114): el de discover por la ruta ABSOLUTA; el de quien nombra una carpeta
  // de artefactos como raiz (delphi_list, la quiere ver) no se confunde
  Forma('mutante "el filtro de lo que no es codigo de un paseo a mano": caza if SkipIdeArtifacts(F) then Cont' + 'inue;',
    'el filtro de lo que no es codigo de un paseo a mano',
    '  if SkipIdeArtifacts(F) then Continue;', 1);
  Forma('mutante "el filtro de lo que no es codigo de un paseo a mano": no confunde RootInArtifacts := SkipId' +
    'eArtifacts(IncludeTrailingPathDelimiter(Root));',
    'el filtro de lo que no es codigo de un paseo a mano',
    '  RootInArtifacts := SkipIdeArtifacts(IncludeTrailingPathDelimiter(Root));', 0);
  // una lista del operador (settings.ini o el entorno) se trocea por EL lector, EntradasDeLista (V128 de la 1.23.1):
  // eran cinco troceados y tres no recortaban ('a, b' dejaba ' b', que no casaba nunca). Solo en Lsp.Settings: fuera
  // de ella un Split de ';' o ',' es de otros formatos (rutas de busqueda, conjuntos de un form...)
  // las otras formas de lanzar: los lanzadores con nombre propio (fuera de su casa) y los otros interpretes (revisor
  // de baterias, 18-oct-2026)
  Tambien('lanzar un programa',
    '  if not CreateProcessConHandles(Cmd, nil, 0, nil, SI, PI) then Exit;');
  Tambien('lanzar un programa',
    '  Ok := CreateProcessEnContenedor(C, Cmd, nil, 0, nil, SI, PI);');
  Tambien('lanzar un shell',
    '  Cmd := ''"'' + Sys32 + ''\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -Command '' + X;');
  Tambien('lanzar un shell',
    '  Cmd := ''pwsh -c '' + X;');
  Tambien('lanzar un shell',
    '  Cmd := Sys32 + ''\cscript.exe //nologo '' + X;');
  Tambien('lanzar un shell',
    '  Cmd := Git + ''\bin\bash.exe -c '' + X;');
  // las otras formas del XML de proyecto a mano: un Pos de una etiqueta (ReadDproj), la linea de continuacion de una
  // regex (el .groupproj) y un Contains; y lo que NO es leerlo: componer
  Tambien('leer o editar XML de proyecto a mano',
    '  Op := Pos(''<platform value="'', Low, Scan);');
  Tambien('leer o editar XML de proyecto a mano',
    '    ''[ \t]*<Projects\s+Include="([^"]*)"\s*(/>|>.*?</Projects>)'', [roSingleLine]) do');
  Tambien('leer o editar XML de proyecto a mano',
    '  if not Dproj.ToLower.Contains(''<import '') then');
end;

procedure Formas2;
begin
  // las otras formas de la raiz por su nombre: el sufijo (DesignClassOf), 'frame' dentro (EsFrame del ayudante) y la
  // regex del ancestro (InspectUnit), hasta el 18-oct-2026; y lo que NO es juzgar: el fuente de una clase nueva que
  // compone el scaffold
  Tambien('la raiz de un designer por el nombre de su clase',
    '  else if Name.EndsWith(''DataModule'', True) then');
  Tambien('la raiz de un designer por el nombre de su clase',
    '  Result := A.ToLower.Contains(''frame'');');
  Tambien('la raiz de un designer por el nombre de su clase',
    '  if TRegEx.IsMatch(UltimoTrozo(T.Ancestro), ''(?i)\AT(?:Form|DataModule|Frame)'') then');
  // las otras dos formas de la pregunta de existir a mano: al reves (Lsp.DesignerEdit) y negada (Lsp.DesignerMeta),
  // hasta el 25-oct-2026
  Tambien('preguntar si existe lo que se va a leer, a mano',
    '  F.HayPas := TFile.Exists(F.Pas) and (ReadPathDenied(F.Pas) = '''');');
  Tambien('preguntar si existe lo que se va a leer, a mano',
    '    if (ReadPathDenied(APas) <> '''') or not TFile.Exists(APas) then');
  // la otra forma del mensaje del lector a mano: su formato del RTL fuera de su casa
  Forma('mutante "el mensaje del lector de forms partido a mano": tambien el formato del RTL fuera de su casa',
    'el mensaje del lector de forms partido a mano',
    '  F := SPropertyException;', 1);
  // la otra forma del evento por su nombre: mirar si empieza por On
  Forma('mutante "un evento por el prefijo On": tambien mirar si el nombre empieza por On',
    'un evento por el prefijo On',
    '  if Prop.StartsWith(''On'') then X := 1;', 1);
  // las otras formas de la plataforma por su nombre: el ABI por SameText (BuildRunner y add-deployfile) y su literal
  // suelto; y lo que NO se caza: una fila de la tabla
  Tambien('la familia de una plataforma por su nombre a mano',
    '  if SameText(APlatform, ''Android64'') then');
  Tambien('la familia de una plataforma por su nombre a mano',
    '    Abi := ''armeabi-v7a'';');
  EnFuente('mutante "la familia de una plataforma por su nombre a mano": una fila de la tabla no se caza',
    'la familia de una plataforma por su nombre a mano', 'Plantado.pas',
    'unit Plantado;' + #10 + 'implementation' + #10 + 'const' + #10 +
    '  X: TPlataformaConocida = (Nombre: ''Android64''; Sistema: spAndroid; Maquina: 0; Abi: ''arm64-v8a'');' + #10 +
    'end.' + #10, 0);
  Forma('mutante "la raiz de un designer por el nombre de su clase": componer el fuente de una clase nueva no' + ' se caza',
    'la raiz de un designer por el nombre de su clase',
    '  S := ''  T'' + ANombre + '' = class(TFrame)'' + CRLF;', 0);
  Forma('mutante "leer o editar XML de proyecto a mano": componer un elemento con XmlAtributo no se caza',
    'leer o editar XML de proyecto a mano',
    '  S := ''<Platform '' + XmlAtributo(''value'', P) + ''>True</Platform>'';', 0);
  // las otras formas de la cabecera de un PNG: la firma en literal y byte a byte (el escritor del nodo) y por sus
  // letras (su lector)
  Tambien('la cabecera de un PNG',
    '  F: array[0..7] of Byte = ($89, $50, $4E, $47, $0D, $0A, $1A, $0A);');
  Tambien('la cabecera de un PNG',
    '  Cab[0] := $89; Cab[1] := $50; Cab[2] := $4E; Cab[3] := $47;');
  Tambien('la cabecera de un PNG',
    '  if (B[1] <> Ord(''P'')) or (B[2] <> Ord(''N'')) or (B[3] <> Ord(''G'')) then Exit;');
  // la otra forma de trocear el argumento de una directiva: el bucle a mano, por la comilla que abre una ruta (el de
  // DirectivasDeFichero hasta el 18-oct-2026)
  Forma('mutante "trocear el argumento de una directiva a mano": tambien el bucle a mano (la comilla que abre' + ' una ruta)',
    'trocear el argumento de una directiva a mano',
    '  if CharInSet(G[P], ['''''''', ''"'']) then Q := P;', 1);
  // una casa con su clase delante es ESE metodo y no otro del mismo nombre: la excepcion de una tool no tapa a sus
  // hermanas de la unidad
  EnFuente('mutante de la casa con clase: el mismo metodo de OTRA clase se caza',
    'las listas crudas de los sitios', 'Mcp.Tools.Workspace.pas',
    'unit Plantado;' + #10 + 'implementation' + #10 + 'function TDelphiListTool.ExecuteWithParams: string;' + #10 +
    'begin' + #10 + '  for R in WorkspaceRoots do' + #10 + 'end;' + #10 + 'end.' + #10, 1);
  EnFuente('...y el de la clase declarada no',
    'las listas crudas de los sitios', 'Mcp.Tools.Workspace.pas',
    'unit Plantado;' + #10 + 'implementation' + #10 + 'function TDelphiWorkspaceTool.ExecuteWithParams: string;' + #10 +
    'begin' + #10 + '  for R in WorkspaceRoots do' + #10 + 'end;' + #10 + 'end.' + #10, 0);
  // las otras formas de la lista de designers: las mascaras de Lsp.Rename y de delphi_search, el orden inverso y el
  // predicado reescrito (revisor propio de la 4.1, 9-oct-2026)
  Tambien('las extensiones de un designer a mano',
    '  for E in TArray<string>.Create(''*.dfm'', ''*.fmx'') do X := 1;');
  Tambien('las extensiones de un designer a mano',
    '  M := [''*.pas'', ''*.fmx'', ''*.dfm''];');
  Tambien('las extensiones de un designer a mano',
    '  if MatchText(Ext, DESIGNER_EXTS) then X := 1;');
  Tambien('las extensiones de un designer a mano',
    '  for var E in DESIGNER_EXTS do if SameText(E, Ext) then X := 1;');
  Tambien('las extensiones de un designer a mano',
    '  OTRA: array [0 .. 1] of string = (''.dfm'', ''.fmx'');');
  // las otras formas de leer texto por su cuenta, y la que NO lo es (un TMemIniFile vacio que se llena con
  // SetStrings desde la puerta)
  Tambien('leer sin la puerta',
    '  L := TFile.ReadAllLines(F);');
  Tambien('leer sin la puerta',
    '  Ini := TMemIniFile.Create(F, TEncoding.UTF8);');
  Tambien('leer sin la puerta',
    '  Ini := TIniFile.Create(F);');
  Tambien('leer sin la puerta',
    '  Lista.LoadFromFile(F);');
  Tambien('leer sin la puerta',
    '  R := TStreamReader.Create(F);');
  Tambien('leer sin la puerta',
    '  T := DecodeSourceBytes(TFile.ReadAllBytes(F));');
  Tambien('leer sin la puerta',
    '  B := TFile.ReadAllBytes(F);');
  Tambien('leer sin la puerta',
    '  S := TFileStream.Create(F, fmOpenRead or fmShareDenyNone);');
  Tambien('leer sin la puerta',
    '  S := TFileStream.Create(F, fmShareDenyWrite);');
  Tambien('leer sin la puerta',
    '  S := TFile.OpenRead(F);');
  Tambien('leer sin la puerta',
    '  S := TFile.Open(F, TFileMode.fmOpen, TFileAccess.faRead);');
  Tambien('leer sin la puerta',
    '  H := FileOpen(F, fmOpenRead);');
  Tambien('leer sin la puerta',
    '  H := CreateFile(PChar(F), GENERIC_READ, FILE_SHARE_READ, nil, OPEN_EXISTING, 0, 0);');
  Tambien('leer sin la puerta',
    '  H := LoadLibraryEx(PChar(F), 0, LOAD_LIBRARY_AS_DATAFILE);');
  Tambien('leer sin la puerta',
    '  if GetFileVersionInfo(PChar(F), 0, N, @B[0]) then X := 1;');
  Tambien('leer sin la puerta',
    '  S := THashSHA2.GetHashStringFromFile(F, THashSHA2.TSHA2Version.SHA256);');
  Forma('...y un TMemIniFile vacio (lo llena SetStrings) no es una lectura',
    'leer sin la puerta',
    '  Ini := TMemIniFile.Create('''');', 0);
  Forma('...y un TFileStream para ESCRIBIR no es una lectura (lo caza la regla de escribir): S := TFileStream' +
    '.Create(F, fmCreate);',
    'leer sin la puerta',
    '  S := TFileStream.Create(F, fmCreate);', 0);
  Forma('...y un TFileStream para ESCRIBIR no es una lectura (lo caza la regla de escribir): S := TFileStream' +
    '.Create(F, fmOpenReadWrite);',
    'leer sin la puerta',
    '  S := TFileStream.Create(F, fmOpenReadWrite);', 0);
end;

procedure Formas3;
begin
  // la otra forma de la raiz de los informes: Combine sobre la casa (V47 de la 1.23)
  Forma('mutante "la raiz de los informes o del correo compuesta a mano": tambien por Combine sobre la casa',
    'la raiz de los informes o del correo compuesta a mano',
    '  D := TPath.Combine(ServerDir, ''messages'');', 1);
  // las otras formas de escribir por su cuenta (y una apertura para LEER, que no)
  Tambien('escribir sin la puerta',
    '  TFile.WriteAllBytes(Ruta, B);');
  Tambien('escribir sin la puerta',
    '  TFile.Copy(A, B, True);');
  Tambien('escribir sin la puerta',
    '  TFile.Move(A, B);');
  Tambien('escribir sin la puerta',
    '  L.SaveToFile(Ruta);');
  Tambien('escribir sin la puerta',
    '  W := TStreamWriter.Create(Ruta);');
  Tambien('escribir sin la puerta',
    '  S := TFileStream.Create(Ruta, fmCreate);');
  Tambien('escribir sin la puerta',
    '  MoveFileEx(PChar(A), PChar(B), 0);');
  Tambien('escribir sin la puerta',
    '  CopyFile(PChar(A), PChar(B), False);');
  Tambien('escribir sin la puerta',
    '  TFile.AppendAllText(Ruta, T);');
  Forma('...y un TFileStream para LEER no es una escritura',
    'escribir sin la puerta',
    '  S := TFileStream.Create(Ruta, fmOpenRead or fmShareDenyNone);', 0);
  // las que la primera forma no veia (revisor de P3: de 16 plantadas no cazaba ninguna)
  Tambien('escribir sin la puerta',
    '  H := CreateFile(PChar(R), GENERIC_WRITE, 0, nil, CREATE_ALWAYS, 0, 0);');
  Tambien('escribir sin la puerta',
    '  S := TFileStream.Create(Ruta, fmOpenWrite);');
  Tambien('escribir sin la puerta',
    '  S := TFileStream.Create(Ruta, fmOpenReadWrite or fmShareDenyWrite);');
  Forma('mutante "escribir sin la puerta": tambien S := TFileStream.Create(Ruta, fmCreate);',
    'escribir sin la puerta',
    '  S := TFileStream.Create(Ruta,' + #10 + '    fmCreate);', 1);
  Tambien('escribir sin la puerta',
    '  S := TFile.Create(Ruta);');
  Tambien('escribir sin la puerta',
    '  S := TFile.OpenWrite(Ruta);');
  Tambien('escribir sin la puerta',
    '  W := TFile.CreateText(Ruta);');
  Tambien('escribir sin la puerta',
    '  TFile.Replace(A, B, C);');
  Tambien('escribir sin la puerta',
    '  Ini := TIniFile.Create(Ruta); Ini.WriteString(''a'', ''b'', ''c'');');
  Tambien('escribir sin la puerta',
    '  Ini.UpdateFile;');
  Tambien('escribir sin la puerta',
    '  Zip.Open(Ruta, zmWrite);');
  Tambien('escribir sin la puerta',
    '  Zip.ExtractAll(Dir);');
  Tambien('escribir sin la puerta',
    '  H := FileCreate(Ruta);');
  Tambien('escribir sin la puerta',
    '  RenameFile(A, B);');
  Tambien('escribir sin la puerta',
    '  CopiaNuestra(A, B);');
  Tambien('escribir sin la puerta',
    '  S := TFile.Open(Ruta, TFileMode.fmOpenOrCreate, TFileAccess.faWrite);');
  Tambien('escribir sin la puerta',
    '  H := BeginUpdateResource(PChar(Exe), False);');
  Forma('...y un CreateFile para LEER no es una escritura',
    'escribir sin la puerta',
    '  H := CreateFile(PChar(R), GENERIC_READ, FILE_SHARE_READ, nil, OPEN_EXISTING, 0, 0);', 0);
  // las otras formas de borrar por su cuenta
  Tambien('borrar sin la puerta',
    '  System.SysUtils.DeleteFile(Ruta);');
  Tambien('borrar sin la puerta',
    '  DeleteFileW(PChar(Ruta));');
  Tambien('borrar sin la puerta',
    '  RemoveDir(Dir);');
  Tambien('borrar sin la puerta',
    '  TDirectory.Delete(Dir, False);');
  Tambien('borrar sin la puerta',
    '  RemoveDirectory(PChar(Dir));');
  Tambien('borrar sin la puerta',
    '  BorraLoNuestro(Ruta);');
  Tambien('borrar sin la puerta',
    '  BorraNombre(Ruta);');
  Tambien('borrar sin la puerta',
    '  SetFileInformationByHandle(H, 21, @B, 4);');
  Tambien('borrar sin la puerta',
    '  H := CreateFile(PChar(R), GENERIC_READ, 0, nil, OPEN_EXISTING, FILE_FLAG_DELETE_ON_CLOSE, 0);');
end;

procedure MideLasFormas;
begin
  Formas1;
  Formas2;
  Formas3;
end;

end.
