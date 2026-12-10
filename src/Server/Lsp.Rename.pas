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
  RESPUESTA, no en el trabajo. }
function RenamePreview(const AFilePath: string; ALine, ACharacter: Integer;
  const ANewName: string; ATodas: Boolean = False): TJSONObject;

{ El rename APLICADO (1.0.17): el mismo preview, y si es aplicable, sus
  cambios apilados y confirmados por el motor de changeset - una edicion por
  linea tocada, preview, commit: huellas, copias en __delphi-patch y todo o
  nada, exactamente lo que un agente hacia a mano con la lista. La respuesta
  es la del preview mas "applied" y el resultado del commit; si no es
  aplicable no se escribe nada y los blockers dicen por que. }
function RenameApply(const AFilePath: string; ALine, ACharacter: Integer;
  const ANewName: string): TJSONObject;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.StrUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  Lsp.References,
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
  Lsp.Lineas;

function RenamePreview(const AFilePath: string; ALine, ACharacter: Integer;
  const ANewName: string; ATodas: Boolean): TJSONObject;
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
  StringPlaces: string; // donde estan las cadenas que bloquean: fichero:linea
  EsLocal: Boolean;
  LocalIni, LocalFin: Integer;
begin
  Result := TJSONObject.Create;
  try
  Blockers := TJSONArray.Create;
  Warnings := TJSONArray.Create;
  Changes := TJSONArray.Create;
  Touched := TList<string>.Create;
  try
    // 1. the new name must be legal before any work
    // EL identificador (Lsp.Pascal): un nombre con una enye o un acento es
    // legal, y aqui se negaba por llevar una letra fuera de A-Z (censo del
    // 4-oct-2026)
    if not EsIdentificador(ANewName) then
    begin
      Blockers.Add(MsgFmt(SR_RENAME_BAD_IDENT_FMT, [ANewName]));
      // un nombre ilegal es una llamada mal hecha, no "no aplicable"
      Result.AddPair('error', MsgFmt(SR_RENAME_BAD_IDENT_FMT, [ANewName]));
      Result.AddPair('applicable', TJSONBool.Create(False));
      Result.AddPair('blockers', Blockers);
      Blockers := nil;
      Exit;
    end;
    if EsPalabraReservada(ANewName) then // la lista del lexico (Lsp.Pascal)
    begin
      Blockers.Add(MsgFmt(SR_RENAME_RESERVED_FMT, [ANewName]));
      Result.AddPair('error', MsgFmt(SR_RENAME_RESERVED_FMT, [ANewName]));
      Result.AddPair('applicable', TJSONBool.Create(False));
      Result.AddPair('blockers', Blockers);
      Blockers := nil;
      Exit;
    end;

    // 2. the references engine does the semantic work
    StringHits := 0;
    StringPlaces := '';
    EsLocal := False;
    LocalIni := 0;
    LocalFin := 0;
    Refs := FindDelphiReferences(AFilePath, ALine, ACharacter);
    try
      Ident := Refs.GetValue('identifier').Value;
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

      // confirmed occurrences become the change list
      Arr := Refs.GetValue('confirmed') as TJSONArray;
      for I := 0 to Arr.Count - 1 do
      begin
        Item := Arr.Items[I] as TJSONObject;
        P := Item.GetValue('path').Value;
        if not RutaEnLista(P, Touched.ToArray) then // la grafia del motor y la del paseo (V211)
          Touched.Add(P);
        // the change list is capped: a symbol with hundreds of uses must
        // not flood a small client's context (measured 2026-08-24). The
        // caps protect the transport; occurrences/files carry the truth.
        if (I >= 100) and not ATodas then
          Continue;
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
            // (en su codigo: un 'X.Nombre' de un comentario no la cualifica)
            if TRegEx.IsMatch(CodigoPascal(Lines[DefLine]),
              '(?i)' + PATRON_IDENT + '\.' + PatronIdentEntero(Ident)) then
              Warnings.Add(MsgFmt(SN_RENAME_QUALIFIED_FMT, [ExtractoDeLinea(Lines, DefLine + 1)]));
          end;
        end;
      end;

      // Cuantas filas lleva "changes" DE VERDAD: es lo que el agente va a
      // estadiar, y puede ser una mas que "occurrences" porque la definicion
      // no es una referencia pero si hay que editarla. Sin esta cifra, quien
      // compare las dos cree que sobra una fila.
      Result.AddPair('changesCount', TJSONNumber.Create(Changes.Count));

      // Las MENCIONES (el nombre escrito en un comentario o en una cadena)
      // llegaban aqui dentro de "unverified" y tumbaban el rename: una linea
      // de documentacion bastaba para que la tool dijera que no se puede.
      // Ya vienen separadas de origen; aqui son un aviso, porque el nombre
      // viejo SI se queda escrito ahi y eso hay que repasarlo a mano.
      if Refs.GetValue('mentionsCount') <> nil then
      begin
        var Menciones := Refs.GetValue('mentionsCount').GetValue<Integer>;
        // los nombres de delphi_references: ahi 'mentions' es la LISTA y
        // 'mentionsCount' la cuenta; aqui 'mentions' era la cuenta (1.15.0)
        Result.AddPair('mentionsCount', TJSONNumber.Create(Menciones));
        if Menciones > 0 then
          Warnings.Add(MsgFmt(SN_RENAME_MENTIONS_FMT, [Menciones]));
      end;
      // ...y las que caen en una CADENA (FindComponent, RTTI por nombre), de
      // TODO el alcance: las cuenta references por el lexico. Aqui se
      // miraban solo los ficheros tocados, y una cadena en otra unidad
      // pasaba como prosa con applicable=true (Hermes, 1.20)
      // Solo las que SON un nombre de codigo (Lsp.Pascal.CadenaQueNombra):
      // una de prosa ('Rutina: %s ...') ya no bloquea, va en el aviso de las
      // menciones (un proyecto FMX real, 10-dic-2026). Y con su sitio: el bloqueo decia
      // cuantas y el agente tenia que buscarlas
      if Refs.GetValue('nameStringsCount') <> nil then
        StringHits := Refs.GetValue('nameStringsCount').GetValue<Integer>;
      if Refs.GetValue('nameStrings') is TJSONArray then
        for var V in TJSONArray(Refs.GetValue('nameStrings')) do
          if V is TJSONObject then
            StringPlaces := StringPlaces + IfThen(StringPlaces <> '', '; ') +
              TJSONObject(V).GetValue<string>('path', '') + ':' +
              IntToStr(TJSONObject(V).GetValue<Integer>('line', 0));

      // one unverified candidate = not applicable, the adopted rule
      Arr := Refs.GetValue('unverified') as TJSONArray;
      if Arr.Count > 0 then
        Blockers.Add(MsgFmt(SR_RENAME_UNVERIFIED_FMT, [Arr.Count]));
      // la cuenta, aparte; 'unverified' es la LISTA, como en references
      Result.AddPair('unverifiedCount', TJSONNumber.Create(Arr.Count));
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
        var PorSuProyecto := Refs.GetValue<Integer>('rejectedByTheirProject', 0);
        var Niegan := Refs.GetValue<Integer>('rejectedHomonyms', RejArr.Count) - PorSuProyecto;
        if Niegan > 0 then
        begin
          Blockers.Add(MsgFmt(SR_RENAME_HOMONYMS_FMT, [Niegan]));
          var Parecidos := TJSONArray.Create;
          Result.AddPair('lookalikes', Parecidos);
          for var V in RejArr do
            if (V is TJSONObject) and (TJSONObject(V).GetValue('project') = nil) then
              Parecidos.AddElement(TJSONObject(V.Clone));
        end;
        if PorSuProyecto > 0 then
          Warnings.Add(MsgFmt(SN_RENAME_HOMONIMOS_DE_SU_PROYECTO_FMT, [PorSuProyecto]));
      end;
      if Refs.GetValue('scope') <> nil then
        Result.AddPair('scope', TJSONArray(Refs.GetValue('scope').Clone));
      // (el proyecto de ese alcance, como lo dice references)
      if Refs.GetValue('project') <> nil then
        Result.AddPair('project', Refs.GetValue('project').Value);
      // A COUNT of unverified references blocks the rename and tells you
      // nothing about which ones they are, so there is no way to go and look
      // (measured 2026-08-25). Name them - that is the whole point of a
      // blocker: it has to be actionable.
      if Arr.Count > 0 then
      begin
        UnvArr := TJSONArray.Create;
        // 'unverified', como en delphi_references (era 'unverifiedRefs')
        Result.AddPair('unverified', UnvArr);
        for I := 0 to Arr.Count - 1 do
        begin
          if I >= 50 then
            Break;
          Item := Arr.Items[I] as TJSONObject;
          Chg := TJSONObject.Create;
          UnvArr.AddElement(Chg);
          Chg.AddPair('path', Item.GetValue('path').Value);
          // la columna tambien, como en changes: sin ella no se puede
          // preguntar a delphi_definition por ese uso (revisor de la 1.15.0)
          if Item.GetValue('line0') <> nil then
            PonPosicion(Chg, Item.GetValue<Integer>('line0'), Item.GetValue<Integer>('character0', -1));
          if Item.GetValue('text') <> nil then
            Chg.AddPair('text', Item.GetValue('text').Value);
          if Item.GetValue('why') <> nil then
            Chg.AddPair('why', Item.GetValue('why').Value);
        end;
      end;
      Result.AddPair('filesScanned', Refs.GetValue('filesScanned').Clone as TJSONNumber);
    finally
      Refs.Free;
    end;

    // 3. what a text rename would silently break: EL paseo de los designers
    // (Lsp.References.UsosEnDisenadores), el mismo con que references los
    // lista; aqui se cuentan por fichero y bloquean
    var DsgIlegibles: TArray<string>;
    // (un form enlaza por nombre lo de la clase, nunca una local)
    var EnForms: TArray<TCandidate> := nil;
    if not EsLocal then
      EnForms := UsosEnDisenadores(AFilePath, Ident, Touched.ToArray, DsgIlegibles);
    DesignerHits := Length(EnForms);
    I := 0;
    while I < Length(EnForms) do
    begin
      P := EnForms[I].Path;
      N := 0;
      while (I < Length(EnForms)) and SameFileName(EnForms[I].Path, P) do
      begin
        Inc(N);
        Inc(I);
      end;
      Warnings.Add(MsgFmt(SN_RENAME_DESIGNER_HIT_FMT, [MsgCuenta(SF_CUENTA_APARICIONES, N), P]));
    end;
    if DesignerHits > 0 then
      Blockers.Add(MsgFmt(SR_RENAME_DESIGNER_FMT, [MsgCuenta(SF_CUENTA_APARICIONES, DesignerHits)]));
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
    // (a una local no se llega por su nombre en una cadena: ni RTTI ni
    // FindComponent; se queda en el aviso de las menciones)
    if (StringHits > 0) and not EsLocal then
      Blockers.Add(MsgFmt(SR_RENAME_STRINGS_FMT, [MsgCuenta(SF_CUENTA_APARICIONES, StringHits), StringPlaces]));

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
      var Cambian := UsosQueCambiariaDeDestino(AFilePath, DefPath, Ident, ANewName, Touched.ToArray, Carpetas);
      if Cambian.Count > 0 then
      begin
        Blockers.Add(MsgFmt(SR_RENAME_CAMBIA_DESTINO_FMT, [Cambian.Count, ANewName]));
        Result.AddPair('retargeted', Cambian);
      end
      else
        Cambian.Free;
    end;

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
    Changes.Free;
    Warnings.Free;
    Blockers.Free;
  end;
  except
    // una excepcion a medio camino (el motor de referencias, un fichero que
    // no se deja leer) dejaba este Result sin liberar: lo devuelto no llega
    // a nadie (menor de la ronda 16; leido en el codigo, una fuga no la ve
    // una bateria)
    Result.Free;
    raise;
  end;
end;

function RenameApply(const AFilePath: string; ALine, ACharacter: Integer;
  const ANewName: string): TJSONObject;
var
  Changes: TJSONArray;
  Chg: TJSONObject;
  Ident, Id, R, P, EncName, Vieja, Nueva: string;
  Hechas: TStringList;          // path|line0 ya apiladas: dos apariciones en una linea = UNA edicion
  Textos: TDictionary<string, TArray<string>>; // lineas de cada fichero, leidas una vez
  Vistas: TDictionary<string, TArray<string>>; // y las de su codigo, alineadas
  I, L0, Apiladas: Integer;
  Lineas, Vista: TArray<string>;
  Ms: TMatchCollection;

  procedure PonResultado(const AClave: string; AValor: TJSONValue);
  begin
    if Result.GetValue(AClave) <> nil then
      Result.RemovePair(AClave).Free;
    Result.AddPair(AClave, AValor);
  end;

  procedure Fallo(const AMotivo: string);
  begin
    if Id <> '' then
      ChangesetExecute('rollback', Id, '', '', '', '', '', '', 0);
    Id := '';
    PonResultado('applied', TJSONBool.Create(False));
    PonResultado('error', TJSONString.Create(MsgConCausa(SR_RENAME_APPLY_FAILED_FMT, AMotivo, [AMotivo])));
    // la nota del preview ("repite con mode=apply") contradice el fallo
    if Result.GetValue('note') <> nil then
      Result.RemovePair('note').Free;
  end;

begin
  Id := '';
  Result := RenamePreview(AFilePath, ALine, ACharacter, ANewName, True);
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
  Hechas := TStringList.Create;
  Textos := TDictionary<string, TArray<string>>.Create;
  Vistas := TDictionary<string, TArray<string>>.Create;
  try
    // exacta, sobre la clave del disco (ClaveDeRuta): sin mayusculas compara
    // con el locale y juntaba dos ficheros que NTFS separa (V105)
    Hechas.CaseSensitive := True;
    Id := ChangesetBegin;
    if Id = '' then
    begin
      Fallo(MsgChangesetsLlenos);
      Exit;
    end;
    Apiladas := 0;
    for I := 0 to Changes.Count - 1 do
    begin
      Chg := Changes.Items[I] as TJSONObject;
      P := TPath.GetFullPath(Chg.GetValue('path').Value);
      L0 := Chg.GetValue('line0').GetValue<Integer>;
      if Hechas.IndexOf(ClaveDeLinea(P, L0)) >= 0 then
        Continue;
      Hechas.Add(ClaveDeLinea(P, L0));
      if not Textos.TryGetValue(ClaveDeRuta(P), Lineas) then
      begin
        var Fuente := PatchLoadText(P, EncName);
        Lineas := SplitToLines(Fuente);
        Textos.Add(ClaveDeRuta(P), Lineas);
        Vistas.Add(ClaveDeRuta(P), SplitToLines(CodigoPascal(Fuente)));
      end;
      Vista := Vistas[ClaveDeRuta(P)];
      if (L0 < 0) or (L0 >= Length(Lineas)) then
      begin
        Fallo(MsgFmt(SR_RENAME_LINE_GONE_FMT, [L0 + 1, P]));
        Exit;
      end;
      { La linea entera, con el identificador cambiado como PALABRA de su
        CODIGO: la cabecera cualificada (TClase.Metodo) conserva la clase,
        y una aparicion doble en la misma linea se cambia de una vez. Todo
        lo que hay en el codigo de esa linea con ese nombre es el simbolo,
        porque una sola referencia sin confirmar ya ha hecho el rename no
        aplicable. Un comentario no se toca: el '// see Foo' de detras de una
        llamada cambiaba y el de la linea de al lado no (revision de la
        1.10.0, medido; la regla del rename de una unit, David 2-oct-2026). }
      Vieja := Lineas[L0];
      Nueva := Vieja;
      Ms := TRegEx.Matches(Vista[L0], '(?i)' + PatronIdentEntero(Ident));
      for var Q := Ms.Count - 1 downto 0 do
        Nueva := Copy(Nueva, 1, Ms[Q].Index - 1) + ANewName +
          Copy(Nueva, Ms[Q].Index + Ms[Q].Length, MaxInt);
      if Nueva = Vieja then
        Continue; // una fila que no lleva el nombre (no deberia pasar): nada que apilar
      R := ChangesetExecute('stage', Id, 'edit', P, '', Vieja, Nueva, '', L0 + 1);
      if not EsMsg(R, SN_CHANGESET_STAGED_FMT) then
      begin
        Fallo(R);
        Exit;
      end;
      Inc(Apiladas);
    end;
    if Apiladas = 0 then
    begin
      Fallo(MsgText(SR_RENAME_NOTHING_TO_STAGE));
      Exit;
    end;
    R := ChangesetExecute('preview', Id, '', '', '', '', '', '', 0);
    // EL lector (Lsp.Json): estaba su cuerpo aqui. Un "unresolved" que no
    // fuera un numero lanzaba en GetValue<Integer>
    var Prev := ObjetoJson(R);
    try
      var Pendientes: Integer;
      if (Prev = nil) or not Prev.TryGetValue<Integer>('unresolved', Pendientes) or
         (Pendientes <> 0) then
      begin
        Fallo(R);
        Exit;
      end;
    finally
      Prev.Free;
    end;
    R := ChangesetExecute('commit', Id, '', '', '', '', '', '', 0);
    Id := ''; // commit consume el changeset, haya ido bien o mal
    if not EsMsg(R, SN_CHANGESET_COMMITTED_FMT) then
    begin
      Fallo(R);
      Exit;
    end;
    PonResultado('applied', TJSONBool.Create(True));
    PonResultado('editsApplied', TJSONNumber.Create(Apiladas));
    PonResultado('commit', TJSONString.Create(R));
    PonResultado('note', TJSONString.Create(MsgText(SN_RENAME_APPLIED_NOTE)));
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
    Vistas.Free;
    Textos.Free;
    Hechas.Free;
  end;
end;

end.
