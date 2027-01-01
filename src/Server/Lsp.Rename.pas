unit Lsp.Rename;

{ Semantic rename, PREVIEW ONLY in this version - deliberately. DelphiLSP 37
  does not implement textDocument/rename, so the rename is built from the
  pieces this server already trusts: definition() anchors the symbol,
  FindDelphiReferences separates CONFIRMED occurrences (each one re-resolved
  against the same definition) from UNVERIFIED candidates, and the designer
  and string scans look for what a text rename would silently break.

  The rule that decides everything (adopted 2026-08-24): a rename is
  APPLICABLE only when the evidence is complete -

    - ZERO unverified references (one single unconfirmed candidate = no);
    - the symbol's definition lives inside the workspace roots (renaming
      the RTL or an installed component is refused);
    - no designer file (.dfm/.fmx) mentions the identifier: a published
      member rename breaks the form binding and the IDE repairs it only
      interactively;
    - no string literal mentions it (FindComponent('X'), RTTI by name,
      StyleLookup - a text occurrence the compiler never checks);
    - the new name is a legal Delphi identifier, not a reserved word, and
      does not already occur (as a word) in any affected file.

  Anything less returns applicable=false with the reasons, and apply (when
  it exists, over delphi_changeset) will refuse. Preview never writes. }

interface

uses
  System.JSON;

{ ATodas: sin el tope de 100 filas en "changes" - lo que apply necesita, que
  edita cada aparicion y no puede quedarse con las cien primeras. El tope
  protege el transporte de un agente pequeno; apply lo vuelve a poner en la
  RESPUESTA, no en el trabajo. EL ALCANCE (David, 24-dic-2026): el proyecto del
  fichero desde el que se pide y, si lo lista un project group, los de ese grupo
  (Lsp.Mudanzas.LosDelGrupoDe); lo de fuera ni se busca - hasta la 1.37 habia un
  allroots=true que recorria todas las raices -. ADesde: el instante en que
  empezo la llamada (EmpiezaLaEspera; 0 = ahora): lo que tarde el motor se le
  descuenta al compilador, que compila el proyecto para decir sus usos. }
function RenamePreview(const AFilePath: string; ALine, ACharacter: Integer;
  const ANewName: string; ATodas: Boolean = False; ADesde: UInt64 = 0): TJSONObject;

{ El rename APLICADO (1.0.17): el mismo preview, y si es aplicable, sus
  cambios apilados y confirmados por el motor de changeset - una edicion por
  linea tocada, preview, commit: huellas, copias en __delphi-patch y todo o
  nada, exactamente lo que un agente hacia a mano con la lista. La respuesta
  es la del preview mas "applied" y el resultado del commit; si no es
  aplicable no se escribe nada y los blockers dicen por que. }
function RenameApply(const AFilePath: string; ALine, ACharacter: Integer;
  const ANewName: string; ADesde: UInt64 = 0): TJSONObject;

{ Renombra la RAIZ de un form, un frame o un modulo de datos (1.34): su Name
  (ANuevo) y su clase (T + Name, como el IDE), su variable global si lleva el
  Name, cada uso de las dos en el codigo (por el motor, con las reglas del
  rename), las cabeceras de los forms que lo incrustan (inline, object,
  inherited) y los valores 'Name.X' de otros forms, y en cada proyecto que
  lista AUnidad el Name que su entrada del .dpr lleva entre llaves y su
  <Form> del .dproj. AAplicar = False:
  preview, no escribe; True: si es aplicable, todo o nada por el changeset.
  El IDE (medido con David el 14-dic-2026) cambia esos sitios POR TEXTO, deja
  el resto y el proyecto sin compilar, y "Ignore" al abrir el form que lo
  incrusta borra el frame. La llaman delphi_designer set prop=Name sobre la
  raiz y delphi_rename_symbol sobre su clase o su variable. El alcance, el de
  un rename: su proyecto y, si lo hay, su project group. }
function RenombraRaiz(const AUnidad, ANuevo: string; AAplicar: Boolean; ADesde: UInt64 = 0): TJSONObject;

{ La respuesta de un rename tal como sale al agente: cada lista por carpeta y
  fichero (el organizador, AgrupaPorFichero) y lo demas enmascarado, menos el
  contenido de cada linea - la de ahora (text, el ancla) y la que queda (new).
  La de delphi_rename_symbol y la de delphi_designer set prop=Name sobre la
  raiz de un form: una forma para las dos puertas. Libera ARet. }
function RespuestaDeRename(ARet: TJSONObject): string;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.StrUtils,
  System.RegularExpressions,
  System.Math,
  System.Generics.Collections,
  Lsp.JuezCompilador, // el compilador, juez de un rename (1.38)
  Lsp.Client,         // ColumnaDelMotor: la columna de dcc, a la nuestra
  Lsp.FormRender,     // EmpiezaLaEspera: el reloj de lo que espera el cliente
  Lsp.References,
  Lsp.Mudanzas,       // LosDelGrupoDe: el project group de un proyecto, el alcance de un rename
  Lsp.ProjectUnits,
  Lsp.Puertas,
  Lsp.Changeset,
  Lsp.Guard,
  Lsp.Session,
  Lsp.Texts,
  Lsp.Pascal,
  Lsp.Rutas, // ClaveDeRuta: la clave de una ruta
  Lsp.Json,
  Lsp.Listas,
  Lsp.Lineas,
  Lsp.PascalDecl,
  Lsp.DesignerForma,
  Lsp.DesignerBin,
  Lsp.JuicioDeForms,
  Lsp.Mascara,
  Lsp.Dproj, // EL lector del .dproj (su <Form>) y DprojDe, su nombrador
  Lsp.ClausulaUses, // la entrada de un .dpr por EL lector y EL escritor de su clausula (D3 de la 1.34)
  Lsp.TodoONada, // FicherosTodoONada: el changeset y los .dproj, en un todo o nada
  Lsp.Extensiones;

const
  // cuantos usos se le preguntan al motor en un rename; con mas, se niega (RENAME-034)
  MAX_USOS_DE_UN_RENAME = 4000;

type
  { un cambio de UNA linea de un fichero, de los que junta un rename: su texto
    nuevo dicho (Explicita; '' = el que tiene) y los identificadores que
    cambian como PALABRA de su codigo (Renombres: viejo -> nuevo). Dos
    renombres en una linea (CreateForm(TForm2, Form2)) son UNA edicion }
  TRenombre = record
    Viejo, Nuevo: string;
    { Donde, en la linea (0-based): las que confirmo el motor. Vacia = todas sus
      apariciones (una columna que no se sabe). Se cambiaban todas siempre, y en
      Cliente.Saldo := Saldo la segunda es otra cosa: el proyecto no compilaba, o
      compilaba con otro valor (M03 de la auditoria de la 1.37, medido) }
    Columnas: TArray<Integer>;
  end;
  TCambioDeLinea = record
    Path: string;
    L0: Integer;
    Explicita: string;
    Renombres: TArray<TRenombre>;
  end;
  // ...y lo que se apila de cada uno: la linea como esta y como queda
  TFilaCambio = record
    Path: string;
    L0: Integer;
    Vieja, Nueva: string;
  end;
  // el <Form> de un .dproj que cambia: lo escribe SU escritor (FormEnDproj),
  // no el changeset, que no escribe un fichero de proyecto (EDIT-128)
  TFormDproj = record
    Dproj, Proyecto, Include: string;
    L0: Integer;
    Vieja, Nueva: string;
  end;

{ Suma a ACambios el de APath:AL0, juntandolo con el que ya hubiera de esa
  linea (la misma clave de ruta): una linea, una edicion. Un renombre que ya
  estaba suma su columna (dos filas de un rename en la misma linea). AColumna
  -1: no se sabe, y son todas las de la linea. }
procedure SumaCambio(var ACambios: TArray<TCambioDeLinea>; const APath: string; AL0: Integer;
  const AExplicita, AViejo, ANuevo: string; AColumna: Integer = -1);
var
  P: string;

  procedure SumaRenombre(var AR: TArray<TRenombre>);
  begin
    if AViejo = '' then
      Exit;
    for var K := 0 to High(AR) do
      if MismoIdentificador(AR[K].Viejo, AViejo) then
      begin
        if AColumna < 0 then
          AR[K].Columnas := nil
        else if (Length(AR[K].Columnas) > 0) and (TArray.IndexOf<Integer>(AR[K].Columnas, AColumna) < 0) then
          AR[K].Columnas := AR[K].Columnas + [AColumna];
        Exit;
      end;
    var R := Default(TRenombre);
    R.Viejo := AViejo;
    R.Nuevo := ANuevo;
    if AColumna >= 0 then
      R.Columnas := [AColumna];
    AR := AR + [R];
  end;

begin
  P := TPath.GetFullPath(APath);
  for var I := 0 to High(ACambios) do
    if (ACambios[I].L0 = AL0) and (ClaveDeRuta(ACambios[I].Path) = ClaveDeRuta(P)) then
    begin
      if AExplicita <> '' then
        ACambios[I].Explicita := AExplicita;
      SumaRenombre(ACambios[I].Renombres);
      Exit;
    end;
  var C := Default(TCambioDeLinea);
  C.Path := P;
  C.L0 := AL0;
  C.Explicita := AExplicita;
  SumaRenombre(C.Renombres);
  ACambios := ACambios + [C];
end;

{ La negativa si AIdent, en la linea ALinea de ARuta, es el nombre de la unidad (o un trozo de el) en su cabecera; '' si
  no. Una unidad es su fichero: cambiado solo el texto, el .pas se quedaba con el viejo y el proyecto no compilaba (F2613;
  revisor de la 1.38: se negaba porque el motor callaba ahi). La de un programa o un paquete es el proyecto entero, y eso
  si es una operacion (segundo lector de la 1.41: se le daban los pasos de una unidad) }
function EsLaCabeceraDeSuUnidad(const ARuta: string; ALinea: Integer; const AIdent: string): string;
var
  Enc: string;
  Cab: TCabeceraFuente;
begin
  var Codigo := CodigoPascal(PatchLoadText(ARuta, Enc));
  if not (CabeceraDeFuente(Codigo, Cab) and (High(LineasDelTexto(Copy(Codigo, 1, Cab.NombreIni))) = ALinea) and
     TRegEx.IsMatch(Cab.Nombre, '(?i)(^|\.)' + TRegEx.Escape(AIdent) + '(\.|$)')) then
    Exit('');
  Result := (if Cab.Palabra = 'unit' then MsgFmt(SR_RENAME_UNIDAD_FMT, [AIdent]) else MsgFmt(SR_RENAME_PROYECTO_FMT, [AIdent]));
end;

{ Si la rutina AIdent, cuya cabecera empieza en la linea ALinea de AVista, se importa por SU nombre: external sin name
  ni index. Renombrada compila, y el programa busca el nombre nuevo en la dll y no arranca (revisor de la 1.38,
  medido). Las directivas de detras de la cabecera, hasta la que no lo sea }
{ Las lineas (0-based) de ACodigo, la vista de codigo de un fuente, donde una clausula exports exporta AIdent sin name:
  la DLL lo saca con el nombre que tiene en Pascal, y quien la carga la busca por el. Gramatica del lenguaje: entradas
  separadas por comas, cada una un nombre (con su unidad o no), sus parametros si distingue una sobrecarga, y index,
  name y resident. Las lineas y no un si o un no: el nombre que se exporta puede ser de otro (un metodo que se llama
  igual), y lo que cuenta es si ESA linea cambia }
function LineasQueExportan(const ACodigo, AIdent: string): TArray<Integer>;
begin
  Result := [];
  for var C in TRegEx.Matches(ACodigo, '(?is)\bexports\b([^;(]*(?:\([^)]*\)[^;(]*)*);') do
  begin
    // los parametros, en blanco: sus comas no separan entradas
    var Clausula := C.Groups[1].Value;
    var Dentro := False;
    for var K := 1 to Length(Clausula) do
    begin
      Dentro := Dentro or (Clausula[K] = '(');
      var Cierra := Clausula[K] = ')';
      if Dentro then
        Clausula[K] := ' ';
      Dentro := Dentro and not Cierra;
    end;
    var Desde := C.Groups[1].Index;
    for var E in Clausula.Split([',']) do
    begin
      var M := TRegEx.Match(E, '(?is)^\s*(?:' + PATRON_IDENT + '\s*\.\s*)*(' + PatronIdentEntero(AIdent) + ')');
      if M.Success and not TRegEx.IsMatch(E, '(?i)\bname\b') then
        Result := Result + [LineaDePosicion(ACodigo, Desde + M.Groups[1].Index - 1) - 1];
      Inc(Desde, Length(E) + 1);
    end;
  end;
end;

function SeImportaPorSuNombre(const AVista: TArray<string>; ALinea: Integer; const AIdent: string): Boolean;
const
  TOPE_DE_CABECERA = 60;
begin
  Result := False;
  if (ALinea < 0) or (ALinea > High(AVista)) or (ColumnaDelNombreDeRutina(AVista[ALinea]) < 0) or
     not MismoIdentificador(IdentifierAt(AVista[ALinea], ColumnaDelNombreDeRutina(AVista[ALinea])), AIdent) then
    Exit;
  var Texto := string.Join(' ', Copy(AVista, ALinea, TOPE_DE_CABECERA));
  // su ';', fuera de los parentesis
  var Hondo := 0;
  var P := 1;
  while (P <= Length(Texto)) and ((Hondo > 0) or (Texto[P] <> ';')) do
  begin
    if Texto[P] = '(' then
      Inc(Hondo)
    else if Texto[P] = ')' then
      Dec(Hondo);
    Inc(P);
  end;
  while P <= Length(Texto) do
  begin
    var M := TRegEx.Match(Copy(Texto, P + 1, MaxInt), '^\s*([A-Za-z]+)\b([^;]*);');
    if not M.Success or not MatchText(M.Groups[1].Value, DIRECTIVAS_DE_RUTINA) then
      Exit;
    if SameText(M.Groups[1].Value, 'external') then
      Exit(not TRegEx.IsMatch(M.Groups[2].Value, '(?i)\b(name|index)\b'));
    Inc(P, M.Length);
  end;
end;

{ La columna de una fila de "changes", si en su linea hay ahi un AIdent; -1 si no
  (la de la definicion la da el motor, y en una cabecera cualificada puede ser la
  de su clase): entonces, todas las de la linea. }
function ColumnaDeLaFila(AFila: TJSONObject; const AIdent: string): Integer;
begin
  Result := AFila.GetValue<Integer>('character0', -1);
  if (Result >= 0) and not MismoIdentificador(IdentifierAt(AFila.GetValue<string>('text', ''), Result), AIdent) then
    Result := -1;
end;

{ El texto nuevo de cada cambio, leyendo cada fichero UNA vez: el explicito,
  y encima cada renombre como PALABRA de su codigo - la vista CodigoPascal del
  fichero entero, que un comentario no se toca; la de la propia linea si su
  texto es explicito. Los que no cambian nada no salen. '' si se pudo; si no,
  el motivo (una linea que ya no esta). La de RenameApply y la de
  RenombraRaiz: una. }
function TextosDeLosCambios(const ACambios: TArray<TCambioDeLinea>;
  out AFilas: TArray<TFilaCambio>): string;
var
  Textos, Vistas: TDictionary<string, TArray<string>>;
  Lineas, Vista: TArray<string>;
  EncName: string;
begin
  Result := '';
  AFilas := [];
  Textos := TDictionary<string, TArray<string>>.Create;
  Vistas := TDictionary<string, TArray<string>>.Create;
  try
    for var C in ACambios do
    begin
      var K := ClaveDeRuta(C.Path);
      if not Textos.TryGetValue(K, Lineas) then
      begin
        var Fuente := PatchLoadText(C.Path, EncName);
        Lineas := SplitToLines(Fuente);
        Textos.Add(K, Lineas);
        Vistas.Add(K, SplitToLines(CodigoPascal(Fuente)));
      end;
      Vista := Vistas[K];
      if (C.L0 < 0) or (C.L0 >= Length(Lineas)) then
        Exit(MsgFmt(SR_RENAME_LINE_GONE_FMT, [C.L0 + 1, C.Path]));
      var Fila: TFilaCambio;
      Fila.Path := C.Path;
      Fila.L0 := C.L0;
      Fila.Vieja := Lineas[C.L0];
      Fila.Nueva := IfThen(C.Explicita <> '', C.Explicita, Fila.Vieja);
      if Length(C.Renombres) > 0 then
      begin
        var VistaL := IfThen(C.Explicita <> '', CodigoPascal(Fila.Nueva), Vista[C.L0]);
        // las apariciones de todos, de la ultima a la primera (las de sus columnas; en una linea
        // explicita, que ya no es la del disco, todas)
        var Inis: TArray<Integer> := [];
        var Lons: TArray<Integer> := [];
        var Noms: TArray<string> := [];
        for var R in C.Renombres do
        begin
          var Suyas := 0;
          // (con el & de un nombre escapado: el nuevo nunca es una palabra reservada, RENAME-014, y pedir Clase para un
          // &Type dejaba &Clase; dirigido de la 1.39)
          for var M in TRegEx.Matches(VistaL, '(?i)&?' + PatronIdentEntero(R.Viejo)) do
          begin
            var Es := (C.Explicita <> '') or (Length(R.Columnas) = 0);
            for var Col in R.Columnas do
              Es := Es or ((Col >= M.Index - 1) and (Col < M.Index - 1 + M.Length));
            if not Es then
              Continue;
            Inc(Suyas);
            var Q := 0;
            while (Q < Length(Inis)) and (Inis[Q] > M.Index) do
              Inc(Q);
            Insert(M.Index, Inis, Q);
            Insert(M.Length, Lons, Q);
            Insert(R.Nuevo, Noms, Q);
          end;
          // una columna que ya no lo lleva: la linea cambio entre el analisis y la escritura
          if (C.Explicita = '') and (Suyas < Length(R.Columnas)) then
            Exit(MsgFmt(SR_RENAME_LINE_GONE_FMT, [C.L0 + 1, C.Path]));
        end;
        for var Q := 0 to High(Inis) do
          Fila.Nueva := Copy(Fila.Nueva, 1, Inis[Q] - 1) + Noms[Q] +
            Copy(Fila.Nueva, Inis[Q] + Lons[Q], MaxInt);
      end;
      if Fila.Nueva <> Fila.Vieja then
        AFilas := AFilas + [Fila];
    end;
  finally
    Vistas.Free;
    Textos.Free;
  end;
end;

{ UN changeset con una edicion por fila (su linea entera, anclada por su
  numero), su preview y su commit: todo o nada, con las huellas y las copias
  del motor. '' si se aplico (AApiladas, ACommit); si no, el motivo, con el
  changeset ya deshecho. Estaba dentro de RenameApply; ahora lo usa tambien
  RenombraRaiz. }
function ApilaFilas(const AFilas: TArray<TFilaCambio>; out AApiladas: Integer;
  out ACommit: string): string;
var
  Id, R: string;
begin
  AApiladas := 0;
  ACommit := '';
  if Length(AFilas) = 0 then
    Exit(MsgText(SR_RENAME_NOTHING_TO_STAGE));
  Id := ChangesetBegin;
  if Id = '' then
    Exit(MsgChangesetsLlenos);
  for var F in AFilas do
  begin
    R := ChangesetExecute('stage', Id, 'edit', F.Path, '', F.Vieja, F.Nueva, '', F.L0 + 1);
    if not EsMsg(R, SN_CHANGESET_STAGED_FMT) then
    begin
      ChangesetExecute('rollback', Id, '', '', '', '', '', '', 0);
      Exit(R);
    end;
    Inc(AApiladas);
  end;
  R := ChangesetExecute('preview', Id, '', '', '', '', '', '', 0);
  // EL lector (Lsp.Json): un "unresolved" que no fuera un numero lanzaba
  var Prev := ObjetoJson(R);
  try
    var Pendientes: Integer;
    if (Prev = nil) or not Prev.TryGetValue<Integer>('unresolved', Pendientes) or
       (Pendientes <> 0) then
    begin
      ChangesetExecute('rollback', Id, '', '', '', '', '', '', 0);
      Exit(R);
    end;
  finally
    Prev.Free;
  end;
  // commit consume el changeset, haya ido bien o mal
  R := ChangesetExecute('commit', Id, '', '', '', '', '', '', 0);
  if not EsMsg(R, SN_CHANGESET_COMMITTED_FMT) then
    Exit(R);
  ACommit := R;
  Result := '';
end;

{ A donde va un uso, dicho: su fichero y su linea, o que es de fuera de los fuentes del proyecto }
function DestinoDicho(const ADestino: TDestinoDeUso): string;
begin
  if ADestino.Path = '' then
    Exit(MsgText(SF_RENAME_DE_FUERA_DEL_PROYECTO));
  Result := TPath.GetFileName(ADestino.Path) + ':' + IntToStr(ADestino.Linea + 1);
end;

type
  { Los jueces de un rename: el compilador de su proyecto y el de cada uno de su project group que compila lo que
    cambia (David, 24-dic-2026: "si el proyecto es unico, lo compilo. Si el proyecto pertenece a un project group,
    compilo el project group"). Cada uno ya compilo el suyo como estaba; los libera quien los pide }
  TJueces = TObjectList<TJuezCompilador>;

{ Un juez que no pudo: por que, en AWarnings (RENAME-045, con su proyecto si AConNombre), y ARet lo lleva }
procedure NoPudoJuzgar(AJuez: TJuezCompilador; AConNombre: Boolean; ARet: TJSONObject; AWarnings: TJSONArray);
begin
  AWarnings.Add(MsgFmt(SN_RENAME_SIN_COMPILAR_FMT,
    [IfThen(AConNombre, TPath.GetFileName(AJuez.Proyecto) + ': ') + AJuez.Motivo]));
  if ARet.GetValue('compilerChecked') = nil then
    ARet.AddPair('compilerChecked', TJSONBool.Create(False));
end;

{ Los jueces del alcance de un rename: el de AProyecto y los de AGrupo que compilan ADeclara (la unidad del
  simbolo), cada uno con su proyecto compilado como esta y ya suelto (lo que dicen esta en memoria: el motor no
  trabaja con el cerrojo de escritura cogido, ni el changeset escribe detras de el). El que no pudo juzgar lo dice
  en AWarnings (RENAME-045) y ARet lleva compilerChecked=false: se sigue como sin el. Para APLICAR, ademas los
  testigos: SumaTestigos }
function JuecesDelAlcance(const AProyecto: string; const AGrupo: TArray<string>; const ADeclara: string;
  ADesde: UInt64; ARet: TJSONObject; AWarnings: TJSONArray): TJueces;
begin
  Result := TJueces.Create(True);
  try
    var Proyectos: TArray<string> := [AProyecto];
    for var G in AGrupo do
      if not RutaEnLista(G, Proyectos) and LoQueCompilaElProyecto(G).Compila(ADeclara) then
        Proyectos := Proyectos + [G];
    for var P in Proyectos do
    begin
      var Juez := TJuezCompilador.Create(P, ADesde);
      Result.Add(Juez);
      // dcc no la compila en ese proyecto: de ella no diria nada, y decir "compila igual" seria falso. El del
      // fichero (solo es el mas cercano) lo dice; uno del grupo que tiene su carpeta a mano y no la usa no resuelve
      // nada (quien renombra solo pregunta al que la compila) y, si nada de lo que cambia es suyo, SumaTestigos lo quita
      if (Juez.Motivo = '') and not Juez.LoCompila(ADeclara) and RutaEnLista(P, [AProyecto]) then
        Juez.NoJuzga(MsgFmt(SF_JUEZ_NO_LA_COMPILA_FMT, [TPath.GetFileName(ADeclara)]));
      if Juez.Motivo <> '' then
        NoPudoJuzgar(Juez, Length(Proyectos) > 1, ARet, AWarnings);
    end;
  except
    Result.Free;
    raise;
  end;
end;

{ ...y los TESTIGOS, antes de ESCRIBIR: los proyectos de AGrupo que no compilan ADeclara pero si un fichero que el
  rename cambia (ATocados), cada uno compilado como esta. No resuelven nada - en ellos ese nombre es de otra
  declaracion -, y despues dicen si lo cambiado los rompe: uno que comparte con el nuestro un fichero que usa el
  nombre, con SU propia unidad de ese nombre, se quedaba roto y con la respuesta en verde (rev5 de la 1.38, medido).
  Con los ficheros que cambian YA sabidos: se elegian antes de que el compilador trajese los suyos, y si el nuestro
  llega a la unidad compartida por su search path, la trae el (segunda pasada de revisores de la 1.38, medido: verde y
  el otro proyecto sin compilar). Y solo al aplicar: un preview los compilaba y no les preguntaba nada }
procedure SumaTestigos(AJueces: TJueces; const AGrupo: TArray<string>; const ADeclara: string;
  const ATocados: TArray<string>; ADesde: UInt64; ARet: TJSONObject; AWarnings: TJSONArray);

  function CompilaAlguno(AJuez: TJuezCompilador): Boolean;
  begin
    Result := False;
    for var F in ATocados do
      Result := Result or AJuez.LoCompila(F);
  end;

begin
  // uno del grupo que al final no compila nada de lo que cambia, sobra
  for var K := AJueces.Count - 1 downto 1 do
    if (AJueces[K].Motivo = '') and not AJueces[K].LoCompila(ADeclara) and not CompilaAlguno(AJueces[K]) then
      AJueces.Delete(K);
  var Ya: TArray<string> := [];
  for var J in AJueces do
    Ya := Ya + [J.Proyecto];
  for var G in AGrupo do
  begin
    if RutaEnLista(G, Ya) then
      Continue;
    var Suyo := LoQueCompilaElProyecto(G);
    var Cuenta := False;
    for var F in ATocados do
      Cuenta := Cuenta or Suyo.Compila(F);
    if not Cuenta then
      Continue;
    var Juez := TJuezCompilador.Create(G, ADesde);
    AJueces.Add(Juez);
    if Juez.Motivo <> '' then
      NoPudoJuzgar(Juez, True, ARet, AWarnings)
    else if not CompilaAlguno(Juez) then
      AJueces.Remove(Juez);
  end;
end;

{ Con el rename YA ESCRITO, el compilador otra vez (AJueces, los que compilaron cada proyecto como estaba; nil = no
  se les pregunto), y en ARet lo que dicen (David, 24-dic-2026: "compilas el proyecto y si te falta algo por
  renombrar, pues te van a salir toda la lista de lo que te falta"). Nada nuevo: compilerChecked y RENAME-044. Un
  error o un uso que va a otra declaracion: compilerFindings, y RENAME-043 de nota - lo que falta por cambiar, o lo
  que el nombre nuevo rompe; nada se deshace -. Un aviso nuevo, RENAME-047 en AWarnings. El que no pudo juzgar,
  RENAME-045. La de RenameApply y la de RenombraRaiz: una. }
procedure LoQueDiceElCompiladorDespues(AJueces: TJueces; ARet: TJSONObject; AWarnings: TJSONArray);
const
  TOPE_EN_EL_TEXTO = 3;
  TOPE_EN_LA_LISTA = 100;
var
  NoSePudo: string;

  function Dicho(const H: THallazgoDeDcc): string;
  begin
    if H.Codigo <> '' then
      Result := H.Codigo + ' ' + H.Texto
    else if H.Ahora.Linea = SIN_DESTINO then
      Result := MsgFmt(SF_RENAME_USO_SE_VA_FMT, [DestinoDicho(H.Antes)])
    else if H.Antes.Linea = SIN_DESTINO then
      Result := MsgFmt(SF_RENAME_USO_NUEVO_FMT, [DestinoDicho(H.Ahora)])
    else
      Result := MsgFmt(SF_RENAME_USO_CAMBIA_FMT, [DestinoDicho(H.Antes), DestinoDicho(H.Ahora)]);
  end;

  function Sitio(const H: THallazgoDeDcc): string;
  begin
    Result := (if H.Path <> '' then TPath.GetFileName(H.Path) else H.Nombre);
    if (Result <> '') and (H.Linea >= 0) then
      Result := Result + '(' + IntToStr(H.Linea + 1) + ')';
  end;

begin
  if AJueces = nil then
    Exit;
  // lo que dice cada uno: un aviso nuevo se dice; lo que cuenta es un error o un uso que cambia de declaracion
  var Graves: TArray<THallazgoDeDcc> := [];
  var DeQuien: TArray<string> := [];
  var Rotos: TArray<string> := [];
  var Comprobados := '';
  var Avisos := '';
  var CuantosAvisos := 0;
  var Ms: Int64 := 0;
  var Todos := True;
  for var Juez in AJueces do
  begin
    // (el que no pudo compilar el suyo ya lo dijo)
    if Juez.Motivo <> '' then
    begin
      Todos := False;
      // ...y el que no compilaba, si compila ahora: es la salida que manda RENAME-043 (renombrar de vuelta), y se
      // quedaba sin decir (B2 de la 1.41; vigilar F10)
      var Error := '';
      if Juez.NoCompilaba then
        if Juez.CompilaAhora(Error, NoSePudo) then
          AWarnings.Add(MsgFmt(SN_RENAME_YA_COMPILA_FMT, [TPath.GetFileName(Juez.Proyecto)]))
        else if NoSePudo = '' then
          AWarnings.Add(MsgFmt(SN_RENAME_SIGUE_SIN_COMPILAR_FMT, [TPath.GetFileName(Juez.Proyecto), Error]));
      Continue;
    end;
    var Nombre := TPath.GetFileName(Juez.Proyecto);
    var Hallazgos := Juez.Despues(NoSePudo);
    if NoSePudo <> '' then
    begin
      Todos := False;
      AWarnings.Add(MsgFmt(SN_RENAME_SIN_COMPILAR_FMT, [IfThen(AJueces.Count > 1, Nombre + ': ') + NoSePudo]));
      Continue;
    end;
    Comprobados := Comprobados + IfThen(Comprobados <> '', ', ') + Nombre;
    Inc(Ms, Juez.MsDeAntes + Juez.MsDeDespues);
    for var H in Hallazgos do
      if H.Codigo.StartsWith('W') then
      begin
        Inc(CuantosAvisos);
        if CuantosAvisos <= TOPE_EN_EL_TEXTO then
          Avisos := Avisos + IfThen(Avisos <> '', '; ') + Trim(Sitio(H) + ' ' + Dicho(H));
      end
      else
      begin
        Graves := Graves + [H];
        DeQuien := DeQuien + [Nombre];
        if not MatchText(Nombre, Rotos) then
          Rotos := Rotos + [Nombre];
      end;
  end;
  if ARet.GetValue('compilerChecked') = nil then
    ARet.AddPair('compilerChecked', TJSONBool.Create(Todos));
  // (los que no caben en el texto se cuentan: decia N avisos y nombraba tres)
  if CuantosAvisos > 0 then
    AWarnings.Add(MsgFmt(SN_RENAME_AVISOS_NUEVOS_FMT, [CuantosAvisos, Avisos +
      IfThen(CuantosAvisos > TOPE_EN_EL_TEXTO, MsgFmt(SF_FILE_Y_MAS_FMT, [CuantosAvisos - TOPE_EN_EL_TEXTO]))]));
  if Comprobados = '' then
    Exit;
  if Length(Graves) = 0 then
  begin
    ARet.AddPair('compilerNote', MsgFmt(SN_RENAME_COMPILADO_FMT, [Comprobados, (Ms + 999) div 1000]));
    Exit;
  end;
  // los usos que cambian de declaracion, delante: de un error se vuelve a enterar cualquier build, y de ellos no
  // (la lista iba cortada a 25 sin decirlo, y los que no salian eran usos que compilan y hacen otra cosa: rev8)
  var Orden: TArray<Integer> := [];
  var HayErrores := False;
  for var Paso := 0 to 1 do
    for var K := 0 to High(Graves) do
      if (Graves[K].Codigo = '') = (Paso = 0) then
        Orden := Orden + [K];
  for var H in Graves do
    HayErrores := HayErrores or (H.Codigo <> '');
  // con un error no hay indice que comparar: los usos de ese proyecto no se miraron, y la respuesta no dice que si
  if HayErrores then
  begin
    ARet.RemovePair('compilerChecked').Free;
    ARet.AddPair('compilerChecked', TJSONBool.Create(False));
  end;
  var Lista := TJSONArray.Create;
  ARet.AddPair('compilerFindings', Lista);
  var Dichos := '';
  for var N := 0 to High(Orden) do
  begin
    var I := Orden[N];
    if N < TOPE_EN_EL_TEXTO then
      Dichos := Dichos + IfThen(Dichos <> '', '; ') + Trim(Sitio(Graves[I]) + ' ' + Dicho(Graves[I]));
    if Lista.Count >= TOPE_EN_LA_LISTA then
      Continue;
    var O := TJSONObject.Create;
    Lista.AddElement(O);
    // la ruta, solo la de un fichero que esta sesion puede leer; de otro, su nombre
    if (Graves[I].Path <> '') and (LugarDeLecturaDenegado(Graves[I].Path, [ltJaula]) = '') then
      O.AddPair('path', Graves[I].Path)
    else if Graves[I].Nombre <> '' then
      O.AddPair('file', Graves[I].Nombre);
    if Graves[I].Linea >= 0 then
      PonPosicion(O, Graves[I].Linea);
    O.AddPair('says', Dicho(Graves[I]));
    if AJueces.Count > 1 then
      O.AddPair('project', DeQuien[I]);
  end;
  if ARet.GetValue('note') <> nil then
    ARet.RemovePair('note').Free;
  // como se sale: con solo errores vale renombrar de vuelta; un uso que cambio de declaracion no vuelve con eso
  var HayUsos := False;
  for var H in Graves do
    HayUsos := HayUsos or (H.Codigo = '');
  ARet.AddPair('note', MsgFmt(SN_RENAME_EL_COMPILADOR_FMT, [string.Join(', ', Rotos), Length(Graves), Dichos,
    MsgText(if HayUsos then SF_RENAME_SALIDA_DE_USOS else SF_RENAME_SALIDA_DE_ERRORES),
    IfThen(Length(Graves) > Lista.Count, MsgFmt(SF_RENAME_LISTA_CORTADA_FMT, [Lista.Count]))]));
end;

{ Si ADefPath:ADefLine es la declaracion de la clase RAIZ del designer de su
  unidad, o la de su variable global (la que lleva su Name): la unidad, el
  Name y la clase de esa raiz. El juez de "es la raiz": la cabecera de su
  designer (InspectUnit); el de donde esta la clase, EL lector; el de la
  variable, VariableDeLaClase. }
function RaizDeLaDefinicion(const ADefPath: string; ADefLine: Integer; const AIdent: string;
  out AUnidad, ANombre, AClase: string; out AEsClase: Boolean): Boolean;
var
  Info: TUnitInfo;
  Enc, Src, VN: string;
  VL, VC: Integer;
begin
  Result := False;
  AUnidad := '';
  ANombre := '';
  AClase := '';
  AEsClase := False;
  if not TieneExtension(ADefPath, ['.pas']) or not TFile.Exists(ADefPath) then
    Exit;
  // un designer que no se deja leer (cogido por otro) no tumba el rename de
  // cualquier simbolo de su unidad: no es la raiz que se sabe (D5 del cierre de
  // la 1.34: InspectUnit lee la cabecera del designer, y su lectura lanza)
  try
    if (InspectUnit(ADefPath, Info) <> '') or (Info.Designer = '') or (Info.ClassName = '') then
      Exit;
  except
    Exit;
  end;
  Src := PatchLoadText(Info.PasPath, Enc);
  if MismoIdentificador(AIdent, Info.ClassName) then
  begin
    var U := LeeFuentePascal(Src);
    try
      var T := U.Clase(Info.ClassName);
      AEsClase := (T <> nil) and (T.Linea = ADefLine);
    finally
      U.Free;
    end;
    Result := AEsClase;
  end
  else if (Info.FormName <> '') and MismoIdentificador(AIdent, Info.FormName) then
    Result := VariableDeLaClase(Src, Info.ClassName, VN, VL, VC, AIdent) and (VL = ADefLine) and
      MismoIdentificador(VN, AIdent);
  if Result then
  begin
    AUnidad := Info.PasPath;
    ANombre := Info.FormName;
    AClase := Info.ClassName;
  end;
end;

{ El <Form> AViejo de la <DCCReference> de AInclude (relativa al proyecto
  AProyecto) en ADproj: su linea (AL0, como esta y como queda) y, con
  AEscribe, ANuevo en su sitio, por el escritor de los de delphi_config
  (PatchSaveConSuSalto): un .dproj no lo escribe el changeset (EDIT-128). La
  <DCCReference> la encuentra FindDccRef y su <Form> EL lector del .dproj
  (Lsp.Dproj: TramosDentro, ValorDeTramo); su valor es Xml[Ini .. Fin - 1] y
  se cambia en su sitio, escapado (XmlEscape). Lee el .dproj en el momento:
  False si ya no hay ese <Form>. }
function FormEnDproj(const ADproj, AProyecto, AInclude, AViejo, ANuevo: string;
  AEscribe: Boolean; out AL0: Integer; out AVieja, ANueva: string): Boolean;
var
  Enc, Xml, Nuevo: string;
  S, Len: Integer;
begin
  Result := False;
  AL0 := -1;
  AVieja := '';
  ANueva := '';
  if not TFile.Exists(ADproj) then
    Exit;
  Xml := PatchLoadText(ADproj, Enc);
  if not FindDccRef(Xml, ADproj, AProyecto, AInclude, S, Len) then
    Exit;
  for var Ref in TramosDeEtiqueta(Xml, 'DCCReference', True) do
  begin
    if (Ref.Abre < S) or (Ref.Abre >= S + Len) then
      Continue;
    for var F in TramosDentro(Xml, 'Form', Ref) do
    begin
      if not MismoIdentificador(ValorDeTramo(Xml, F).Trim, AViejo) then
        Continue;
      Nuevo := Copy(Xml, 1, F.Ini - 1) + XmlEscape(ANuevo) + Copy(Xml, F.Fin, MaxInt);
      var Lineas := SplitToLines(Xml);
      var LineasN := SplitToLines(Nuevo);
      AL0 := LineaDePosicion(Xml, F.Ini) - 1;
      if (AL0 < 0) or (AL0 >= Length(Lineas)) or (AL0 >= Length(LineasN)) then
        Exit;
      AVieja := Lineas[AL0];
      ANueva := LineasN[AL0];
      if AEscribe then
        PatchSaveConSuSalto(ADproj, Nuevo, Enc);
      Exit(True);
    end;
  end;
end;

{ EL rename: el preview de RenamePreview y la parte de lo que escribe
  RenameApply y RenombraRaiz. ADelLlamador: lo llama RenombraRaiz, que rehace
  los designers el mismo - sus apariciones no bloquean (RENAME-019) y van en
  designerHits - y no se redirige a la raiz. ARaizUnidad <> '': el simbolo es
  la clase o la variable de la raiz de un form, y el que llama renombra el
  form entero con ARaizNombre (lo devuelto es un preview a medias: se tira).
  ADesde: el instante en que empezo la llamada (EmpiezaLaEspera): lo que se le da al compilador. AJueces: el
  compilador, si se le pregunto (1.38) - sin mas bloqueos que los que el puede levantar, y nunca a peticion de
  RenombraRaiz -, con cada proyecto del alcance ya compilado como esta (JuecesDelAlcance); los libera quien llama,
  despues de preguntarles otra vez con el rename escrito (LoQueDiceElCompiladorDespues). }
function RenameNucleo(const AFilePath: string; ALine, ACharacter: Integer;
  const ANewName: string; ATodas, ADelLlamador, AAplicar: Boolean; ADesde: UInt64;
  out AJueces: TJueces; out ARaizUnidad, ARaizNombre: string): TJSONObject;
const
  LINEAS_DE_FORM_DICHAS = 3; // de las que atan el nombre en un form, las que van en el aviso (RENAME-005)
var
  Refs, DefObj: TJSONObject;
  Blockers, Warnings, Changes, UnvArr, RejArr: TJSONArray;
  Ident, DefPath, EncName, Text, P: string;
  Arr: TJSONArray;
  I, N, Files, DefLine: Integer;
  HasDef: Boolean;
  Lines: TArray<string>;
  Touched: TList<string>;
  Item, Chg: TJSONObject;
  DesignerHits, StringHits: Integer;
  StringPlaces: string; // donde estan las cadenas que son el nombre entero: fichero:linea y su texto
  EsLocal: Boolean;
  SinNadie: Boolean;    // la unidad del simbolo no la compila ningun proyecto: no hay compilador que preguntar
  Suelta: Boolean;      // ...y el simbolo no es local: su alcance es su carpeta
  LocalIni, LocalFin: Integer;
  RaizSinT: Boolean; // ya se dijo RENAME-025: la clase de una raiz sin T
  ConElNuevo: TListaDeRutas; // los de sus carpetas de busqueda que escriben el nombre nuevo (paso 5)
  Proyecto: string;             // el .dproj con que contesto el motor: el que compila el juez
  PendUnv, PendRej: TJSONArray; // lo que el motor dejo sin verificar y lo que dio por otro simbolo, para el compilador
  TextoUnv, TextoRej: string;   // sus dos bloqueos, como se dijeron
  PorQueUnv: string;            // ...y el motivo del primero, el de references (va tambien con los que queden)
  SonOtro: TJSONArray;          // de esos, los que el compilador dice que son otro simbolo: no niegan, y se listan
  NieganSinListar: Integer;     // parecidos que niegan y no vienen en la lista (va cortada a 25)
  Truncada: Boolean;
  Grupo: TArray<string>;        // los demas proyectos de su project group: con el nuestro, EL alcance
  AvisosDeLasBaratas: TArray<string>; // los avisos de LasNegativasBaratas, como se dijeron: la segunda vez se rehacen
  DeSuMotor: TJSONArray;        // los parecidos que el motor de SU proyecto da por otro simbolo (RENAME-024)
  PorSuProyecto: Integer;       // ...y cuantos son

  // si esa aparicion esta ya en lo que se cambia
  function YaEsta(const APath: string; ALinea0, ACol: Integer): Boolean;
  begin
    Result := False;
    for var V in Changes do
    begin
      var Fila := TJSONObject(V);
      var Suya := Fila.GetValue<Integer>('character0', -1);
      if (Fila.GetValue<Integer>('line0', -1) = ALinea0) and SameFileName(Fila.GetValue<string>('path', ''), APath) and
         ((Suya < 0) or (Suya = ACol)) then
        Exit(True);
    end;
  end;

  // la lista "unverified" de la respuesta: los primeros de ALista, con lo que hace falta para ir a mirarlos
  procedure ListaDeSinVerificar(ALista: TJSONArray);
  begin
    UnvArr := TJSONArray.Create;
    // 'unverified', como en delphi_references (era 'unverifiedRefs')
    Result.AddPair('unverified', UnvArr);
    for var K := 0 to ALista.Count - 1 do
    begin
      if K >= 50 then
        Break;
      var Uno := ALista.Items[K] as TJSONObject;
      var Fila := TJSONObject.Create;
      UnvArr.AddElement(Fila);
      Fila.AddPair('path', Uno.GetValue('path').Value);
      // la columna tambien, como en changes: sin ella no se puede
      // preguntar a delphi_definition por ese uso (revisor de la 1.15.0)
      if Uno.GetValue('line0') <> nil then
        PonPosicion(Fila, Uno.GetValue<Integer>('line0'), Uno.GetValue<Integer>('character0', -1));
      if Uno.GetValue('text') <> nil then
        Fila.AddPair('text', Uno.GetValue('text').Value);
      // ...y por que no se sabe, como lo dice references (se copiaba un campo que nadie escribe)
      if Uno.GetValue('note') <> nil then
        Fila.AddPair('note', Uno.GetValue('note').Value);
    end;
  end;

  // la lista "lookalikes" de la respuesta: los primeros de ALista (los que niegan van delante), y cuantos son si no
  // caben. El rename se los pide TODOS a references para que el compilador los juzgue - con mas de 25 tocayos, los
  // de detras del corte seguian negando sin salir en ninguna lista (rev5 de la 1.38) -, y la respuesta no se inunda
  procedure ListaDeParecidos(ALista: TJSONArray);
  const
    TOPE_DE_PARECIDOS = 25;
  begin
    if Result.GetValue('lookalikes') <> nil then
      Result.RemovePair('lookalikes').Free;
    if Result.GetValue('lookalikesCount') <> nil then
      Result.RemovePair('lookalikesCount').Free;
    if ALista.Count = 0 then
      Exit;
    var Arr := TJSONArray.Create;
    Result.AddPair('lookalikes', Arr);
    for var K := 0 to ALista.Count - 1 do
    begin
      if K >= TOPE_DE_PARECIDOS then
        Break;
      Arr.AddElement(TJSONValue(ALista.Items[K].Clone));
    end;
    if ALista.Count > TOPE_DE_PARECIDOS then
      Result.AddPair('lookalikesCount', TJSONNumber.Create(ALista.Count));
  end;

  // LO QUE DICE EL COMPILADOR DE LOS USOS (1.38; AJuez ya compilo su proyecto como esta, y dcc dice de cada uso a que
  // declaracion va). Lo que el motor dejo sin verificar (PendUnv) o dio por otro simbolo (PendRej): si va a
  // nuestra declaracion entra en Changes, y si va a otra deja de ser una duda. Y los usos que el motor ni miro -
  // un fichero fuera de su barrido - entran tambien: la lista es la del compilador (David, 24-dic-2026). ASon y
  // AOtros: los resueltos; AFuera: los ficheros con usos que esta sesion no puede leer, por su nombre
  procedure LosUsosDelCompilador(AJuez: TJuezCompilador; var ASon, AOtros: Integer; var AFuera: TArray<string>);
  var
    Nuestros: TArray<TDestinoDeUso>;
    // donde vive el nuestro y donde vive otro (fichero y linea): a donde resolvio el MOTOR cada parecido que el
    // compilador da por el nuestro, y por otro; y de los que da por otro, tambien a donde los manda EL (su declaracion)
    DeLosNuestros, DeOtro: TArray<TDestinoDeUso>;
    Textos: TDictionary<string, TArray<string>>;
    D: TDestinoDeUso;

    function EsNuestro(const ADestino: TDestinoDeUso): Boolean;
    begin
      Result := False;
      for var Uno in Nuestros do
        Result := Result or ((Uno.Linea = ADestino.Linea) and (Uno.Col = ADestino.Col) and
          SameFileName(Uno.Path, ADestino.Path));
    end;

    procedure Entra(const APath: string; ALinea0, ACol: Integer; const ATexto: string);
    begin
      if YaEsta(APath, ALinea0, ACol) then
        Exit;
      var Fila := TJSONObject.Create;
      Changes.AddElement(Fila);
      Fila.AddPair('path', APath);
      PonPosicion(Fila, ALinea0, ACol);
      Fila.AddPair('text', ATexto);
      if not RutaEnLista(APath, Touched.ToArray) then
        Touched.Add(APath);
    end;

    // a donde dice el motor que va una fila (su resolvedTo y su linea); False si no lo dice
    function DondeDiceElMotor(AFila: TJSONObject; out ALugar: TDestinoDeUso): Boolean;
    begin
      ALugar.Path := AFila.GetValue<string>('resolvedTo', '');
      ALugar.Linea := AFila.GetValue<Integer>('resolvedLine0', -1);
      ALugar.Col := 0;
      Result := (ALugar.Path <> '') and (ALugar.Linea >= 0);
    end;

    // a donde va lo de una fila (su sitio y su texto), si dcc lo dice y es uno solo. Si dice varios - un alias y lo que
    // nombra, que se llaman igual, no los distingue -, el que diga tambien el MOTOR; y si no dice ninguno de esos, no se
    // sabe. ANuestra: es una de las que el motor confirmo
    function DestinoDeLaFila(AFila: TJSONObject; out ADestino: TDestinoDeUso; ANuestra: Boolean = False): Boolean;
    begin
      Result := False;
      var Col := AFila.GetValue<Integer>('character0', -1);
      if (Col < 0) or (AFila.GetValue('text') = nil) then
        Exit;
      var Van := AJuez.DestinosDe(AFila.GetValue<string>('path', ''), AFila.GetValue<Integer>('line0', -1), Col,
        AFila.GetValue<string>('text', ''), Ident);
      var DelMotor: TDestinoDeUso;
      if (Length(Van) > 1) and not DondeDiceElMotor(AFila, DelMotor) then
      begin
        if not ANuestra then
          Exit;
        DelMotor.Path := DefPath;
        DelMotor.Linea := DefLine;
      end;
      // (lo de fuera del proyecto no tiene sitio para dcc: es el si el motor lo pone en un fichero que no se compila)
      for var Uno in Van do
        if (Length(Van) = 1) or ((Uno.Path = '') and not AJuez.LoCompila(DelMotor.Path)) or
           ((Uno.Path <> '') and (Uno.Linea = DelMotor.Linea) and SameFileName(Uno.Path, DelMotor.Path)) then
        begin
          ADestino := Uno;
          Exit(True);
        end;
    end;

    // lo que dcc calla SIEMPRE: una variable en linea ('var Partes := ...') y sus usos, de los que en su indice no hay
    // nada (medido el 26-dic-2026, nueve formas). Es otro simbolo si el motor dice que la fila va a una linea de su
    // mismo fichero que la declara asi, y el compilador, que compila ese fichero, no dice otra cosa. Con su punto
    // delante no es una variable. Y si el motor se equivocase, el uso olvidado dejaria de compilar - el nuestro ya no se
    // llama asi - y lo diria el compilador despues. Sin esto un campo no se podia renombrar si en cualquier unidad del
    // proyecto habia una variable en linea de ese nombre (RENAME-017; tambien en la 1.37.0)
    function EsDeUnaEnLinea(AFila: TJSONObject): Boolean;
    begin
      var DelMotor: TDestinoDeUso;
      Result := DondeDiceElMotor(AFila, DelMotor) and SameFileName(DelMotor.Path, AFila.GetValue<string>('path', '')) and
        not ((DelMotor.Linea = DefLine) and SameFileName(DelMotor.Path, DefPath)) and AJuez.LoCompila(DelMotor.Path) and
        not AFila.GetValue<string>('text', '').Substring(0, AFila.GetValue<Integer>('character0', 0)).TrimRight.EndsWith('.') and
        LaDeclaraEnLinea(DelMotor.Path, DelMotor.Linea, Ident);
    end;

    function VanAhi(const ADonde: TArray<TDestinoDeUso>; const ALugar: TDestinoDeUso): Boolean;
    begin
      Result := False;
      for var Uno in ADonde do
        Result := Result or ((Uno.Linea = ALugar.Linea) and SameFileName(Uno.Path, ALugar.Path));
    end;

  begin
    // los alias que se llaman como lo que nombran, de los que el compilador no distingue los usos: el nuestro y los de lo que
    // el motor - el nuestro, o el de otro proyecto del grupo - dio por otro o no supo decir. Una fila que el motor lleva a
    // su misma linea es una declaracion
    for var Lista in TArray<TJSONArray>.Create(Changes, PendRej, PendUnv, DeSuMotor) do
      for var V in Lista do
      begin
        var Fila := TJSONObject(V);
        var Suya := Fila.GetValue<string>('path', '');
        var Linea := Fila.GetValue<Integer>('line0', -1);
        var Col := Fila.GetValue<Integer>('character0', -1);
        var DelMotor: TDestinoDeUso;
        if not DondeDiceElMotor(Fila, DelMotor) then
        begin
          DelMotor.Path := (if Lista = Changes then DefPath else Suya);
          DelMotor.Linea := (if Lista = Changes then DefLine else Linea);
        end;
        if (Linea >= 0) and (Col >= 0) and (DelMotor.Linea = Linea) and SameFileName(DelMotor.Path, Suya) then
          AJuez.AnotaAlias(Suya, Linea, Col, Fila.GetValue<string>('text', ''), Ident);
      end;
    // lo que el MOTOR dio por OTRO simbolo: donde resolvio cada parecido que rechazo (su fichero y su linea)
    var OtroSegunElMotor: TArray<TDestinoDeUso> := nil;
    for var K := 0 to PendRej.Count - 1 do
    begin
      var DelMotor: TDestinoDeUso;
      // (en la linea de nuestra declaracion no: dos declaraciones en una linea no se distinguen por ella)
      if DondeDiceElMotor(TJSONObject(PendRej.Items[K]), DelMotor) and
         not ((DelMotor.Linea = DefLine) and SameFileName(DelMotor.Path, DefPath)) then
        OtroSegunElMotor := OtroSegunElMotor + [DelMotor];
    end;
    // nuestro simbolo, para dcc: a donde van los usos que el motor confirmo. Menos el que el compilador manda justo a
    // donde el motor resolvio lo que EL MISMO dio por otro simbolo: ese lo confirmo por error, y con el su
    // declaracion pasaba a ser "la nuestra" y se renombraban los dos - un campo y una variable de la unidad con el
    // mismo nombre: pedido el campo, cambiaban tambien la declaracion de la variable y sus usos en otros dos
    // ficheros, en verde, cuando hasta la 1.37 se negaba con RENAME-017 (rev5 de la 1.38, medido). Los dos jueces
    // dicen de ese sitio que es otro: sale de lo que se cambia y se queda en lookalikes
    for var K := Changes.Count - 1 downto 0 do
    begin
      var Fila := TJSONObject(Changes.Items[K]);
      if not DestinoDeLaFila(Fila, D, True) then
        Continue;
      if D.Path = '' then
      begin
        // ...o el que manda FUERA de lo que este proyecto compila (un simbolo importado: la RTL, un paquete), cuando
        // la unidad de nuestra declaracion si la compila el: no es el nuestro. Se quedaba en lo que se cambia, y un
        // campo que se llama como una global de la RTL se llevaba por delante los usos de la global: roto, o - si el
        // nombre nuevo tambien es de la RTL - en verde y con el programa haciendo otra cosa (segunda pasada de
        // revisores de la 1.38, medido). Nuestra declaracion no, ni la cabecera de un pariente (via)
        if ((Fila.GetValue<Integer>('line0', -1) = DefLine) and SameFileName(Fila.GetValue<string>('path', ''), DefPath)) or
           (Fila.GetValue('via') <> nil) then
          Continue;
        Inc(AOtros);
        Changes.Remove(K);
        SonOtro.AddElement(Fila);
        if Fila.GetValue('resolvedTo') = nil then
          Fila.AddPair('resolvedTo', MsgText(SF_RENAME_DE_FUERA_DEL_PROYECTO));
        Continue;
      end;
      if VanAhi(OtroSegunElMotor, D) then
      begin
        Inc(AOtros);
        Changes.Remove(K);
        SonOtro.AddElement(Fila);
        if Fila.GetValue('resolvedTo') = nil then
          PonResuelto(Fila, D.Path, D.Linea);
        Continue;
      end;
      if not EsNuestro(D) then
        Nuestros := Nuestros + [D];
    end;
    // 0. las variables en linea de ese nombre, tambien cuando del nuestro dcc no dice nada (una constante)
    for var K := PendRej.Count - 1 downto 0 do
      if not DestinoDeLaFila(TJSONObject(PendRej.Items[K]), D) and EsDeUnaEnLinea(TJSONObject(PendRej.Items[K])) then
      begin
        Inc(AOtros);
        SonOtro.AddElement(TJSONObject(PendRej.Remove(K)));
      end;
    if Length(Nuestros) = 0 then
      Exit;
    // 1. lo que el motor no supo decir
    for var Lista in TArray<TJSONArray>.Create(PendUnv, PendRej) do
      for var K := Lista.Count - 1 downto 0 do
      begin
        var Uno := TJSONObject(Lista.Items[K]);
        if not DestinoDeLaFila(Uno, D) then
          Continue;
        var DelMotor: TDestinoDeUso;
        if DondeDiceElMotor(Uno, DelMotor) then
          if EsNuestro(D) then
            DeLosNuestros := DeLosNuestros + [DelMotor]
          else
            DeOtro := DeOtro + [DelMotor];
        if (D.Path <> '') and not EsNuestro(D) then
          DeOtro := DeOtro + [D];
        if EsNuestro(D) then
        begin
          Entra(Uno.GetValue<string>('path', ''), Uno.GetValue<Integer>('line0', -1),
            Uno.GetValue<Integer>('character0', -1), Uno.GetValue<string>('text', ''));
          Inc(ASon);
          Lista.Remove(K).Free;
        end
        else
        begin
          // es otro simbolo, lo dice el compilador: ya no niega. Se queda con el nombre viejo, y se sigue
          // listando ("lookalikes") con donde se declara
          Inc(AOtros);
          var Fila := TJSONObject(Lista.Remove(K));
          SonOtro.AddElement(Fila);
          if Fila.GetValue('resolvedTo') = nil then
            if D.Path = '' then
              Fila.AddPair('resolvedTo', MsgText(SF_RENAME_DE_FUERA_DEL_PROYECTO))
            else
              PonResuelto(Fila, D.Path, D.Linea);
        end;
      end;
    // 1b. ...y lo que DECLARA a ese otro, de lo que dcc no apunta nada: una fila en la linea donde, segun el motor o
    // segun el compilador, vive lo que el compilador acaba de dar por otro simbolo - y a la que, segun el motor, no va
    // nada de lo nuestro -. Deja de negar. Dos casos medidos, volcando el indice de dcc: (1) el PARAMETRO en la
    // cabecera de la implementacion, que el motor resuelve a si misma y a la que manda sus usos (dcc los manda a la
    // declaracion de la clase): un campo que se llamaba como el parametro de un metodo de su clase no se podia
    // renombrar, RENAME-017 con una sola fila (el completo de Sonnet sobre la r13 de la 1.38, 25-dic-2026); (2) el
    // nombre de un METODO en la cabecera de su implementacion, que el motor resuelve a su declaracion en la clase y a
    // donde dcc manda esa declaracion y sus usos: un metodo no se podia renombrar si otra clase del proyecto tenia
    // uno del mismo nombre (el parcial de Fable sobre la r14, el mismo dia: hasta entonces la regla pedia que el
    // motor resolviese la fila a su propia linea, y esa no lo hace). Sin nadie que lo diga - un parametro que nadie
    // usa, la segunda sobrecarga de una rutina, de la que dcc no apunta ni la declaracion ni los usos - sigue
    // negando: no hay juez
    for var K := PendRej.Count - 1 downto 0 do
    begin
      var Uno := TJSONObject(PendRej.Items[K]);
      var Suya: TDestinoDeUso;
      Suya.Path := Uno.GetValue<string>('path', '');
      Suya.Linea := Uno.GetValue<Integer>('line0', -1);
      Suya.Col := 0;
      if VanAhi(DeOtro, Suya) and not VanAhi(DeLosNuestros, Suya) then
      begin
        Inc(AOtros);
        SonOtro.AddElement(TJSONObject(PendRej.Remove(K)));
      end;
    end;
    // 2. ...y los que ni miro. Lo de un include sale con el fichero de su unidad y la linea del include: ahi no
    // esta el nombre, y se queda para lo que diga el compilador despues
    Textos := TDictionary<string, TArray<string>>.Create;
    try
      for var S in AJuez.UsosQueVanA(Nuestros) do
      begin
        var Suyas: TArray<string>;
        if not Textos.TryGetValue(ClaveDeRuta(S.Path), Suyas) then
        begin
          Suyas := nil;
          if LugarDeLecturaDenegado(S.Path, [ltJaula]) <> '' then
          begin
            // lo usa un fichero del proyecto que esta sesion no puede leer: se queda con el nombre viejo
            if not MatchText(TPath.GetFileName(S.Path), AFuera) then
              AFuera := AFuera + [TPath.GetFileName(S.Path)];
          end
          else
            try
              var Enc: string;
              Suyas := SplitToLines(PatchLoadText(S.Path, Enc));
            except
              // uno que no se deja leer ahora: lo dira el compilador despues
            end;
          Textos.Add(ClaveDeRuta(S.Path), Suyas);
        end;
        if (S.Linea < 0) or (S.Linea > High(Suyas)) then
          Continue;
        var Linea := Suyas[S.Linea].TrimRight([#13, #10]);
        // (la columna, por EL que sabe en que la cuenta dcc: en los bytes del fichero, que en uno ANSI no son UTF-8)
        var Col := AJuez.ColumnaDeTexto(S.Path, Linea, S.ColDeDcc);
        // (menos lo que puede ser de un alias homonimo: arriba se decidio con el motor, y lo que el motor no miro lo dira
        // el compilador despues)
        if MismoIdentificador(IdentifierAt(Linea, Col), Ident) and
           (Length(AJuez.DestinosDe(S.Path, S.Linea, Col, Linea, Ident)) <= 1) then
          Entra(S.Path, S.Linea, Col, Linea);
      end;
    finally
      Textos.Free;
    end;
  end;

  // Si ALinea es la cabecera de Ident con su clase delante (TClase.Metodo): en su codigo, que un 'X.Nombre' de un
  // comentario no la cualifica, y un nivel por EL patron de las cabeceras, con sus genericos (TGen<T>.Bar no avisaba;
  // P3 del cierre de la 1.34)
  function EsCabeceraConSuClase(const ALinea: string): Boolean;
  begin
    Result := TRegEx.IsMatch(CodigoPascal(ALinea), '(?i)' + PATRON_NIVEL_DE_CABECERA + '\s*\.\s*' + PatronIdentEntero(Ident));
  end;

  // Las llamadas que YA escriben el nombre nuevo y de las que AJuez no dice a donde van: por una interfaz, o sobre una
  // instancia de una clase generica (medido volcando el indice: sin destino antes y despues). Si el objeto es de
  // la clase de lo que se renombra, con el nombre nuevo la llamada pasa a el, compila y hace otra cosa, y nadie lo veia
  // (V5-1 de la 1.38: L.Clear con TLista<T> = class(TList<T>) y Vaciar -> Clear, el programa escribia 0 y escribe 1).
  // Tras un punto o, en el cuerpo de un metodo, sin el: el Clear a secas de una clase que hereda de TLista<Integer> es
  // la misma llamada (revisor de la 1.38, medido: 0 y 1). Aqui se dicen sus sitios; no niega: casi todas seran de
  // otro. Solo si lo renombrado es miembro de un tipo
  procedure AvisaDeLasQueNadieSabe(AJuez: TJuezCompilador);
  const
    TOPE_DE_SITIOS = 8;
    // las que se cuentan: a un nombre como Add le salian 16.000, y contarlas no dice nada mas
    TOPE_DE_CUENTA = 100;
  var
    Enc, P: string;
    Cuerpos: TArray<TCuerpoPas>; // los del fichero que se mira
    LaDeclara: TArray<Integer>;  // ...y si declaran en linea algo de ese nombre: 0 sin mirar, 1 si, 2 no
    EnLinea: TRegEx;

    // si la aparicion de la posicion APos (1-based) de ACodigo, sin punto delante, puede ser una llamada a un miembro:
    // dentro del begin..end de un metodo, y ni una etiqueta ni algo declarado en linea con ese nombre (var A, Clear:
    // Integer; const Clear = 3: el indice calla los suyos). El cuerpo se mira una vez, no por aparicion (revisor de la
    // 1.38: 50 s con miles en un metodo largo)
    function PuedeSerDeSuClase(const ACodigo: string; APos: Integer): Boolean;
    begin
      var K := APos + Length(ANewName);
      while (K <= Length(ACodigo)) and CharInSet(ACodigo[K], [' ', #9]) do
        Inc(K);
      if (K <= Length(ACodigo)) and (ACodigo[K] = ':') and ((K = Length(ACodigo)) or (ACodigo[K + 1] <> '=')) then
        Exit(False);
      for var I := 0 to High(Cuerpos) do
        if (APos >= Cuerpos[I].CuerpoIni) and (APos <= Cuerpos[I].CuerpoFin) and Cuerpos[I].Nombre.Contains('.') then
        begin
          if LaDeclara[I] = 0 then
            LaDeclara[I] := (if EnLinea.IsMatch(Copy(ACodigo, Cuerpos[I].CuerpoIni,
              Cuerpos[I].CuerpoFin - Cuerpos[I].CuerpoIni + 1)) then 1 else 2);
          Exit(LaDeclara[I] = 2);
        end;
      Result := False;
    end;

  begin
    if EsLocal or MismoIdentificador(Ident, ANewName) or (PathDenied(DefPath) <> '') then
      Exit;
    // (la definicion de un metodo es para el motor su cabecera de la implementacion, fuera de la clase)
    var DeLaDefinicion := PatchLoadText(DefPath, Enc);
    var Filas := SplitToLines(DeLaDefinicion);
    if (DefLine < 0) or (DefLine > High(Filas)) then
      Exit;
    if not EsCabeceraConSuClase(Filas[DefLine]) then
    begin
      var U := LeeFuentePascal(DeLaDefinicion);
      try
        if U.TipoEnLinea(DefLine, [ctClase, ctRegistro, ctInterfaz, ctAyudante]) = nil then
          Exit;
      finally
        U.Free;
      end;
    end;
    var Sitios: TArray<string> := [];
    var Total := 0;
    // (los que dcc compila, y no ConElNuevo: esa lista solo trae los de fuera de la carpeta del proyecto)
    var Suyos: TArray<string> := [];
    for var C in AJuez.LosQueCompila do
      if EsRutaDeFuente(C) and Lsp.References.EsNuestro(C) and (ReadPathDenied(C) = '') then
        Suyos := Suyos + [C];
    var Textos := TextosDe(ExtractFilePath(DefPath), Suyos);
    // compilada UNA vez: por linea, 400 unidades tardaban 45 s mas (revisor de la 1.38, medido)
    var Escrito := TRegEx.Create('(\.\s*)?(' + PatronIdentEntero(ANewName) + ')', [roIgnoreCase]);
    EnLinea := TRegEx.Create('\b(?:var|const)\s+(?:' + PATRON_IDENT + '\s*,\s*)*' + PatronIdentEntero(ANewName), [roIgnoreCase]);
    var Cabecera := TRegEx.Create('^\s*' + PatronInicioDeRutina(True) + '\b', [roIgnoreCase]);
    for var N := 0 to High(Suyos) do
    begin
      if Total >= TOPE_DE_CUENTA then
        Break;
      if not Textos[N].Leido or not Escrito.IsMatch(Textos[N].Texto) then
        Continue;
      P := Suyos[N];
      var EnCodigo := CodigoPascal(Textos[N].Texto);
      var Reales := SplitToLines(Textos[N].Texto);
      var Codigo := SplitToLines(EnCodigo);
      var Inicios := IniciosDeLinea(EnCodigo);
      var Leidos := False;
      for var L := 0 to Min(High(Reales), Min(High(Codigo), High(Inicios))) do
        for var M in Escrito.Matches(Codigo[L]) do
        begin
          if Total >= TOPE_DE_CUENTA then
            Break;
          var Col := M.Groups[2].Index - 1;
          // la cabecera de otra rutina que se llama igual (procedure TGen2<T>.Clear) no llama a nadie. Solo se pregunta de
          // una linea que abre una: leerla cuesta medio milisegundo, y eran 27 s de 63.000 apariciones (medido)
          if (M.Groups[1].Length > 0) and Cabecera.IsMatch(Codigo[L]) and (Col = ColumnaDelNombreDeRutina(Codigo[L])) then
            Continue;
          if M.Groups[1].Length = 0 then
          begin
            if not Leidos then
            begin
              var U := LeeFuentePascal(Textos[N].Texto);
              try
                Cuerpos := U.Cuerpos;
              finally
                U.Free;
              end;
              LaDeclara := nil;
              SetLength(LaDeclara, Length(Cuerpos));
              Leidos := True;
            end;
            if not PuedeSerDeSuClase(EnCodigo, Inicios[L] + Col) then
              Continue;
          end;
          if Length(AJuez.DestinosDe(P, L, Col, Reales[L], ANewName)) = 0 then
          begin
            Inc(Total);
            if Total <= TOPE_DE_SITIOS then
              Sitios := Sitios + [ExtractFileName(P) + ':' + (L + 1).ToString];
          end;
        end;
    end;
    if Total = 0 then
      Exit;
    var Mas := '';
    if Total >= TOPE_DE_CUENTA then
      Mas := MsgFmt(SF_RENAME_AL_MENOS_MAS_FMT, [Total - TOPE_DE_SITIOS])
    else if Total > TOPE_DE_SITIOS then
      Mas := MsgFmt(SF_FILE_Y_MAS_FMT, [Total - TOPE_DE_SITIOS]);
    Warnings.Add(MsgFmt(SN_RENAME_NADIE_SABE_FMT, [ANewName, string.Join(', ', Sitios) + Mas, Ident]));
  end;

  // LO QUE NIEGA SIN COMPILAR (pasos 3 a 5): un form que ata el nombre (RENAME-019), un fichero que cambia y no se escribe (RENAME-028), el nombre nuevo ya escrito en uno de los que
  // se escriben (RENAME-021) y una llamada que cambiaria de destino en uno que no (RENAME-023). Todo sale de los
  // ficheros que se escriben (Touched): se mira ANTES de compilar - un rename que ya era "no" compilaba el proyecto
  // entero para decirlo -, y otra vez si el compilador cambia esos ficheros
  procedure LasNegativasBaratas;
  var
    P, Text: string;
    I, N: Integer;
    Lines: TArray<string>;
  begin
    // (la segunda vez, sin lo que dijo la primera. Solo pudo ser esto: lo demas que dice va con una negativa, y con
    // una negativa no se compila)
    for var Clave in TArray<string>.Create('designerKept', 'retargeted') do
      if Result.GetValue(Clave) <> nil then
        Result.RemovePair(Clave).Free;
    for var K := Warnings.Count - 1 downto 0 do
      if MatchStr(Warnings.Items[K].Value, AvisosDeLasBaratas) then
        Warnings.Remove(K).Free;
    AvisosDeLasBaratas := [];

    // 3. what a text rename would silently break: EL paseo de los designers
    // (Lsp.References.UsosEnDisenadores), el mismo con que references los
    // lista; aqui se cuentan por fichero y bloquean. Si los rehace quien
    // llama (el renombrado de la raiz de un form, 1.34), van en designerHits
    var DsgIlegibles: TArray<string>;
    // (un form enlaza por nombre lo de la clase, nunca una local)
    var EnForms: TArray<TCandidate> := nil;
    // los de su project group que COMPILAN la unidad del simbolo: los unicos del grupo que cuentan aqui. Entraban
    // todos, y el form de otro proyecto del grupo, que no la compila, negaba el rename con RENAME-019 por un
    // componente que se llamaba igual (rev6 de la 1.38, medido contra lo de antes)
    var DelGrupo: TArray<string> := nil;
    var LosDelGrupo: TArray<TLoQueCompila> := nil;
    for var G in Grupo do
    begin
      var Suyo := LoQueCompilaElProyecto(G);
      if Suyo.Compila(DefPath) then
      begin
        DelGrupo := DelGrupo + [G];
        LosDelGrupo := LosDelGrupo + [Suyo];
      end;
    end;
    if not EsLocal then
      EnForms := UsosEnDisenadores(AFilePath, Ident, Touched.ToArray, DsgIlegibles, DelGrupo);
    // los forms de otro proyecto no son de este rename: ni se cambian ni lo niegan
    // (el de una unidad que SI cambia es suyo siempre; van por fichero: se juzga una vez cada uno)
    if Length(EnForms) > 0 then
    begin
      var Nuestro := LoQueCompila(TPath.GetFullPath(AFilePath));
      var Juzgado := '';
      var EsNuestro := True;
      for var K := High(EnForms) downto 0 do
      begin
        if EnForms[K].Path <> Juzgado then
        begin
          Juzgado := EnForms[K].Path;
          EsNuestro := RutaEnLista(UnidadDeDesigner(Juzgado), Touched.ToArray) or
            Nuestro.Compila(UnidadDeDesigner(Juzgado));
          for var Suyo in LosDelGrupo do
            EsNuestro := EsNuestro or Suyo.Compila(UnidadDeDesigner(Juzgado));
        end;
        if not EsNuestro then
          Delete(EnForms, K, 1);
      end;
    end;
    // lo escrito en una CADENA (el Caption 'Guardar' de un boton) no ata nada: se queda y se dice, como al
    // renombrar un form. Un metodo que se llamaba como el texto de un boton no se podia renombrar (medido)
    if not ADelLlamador then
    begin
      var Guardadas: TJSONArray := nil;
      var Atan: TArray<TCandidate> := nil;
      for var C in EnForms do
        if EnCadenaDeForm(C) then
        begin
          if Guardadas = nil then
          begin
            Guardadas := TJSONArray.Create;
            Result.AddPair('designerKept', Guardadas);
          end;
          var G := TJSONObject.Create;
          Guardadas.AddElement(G);
          G.AddPair('path', C.Path);
          PonPosicion(G, C.Line);
          G.AddPair('text', C.Text);
        end
        else
          Atan := Atan + [C];
      EnForms := Atan;
      if Guardadas <> nil then
        AvisosDeLasBaratas := AvisosDeLasBaratas + [MsgFmt(SN_RENAME_EN_CADENA_DE_FORM_FMT, [Guardadas.Count, Ident])];
    end;
    DesignerHits := Length(EnForms);
    if ADelLlamador then
    begin
      var Hits := TJSONArray.Create;
      Result.AddPair('designerHits', Hits);
      for var C in EnForms do
      begin
        var H := TJSONObject.Create;
        Hits.AddElement(H);
        H.AddPair('path', C.Path);
        PonPosicion(H, C.Line);
      end;
    end
    else
    begin
      I := 0;
      while I < Length(EnForms) do
      begin
        P := EnForms[I].Path;
        N := 0;
        // (las primeras, con su linea y lo que atan: con solo el fichero habia que ir a buscarlas al form -
        // prueba parcial de la 1.38, 25-dic-2026)
        var Lineas := '';
        while (I < Length(EnForms)) and SameFileName(EnForms[I].Path, P) do
        begin
          if N < LINEAS_DE_FORM_DICHAS then
            Lineas := Lineas + IfThen(Lineas <> '', '; ') +
              MsgFmt(SF_RENAME_LINEA_DE_FORM_FMT, [EnForms[I].Line + 1, EnForms[I].Text.Trim])
          else if N = LINEAS_DE_FORM_DICHAS then
            Lineas := Lineas + '; ...';
          Inc(N);
          Inc(I);
        end;
        Warnings.Add(MsgFmt(SN_RENAME_DESIGNER_HIT_FMT, [MsgCuenta(SF_CUENTA_APARICIONES, N), P, Lineas]));
      end;
      // (T14 del cierre de la 1.34) tras RENAME-025 no va RENAME-019: mandaba usar esta
      // tool sobre la clase, que es lo que se acaba de hacer
      if (DesignerHits > 0) and not RaizSinT then
        Blockers.Add(MsgFmt(SR_RENAME_DESIGNER_FMT, [MsgCuenta(SF_CUENTA_APARICIONES, DesignerHits)]));
    end;
    if Length(DsgIlegibles) > 0 then
    begin
      Blockers.Add(MsgFmt(SR_RENAME_ILEGIBLES_FMT, [Length(DsgIlegibles)]));
      var IleArr := Result.GetValue('unreadable') as TJSONArray;
      if IleArr = nil then
      begin
        IleArr := TJSONArray.Create;
        Result.AddPair('unreadable', IleArr);
      end;
      for var D in DsgIlegibles do
        IleArr.Add(D);
    end;
    // lo que cambia y no se escribe se dice YA, como en la raiz de un form (RENAME-028): el preview salia
    // applicable y el apply se negaba. Los del llamador los juzga el (RenombraRaiz)
    if not ADelLlamador then
      for P in Touched do
      begin
        var Neg := PathDenied(P);
        if Neg <> '' then
          Blockers.Add(MsgFmt(SR_RENAME_RAIZ_NO_ESCRIBE_FMT, [P, Neg]));
      end;

    // 4. collision: the new name already lives in an affected file - en su
    // CODIGO: nombrado en un comentario no choca con nada, y bloqueaba
    // (revision de la 1.10.0, medido)
    N := 0;
    for P in Touched do
    begin
      Text := PatchLoadText(P, EncName);
      if EsLocal then
      begin
        // lo que importa es su rutina: en otra, ese nombre es de otra local
        Lines := SplitToLines(CodigoPascal(Text));
        for I := LocalIni to LocalFin do
          if I <= High(Lines) then
            Inc(N, TRegEx.Matches(Lines[I], '(?i)' + PatronIdentEntero(ANewName)).Count);
      end
      else
        Inc(N, TRegEx.Matches(CodigoPascal(Text), '(?i)' + PatronIdentEntero(ANewName)).Count);
    end;
    if N > 0 then
      Blockers.Add(MsgFmt(SR_RENAME_COLLISION_FMT, [ANewName, N]));

    // 5. ...y una unidad que NO escribe: si usa las dos y la renombrada va
    // detras, sus llamadas cambian de destino y compila igual (V132b de la 1.25;
    // medido con dcc: gana la ultima del uses)
    if not EsLocal and (PathDenied(DefPath) = '') and not MismoIdentificador(Ident, ANewName) then
    begin
      var Carpetas: TArray<string> := nil;
      if Result.GetValue('scope') is TJSONArray then
        for var V in TJSONArray(Result.GetValue('scope')) do
          Carpetas := Carpetas + [V.Value];
      var Cambian := UsosQueCambiariaDeDestino(AFilePath, DefPath, Ident, ANewName, Touched.ToArray, Carpetas,
        ConElNuevo.ToStringArray, Length(Grupo) = 0);
      if Cambian.Count > 0 then
      begin
        // las que hoy van a otra declaracion compilan igual y harian otra cosa: se niega. Las que no van a ninguna que el
        // motor diga son casi siempre un identificador sin declarar - quien cambio antes los usos, o renombra de vuelta
        // tras un RENAME-043 -, y se decia de ellas que "resuelven a otra unidad": con el nombre nuevo, compilan. Si
        // alguna si iba a algo, lo dice el compilador con el rename escrito
        var DeOtro := 0;
        for var V in Cambian do
          if TJSONObject(V).GetValue('resolvedTo') <> nil then
            Inc(DeOtro);
        if DeOtro > 0 then
          Blockers.Add(MsgFmt(SR_RENAME_CAMBIA_DESTINO_FMT, [DeOtro, ANewName]));
        if DeOtro < Cambian.Count then
          AvisosDeLasBaratas := AvisosDeLasBaratas + [MsgFmt(SN_RENAME_YA_LO_LLAMAN_FMT, [Cambian.Count - DeOtro, ANewName])];
        Result.AddPair('retargeted', Cambian);
      end
      else
        Cambian.Free;
    end;
    for var S in AvisosDeLasBaratas do
      Warnings.Add(S);
  end;

begin
  ARaizUnidad := '';
  ARaizNombre := '';
  AJueces := nil;
  PendUnv := nil;
  PendRej := nil;
  TextoUnv := '';
  TextoRej := '';
  PorQueUnv := '';
  SonOtro := nil;
  NieganSinListar := 0;
  PorSuProyecto := 0;
  SinNadie := False;
  Truncada := False;
  Proyecto := '';
  Result := TJSONObject.Create;
  try
  Blockers := TJSONArray.Create;
  Warnings := TJSONArray.Create;
  Changes := TJSONArray.Create;
  DeSuMotor := TJSONArray.Create;
  Touched := TList<string>.Create;
  ConElNuevo := TListaDeRutas.Create;
  try
    // 1. the new name must be legal before any work
    // EL identificador (Lsp.Pascal): un nombre con una enye o un acento es
    // legal, y aqui se negaba por llevar una letra fuera de A-Z (censo del
    // 4-oct-2026)
    var NoSePuede := '';
    if not EsIdentificador(ANewName) then
      NoSePuede := MsgFmt(SR_RENAME_BAD_IDENT_FMT, [ANewName])
    else if EsPalabraReservada(ANewName) then // la lista del lexico (Lsp.Pascal)
      NoSePuede := MsgFmt(SR_RENAME_RESERVED_FMT, [ANewName])
    else
    begin
      // el nombre de la unidad en su cabecera: el motor calla ahi y salia LSP-003 ("text that is not a symbol"), donde
      // apunta quien quiere renombrar la unidad (1-ene-2027)
      var EncF: string;
      var Fuente := LineasDelTexto(PatchLoadText(AFilePath, EncF));
      if (ALine >= 0) and (ALine < Length(Fuente)) then
      begin
        var Aqui := IdentifierAt(Fuente[ALine], ACharacter);
        if Aqui <> '' then
          NoSePuede := EsLaCabeceraDeSuUnidad(AFilePath, ALine, Aqui);
      end;
    end;
    // una llamada mal hecha, no "no aplicable"
    if NoSePuede <> '' then
    begin
      Blockers.Add(NoSePuede);
      Result.AddPair('error', NoSePuede);
      Result.AddPair('applicable', TJSONBool.Create(False));
      Result.AddPair('blockers', Blockers);
      Blockers := nil;
      Exit;
    end;

    // 2. the references engine does the semantic work
    StringHits := 0;
    StringPlaces := '';
    EsLocal := False;
    Suelta := False;
    LocalIni := 0;
    LocalFin := 0;
    RaizSinT := False;
    // con su propio tope de usos, el UNICO: los de references (400 usos, 40 ficheros) son para una lista
    // que se lee, y con el de ficheros un nombre usado en 41 se negaba por "sin confirmar" (medido)
    // EL ALCANCE (David, 24-dic-2026: "un proyecto de Delphi es un proyecto suelto o es un proyecto que pertenece a
    // un project group. Nada mas"): el proyecto del fichero y, si lo lista un grupo, los de ese grupo. Lo de fuera
    // ni se busca: quien lo use desde otro sitio lo vera cuando compile lo suyo, como con el IDE
    Grupo := LosDelGrupoDe(TLspSession.Instance.FindDproj(AFilePath));
    Refs := FindDelphiReferences(AFilePath, ALine, ACharacter, False, MAX_USOS_DE_UN_RENAME,
      MAX_USOS_DE_UN_RENAME, Length(Grupo) = 0, ANewName, ConElNuevo, Grupo);
    try
      Ident := Refs.GetValue('identifier').Value;
      // (el proyecto con que contesto el motor, como lo dice references: el que compilara el juez)
      Proyecto := Refs.GetValue<string>('project', '');
      // (otro escribia la unidad mientras se preguntaba: aplicado, lo corta la huella de cada fichero; un preview lo dice)
      if Refs.GetValue('changedNote') <> nil then
        Warnings.Add(Refs.GetValue<string>('changedNote'));
      // una local: su rutina es todo su alcance (V40 de la 1.25)
      if Refs.GetValue('localTo') is TJSONObject then
      begin
        EsLocal := True;
        LocalIni := Refs.GetValue('localTo').GetValue<Integer>('fromLine') - 1;
        LocalFin := Refs.GetValue('localTo').GetValue<Integer>('toLine') - 1;
        Result.AddPair('localTo', TJSONObject(Refs.GetValue('localTo').Clone));
      end;
      Result.AddPair('symbol', Ident);
      Result.AddPair('newName', ANewName);
      if MismoIdentificador(Ident, ANewName) then
        Blockers.Add(MsgText(SR_RENAME_SAME_NAME));
      DefObj := Refs.GetValue('definition') as TJSONObject;
      DefPath := DefObj.GetValue('path').Value;
      // references ya da las dos convenciones de la casa (line 1-based,
      // line0 0-based), las mismas que "changes" (1.15.0)
      DefLine := DefObj.GetValue('line0').GetValue<Integer>;
      Result.AddPair('definition', TJSONObject(DefObj.Clone));
      // the definition must be OURS to rename - and a definition outside
      // the jail (an RTL unit can be 1 MB) is NEVER scanned further
      if PathDenied(DefPath) <> '' then
        Blockers.Add(MsgText(SR_RENAME_LIBRARY))
      else if not RutaEnLista(DefPath, Touched.ToArray) then // EL juez de rutas (V211)
        Touched.Add(DefPath);
      // un fichero suelto, que ningun proyecto compila: se renombra en su carpeta, que es lo que se ha mirado, y
      // se DICE (David, 24-dic-2026: "si es un archivo suelto o un form suelto que no pertenece a ningun proyecto,
      // pues se cambia y punto"). Se negaba desde el mismo dia (RENAME-040, por test_unidad_compartida_137 S7: una
      // unidad de OTRA carpeta que la usaba dejaba de compilar): eso es de fuera del alcance de un rename
      SinNadie := (PathDenied(DefPath) = '') and NingunoLaCompila(DefPath);
      Suelta := SinNadie and not EsLocal;
      if Suelta then
        Warnings.Add(MsgFmt(SN_RENAME_SIN_PROYECTO_FMT, [TPath.GetFileName(DefPath)]));
      if PathDenied(DefPath) = '' then
      begin
        var DeCabecera := EsLaCabeceraDeSuUnidad(DefPath, DefLine, Ident);
        if DeCabecera <> '' then
          Blockers.Add(DeCabecera);
      end;
      // la clase o la variable global de la RAIZ de un form: se renombra el
      // form entero con su Name (RenombraRaiz, 1.34; era RENAME-019 por su
      // cabecera en el designer). La clase es T + Name, como la escribe el IDE
      if not ADelLlamador and (PathDenied(DefPath) = '') then
      begin
        var RU, RNom, RCla: string;
        var EsClase: Boolean;
        if RaizDeLaDefinicion(DefPath, DefLine, Ident, RU, RNom, RCla, EsClase) then
        begin
          if not EsClase then
          begin
            ARaizUnidad := RU;
            ARaizNombre := ANewName;
            Exit;
          end;
          if NameDeClaseDeRaiz(ANewName) <> '' then
          begin
            ARaizUnidad := RU;
            ARaizNombre := NameDeClaseDeRaiz(ANewName);
            Exit;
          end;
          Blockers.Add(MsgFmt(SR_RENAME_RAIZ_SIN_T_FMT, [ANewName, Ident]));
          RaizSinT := True;
        end;
      end;

      // confirmed occurrences become the change list
      Arr := Refs.GetValue('confirmed') as TJSONArray;
      for I := 0 to Arr.Count - 1 do
      begin
        Item := Arr.Items[I] as TJSONObject;
        P := Item.GetValue('path').Value;
        if not RutaEnLista(P, Touched.ToArray) then // la grafia del motor y la del paseo (V211)
          Touched.Add(P);
        // (todas: el compilador las mira todas. El tope de 100 de la respuesta - un simbolo con cientos de usos
        // no inunda el contexto de un cliente pequeno, medido el 2026-08-24 - se pone al final)
        Chg := TJSONObject.Create;
        Changes.AddElement(Chg);
        Chg.AddPair('path', P);
        // BOTH conventions, spelled out. "line" used to be the language
        // server's 0-based number while the note told the reader to feed it
        // to delphi_changeset, whose atline is 1-based: a guaranteed
        // off-by-one, and worst exactly where an anchor repeats (a method's
        // declaration and its implementation). delphi_search already answers
        // like this; now so does rename.
        // (references las trae ya asi desde la 1.15.0). Two occurrences on ONE
        // line came out as two identical entries with no column, and "one edit
        // per line" then staged the same line twice (measured 2026-08-25): the
        // column tells them apart, and the count says a single edit has to
        // replace both. Por EL formato de una posicion (PonPosicion): se
        // copiaban sus campos a mano (WHEN SEEN de F1 de la 1.29)
        PonPosicion(Chg, Item.GetValue<Integer>('line0'), Item.GetValue<Integer>('character0', -1));
        // la linea tal cual, que es el ancla (iba dos veces: text y anchor)
        Chg.AddPair('text', Item.GetValue('text').Value);
      end;
      // "occurrences" cuenta REFERENCIAS; "changes" puede llevar una fila mas,
      // la de la propia definicion, que no es una referencia pero si hay que
      // editarla. Decir las dos cifras evita que el que las compare crea que
      // ha encontrado un duplicado.
      Result.AddPair('occurrences', TJSONNumber.Create(Arr.Count));
      if (Arr.Count > 100) and not ATodas then
        Result.AddPair('changesTruncated', TJSONBool.Create(True));

      // The DEFINITION line itself is not a "reference", so it never came in
      // the confirmed list - and changes IS the contract an agent stages.
      // Measured 2026-08-25 by an agent that did exactly what the note said:
      // renaming everything listed left the implementation header untouched
      // and the unit stopped compiling (E2065 Unsatisfied forward). Add it.
      if (DefLine >= 0) and (PathDenied(DefPath) = '') and TFile.Exists(DefPath) then
      begin
        HasDef := False;
        for I := 0 to Changes.Count - 1 do
        begin
          Item := Changes.Items[I] as TJSONObject;
          // POR line0, que es la 0-based - igual que DefLine. Esta linea
          // comparaba "line", que se escribe arriba en base 1, contra DefLine
          // en base 0: nunca casaba, asi que la fila de la definicion se
          // anadia SIEMPRE y todo rename de rutina salia con una fila
          // duplicada y "applicable": true (medido 2026-09-20 por un agente
          // auditor: 13 apariciones reales, 14 filas en "changes"). Y al
          // reves: una aparicion confirmada en la linea justo ANTERIOR a la
          // definicion casaba por accidente y entonces la fila NO se anadia -
          // que es exactamente el E2065 que el comentario de arriba dice
          // haber arreglado. Un off-by-one que fallaba en los dos sentidos.
          if SameFileName(Item.GetValue('path').Value, DefPath) and
             (Item.GetValue('line0').GetValue<Integer> = DefLine) then
          begin
            HasDef := True;
            Break;
          end;
        end;
        if not HasDef then
        begin
          // las lineas como las cuenta el LSP (CRLF, LF o CR): el troceador
          // de todos (Lsp.Lineas.SplitToLines)
          Lines := SplitToLines(PatchLoadText(DefPath, EncName));
          if (DefLine >= 0) and (DefLine < Length(Lines)) then
          begin
            Chg := TJSONObject.Create;
            Changes.AddElement(Chg);
            Chg.AddPair('path', DefPath);
            // como cada aparicion de arriba, y como la definicion de references (V210)
            PonPosicion(Chg, DefLine, DefObj.GetValue<Integer>('character0', -1));
            // the line as it IS - the anchor, as for every occurrence: without
            // it, one last trip to delphi_read for no reason (field round 11)
            Chg.AddPair('text', Lines[DefLine].TrimRight([#13, #10]));
            Chg.AddPair('kind', 'definition');
            // a qualified implementation header (TClass.Method) must keep the
            // class part: say it instead of letting the agent replace the lot
            if EsCabeceraConSuClase(Lines[DefLine]) then
              Warnings.Add(MsgFmt(SN_RENAME_QUALIFIED_FMT, [ExtractoDeLinea(Lines, DefLine + 1)]));
          end;
        end;
      end;

      // una que se importa de una dll por su nombre
      for var V in Changes do
      begin
        var EncDeEsa: string;
        if (ColumnaDelNombreDeRutina(V.GetValue<string>('text', '')) >= 0) and SeImportaPorSuNombre(
           LineasDelTexto(CodigoPascal(PatchLoadText(V.GetValue<string>('path', ''), EncDeEsa))),
           V.GetValue<Integer>('line0', -1), Ident) then
        begin
          Blockers.Add(MsgFmt(SR_RENAME_IMPORTADA_FMT, [Ident]));
          Break;
        end;
      end;

      // Cuantas filas lleva "changes" DE VERDAD: es lo que el agente va a
      // estadiar, y puede ser una mas que "occurrences" porque la definicion
      // no es una referencia pero si hay que editarla. Sin esta cifra, quien
      // compare las dos cree que sobra una fila.
      // (changesCount, al final: el compilador puede anadir filas)

      // Las MENCIONES (el nombre escrito en un comentario o en una cadena)
      // llegaban aqui dentro de "unverified" y tumbaban el rename: una linea
      // de documentacion bastaba para que la tool dijera que no se puede.
      // Ya vienen separadas de origen; aqui son un aviso, porque el nombre
      // viejo SI se queda escrito ahi y eso hay que repasarlo a mano.
      var Menciones := 0;
      if Refs.GetValue('mentionsCount') <> nil then
      begin
        Menciones := Refs.GetValue('mentionsCount').GetValue<Integer>;
        // los nombres de delphi_references: ahi 'mentions' es la LISTA y
        // 'mentionsCount' la cuenta; aqui 'mentions' era la cuenta (1.15.0)
        Result.AddPair('mentionsCount', TJSONNumber.Create(Menciones));
      end;
      // ...y las que caen en una CADENA (FindComponent, RTTI por nombre), de
      // TODO el alcance: las cuenta references por el lexico. Aqui se
      // miraban solo los ficheros tocados, y una cadena en otra unidad
      // pasaba como prosa con applicable=true (Hermes, 1.20)
      // Solo las que SON un nombre de codigo (Lsp.Pascal.CadenaQueNombra):
      // una de prosa ('Rutina: %s ...') va en el aviso de las menciones (un
      // proyecto FMX real, 10-dic-2026). Y con su sitio y su linea: se decia
      // cuantas y el agente tenia que buscarlas
      if Refs.GetValue('nameStringsCount') <> nil then
        StringHits := Refs.GetValue('nameStringsCount').GetValue<Integer>;
      // (las que son el nombre entero llevan su aviso, con su linea: aqui no se cuentan otra vez)
      if not EsLocal then
        Dec(Menciones, StringHits);
      if Menciones > 0 then
        Warnings.Add(MsgFmt(SN_RENAME_MENTIONS_FMT, [Menciones]));
      var Sitios: TArray<string> := [];
      if Refs.GetValue('nameStrings') is TJSONArray then
        for var V in TJSONArray(Refs.GetValue('nameStrings')) do
          if V is TJSONObject then
            Sitios := Sitios + [TJSONObject(V).GetValue<string>('path', '') + ':' +
              IntToStr(TJSONObject(V).GetValue<Integer>('line', 0)) + ' ' +
              LineaCitada(TJSONObject(V).GetValue<string>('text', '').Trim)];
      StringPlaces := string.Join('; ', Sitios);
      // (references da como mucho veinticinco: las demas se cuentan, y con que verlas)
      if StringHits > Length(Sitios) then
        StringPlaces := StringPlaces + MsgFmt(SF_RENAME_CADENAS_DE_MAS_FMT, [StringHits - Length(Sitios), Ident]);
      // (a una local no se llega por su nombre en una cadena: ni RTTI ni FindComponent; va con las menciones)
      // Se dicen y no se niega (B1 de la 1.41): nada aqui distingue el nombre que se busca del texto de un boton, y
      // negarse mandaba a hacerlo a mano, o a cambiar el texto del boton para pasar (Sonnet, 25-dic-2026)
      if (StringHits > 0) and not EsLocal then
        Warnings.Add(MsgFmt(SN_RENAME_STRINGS_FMT, [MsgCuenta(SF_CUENTA_APARICIONES, StringHits), StringPlaces]));

      // one unverified candidate = not applicable, the adopted rule
      Arr := Refs.GetValue('unverified') as TJSONArray;
      if Arr.Count > 0 then
      begin
        // ...con el motivo, el de references (R2 y R6 de la 1.38)
        PorQueUnv := Refs.GetValue<string>('unresolvedNote', '');
        TextoUnv := MsgFmt(SR_RENAME_UNVERIFIED_FMT, [Arr.Count]) + IfThen(PorQueUnv <> '', ' ' + PorQueUnv);
        Blockers.Add(TextoUnv);
      end;
      // la cuenta, aparte; 'unverified' es la LISTA, como en references
      Result.AddPair('unverifiedCount', TJSONNumber.Create(Arr.Count));
      // ...y para el compilador, que puede decir de cada uno a que declaracion va (paso 2b)
      PendUnv := TJSONArray(Arr.Clone);
      // ...y los que ni se preguntaron, por el tope: cambiar los demas dejaba el proyecto sin compilar
      var SinPreguntar := Refs.GetValue<Integer>('notChecked', 0);
      if SinPreguntar > 0 then
        Blockers.Add(MsgFmt(SR_RENAME_SIN_JUZGAR_FMT, [SinPreguntar, MAX_USOS_DE_UN_RENAME]));
      // un fichero del alcance sin leer es peor que un candidato sin
      // confirmar: ni se sabe si hay alguno (references, LSP-040)
      if Refs.GetValue('unreadable') is TJSONArray then
      begin
        var Ile := TJSONArray(Refs.GetValue('unreadable'));
        if Ile.Count > 0 then
        begin
          Blockers.Add(MsgFmt(SR_RENAME_ILEGIBLES_FMT, [Ile.Count]));
          Result.AddPair('unreadable', TJSONArray(Ile.Clone));
        end;
      end;
      // A "homonym" the engine resolved somewhere else may be the real thing
      // seen through another project's settings - which is exactly how a
      // rename came back applicable and broke a sibling's build (measured
      // 2026-08-25). They are BLOCKERS with their location: the caller looks
      // and decides. Salvo los de OTRO proyecto que el motor de SU proyecto
      // juzgo otra definicion (B1 de la 1.28): references los lista con su
      // "project" y los cuenta en rejectedByTheirProject, y van de aviso.
      // La cuenta, de rejectedHomonyms: la lista va cortada a 25
      if Refs.GetValue('rejected') <> nil then
      begin
        RejArr := Refs.GetValue('rejected') as TJSONArray;
        PorSuProyecto := Refs.GetValue<Integer>('rejectedByTheirProject', 0);
        var Niegan := Refs.GetValue<Integer>('rejectedHomonyms', RejArr.Count) - PorSuProyecto;
        if Niegan > 0 then
        begin
          TextoRej := MsgFmt(SR_RENAME_HOMONYMS_FMT, [Niegan]);
          Blockers.Add(TextoRej);
          // ...y para el compilador, todos (references se los da enteros a quien renombra)
          PendRej := TJSONArray.Create;
          for var V in RejArr do
            if (V is TJSONObject) and (TJSONObject(V).GetValue('project') = nil) then
              PendRej.AddElement(TJSONObject(V.Clone));
          ListaDeParecidos(PendRej);
          if Niegan > PendRej.Count then
            NieganSinListar := Niegan - PendRej.Count;
        end;
        // (los de otro proyecto que su motor da por otro simbolo, RENAME-024: se dicen al final, que el compilador
        // del nuestro puede traer alguno a lo que se cambia)
        for var V in RejArr do
          if (V is TJSONObject) and (TJSONObject(V).GetValue('project') <> nil) then
            DeSuMotor.AddElement(TJSONObject(V.Clone));
      end;
      if Refs.GetValue('scope') <> nil then
        Result.AddPair('scope', TJSONArray(Refs.GetValue('scope').Clone));
      // ...y las raices de red que no se miraron: un aviso, no un bloqueo (R2 de
      // la 1.35: los consumidores de una unidad local viven en discos locales)
      if Refs.GetValue('skippedRoots') is TJSONArray then
      begin
        Result.AddPair('skippedRoots', TJSONArray(Refs.GetValue('skippedRoots').Clone));
        Warnings.Add(Refs.GetValue('skippedRootsNote').Value);
      end;
      // (el proyecto de ese alcance, como lo dice references)
      if Refs.GetValue('project') <> nil then
        Result.AddPair('project', Refs.GetValue('project').Value);
      // ...y que es el UNICO: los demas no se han buscado (una local no sale de su rutina; y de una unidad suelta
      // ya lo dice RENAME-040: con las dos, la nota hablaba de "this project" sin proyecto ninguno - prueba parcial
      // de la 1.38, 25-dic-2026)
      if not EsLocal and not Suelta then
        Result.AddPair('otherProjectsNote', MsgText(SN_RENAME_SOLO_SU_PROYECTO));
      if Refs.GetValue('otherFiles') <> nil then
      begin
        Result.AddPair('otherFiles', TJSONArray(Refs.GetValue('otherFiles').Clone));
        Result.AddPair('otherFilesCount', TJSONNumber(Refs.GetValue('otherFilesCount').Clone));
      end;
      if Refs.GetValue('keptPlaces') <> nil then
      begin
        Result.AddPair('keptPlaces', TJSONArray(Refs.GetValue('keptPlaces').Clone));
        Warnings.Add(Refs.GetValue('keptPlacesNote').Value);
      end;
      // A COUNT of unverified references blocks the rename and tells you
      // nothing about which ones they are, so there is no way to go and look
      // (measured 2026-08-25). Name them - that is the whole point of a
      // blocker: it has to be actionable.
      if Arr.Count > 0 then
        ListaDeSinVerificar(Arr);
      Result.AddPair('filesScanned', Refs.GetValue('filesScanned').Clone as TJSONNumber);
    finally
      Refs.Free;
    end;

    // 3-5. LO QUE NIEGA SIN COMPILAR, antes de compilar: un form que ata el nombre, un
    // fichero que no se escribe, el nombre nuevo ya escrito, una llamada que cambiaria de destino. Iba detras del
    // compilador, y un rename que ya era "no" compilaba antes el proyecto entero, con el cerrojo de escritura
    // cogido (rev5 y rev7 de la 1.38, medido)
    var NieganAntes := Blockers.Count;
    LasNegativasBaratas;
    // (...y las dudas del motor, que el compilador habria resuelto, siguen negando: se dice que no se le pregunto)
    if not ADelLlamador and not SinNadie and (Blockers.Count > NieganAntes) and (TextoUnv + TextoRej <> '') and
       (NieganAntes = Ord(TextoUnv <> '') + Ord(TextoRej <> '')) then
      Warnings.Add(MsgText(SN_RENAME_COMPILADOR_SIN_PREGUNTAR));

    // 2b. EL COMPILADOR (1.38, Lsp.JuezCompilador; David, 24-dic-2026: "compilas el proyecto y si te falta algo por
    // renombrar, pues te van a salir toda la lista de lo que te falta"). Con el proyecto compilado como esta, dcc
    // dice de cada uso a que declaracion va: lo que el motor no supo decir se resuelve, y lo que ni miro entra.
    // Solo si nada mas lo niega ya - compilar cuesta - y nunca para RenombraRaiz, que le pregunta el
    if PendUnv = nil then
      PendUnv := TJSONArray.Create;
    if PendRej = nil then
      PendRej := TJSONArray.Create;
    SonOtro := TJSONArray.Create;
    // Ni para una unidad SUELTA, tampoco para una local suya: no hay proyecto que compilar (RENAME-040), y se
    // compilaba entero el .dproj mas cercano - en cada preview y en cada apply - para acabar diciendo que no la
    // compila, o el error de un proyecto que no es el suyo (rev8 y rev10 de la 1.38, medido; David, 24-dic-2026:
    // "se cambia y punto")
    if not ADelLlamador and not SinNadie and (Blockers.Count = Ord(TextoUnv <> '') + Ord(TextoRej <> '')) then
    begin
      var SeEscribian := string.Join('|', Touched.ToArray);
      AJueces := JuecesDelAlcance(Proyecto, Grupo, DefPath, ADesde, Result, Warnings);
      begin
        var Son := 0;
        var Otros := 0;
        var Fuera: TArray<string> := [];
        var Antes := Changes.Count;
        for var Juez in AJueces do
          // (solo el que compila la unidad del simbolo: uno del grupo que esta de testigo no resuelve nada)
          if (Juez.Motivo = '') and Juez.LoCompila(DefPath) then
            LosUsosDelCompilador(Juez, Son, Otros, Fuera);
        // un uso en un fichero del proyecto que esta sesion no puede escribir: se quedaria con el nombre viejo
        for var F in Fuera do
          Blockers.Add(MsgFmt(SR_RENAME_RAIZ_NO_ESCRIBE_FMT, [F, MsgText(SF_REFS_DE_FUERA)]));
        if Changes.Count > Antes then
          Result.AddPair('foundByCompiler', TJSONNumber.Create(Changes.Count - Antes));
        if Son + Otros > 0 then
        begin
          Warnings.Add(MsgFmt(SN_RENAME_RESUELTOS_FMT, [Son, Otros]));
          // los dos bloqueos del motor y sus listas, con lo que queda sin resolver
          for I := Blockers.Count - 1 downto 0 do
            if ((TextoUnv <> '') and (Blockers.Items[I].Value = TextoUnv)) or
               ((TextoRej <> '') and (Blockers.Items[I].Value = TextoRej)) then
              Blockers.Remove(I).Free;
          if PendUnv.Count > 0 then
            Blockers.Add(MsgFmt(SR_RENAME_UNVERIFIED_FMT, [PendUnv.Count]) + IfThen(PorQueUnv <> '', ' ' + PorQueUnv));
          if PendRej.Count + NieganSinListar > 0 then
            Blockers.Add(MsgFmt(SR_RENAME_HOMONYMS_FMT, [PendRej.Count + NieganSinListar]));
          Result.RemovePair('unverifiedCount').Free;
          Result.AddPair('unverifiedCount', TJSONNumber.Create(PendUnv.Count));
          if Result.GetValue('unverified') <> nil then
            Result.RemovePair('unverified').Free;
          if PendUnv.Count > 0 then
            ListaDeSinVerificar(PendUnv);
          // los parecidos: los que siguen sin saberse, que niegan, y detras los que el compilador da por otro
          var Parecidos := TJSONArray(PendRej.Clone);
          try
            for var K := SonOtro.Count - 1 downto 0 do
              Parecidos.AddElement(TJSONValue(SonOtro.Items[K].Clone));
            ListaDeParecidos(Parecidos);
          finally
            Parecidos.Free;
          end;
        end;
        // con mas ficheros que escribir - los usos que el motor ni miro -, lo que niega sin compilar se mira otra
        // vez: sale de ellos
        if SeEscribian <> string.Join('|', Touched.ToArray) then
          LasNegativasBaratas;
        if Blockers.Count = 0 then
          for var Juez in AJueces do
            if (Juez.Motivo = '') and Juez.LoCompila(DefPath) then
            begin
              AvisaDeLasQueNadieSabe(Juez);
              Break;
            end;
        // ...y con lo que cambia ya sabido, y si de verdad se va a escribir, los demas del grupo que lo compilan
        if AAplicar and (Blockers.Count = 0) then
          SumaTestigos(AJueces, Grupo, DefPath, Touched.ToArray, ADesde, Result, Warnings);
      end;
    end;

    // una que se EXPORTA con su nombre, y el de fuera cambia con el (F5 de la 1.38): con todo lo que cambia ya sabido
    for P in Touched do
    begin
      var Exportan := LineasQueExportan(CodigoPascal(PatchLoadText(P, EncName)), Ident);
      var Cambia := False;
      if Length(Exportan) > 0 then
        for var V in Changes do
          Cambia := Cambia or (SameFileName(V.GetValue<string>('path', ''), P) and
            (TArray.IndexOf<Integer>(Exportan, V.GetValue<Integer>('line0', -1)) >= 0));
      if Cambia then
        Warnings.Add(MsgFmt(SN_RENAME_EXPORTADA_FMT, [Ident, ExtractFileName(P), ANewName]));
    end;

    // los de otro proyecto que se quedan como estan (RENAME-024): los que el compilador del nuestro trajo a lo que
    // se cambia ya no son de esos, y se decia "se quedan" de una linea que si cambiaba
    for var V in DeSuMotor do
    begin
      var Suya := TJSONObject(V);
      if YaEsta(Suya.GetValue<string>('path', ''), Suya.GetValue<Integer>('line0', -1), Suya.GetValue<Integer>('character0', -1)) then
        Dec(PorSuProyecto);
    end;
    if PorSuProyecto > 0 then
      Warnings.Add(MsgFmt(SN_RENAME_HOMONIMOS_DE_SU_PROYECTO_FMT, [PorSuProyecto]));

    // el tope de 100 filas de la respuesta (ATodas: sin el): las cien primeras y la de la definicion. Se ponia al
    // reunirlas, y el compilador las mira todas
    if not ATodas then
      for I := Changes.Count - 1 downto 100 do
      begin
        Item := Changes.Items[I] as TJSONObject;
        if (Item.GetValue('kind') = nil) and not (SameFileName(Item.GetValue<string>('path', ''), DefPath) and
           (Item.GetValue<Integer>('line0', -1) = DefLine)) then
        begin
          Changes.Remove(I).Free;
          Truncada := True;
        end;
      end;
    if Truncada and (Result.GetValue('changesTruncated') = nil) then
      Result.AddPair('changesTruncated', TJSONBool.Create(True));
    Result.AddPair('changesCount', TJSONNumber.Create(Changes.Count));

    Files := Touched.Count;
    // filesTouched: en ESTA respuesta 'files' es tambien la lista de cada
    // carpeta de changes (el organizador), y aqui era un numero (1.15.0)
    Result.AddPair('filesTouched', TJSONNumber.Create(Files));
    Result.AddPair('changes', Changes);
    Changes := nil;
    Result.AddPair('applicable', TJSONBool.Create(Blockers.Count = 0));
    Result.AddPair('blockers', Blockers);
    Blockers := nil;
    Result.AddPair('warnings', Warnings);
    Warnings := nil;
    Result.AddPair('note', MsgText(SN_RENAME_PREVIEW_NOTE));
  finally
    Touched.Free;
    ConElNuevo.Free;
    Changes.Free;
    Warnings.Free;
    Blockers.Free;
    PendUnv.Free;
    PendRej.Free;
    SonOtro.Free;
    DeSuMotor.Free;
  end;
  except
    // una excepcion a medio camino (el motor de referencias, un fichero que
    // no se deja leer) dejaba este Result sin liberar: lo devuelto no llega
    // a nadie (menor de la ronda 16; leido en el codigo, una fuga no la ve
    // una bateria)
    FreeAndNil(AJueces);
    Result.Free;
    raise;
  end;
end;

{ El form cuya raiz se pide renombrar desde AFilePath, por el proyecto que lo sirve: si no es el
  nuestro, renombrarlo alli dejaba el nuestro sin el. '' o la respuesta con la negativa }
function RaizDeOtroProyecto(const AFilePath, AUnidad: string; AAplicar: Boolean): TJSONObject;
begin
  Result := nil;
  var Nuestro := TLspSession.Instance.FindDproj(AFilePath);
  var Suyo := TLspSession.Instance.FindDproj(AUnidad);
  // (el suyo o uno de su project group: es el alcance de un rename)
  if (Nuestro = '') or (Suyo = '') or RutaEnLista(Suyo, [Nuestro] + LosDelGrupoDe(Nuestro)) then
    Exit;
  var Motivo := MsgFmt(SR_RENAME_RAIZ_DE_OTRO_FMT, [AUnidad, Suyo, Nuestro]);
  Result := TJSONObject.Create;
  Result.AddPair('error', Motivo);
  Result.AddPair('applicable', TJSONBool.Create(False));
  if AAplicar then
    Result.AddPair('applied', TJSONBool.Create(False));
  Result.AddPair('blockers', TJSONArray.Create.Add(Motivo));
end;

function RenamePreview(const AFilePath: string; ALine, ACharacter: Integer;
  const ANewName: string; ATodas: Boolean; ADesde: UInt64): TJSONObject;
var
  RU, RN: string;
  Jueces: TJueces;
begin
  var Desde := (if ADesde <> 0 then ADesde else EmpiezaLaEspera);
  Result := RenameNucleo(AFilePath, ALine, ACharacter, ANewName, ATodas, False, False, Desde, Jueces, RU, RN);
  // (un preview no escribe: el compilador ya dijo lo suyo de los usos, y no hay un despues)
  Jueces.Free;
  // la clase o la variable de la raiz de un form: el form entero (1.34)
  if RU <> '' then
  begin
    Result.Free;
    Result := RaizDeOtroProyecto(AFilePath, RU, False);
    if Result = nil then
      Result := RenombraRaiz(RU, RN, False, Desde);
  end;
end;

function RenameApply(const AFilePath: string; ALine, ACharacter: Integer;
  const ANewName: string; ADesde: UInt64): TJSONObject;
var
  Jueces: TJueces;
  Changes: TJSONArray;
  Ident, R, RU, RN, Commit: string;
  Cambios: TArray<TCambioDeLinea>;
  Filas: TArray<TFilaCambio>;
  Apiladas: Integer;

  procedure PonResultado(const AClave: string; AValor: TJSONValue);
  begin
    if Result.GetValue(AClave) <> nil then
      Result.RemovePair(AClave).Free;
    Result.AddPair(AClave, AValor);
  end;

  // (el changeset ya lo deshizo ApilaFilas)
  procedure Fallo(const AMotivo: string);
  begin
    PonResultado('applied', TJSONBool.Create(False));
    PonResultado('error', TJSONString.Create(MsgConCausa(SR_RENAME_APPLY_FAILED_FMT, AMotivo, [AMotivo])));
    // la nota del preview ("repite con mode=apply") contradice el fallo
    if Result.GetValue('note') <> nil then
      Result.RemovePair('note').Free;
  end;

begin
  var Desde := (if ADesde <> 0 then ADesde else EmpiezaLaEspera);
  Result := RenameNucleo(AFilePath, ALine, ACharacter, ANewName, True, False, True, Desde, Jueces, RU, RN);
  try
  // la clase o la variable de la raiz de un form: el form entero (1.34)
  if RU <> '' then
  begin
    Result.Free;
    Result := RaizDeOtroProyecto(AFilePath, RU, True);
    if Result = nil then
      Result := RenombraRaiz(RU, RN, True, Desde);
    Exit;
  end;
  if not ((Result.GetValue('applicable') is TJSONBool) and
          TJSONBool(Result.GetValue('applicable')).AsBoolean) then
  begin
    PonResultado('applied', TJSONBool.Create(False));
    // el preview ya puede traer su propio error (un nombre ilegal): manda
    if Result.GetValue('error') = nil then
      PonResultado('error', TJSONString.Create(MsgText(SR_RENAME_NOT_APPLICABLE)));
    if Result.GetValue('note') <> nil then
      Result.RemovePair('note').Free;
    Exit;
  end;
  Changes := Result.GetValue('changes') as TJSONArray;
  Ident := Result.GetValue('symbol').Value;
  { Cada fila, su linea con el identificador cambiado como PALABRA de su
    CODIGO (TextosDeLosCambios): la cabecera cualificada (TClase.Metodo)
    conserva la clase, dos apariciones en una linea son UNA edicion y un
    comentario no se toca (revision de la 1.10.0, medido; la regla del rename
    de una unit, David 2-oct-2026). Y en su COLUMNA: en una linea puede haber
    otro con ese nombre, que references descarto por homonimo (SinNombrarla,
    o el de otro proyecto). }
  Cambios := [];
  for var V in Changes do
    SumaCambio(Cambios, TJSONObject(V).GetValue('path').Value,
      TJSONObject(V).GetValue<Integer>('line0'), '', Ident, ANewName, ColumnaDeLaFila(TJSONObject(V), Ident));
  R := TextosDeLosCambios(Cambios, Filas);
  if R = '' then
    R := ApilaFilas(Filas, Apiladas, Commit);
  if R <> '' then
  begin
    Fallo(R);
    Exit;
  end;
  PonResultado('applied', TJSONBool.Create(True));
  PonResultado('editsApplied', TJSONNumber.Create(Apiladas));
  PonResultado('commit', TJSONString.Create(Commit));
  PonResultado('note', TJSONString.Create(MsgText(SN_RENAME_APPLIED_NOTE)));
  if Result.GetValue('otherProjectsNote') <> nil then
    PonResultado('otherProjectsNote', TJSONString.Create(MsgText(SN_RENAME_SOLO_APLICADO)));
  // el compilador, con el nombre nuevo ya escrito: lo que diga es la lista de lo que falta
  LoQueDiceElCompiladorDespues(Jueces, Result, Result.GetValue('warnings') as TJSONArray);
  { El tope de 100 filas vuelve a la RESPUESTA: lo aplicado esta en el
    disco, y un simbolo con cientos de usos no tiene que inundar el
    contexto de un cliente pequeno. }
  if Changes.Count > 100 then
  begin
    while Changes.Count > 100 do
      Changes.Remove(Changes.Count - 1).Free;
    PonResultado('changesTruncated', TJSONBool.Create(True));
  end;
  finally
    Jueces.Free;
  end;
end;

function RenombraRaiz(const AUnidad, ANuevo: string; AAplicar: Boolean;
  ADesde: UInt64): TJSONObject;
var
  Jueces, SinJueces: TJueces; // el compilador, antes de escribir y despues (1.38); los de RenameNucleo no vienen
  Desde: UInt64;
  Info: TUnitInfo;
  Enc, Src, ClaseNueva, VarNombre, RU, RN, Commit, Motivo: string;
  Blockers, Warnings, Guardadas, Filas_: TJSONArray;
  Cambios: TArray<TCambioDeLinea>;
  Filas: TArray<TFilaCambio>;
  PClase, PVar: TJSONObject;
  ClaseL, ClaseC, VarL, VarC, Apiladas: Integer;
  RenombraVar: Boolean;
  Sitios: TArray<TCandidate>; // las lineas de los designers que hay que mirar
  Dprojs: TArray<TFormDproj>;
  PrjsDeLaUnidad: TArray<string>; // los .dpr/.dpk que listan la unidad del form
  Nuestro: TLoQueCompila;         // lo que compila el proyecto que se renombra
  Grupo: TArray<string>;          // los demas proyectos de su project group: con el nuestro, EL alcance

  // un rechazo de la llamada misma: un nombre ilegal, una unidad sin form
  procedure Error(const AMsg: string);
  begin
    Result.AddPair('error', AMsg);
    Result.AddPair('applicable', TJSONBool.Create(False));
    // (D6 del cierre de la 1.34) un apply lleva su applied=false, como el de RenameApply
    if AAplicar then
      Result.AddPair('applied', TJSONBool.Create(False));
    Blockers.Add(AMsg);
  end;

  // los designers ilegibles de un paseo: no se sabe si lo nombran (como en el rename)
  procedure Ilegibles(const AIle: TArray<string>);
  begin
    if Length(AIle) = 0 then
      Exit;
    Blockers.Add(MsgFmt(SR_RENAME_ILEGIBLES_FMT, [Length(AIle)]));
    var Arr := Result.GetValue('unreadable') as TJSONArray;
    if Arr = nil then
    begin
      Arr := TJSONArray.Create;
      Result.AddPair('unreadable', Arr);
    end;
    for var D in AIle do
      Arr.Add(D);
  end;

  // (T1 del cierre de la 1.34, MEDIDO en vivo: un Demo\ con su .dproj y su
  // UMain/TFormMain dentro de la carpeta del proyecto perdia su cabecera) un
  // designer AJENO entra solo si es del mismo programa: el motor confirmo
  // cambios en su unidad (un frame incrustado lleva su campo) o un proyecto que
  // lista la nuestra lista tambien la suya (un DM.X no tiene codigo), EL juez de
  // References (ProyectoListaUnidad). En otro proyecto la misma clase es OTRO
  // simbolo (RENAME-024)
  function DelMismoPrograma(const ADesigner: string; const AConMotor: TArray<string>): Boolean;
  begin
    var Pas := UnidadDeDesigner(ADesigner);
    if RutaEnLista(Pas, AConMotor) then
      Exit(True);
    for var Prj in PrjsDeLaUnidad do
      try
        if ProyectoListaUnidad(Prj, Pas, True) then
          Exit(True);
      except
        // uno que no se deja leer no la lista (como References)
      end;
    // ...o el nuestro la compila sin listarla (una carpeta de forms en su search path): se quedaba en el
    // nombre viejo sin decirlo, y su DataSource vacio al ejecutar (revisor de la r3, 22-dic-2026, medido)
    Result := (Nuestro.Dproj <> '') and not Nuestro.Duda and Nuestro.Compila(Pas);
  end;

  // lo que dice el motor de un nombre (un rename suyo, sin escribir): sus
  // bloqueos y sus avisos, sus filas con el identificador que cambia, lo que
  // hace falta para actuar (sin verificar, parecidos, cambios de destino,
  // ilegibles) y sus apariciones en los designers
  procedure TomaDe(P: TJSONObject; const AViejo, ANuevoId: string);
  begin
    if P = nil then
      Exit;
    if P.GetValue('error') <> nil then
      Blockers.Add(P.GetValue('error').Value);
    if P.GetValue('blockers') is TJSONArray then
      for var B in TJSONArray(P.GetValue('blockers')) do
        Blockers.Add(B.Value);
    // (la clase y la variable traen el mismo aviso de raices no miradas: una vez)
    if P.GetValue('warnings') is TJSONArray then
      for var W in TJSONArray(P.GetValue('warnings')) do
      begin
        var Ya := False;
        for var Dicho in Warnings do
          Ya := Ya or SameStr(Dicho.Value, W.Value);
        if not Ya then
          Warnings.Add(W.Value);
      end;
    for var Una in TArray<string>.Create('skippedRoots', 'otherFiles', 'otherFilesCount', 'keptPlaces') do
      if (P.GetValue(Una) <> nil) and (Result.GetValue(Una) = nil) then
        Result.AddPair(Una, TJSONValue(P.GetValue(Una).Clone));
    if P.GetValue('changes') is TJSONArray then
      for var V in TJSONArray(P.GetValue('changes')) do
        SumaCambio(Cambios, TJSONObject(V).GetValue('path').Value,
          TJSONObject(V).GetValue<Integer>('line0'), '', AViejo, ANuevoId, ColumnaDeLaFila(TJSONObject(V), AViejo));
    for var Clave in TArray<string>.Create('unverified', 'lookalikes', 'retargeted', 'unreadable') do
      if P.GetValue(Clave) is TJSONArray then
      begin
        var Destino := Result.GetValue(Clave) as TJSONArray;
        if Destino = nil then
        begin
          Destino := TJSONArray.Create;
          Result.AddPair(Clave, Destino);
        end;
        for var V in TJSONArray(P.GetValue(Clave)) do
          Destino.AddElement(TJSONValue(V.Clone));
      end;
    if P.GetValue('designerHits') is TJSONArray then
      for var V in TJSONArray(P.GetValue('designerHits')) do
      begin
        var C: TCandidate;
        C.Path := TJSONObject(V).GetValue('path').Value;
        C.Line := TJSONObject(V).GetValue<Integer>('line0');
        C.Col := 0;
        Sitios := Sitios + [C];
      end;
  end;

  // los designers: la RAIZ de los suyos (su Name y su clase); en todos, las
  // cabeceras con la clase vieja (inline, object, inherited: los forms que lo
  // incrustan) y los valores 'NameViejo.X' de otros forms. Lo demas que nombre
  // al viejo (un Caption igual al Name: el IDE de FMX no lo cambia) se queda
  // y se dice (designerKept)
  procedure Disenadores;
  var
    Propios, Ficheros, ConMotor: TArray<string>;
  begin
    // las unidades con cambios del motor, antes de anadir los de los forms
    ConMotor := [];
    for var C in Cambios do
      if not RutaEnLista(C.Path, ConMotor) then
        ConMotor := ConMotor + [C.Path];
    Propios := [];
    for var D in DesignersDeUnidad(Info.PasPath) do
      if TFile.Exists(D) then
      begin
        Propios := Propios + [TPath.GetFullPath(D)];
        var C: TCandidate;
        C.Path := D;
        C.Line := -1; // su raiz
        C.Col := 0;
        Sitios := Sitios + [C];
      end;
    Ficheros := [];
    for var S in Sitios do
      if not RutaEnLista(S.Path, Ficheros) then
        Ficheros := Ficheros + [TPath.GetFullPath(S.Path)];
    // los lectores de una linea de form, con su regex compilada una vez para todos los
    // ficheros: la de una linea la compila en cada llamada (Z3b#2 de la 1.35)
    var RObj := RegexDeLineaDeObjeto;
    var RProp := RegexDeLineaDePropiedad;
    for var F in Ficheros do
    begin
      var EsPropio := RutaEnLista(F, Propios);
      if not EsPropio and not DelMismoPrograma(F, ConMotor) then
        Continue;
      if IsBinaryDesignerFile(F) then
      begin
        Blockers.Add(MsgFmt(SR_RENAME_RAIZ_BINARIO_FMT, [F]));
        Continue;
      end;
      var Lineas := SplitToLines(PatchLoadText(F, Enc));
      var Raiz := 0;
      while (Raiz < Length(Lineas)) and (Trim(Lineas[Raiz]) = '') do
        Inc(Raiz);
      var Clave, Nom, Cla, Resto: string;
      // en el suyo, ningun componente puede llamarse como el form
      if EsPropio then
        for var L := Raiz + 1 to High(Lineas) do
          if LineaDeObjeto(RObj, TrimLeft(Lineas[L]), Clave, Nom, Cla, Resto) and
             MismoIdentificador(Nom, ANuevo) then
          begin
            Blockers.Add(MsgFmt(SR_RENAME_RAIZ_NOMBRE_OCUPADO_FMT, [ANuevo, F]));
            Break;
          end;
      var Hechas: TArray<Integer> := [];
      for var S in Sitios do
      begin
        // EL juez de rutas, el mismo que junto Ficheros (D12 de la 1.34: con
        // SameFileName una grafia 8.3 del mismo fichero se perdia en silencio)
        if not RutaEnLista(S.Path, [F]) then
          Continue;
        var L := S.Line;
        if L < 0 then
          L := Raiz;
        if L >= Length(Lineas) then
          Continue;
        var Ya := False;
        for var H in Hechas do
          if H = L then
            Ya := True;
        if Ya then
          Continue;
        Hechas := Hechas + [L];
        var Linea := Lineas[L];
        if LineaDeObjeto(RObj, TrimLeft(Linea), Clave, Nom, Cla, Resto) then
        begin
          // la raiz de un designer AJENO nunca: una incrustacion no es la raiz de nadie
          if not EsPropio and (L = Raiz) then
            Continue;
          var NomN := Nom;
          var ClaN := Cla;
          if EsPropio and (L = Raiz) and MismoIdentificador(Nom, Info.FormName) then
            NomN := ANuevo;
          if MismoIdentificador(Cla, Info.ClassName) then
            ClaN := ClaseNueva;
          if (NomN <> Nom) or (ClaN <> Cla) then
            SumaCambio(Cambios, F, L, LineaDeObjetoCon(Linea, Clave, NomN, ClaN, Resto), '', '');
          // una cabecera que no es suya (un componente que se llama igual): nada
          Continue;
        end;
        // un valor que nombra el form (Form2.Edit1, o Form2 a secas): EL lector de la
        // linea (LineaDePropiedad; la regex con \w no veia una propiedad con acento, P7)
        // y EL parser del IDE dicen que es un identificador, no una cadena (D2 de la
        // 1.34). Con punto, un componente suyo: se renombra. A secas, la referencia al
        // form o un enumerado que se escribe igual (el Client de FMX): no se sabe,
        // y se niega (lo aplicaba como aviso y quedaba roto)
        var Prop, Valor: string;
        if LineaDePropiedadCon(RProp, Linea, Prop, Valor) and EsIdentificadorDeForm(Valor) then
        begin
          var Punto := Pos('.', Valor);
          if MismoIdentificador(IfThen(Punto > 0, Copy(Valor, 1, Punto - 1), Valor), Info.FormName) then
          begin
            if Punto > 0 then
            begin
              var Base := TrimRight(Linea);
              SumaCambio(Cambios, F, L, Copy(Base, 1, Length(Base) - Length(Valor)) + ANuevo +
                Copy(Valor, Punto, MaxInt), '', '');
            end
            else
              Blockers.Add(MsgFmt(SR_RENAME_RAIZ_VALOR_DESNUDO_FMT, [F, L + 1, Trim(Linea)]));
            Continue;
          end;
        end;
        var G := TJSONObject.Create;
        Guardadas.AddElement(G);
        G.AddPair('path', F);
        PonPosicion(G, L);
        G.AddPair('text', Linea);
      end;
    end;
  end;

  // los proyectos que la listan (.dpr, .dpk): el Name entre llaves de su
  // entrada, como lo escribe el IDE (UForm2 in 'UForm2.pas' seguido del Name
  // entre llaves), y el <Form> de su <DCCReference> en el .dproj (FindDccRef)
  // (D3 del cierre de la 1.34) SU entrada por EL lector de la clausula (FindUses,
  // LeeEntradaDeUses) y su ruta por EL resolutor (MismoInclude), y reescrita por SU
  // escritor (EntradaDelUses, EntradaReescrita): una regex sobre las lineas tomaba
  // una entrada comentada antes de la real, 'Vista.Main' por 'Main', y cortaba la
  // ruta 'David''s' en su primera comilla; el {Name} y el <Form> se quedaban viejos
  procedure Proyectos;
  begin
    for var Prj in PrjsDeLaUnidad do
    begin
      var Texto := PatchLoadText(Prj, Enc);
      var U := FindUses(Texto);
      var Include := '';
      // cada entrada en su sitio, en el orden del lector: el texto de una igual a
      // otra anterior (en un comentario) no la confunde
      var Cursor := U.StartPos;
      if U.Found then
        for var E in U.Entries do
        begin
          var P := PosEx(E, Texto, Cursor);
          if P > 0 then
            Cursor := P + Length(E);
          var LE := LeeEntradaDeUses(E);
          if (LE.Include = '') or not MismoInclude(Prj, LE.Include, Info.PasPath) then
            Continue;
          Include := LE.Include;
          if MismoIdentificador(LE.Form, Info.FormName) and (P > 0) then
          begin
            // las lineas que cambian, comparando el texto con la entrada reescrita
            var Antes := SplitToLines(Texto);
            var Despues := SplitToLines(Copy(Texto, 1, P - 1) +
              EntradaReescrita(E, EntradaDelUses(LE.Nombre, LE.Include, ANuevo, LE.DesignClass)) +
              Copy(Texto, P + Length(E), MaxInt));
            if Length(Antes) = Length(Despues) then
              for var L := 0 to High(Antes) do
                if Antes[L] <> Despues[L] then
                  SumaCambio(Cambios, Prj, L, Despues[L], '', '');
          end;
          Break;
        end;
      var Dproj := DprojDe(Prj);
      var DL0: Integer;
      var DVieja, DNueva: string;
      if (Include <> '') and FormEnDproj(Dproj, Prj, Include, Info.FormName, ANuevo, False, DL0, DVieja, DNueva) then
      begin
        var D: TFormDproj;
        D.Dproj := Dproj;
        D.Proyecto := Prj;
        D.Include := Include;
        D.L0 := DL0;
        D.Vieja := DVieja;
        D.Nueva := DNueva;
        Dprojs := Dprojs + [D];
      end;
    end;
  end;

begin
  Result := TJSONObject.Create;
  Blockers := TJSONArray.Create;
  Warnings := TJSONArray.Create;
  Guardadas := TJSONArray.Create;
  PClase := nil;
  PVar := nil;
  Jueces := nil;
  Desde := (if ADesde <> 0 then ADesde else EmpiezaLaEspera);
  Cambios := [];
  Sitios := [];
  try
    try
      // 1. el nombre nuevo, legal antes de nada (como en el rename)
      if not EsIdentificador(ANuevo) then
      begin
        Error(MsgFmt(SR_RENAME_BAD_IDENT_FMT, [ANuevo]));
        Exit;
      end;
      if EsPalabraReservada(ANuevo) then
      begin
        Error(MsgFmt(SR_RENAME_RESERVED_FMT, [ANuevo]));
        Exit;
      end;
      // 2. la raiz: su Name y su clase, los de la cabecera de su designer
      if (InspectUnit(AUnidad, Info) <> '') or (Info.Designer = '') or
         (Info.FormName = '') or (Info.ClassName = '') then
      begin
        Error(MsgFmt(SR_RENAME_RAIZ_SIN_FORM_FMT, [AUnidad]));
        Exit;
      end;
      // la clase es T + Name, como la escribe el IDE (medido: aun cuando la
      // vieja no lo era, TPrincipal de FormMain paso a TVentana)
      ClaseNueva := ClaseDeRaiz(ANuevo);
      var Form := TJSONObject.Create;
      Result.AddPair('form', Form);
      Form.AddPair('name', Info.FormName);
      Form.AddPair('newName', ANuevo);
      Form.AddPair('class', Info.ClassName);
      Form.AddPair('newClass', ClaseNueva);
      Result.AddPair('unit', Info.PasPath);
      // (D7 del cierre de la 1.34) solo las mayusculas no es otro nombre en Pascal:
      // RENAME-015 sola (el motor daba ademas COLLISION)
      if MismoIdentificador(Info.FormName, ANuevo) and MismoIdentificador(Info.ClassName, ClaseNueva) then
      begin
        Error(MsgText(SR_RENAME_SAME_NAME));
        Exit;
      end;
      Src := PatchLoadText(Info.PasPath, Enc);
      // 3. la clase por EL lector, y la columna de su nombre en su linea
      ClaseL := -1;
      ClaseC := -1;
      var U := LeeFuentePascal(Src);
      try
        var T := U.Clase(Info.ClassName);
        if T <> nil then
          ClaseL := T.Linea;
      finally
        U.Free;
      end;
      if ClaseL >= 0 then
      begin
        var Vista := SplitToLines(CodigoPascal(Src));
        if ClaseL < Length(Vista) then
        begin
          var M := TRegEx.Match(Vista[ClaseL], '(?i)' + PatronIdentEntero(Info.ClassName));
          if M.Success then
            ClaseC := M.Index - 1;
        end;
      end;
      if ClaseC < 0 then
      begin
        Error(MsgFmt(SR_RENAME_RAIZ_SIN_FORM_FMT, [AUnidad]));
        Exit;
      end;
      // ...y su variable global, si lleva su Name; si no, solo cambia su tipo
      // (la clase). El IDE la dejaba y ponia el Name en el CreateForm: medido,
      // no compilaba
      RenombraVar := VariableDeLaClase(Src, Info.ClassName, VarNombre, VarL, VarC, Info.FormName) and
        MismoIdentificador(VarNombre, Info.FormName) and not SameStr(VarNombre, ANuevo);
      if VarNombre <> '' then
      begin
        Form.AddPair('variable', VarNombre);
        Form.AddPair('newVariable', IfThen(RenombraVar, ANuevo, VarNombre));
      end;
      // 4. lo que dice el motor de cada nombre: las reglas de un rename
      if not SameStr(Info.ClassName, ClaseNueva) then
      begin
        PClase := RenameNucleo(Info.PasPath, ClaseL, ClaseC, ClaseNueva, True, True, False, Desde, SinJueces, RU, RN);
        TomaDe(PClase, Info.ClassName, ClaseNueva);
      end;
      if RenombraVar then
      begin
        PVar := RenameNucleo(Info.PasPath, VarL, VarC, ANuevo, True, True, False, Desde, SinJueces, RU, RN);
        TomaDe(PVar, VarNombre, ANuevo);
      end;
      // (D1 del cierre de la 1.34) sin variable que lleve su Name, los forms que lo
      // nombran (DM.Popup1) se buscan por el Name: un form enlaza por NOMBRE
      // (FindGlobalComponent), no por la variable, y solo se miraban por su rename
      // (el alcance: el proyecto de la unidad y, si lo lista un project group, los de ese grupo)
      Nuestro := LoQueCompila(Info.PasPath);
      Grupo := LosDelGrupoDe(Nuestro.Dproj);
      if not RenombraVar then
      begin
        var IleN: TArray<string>;
        for var C in UsosEnDisenadores(Info.PasPath, Info.FormName, [Info.PasPath], IleN,
          (if Length(Grupo) > 0 then Grupo else nil)) do
          Sitios := Sitios + [C];
        Ilegibles(IleN);
      end;
      // 5. los forms y los proyectos (los que listan la unidad: el alcance de los dos)
      PrjsDeLaUnidad := [];
      if Nuestro.Dproj <> '' then
        Result.AddPair('project', Nuestro.Dproj);
      for var DelAlcance in [Nuestro.Dproj] + Grupo do
        try
          if (DelAlcance <> '') and ProyectoListaUnidad(DelAlcance, Info.PasPath) then
            PrjsDeLaUnidad := PrjsDeLaUnidad + [FuentePrincipalDe(DelAlcance)];
        except
          // uno que no se deja leer no la lista (como References)
        end;
      // (de un form sin proyecto no hay "this project" del que hablar: la otra puerta de la misma nota)
      if Nuestro.Dproj <> '' then
        Result.AddPair('otherProjectsNote', MsgText(SN_RENAME_SOLO_SU_PROYECTO));
      Disenadores;
      Proyectos;
      // 6. lo que se escribe, cada fichero por la puerta de escritura
      var Vistos: TArray<string> := [];
      for var C in Cambios do
        if not RutaEnLista(C.Path, Vistos) then
          Vistos := Vistos + [C.Path];
      for var D in Dprojs do
        if not RutaEnLista(D.Dproj, Vistos) then
          Vistos := Vistos + [D.Dproj];
      for var V in Vistos do
      begin
        var Neg := EscrituraDenegada(V);
        if Neg <> '' then
          Blockers.Add(MsgFmt(SR_RENAME_RAIZ_NO_ESCRIBE_FMT, [V, Neg]));
      end;
      Motivo := TextosDeLosCambios(Cambios, Filas);
      if Motivo <> '' then
        Blockers.Add(Motivo);
      // la respuesta: cada linea como esta (text, el ancla) y como queda (new),
      // las de los .dproj tambien
      var Todas := Filas;
      for var D in Dprojs do
      begin
        var FD: TFilaCambio;
        FD.Path := D.Dproj;
        FD.L0 := D.L0;
        FD.Vieja := D.Vieja;
        FD.Nueva := D.Nueva;
        Todas := Todas + [FD];
      end;
      Filas_ := TJSONArray.Create;
      Result.AddPair('changes', Filas_);
      for var F in Todas do
      begin
        if Filas_.Count >= 100 then
        begin
          Result.AddPair('changesTruncated', TJSONBool.Create(True));
          Break;
        end;
        var Fila := TJSONObject.Create;
        Filas_.AddElement(Fila);
        Fila.AddPair('path', F.Path);
        PonPosicion(Fila, F.L0);
        Fila.AddPair('text', F.Vieja);
        Fila.AddPair('new', F.Nueva);
      end;
      Result.AddPair('changesCount', TJSONNumber.Create(Length(Todas)));
      Result.AddPair('filesTouched', TJSONNumber.Create(Length(Vistos)));
      if Guardadas.Count > 0 then
      begin
        Warnings.Add(MsgFmt(SN_RENAME_RAIZ_GUARDADAS_FMT, [Guardadas.Count, Info.FormName]));
        Result.AddPair('designerKept', Guardadas);
        Guardadas := nil;
      end;
      Result.AddPair('applicable', TJSONBool.Create(Blockers.Count = 0));
      // 7. apply: todo o nada, por el changeset
      if not AAplicar then
        Result.AddPair('note', MsgText(SN_RENAME_RAIZ_NOTE))
      else if Blockers.Count > 0 then
      begin
        Result.AddPair('applied', TJSONBool.Create(False));
        Result.AddPair('error', MsgText(SR_RENAME_NOT_APPLICABLE));
      end
      else
      begin
        // el changeset (las lineas de codigo y de los forms) y los .dproj por
        // su escritor, en UN todo o nada (FicherosTodoONada, la foto de todos
        // los ficheros): si algo falla a mitad, todo vuelve como estaba
        var FilasA := Filas;
        var DprojsA := Dprojs;
        var Viejo := Info.FormName;
        var Nuevo := ANuevo;
        var ApiladasA := 0;
        var CommitA := '';
        var VistosA := Vistos;
        // el compilador, con el proyecto como esta ANTES de escribir (y suelto: el changeset toma su cerrojo
        // delante del de escritura); despues de escribir se le pregunta otra vez
        // (un form suelto no lo compila nadie: no hay a quien preguntar, como con una unidad - RenameNucleo, SinNadie -.
        // Compilaba entero el .dproj de al lado y contestaba con RENAME-040 y con el error de ese proyecto)
        if not NingunoLaCompila(Info.PasPath) then
        begin
          Jueces := JuecesDelAlcance(Nuestro.Dproj, Grupo, Info.PasPath, Desde, Result, Warnings);
          SumaTestigos(Jueces, Grupo, Info.PasPath, Vistos, Desde, Result, Warnings);
        end;
        // los dos cerrojos en EL orden del commit de un changeset: el suyo y luego
        // el de escritura (ConElCerrojoDelChangeset). Al reves, este renombrado y un
        // changeset de otro agente se esperaban para siempre (revisor de la 1.35)
        Motivo := ConElCerrojoDelChangeset(
          function: string
          begin
            EnterFileEdit;
            try
              Result := FicherosTodoONada(VistosA,
                function: string
                var
                  L0: Integer;
                  V, N: string;
                begin
                  Result := ApilaFilas(FilasA, ApiladasA, CommitA);
                  if Result <> '' then
                    Exit;
                  for var D in DprojsA do
                    if not FormEnDproj(D.Dproj, D.Proyecto, D.Include, Viejo, Nuevo, True, L0, V, N) then
                      Exit(MsgFmt(SR_RENAME_LINE_GONE_FMT, [D.L0 + 1, D.Dproj]));
                end);
            finally
              LeaveFileEdit;
            end;
          end);
        Apiladas := ApiladasA;
        Commit := CommitA;
        if Motivo <> '' then
        begin
          Result.AddPair('applied', TJSONBool.Create(False));
          Result.AddPair('error', MsgConCausa(SR_RENAME_APPLY_FAILED_FMT, Motivo, [Motivo]));
        end
        else
        begin
          Result.AddPair('applied', TJSONBool.Create(True));
          Result.AddPair('editsApplied', TJSONNumber.Create(Apiladas));
          Result.AddPair('commit', Commit);
          // el .dproj no lo escribe el changeset: la nota lo dice (RENAME-004
          // decia "todas las lineas, por el changeset")
          Result.AddPair('note', MsgText(SN_RENAME_RAIZ_APLICADA));
          if Result.GetValue('otherProjectsNote') <> nil then
          begin
            Result.RemovePair('otherProjectsNote').Free;
            Result.AddPair('otherProjectsNote', MsgText(SN_RENAME_SOLO_APLICADO));
          end;
          LoQueDiceElCompiladorDespues(Jueces, Result, Warnings);
        end;
      end;
    finally
      Result.AddPair('blockers', Blockers);
      Result.AddPair('warnings', Warnings);
      Guardadas.Free;
      PClase.Free;
      PVar.Free;
      Jueces.Free;
    end;
  except
    Result.Free;
    raise;
  end;
end;

function RespuestaDeRename(ARet: TJSONObject): string;
begin
  try
    for var Campo in TArray<string>.Create('changes', 'unverified', 'lookalikes', 'designerKept', 'keptPlaces') do
      AgrupaPorFichero(ARet, Campo);
    Result := EnmascaraJsonSalvo(ARet.ToJSON, CONTENIDO_DE_UN_USO);
  finally
    ARet.Free;
  end;
end;

end.
