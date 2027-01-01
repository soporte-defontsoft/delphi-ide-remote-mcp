unit Bat.Round37;

{ E2E battery: la papelera recuperable, que no se podia ni encontrar ni
  restaurar del todo.

  TRES sintomas apuntados como bugs conocidos por separado, UNA causa: al
  aparcar un fichero, delphi_delete le pone el sello de hora DETRAS de la
  extension -"UFicha.pas-215825250"-, y nadie sabia quitarselo.

    T1  delphi_list includetrash=true encuentra lo BORRADO
        (ensenaba las copias de seguridad, que conservan su nombre, y escondia
        justo lo borrado, que es lo unico que ese flag promete)
    T2  ...sin ensenar los marcadores .by, que no son ficheros del usuario
    T3  restaurar una unit de formulario se lleva su .dfm: desde V19 (1.23) el
        par va por un comodin, UFicha.* desde su cajon (antes el .pas se lo
        llevaba solo, y el camino de "esto es una unit" miraba la extension,
        leia ".pas-215825250" y no entraba: quedaba una unit sin designer, que
        el IDE ya no abre)
    T4  ...y lo dice en la respuesta: los dos MOVED, sin aviso del par
    T5  restaurar NO deja una papelera dentro de la papelera
        (hacia copia de la copia, con el sello doblado, y cada restauracion
        anadia otra capa)
    T6  restaurar barre el marcador .by de los dos ficheros
    T7  sin includetrash la papelera sigue escondida (no se ha abierto de par
        en par por el camino)
    T8  EL NOMBRADOR: la copia previa a un restore -que se componia a mano, con
        OTRA forma de sello (".pas.antes-restaurar-221530")- tambien se
        encuentra y tambien se restaura. Tres sitios componian rutas dentro de
        __delphi-patch con tres convenciones y el lector solo entendia una:
        arreglado el borde, el punto seguia abierto. Ahora el sello lo pone UN
        nombrador y lo que distingue una copia de otra es su CAJON.

  De tests\python\test_round37.py. }

interface

implementation

uses
  System.SysUtils, Lsp.Papelera, Bat.Ide, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  TOK = 'r37';

type
  TRound37 = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure TRound37.Mide;
begin
  var Exedir := Base + '\srv';
  CreaCarpeta(Exedir);
  var Port := PuertoLibre;
  EscribeDos(Exedir + '\settings.ini', string.Join(#10,
    ['[Server]', 'BindIP=127.0.0.1', '', '[Workspace.R37]', Format('Token=%s', [TOK]), Format('Roots=%s', [Jaula]), '']));
  ArrancaHttp(Port);
  // el plazo de esta bateria
  Cliente(Port, TOK, 180, 'r37');
  var Proy := Jaula + '\p';
  Llama('delphi_create', ['kind', 'project-vcl', 'name', 'Pap', 'dir', Proy]);
  var Dpr := Proy + '\Pap.dpr';
  Llama('delphi_create', ['kind', 'form-vcl', 'name', 'UFicha', 'project', Dpr]);
  var Pas := Proy + '\UFicha.pas';
  var Dfm := Proy + '\UFicha.dfm';
  Check('setup: el form y su designer existen', Existe(Pas) and Existe(Dfm));
  var Borrado := Llama('delphi_delete', ['path', Proy + '\UFicha.*']);
  Check('setup: borrado a la papelera', Abre(Borrado, SK_FILE_BORRADO_PAPELERA_FMT) and not Existe(Pas) and not Existe(Dfm),
    Copy(Borrado, 1, 200));
  // T1
  var Lst := TJson.Cargado(Llama('delphi_list', ['root', Proy, 'includetrash', True]));
  var Rutas := Cada(DeCadaGrupo(Lst), function(const FLeido: TJson): string
begin
  Result := FLeido.Debe('path').Txt;
end);
  var Enpap := LosQue(Rutas, function(const P: string): Boolean
begin
  Result := P.Replace('/', '\').Contains(CAJON_BORRADOS);
end);
  Check('T1 includetrash encuentra la unit BORRADA', Alguno(Enpap, function(const P: string): Boolean
begin
  Result := P.Contains('UFicha.pas-');
end), Copy(Junta(Rutas), 1, 300));
  Check('T1b ...y tambien su designer borrado', Alguno(Enpap, function(const P: string): Boolean
begin
  Result := P.Contains('UFicha.dfm-');
end), Copy(Junta(Rutas), 1, 300));
  // T2 sobre un listado que SI trae la papelera: vacio tambien "no tenia .by" ...y con las marcas EN DISCO: sin ellas, T2 ("no
  // se cuelan") y T6 ("se barren") pasaban sin medir nada (revisor de baterias de la 1.27)
  var Marcas := Cada(LosQue(Debajo(Proy + '\' + PAPELERA), function(const Ruta: string): Boolean
begin
  Result := EsMarcaDeDueno(Ruta) and ExtractFileName(Ruta).Contains('UFicha');
end), function(Ruta: string): string
begin
  Result := ExtractFileName(Ruta);
end);
  Check('T2 no se cuelan los marcadores .by', (Enpap <> nil) and (Marcas <> nil) and
    not Alguno(Rutas, function(const P: string): Boolean
begin
  Result := EsMarcaDeDueno(P);
end), Format('marcas en disco %s | %s', [Junta(Marcas), Copy(Junta(Rutas), 1, 300)]));
  // T7
  var Sin := TJson.Cargado(Llama('delphi_list', ['root', Proy]));
  // escondida = el listado la CUENTA como oculta (hiddenTrash), no solo que no aparezca: un listado vacio tampoco la ensenaba
  // lo vivo si sale
  Check('T7 sin includetrash la papelera sigue escondida', (Sin['hiddenTrash'].Num(0) >= 1) and (DeCadaGrupo(Sin) <> nil) and
    not Alguno(DeCadaGrupo(Sin), function(const FLeido: TJson): Boolean
begin
  Result := FLeido.Debe('path').Txt.Replace('/', '\').Contains(CAJON_BORRADOS);
end), Copy(Sin.Txt, 1, 260));
  // T3 La copia se localiza EN DISCO y no en la respuesta de T1, a proposito: asi T3-T6 miden la restauracion aunque el
  // listado no sepa encontrarla, que es justo lo que pasa contra un build anterior. Una bateria que se cae en el primer fallo
  // deja de medir los demas.
  var Copia: string := '';
  for var Ruta2 in Debajo(Proy) do
  begin
    if ExtractFileName(Ruta2).StartsWith('UFicha.pas-') and not EsMarcaDeDueno(Ruta2) then
      Copia := Ruta2;
  end;
  Check('setup: la copia de la unit esta en la papelera', Copia <> '', Proy);
  var Rest: string;
  if Copia <> '' then
    Rest := Llama('delphi_move', ['path', ExtractFileDir(Copia) + '\UFicha.*', 'dest', Proy])
  else
    Rest := '(no se encontro la copia)';
  Check('T3 la unit vuelve', Existe(Pas), Copy(Rest, 1, 200));
  Check('T3b y su .dfm vuelve CON ella', Existe(Dfm), Copy(Rest, 1, 260));
  Check('T4 ...y la respuesta lo dice: los dos MOVED, sin aviso del par', Abre(Rest, SK_MOVE_MOVIDO_FMT) and
    (Veces(Etiqueta(SK_MOVE_MOVIDO_FMT), Rest) = 2) and Rest.Contains('UFicha.pas') and Rest.Contains('UFicha.dfm') and
    not Es(Rest, SN_FILE_PAR_PARTIDO_FMT), Copy(Rest, 1, 500));
  // T5
  var Anidada: TArray<string> := nil;
  for var Sub in Debajo(Proy + '\' + PAPELERA, True) do
    if Veces(PAPELERA, Sub) > 1 then
      Anidada := Anidada + [Sub];
  // T5/T5b miran la papelera DESPUES de una restauracion que ocurrio (la unit volvio): sin restaurar, tampoco habia nada
  // anidado ni doblado
  var Restaurada := Existe(Pas);
  Check('T5 restaurar no crea una papelera dentro de la papelera', Restaurada and (Anidada = nil),
    Copy(Junta(Anidada), 1, 240));
  var Dobles: TArray<string> := nil;
  for var Ruta3 in Debajo(Proy + '\' + PAPELERA) do
  begin
    if (Veces('-', ExtractFileName(Ruta3)) >= 2) and
      SonDigitos(ExtractFileName(Ruta3).Split(['-'])[High(ExtractFileName(Ruta3).Split(['-']))]) and
      SonDigitos(ExtractFileName(Ruta3).Split(['-'])[High(ExtractFileName(Ruta3).Split(['-'])) - 1]) then
      Dobles := Dobles + [ExtractFileName(Ruta3)];
  end;
  Check('T5b ...ni sellos de hora encadenados', Restaurada and (Dobles = nil), Copy(Junta(Dobles), 1, 240));
  // T6
  var Quedan: TArray<string> := nil;
  for var Suelto in Debajo(Proy + '\' + PAPELERA) do
    if EsMarcaDeDueno(Suelto) then
      Quedan := Quedan + [ExtractFileName(Suelto)];
  Check('T6 los marcadores .by de lo restaurado se barren', (Marcas <> nil) and
    not Alguno(Quedan, function(const X: string): Boolean
begin
  Result := X.Contains('UFicha');
end), Format('antes %s | quedan %s', [Junta(Marcas), Copy(Junta(Quedan), 1, 240)]));
  // T8 Se edita UMain.pas y se restaura: eso deja una copia "previa al restore" que ANTES se llamaba UMain.pas.antes-
  // restaurar-221530 y que ningun lector de la papelera reconocia.
  var Umain := Proy + '\UMain.pas';
  var Orig := Crudo(Umain);
  Llama('delphi_edit', ['path', Umain, 'old', 'implementation', 'new', 'implementation' + #10 + #10 +
    '// linea que se perdera al restaurar']);
  var R := Llama('delphi_edit', ['path', Umain, 'restore', True, 'confirm', True]);
  Check('T8 setup: restaurado', Abre(R, SK_EDIT_RESTAURADO_DESDE_FMT), Copy(R, 1, 200));
  var Previas: TArray<string> := nil;
  for var Ruta4 in Debajo(Proy + '\' + PAPELERA) do
  begin
    // la marca de dueno de la copia no es otra copia (la lleva desde la sexta revision, como toda copia sellada)
    if ExtractFileName(Ruta4).StartsWith('UMain.pas') and (ExtractFileName(Ruta4) <> 'UMain.pas') and
      not EsMarcaDeDueno(Ruta4) then
      Previas := Previas + [Ruta4];
  end;
  Check('T8b la copia previa al restore lleva el sello del NOMBRADOR', (Previas <> nil) and
    Todos(Previas, function(const P: string): Boolean
begin
  Result := SonDigitos(P.Split(['-'])[High(P.Split(['-']))]) and (Length(P.Split(['-'])[High(P.Split(['-']))]) = 9);
end), Copy(Junta(Cada(Previas, function(P: string): string
begin
  Result := ExtractFileName(P);
end)), 1, 240));
  var Lst2 := TJson.Cargado(Llama('delphi_list', ['root', Proy, 'includetrash', True]));
  Check('T8c ...y includetrash la encuentra, como a las de borrado',
    Alguno(DeCadaGrupo(Lst2), function(const FLeido: TJson): Boolean
begin
  Result := FLeido.Debe('path').Trae('UMain.pas-');
end), Copy(Junta(Cada(DeCadaGrupo(Lst2), function(const FLeido: TJson): string
begin
  Result := FLeido.Debe('path').Txt;
end)), 1, 300));
end;

initialization
  Apunta('round37', 'test_round37', TRound37);

end.
