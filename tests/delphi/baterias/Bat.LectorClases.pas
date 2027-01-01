unit Bat.LectorClases;

{ E2E battery - EL lector de clases (Lsp.PascalDecl.LeeFuentePascal), 4-oct-2026.

  Six places of the server read classes line by line, each with its own regex
  and its own idea of where a class ends (the first 'end;', or counting
  depth): check-binding, insert=metodo, the class of a method and the
  inheritance map of delphi_references, the ancestor chain of add-unit, the
  owner of each member in the folder digest of delphi_symbols. A nested
  record, a nested type with its own 'public', a class written on one line
  or a method of the same name in a nested type fooled them. They all read
  the token reader now, and the ancestor chain is ONE (CadenaDeAncestros).
  What each check measures, through the real server (every one of them was
  seen red against the line readers, the 1.12.1 exe):

    C1  insert=metodo visibility=public goes to the class's public, not to the
        public of a nested type declared before it
    C2  insert=metodo into a NESTED class qualifies the implementation with
        its whole name (TOuter.TInner.X), and the project compiles
    C3  a class that opens and closes on one line: EDIT-120, nothing written
    C4  a method of the same name in a nested type is not "already declared"
        in the outer class: both halves are written and it compiles
    C5  check-binding: a nested record does not end the form class (its later
        published field and method were "missing")
    C6  folder digest: the members after a nested record keep their owner
    C7  references: a call that resolves to an override declared after a
        nested type whose 'end;' is at four spaces (an abstract override:
        the definition is the declaration in the class) is the same method,
        not a homonym. With an implementation the line reader was rescued by
        the qualified 'procedure THija.Pinta;' (measured: the first version of
        this check passed against the 1.12.1 exe; an abstract BASE does not
        resolve at all, LSP-003)
    C8  ONE list of routine directives (Lsp.Pascal): insert=metodo did not
        know noreturn, and left it on the implementation

  And what the review of 1.13.0 found in the reader itself:

    C9  a class helper has methods: insert=metodo found it with the old regex
        and not with the reader (it skipped the helper whole)
    C10 a generic class qualifies its implementation with its parameters
        (TCaja<T>.X; TCaja.X does not compile) and sees the one already there
    C11 an interposer class (TBaseInter = class(UBaseInter.TBaseInter)) is
        not a cycle: check-binding called the inherited components missing
    C12 a class header repeated in the two branches of an IFDEF is not a
        nested type: everything after it was nested in it
    C13 a routine body repeated in the two branches is not the main block:
        the implementation classes after it were gone
    C14 the header of a generic class is a header: missing from the digest,
        and its first field glued to it by symbols filter
    C15 the fields of a 'class var' are class fields (the record said so and
        nobody set it): a component with only a class var has no field

  De tests\python\test_lector_clases.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  FAM = '''
    unit UFam;

    interface

    type
      TBase = class
      public
        procedure Pinta; virtual;
      end;

      THija = class(TBase)
      private type
        TReg = record
          A: Integer;
        end;
      public
        procedure Pinta; override; abstract;
      end;

    procedure Usa(H: THija);

    implementation

    procedure TBase.Pinta;
    begin
    end;

    procedure Usa(H: THija);
    begin
      H.Pinta;
    end;

    end.

    ''';

type
  TLectorClases = class(TPrueba)
  strict private
    DPR: string;
    PRJ: string;
    procedure Guarda(const Ruta: string; const ElTexto: string);
    function Unidad(const Nombre: string; const ElTexto: string): string;
  public
    procedure Mide; override;
  end;

procedure TLectorClases.Guarda(const Ruta: string; const ElTexto: string);
begin
  EscribeCrudo(Ruta, #$EF#$BB#$BF + AUtf8(Crlf(ElTexto)));
end;

function TLectorClases.Unidad(const Nombre: string; const ElTexto: string): string;
begin
  Llama('delphi_create', ['kind', 'unit', 'name', Nombre, 'project', DPR]);
  var Ruta := PRJ + '\' + Nombre + '.pas';
  Guarda(Ruta, ElTexto);
  Result := Ruta;
end;

{ Lo que declara una unidad, segun el digest de su carpeta. }
function Declara(const AResp: TJson; const AUnidad: string): TArray<TJson>;
begin
  Result := nil;
  for var U in DeCadaGrupo(AResp, 'units') do
    if U['unit'].Txt = AUnidad then
      Result := Result + U['declares'].Lista;
end;

{ Cuantas de esas declaraciones empiezan asi y, si se dice, traen (y son de) eso. }
function Cuantas(const ADecls: TArray<TJson>; const AEmpieza: string; const ATrae: string = ''; const ADe: string = ''): Integer;
begin
  Result := 0;
  for var D in ADecls do
    if D['decl'].Txt.StartsWith(AEmpieza) and ((ATrae = '') or D['decl'].Txt.Contains(ATrae) and (not ATrae.StartsWith(')') or D['decl'].Txt.EndsWith(ATrae))) and ((ADe = '') or (D['of'].Txt = ADe)) then
      Inc(Result);
end;

procedure TLectorClases.Mide;
begin
  Arranca(['DELPHI_MCP_ROOTS=' + Base], 300);
  Writeln('== lector-clases battery ==');
  PRJ := Base + '\Lector';
  DPR := PRJ + '\Lector.dpr';
  var Dproj := PRJ + '\Lector.dproj';
  var R := Llama('delphi_create', ['kind', 'project-console', 'name', 'Lector', 'dir', PRJ]);
  Exige(Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), R);
  // C1 / C2 / C4: una clase con un tipo anidado
  R := Llama('delphi_create', ['kind', 'unit', 'name', 'UAnidada', 'project', DPR]);
  var Uani := PRJ + '\UAnidada.pas';
  Guarda(Uani, '''
    unit UAnidada;

    interface

    type
      TOuter = class
      private
        type
          TInner = class
          public
            procedure DeDentro;
            procedure Hola;
          end;
      public
        procedure DeFuera;
      end;

    implementation

    procedure TOuter.TInner.DeDentro;
    begin
    end;

    procedure TOuter.TInner.Hola;
    begin
    end;

    procedure TOuter.DeFuera;
    begin
    end;

    end.

    ''');
  R := Llama('delphi_edit', ['path', Uani, 'insert', 'metodo', 'inclass', 'TOuter', 'visibility', 'public', 'code',
    'procedure Nuevo;'#10'begin'#10'end;']);
  var U := TalCual(Uani);
  var Interno := U.Substring(U.IndexOf('TInner = class'),
    U.IndexOf('  public'#13#10'    procedure DeFuera;') - (U.IndexOf('TInner = class')));
  Check('C1 visibility=public: en el public de LA clase, no en el del tipo anidado',
    Abre(R, SK_EDIT_INSERT_METODO_DOS_MITADES_FMT) and (U.IndexOf('procedure DeFuera;') < U.IndexOf('procedure Nuevo;')) and
    (U.IndexOf('procedure Nuevo;') < U.IndexOf('implementation')) and not Interno.Contains('Nuevo'), Copy(R, 1, 300) + ' | ' +
    Copy(U, 1, 700));
  R := Llama('delphi_edit', ['path', Uani, 'insert', 'metodo', 'inclass', 'TInner', 'code',
    'procedure Otro;'#10'begin'#10'end;']);
  U := TalCual(Uani);
  Check('C2 insert en una clase ANIDADA: la implementacion con su nombre completo',
    Abre(R, SK_EDIT_INSERT_METODO_DOS_MITADES_FMT) and U.Contains('procedure TOuter.TInner.Otro;'), Copy(R, 1, 300) + ' | ' +
    Cola(U, 500));
  R := Llama('delphi_edit', ['path', Uani, 'insert', 'metodo', 'inclass', 'TOuter', 'code',
    'procedure Hola;'#10'begin'#10'end;']);
  U := TalCual(Uani);
  Check('C4 un metodo que se llama como uno de la anidada: las DOS mitades en la de fuera',
    Abre(R, SK_EDIT_INSERT_METODO_DOS_MITADES_FMT) and U.Contains('procedure TOuter.Hola;') and
    (Veces('procedure Hola;', U) = 2), Copy(R, 1, 300) + ' | ' + Copy(U, 1, 800));
  var Err := '';
  var Compila := Construye(Srv, Dproj, Err);
  Check('C2b/C4b ...y el proyecto COMPILA', Compila, Err);
  // C3: la clase de una linea
  R := Llama('delphi_create', ['kind', 'unit', 'name', 'UUnaLinea', 'project', DPR]);
  var Uuna := PRJ + '\UUnaLinea.pas';
  Guarda(Uuna, '''
    unit UUnaLinea;

    interface

    type
      TUna = class(TObject) end;
      TOtra = class
      public
        procedure X;
      end;

    implementation

    procedure TOtra.X;
    begin
    end;

    end.

    ''');
  var Antes := Crudo(Uuna);
  R := Llama('delphi_edit', ['path', Uuna, 'insert', 'metodo', 'inclass', 'TUna', 'code', 'procedure Y;'#10'begin'#10'end;']);
  Check('C3 una clase de una linea: rechazado (EDIT-120) y nada escrito', Rechazado(R) and
    Es(R, SR_EDIT_CLASE_EN_UNA_LINEA_FMT) and (Crudo(Uuna) = Antes), Copy(R, 1, 300));
  // C5: check-binding con un record anidado en la clase del form
  var FP := PRJ + '\UFormRec.pas';
  Guarda(FP, '''
    unit UFormRec;

    interface

    uses
      Vcl.Forms, Vcl.StdCtrls, System.Classes;

    type
      TFormRec = class(TForm)
        lblUno: TLabel;
      private
        type
          TReg = record
            A: Integer;
          end;
      published
        lblTarde: TLabel;
        procedure lblTardeClick(Sender: TObject);
      end;

    implementation

    {$R *.dfm}

    procedure TFormRec.lblTardeClick(Sender: TObject);
    begin
    end;

    end.

    ''');
  var FD := PRJ + '\UFormRec.dfm';
  Guarda(FD, '''
    object FormRec: TFormRec
      object lblUno: TLabel
      end
      object lblTarde: TLabel
        OnClick = lblTardeClick
      end
    end

    ''');
  var D := TJson.De(Llama('delphi_designer', ['command', 'check-binding', 'path', FD]));
  Check('C5 check-binding: un record anidado no cierra la clase del form', D['clean'].Si and
    not (D['componentsWithoutField'].Algo) and not (D['eventsWithoutMethod'].Algo), Copy(D.Txt, 1, 500));
  // C6: el resumen de carpeta, detras de un record anidado
  var DIG := Base + '\Dig';
  CreaCarpeta(DIG);
  Guarda(DIG + '\UDig2.pas', '''
    unit UDig2;

    interface

    type
      TCosa2 = class
      private
        type
          TR = record
            A: Integer;
          end;
      public
        procedure Despues;
      end;

    implementation

    procedure TCosa2.Despues;
    begin
    end;

    end.

    ''');
  D := TJson.De(Llama('delphi_symbols', ['path', DIG]));
  var Decl := PorClave(Dentro(DeCadaGrupo(D, 'units'), 'declares'), 'decl', 'of');
  Check('C6 digest: lo de detras de un record anidado sigue siendo de su clase',
    (Decl['procedure Despues;'].Txt = 'TCosa2') and (Decl['A: Integer;'].Txt = 'TCosa2.TR'), Copy(Decl.Txt, 1, 400));
  // C7: references, el override detras de un tipo anidado
  R := Llama('delphi_create', ['kind', 'unit', 'name', 'UFam', 'project', DPR]);
  var Ufam := PRJ + '\UFam.pas';
  Guarda(Ufam, FAM);
  Compila := Construye(Srv, Dproj, Err);
  Check('C7a el proyecto con la familia compila', Compila, Err);
  var LasLineas := FAM.Split([#10]);
  var LaBase := IndiceDe(LasLineas, function(const L: string): Boolean
begin
  Result := (L.Trim = 'procedure Pinta; virtual;');
end);
  var J := TJson.De(Llama('delphi_references', ['path', Ufam, 'line', LaBase, 'character',
    LasLineas[LaBase].IndexOf('Pinta') + 1]));
  var Llamada := LosQue(Aciertos(J, 'confirmed'), function(const C: TJson): Boolean
begin
  Result := C['text'].Trae('H.Pinta');
end);
  Check('C7 references: la llamada a un override de detras de un tipo anidado es el mismo metodo (via override)',
    (Length(Llamada) = 1) and (Llamada[0]['via'].Txt = 'override') and
    not Alguno(Aciertos(J, 'rejected'), function(const C: TJson): Boolean
begin
  Result := C['text'].Trae('H.Pinta');
end), Copy(J.Txt, 1, 600));
  // C8: la lista UNICA de directivas de rutina
  R := Llama('delphi_create', ['kind', 'unit', 'name', 'UDirectiva', 'project', DPR]);
  var Udir := PRJ + '\UDirectiva.pas';
  Guarda(Udir, '''
    unit UDirectiva;

    interface

    uses
      System.SysUtils;

    type
      TDir = class
      public
        procedure Base;
      end;

    implementation

    procedure TDir.Base;
    begin
    end;

    end.

    ''');
  R := Llama('delphi_edit', ['path', Udir, 'insert', 'metodo', 'inclass', 'TDir', 'code', '''
    procedure Fallar; noreturn;
    begin
      raise Exception.Create('x');
    end;
    ''']);
  U := TalCual(Udir);
  var Clase := Copy(U, 1, U.IndexOf('implementation'));
  var Impl := U.Substring(U.IndexOf('implementation'));
  Check('C8 noreturn es una directiva: va con la declaracion, no con la implementacion',
    Abre(R, SK_EDIT_INSERT_METODO_DOS_MITADES_FMT) and Clase.Contains('procedure Fallar; noreturn;') and
    Impl.Contains('procedure TDir.Fallar;') and not Impl.Contains('noreturn'), Copy(R, 1, 300) + ' | ' + U);
  Compila := Construye(Srv, Dproj, Err);
  Check('C8b ...y el proyecto COMPILA', Compila, Err);
  // C9..C14: lo que dejo la revision de la 1.13.0
  // C9: un class helper tiene metodos (el lector lo saltaba y insert no lo veia)
  var Uayu := Unidad('UAyuda', '''
    unit UAyuda;

    interface

    uses
      System.Classes;

    type
      TListaAyuda = class helper for TStringList
      public
        function Cuantas: Integer;
      end;

    implementation

    function TListaAyuda.Cuantas: Integer;
    begin
      Result := Count;
    end;

    end.

    ''');
  R := Llama('delphi_edit', ['path', Uayu, 'insert', 'metodo', 'inclass', 'TListaAyuda', 'code', '''
    function Vacia: Boolean;
    begin
      Result := Count = 0;
    end;
    ''']);
  U := TalCual(Uayu);
  Check('C9 insert=metodo en un class helper: las dos mitades', Abre(R, SK_EDIT_INSERT_METODO_DOS_MITADES_FMT) and
    U.Contains('function TListaAyuda.Vacia: Boolean;'), Copy(R, 1, 300) + ' | ' + Cola(U, 400));
  // C10: una clase generica se cualifica con sus parametros (TCaja.X no compila)
  var Ucaja := Unidad('UCaja', '''
    unit UCaja;

    interface

    type
      TCaja<T: class, constructor> = class(TObject)
      private
        FValor: T;
      public
        procedure Pon(const AValor: T);
      end;

    implementation

    procedure TCaja<T>.Pon(const AValor: T);
    begin
      FValor := AValor;
    end;

    end.

    ''');
  R := Llama('delphi_edit', ['path', Ucaja, 'insert', 'metodo', 'inclass', 'TCaja', 'code', '''
    procedure Vacia;
    begin
      FValor := Default(T);
    end;
    ''']);
  U := TalCual(Ucaja);
  Check('C10 insert=metodo en una generica: TCaja<T>.Vacia en la implementacion',
    Abre(R, SK_EDIT_INSERT_METODO_DOS_MITADES_FMT) and U.Contains('procedure TCaja<T>.Vacia;'), Copy(R, 1, 300) + ' | ' +
    Cola(U, 400));
  Antes := Crudo(Ucaja);
  R := Llama('delphi_edit', ['path', Ucaja, 'insert', 'metodo', 'inclass', 'TCaja', 'code',
    'procedure Pon(const AValor: T);'#10'begin'#10'end;']);
  Check('C10b ...y la que ya estaba (TCaja<T>.Pon) se ve: entera, nada escrito', Rechazado(R) and
    Es(R, SR_EDIT_EXISTE_ENTERO_DECLARACION_LINEA_FMT) and (Crudo(Ucaja) = Antes), Copy(R, 1, 300));
  // C11: la clase interpuesta (TBaseInter = class(UBaseInter.TBaseInter)) no es un ciclo: la cadena sale de la unidad y lo
  // heredado no "falta"
  var FIPAS := PRJ + '\UFormInter.pas';
  Guarda(FIPAS, '''
    unit UFormInter;

    interface

    uses
      Vcl.Forms, Vcl.StdCtrls, System.Classes, UBaseInter;

    type
      TBaseInter = class(UBaseInter.TBaseInter)
      end;

      TFormInter = class(TBaseInter)
        lblPropio: TLabel;
      end;

    implementation

    {$R *.dfm}

    end.

    ''');
  var FIDFM := PRJ + '\UFormInter.dfm';
  Guarda(FIDFM, '''
    inherited FormInter: TFormInter
      inherited lblHeredado: TLabel
      end
      object lblPropio: TLabel
      end
    end

    ''');
  D := TJson.De(Llama('delphi_designer', ['command', 'check-binding', 'path', FIDFM]));
  Check('C11 check-binding con una interpuesta: lo heredado no falta y se dice que la cadena sale', D['clean'].Si and
    not (D['componentsWithoutField'].Algo) and D.Trae('partialNote'), Copy(D.Txt, 1, 500));
  // ...y su nota no dice "un campo por objeto, ningun campo de mas" (DSGN-034), que es justo lo que no se mira: lo contradecia
  // su partialNote (A02 de la auditoria externa de la 1.35, medido)
  Check('C11b ...con la nota de lo PARCIAL (DSGN-275), no la de cuadrar entero (ROJO contra la 1.35.0: DSGN-034)',
    Es(D['note'].Txt, SN_DESIGNER_BINDING_OK_PARCIAL) and not Es(D['note'].Txt, SN_DESIGNER_BINDING_OK), D['note'].Txt);
  // C12: las dos ramas de un IFDEF con la cabecera repetida: lo de detras no es un tipo anidado (insert escribia
  // TDos.TDetras.Tres)
  var Udos := Unidad('UDosRamas', '''
    unit UDosRamas;

    interface

    type
    {$IFDEF NUNCA_DEFINIDO}
      TDos = class(TInterfacedObject)
    {$ELSE}
      TDos = class(TObject)
    {$ENDIF}
      public
        procedure Uno;
      end;

      TDetras = class
      public
        procedure Dos;
      end;

    implementation

    procedure TDos.Uno;
    begin
    end;

    procedure TDetras.Dos;
    begin
    end;

    end.

    ''');
  R := Llama('delphi_edit', ['path', Udos, 'insert', 'metodo', 'inclass', 'TDetras', 'code',
    'procedure Tres;'#10'begin'#10'end;']);
  U := TalCual(Udos);
  Check('C12 detras de una cabecera repetida por un IFDEF: TDetras.Tres, no TDos.TDetras.Tres',
    Abre(R, SK_EDIT_INSERT_METODO_DOS_MITADES_FMT) and U.Contains('procedure TDetras.Tres;') and
    not U.Contains('TDos.TDetras'), Copy(R, 1, 300) + ' | ' + Cola(U, 500));
  // C13: el cuerpo de una rutina repetido en las dos ramas: las clases del implementation de detras siguen ahi
  var Ucue := Unidad('UCuerpoDoble', '''
    unit UCuerpoDoble;

    interface

    procedure Suma;

    implementation

    procedure Suma;
    {$IFDEF NUNCA_DEFINIDO}
    begin
    end;
    {$ELSE}
    begin
    end;
    {$ENDIF}

    type
      TDetrasImpl = class
      public
        procedure Hola;
      end;

    procedure TDetrasImpl.Hola;
    begin
    end;

    end.

    ''');
  R := Llama('delphi_edit', ['path', Ucue, 'insert', 'metodo', 'inclass', 'TDetrasImpl', 'code',
    'procedure Adios;'#10'begin'#10'end;']);
  U := TalCual(Ucue);
  Check('C13 una clase del implementation detras de un cuerpo repetido: insert la encuentra',
    Abre(R, SK_EDIT_INSERT_METODO_DOS_MITADES_FMT) and U.Contains('procedure TDetrasImpl.Adios;'), Copy(R, 1, 300) + ' | ' +
    Cola(U, 400));
  Compila := Construye(Srv, Dproj, Err);
  Check('C9b..C13b ...y el proyecto COMPILA (helper, generica, dos ramas, cuerpo doble)', Compila, Err);
  // C14: la cabecera de una generica (TGen<T: class, constructor> = class) es una cabecera: sale en el resumen y no se le pega
  // su primer campo
  var Ugen := DIG + '\UDigGen.pas';
  Guarda(Ugen, '''
    unit UDigGen;

    interface

    type
      TGen<T: class, constructor> = class(TObject)
      protected
        FDato: T;
      end;

    implementation

    end.

    ''');
  D := TJson.De(Llama('delphi_symbols', ['path', DIG]));
  var Decls := Declara(D, 'UDigGen');
  Check('C14 digest: la cabecera de una generica sale, sin su primer campo', (Cuantas(Decls, 'TGen<') = 1) and
    (Cuantas(Decls, 'TGen<', 'FDato') = 0) and (Cuantas(Decls, 'FDato: T;', '', 'TGen') > 0), Copy(D.Txt, 1, 500));
  // (el texto tal cual: sin settings de proyecto, detras del JSON va la nota LSP-021)
  var F := Llama('delphi_symbols', ['path', Ugen, 'filter', 'TGen']);
  Check('C14b symbols filter: el decl de la generica no lleva pegado su primer campo',
    F.Contains('"decl":"TGen<T: class, constructor> = class(TObject)"'), Copy(F, 1, 500));
  // C14c: el uses del digest lo da EL lector (Lsp.PascalDecl): unir lineas cortaba uno de mas de nueve (doce unidades salian
  // ocho y una coma colgando; medido el 10-oct-2026 con delphi_symbols de una carpeta)
  var UDU := DIG + '\UDigUses.pas';
  Guarda(UDU, '''
    unit UDigUses;

    interface

    uses

    ''' + string.Join('', CadaNumero(1, 11, function(I: Integer): string
begin
  Result := Format('  U%.2d,'#10, [I]);
end)) + '''
      U12;

    procedure Ultima;

    implementation

    procedure Ultima;
    begin
    end;

    end.

    ''');
  D := TJson.De(Llama('delphi_symbols', ['path', DIG]));
  var Du := LosQue(DeCadaGrupo(D, 'units'), function(const ULeido: TJson): Boolean
begin
  Result := (ULeido['unit'].Txt = 'UDigUses');
end);
  Check('C14c digest: un uses de doce lineas sale ENTERO (eran nueve como mucho) y lo de detras sigue', (Du <> nil) and
    (Du[0]['uses'].Txt = string.Join(', ', CadaNumero(1, 12, function(I: Integer): string
begin
  Result := Format('U%.2d', [I]);
end))) and Alguno(Du[0]['declares'].Lista, function(const X: TJson): Boolean
begin
  Result := (X['decl'].Txt = 'procedure Ultima;');
end), Copy(Juntos(Du), 1, 500));
  // C14d: ...y el tope de NUEVE lineas de StatementAt, su origen (revisor 7, M4): un enum de doce miembros y una funcion de
  // diez parametros, uno por linea, salen enteros (la funcion con su tipo)
  var UDL := DIG + '\UDigLargos.pas';
  Guarda(UDL, '''
    unit UDigLargos;

    interface

    type
      TColorLargo = (

    ''' + string.Join('', CadaNumero(1, 11, function(I: Integer): string
begin
  Result := Format('    cl%.2d,'#10, [I]);
end)) + '''
        cl12);

    function Muchos(

    ''' + string.Join('', CadaNumero(1, 9, function(I: Integer): string
begin
  Result := Format('  A%.2d: Integer;'#10, [I]);
end)) + '''
      A10: Integer): Boolean;

    implementation

    function Muchos(

    ''' + string.Join('', CadaNumero(1, 9, function(I: Integer): string
begin
  Result := Format('  A%.2d: Integer;'#10, [I]);
end)) + '''
      A10: Integer): Boolean;
    begin
      Result := True;
    end;

    end.

    ''');
  D := TJson.De(Llama('delphi_symbols', ['path', DIG]));
  var Dl := Declara(D, 'UDigLargos');
  Check('C14d digest: un enum de doce miembros y una funcion de diez parametros, uno por linea, salen enteros',
    (Cuantas(Dl, 'TColorLargo', 'cl12') > 0) and (Cuantas(Dl, 'function Muchos', '): Boolean;') > 0), Copy(D.Txt, 1, 600));
  // C14e (A26 de la 1.23): un fuente con TABULADORES. Las regex del digest con [ ] perdian class<TAB>procedure, la constante
  // MAXTAB<TAB>=<TAB>1 y la variable VTab<TAB>:<TAB>Integer (medido contra r1222bv); el tipo (por el lector) y procedure<TAB>X
  // ya salian. En su carpeta: el tope del digest no lo deja fuera
  var Digt := Base + '\DigTab';
  CreaCarpeta(Digt);
  Guarda(Digt + '\UDigTab.pas', 'unit UDigTab;'#10#10'interface'#10#10'type'#10#9'TTab = ' +
      'class'#10#9'public'#10#9#9'class'#9'procedure Clase;'#10#9#9'procedure ' +
      'Normal;'#10#9'end;'#10#10'const'#10#9'MAXTAB'#9'='#9'1;'#10#10'var'#10#9'VTab'#9':'#9'Integer;'#10#10'procedure'#9'Suelta;'#10#10'implementation'#10#10'class procedure TTab.Clase;'#10'begin'#10'end;'#10#10'procedure TTab.Normal;'#10'begin'#10'end;'#10#10'procedure Suelta;'#10'begin'#10'end;'#10#10'end.'#10);
  D := TJson.De(Llama('delphi_symbols', ['path', Digt]));
  var Dt := Declara(D, 'UDigTab');
  Check('C14e digest de un fuente con tabuladores: class<TAB>procedure, la constante y la variable salen (ROJO contra ' +
      'r1222bx), y lo que ya salia sigue', (Cuantas(Dt, 'class'#9'procedure Clase;') > 0) and (Cuantas(Dt, 'MAXTAB') > 0) and
    (Cuantas(Dt, 'VTab') > 0) and (Cuantas(Dt, 'TTab') > 0) and (Cuantas(Dt, 'procedure'#9'Suelta;') > 0), Copy(D.Txt, 1, 600));
  // C15: un class var no es el campo de un componente (el streaming busca campos de la instancia): el lector no marcaba los
  // campos de un 'class var'. En la seccion published implicita, donde check-binding mira
  var CVPAS := PRJ + '\UFormCV.pas';
  Guarda(CVPAS, '''
    unit UFormCV;

    interface

    uses
      Vcl.Forms, Vcl.StdCtrls, System.Classes;

    type
      TFormCV = class(TForm)
        lblBien: TLabel;
        class var chkDeClase: TCheckBox;
      end;

    implementation

    {$R *.dfm}

    end.

    ''');
  var CVDFM := PRJ + '\UFormCV.dfm';
  Guarda(CVDFM, '''
    object FormCV: TFormCV
      object lblBien: TLabel
      end
      object chkDeClase: TCheckBox
      end
    end

    ''');
  // (18-oct-2026) de una clase que ningun campo nombra: con otro campo TLabel, TReader lo crea (System.Classes, GetFieldClass)
  // y ya no se avisa
  D := TJson.De(Llama('delphi_designer', ['command', 'check-binding', 'path', CVDFM]));
  Check('C15 check-binding: el componente que solo tiene un class var no tiene campo', D['clean'].No and
    D['componentsWithoutField'].Txt.Contains('chkDeClase') and not D['componentsWithoutField'].Txt.Contains('lblBien'),
    Copy(D.Txt, 1, 500));
  // C16: references en una familia GENERICA: la llamada a un override y su declaracion son el mismo metodo (via override). Su
  // definicion es la cabecera 'procedure THija<T>.Pinta;', y la clase se leia con UN identificador delante del punto: salian
  // rechazadas como homonimos (medido el 4-oct-2026; sin genericos, confirmadas)
  var Ufamg := Unidad('UFamG', '''
    unit UFamG;

    interface

    type
      TBaseG<T> = class
      public
        procedure Pinta; virtual;
      end;

      THijaG<T> = class(TBaseG<T>)
      public
        procedure Pinta; override;
      end;

    procedure UsaG(H: THijaG<Integer>);

    implementation

    procedure TBaseG<T>.Pinta;
    begin
    end;

    procedure THijaG<T>.Pinta;
    begin
    end;

    procedure UsaG(H: THijaG<Integer>);
    begin
      H.Pinta;
    end;

    end.

    ''');
  Compila := Construye(Srv, Dproj, Err);
  Check('C16a la familia generica compila', Compila, Err);
  LasLineas := TalCual(Ufamg).Split([#13#10]);
  LaBase := IndiceDe(LasLineas, function(const L: string): Boolean
begin
  Result := (L.Trim = 'procedure Pinta; virtual;');
end);
  J := TJson.De(Llama('delphi_references', ['path', Ufamg, 'line', LaBase, 'character', LasLineas[LaBase].IndexOf('Pinta') +
    1]));
  var DeLaFamilia := LosQue(Aciertos(J, 'confirmed'), function(const C: TJson): Boolean
begin
  Result := (C['via'].Txt = 'override');
end);
  // (los rechazados de OTRA unidad son otra familia: la de C7 tambien llama H.Pinta)
  var RechazadosAqui := LosQue(Aciertos(J, 'rejected'), function(const C: TJson): Boolean
begin
  Result := C['path'].Txt.EndsWith('UFamG.pas');
end);
  Check('C16 references en una generica: la llamada y el override son el mismo metodo (via override)',
    Alguno(DeLaFamilia, function(const C: TJson): Boolean
begin
  Result := C['text'].Trae('H.Pinta');
end) and Alguno(DeLaFamilia, function(const C: TJson): Boolean
begin
  Result := C['text'].Trae('Pinta; override');
end) and not Alguno(RechazadosAqui, function(const C: TJson): Boolean
begin
  Result := C['text'].Trae('Pinta');
end), Copy(J.Txt, 1, 700));
  // C17: insert=metodo visibility=published en una clase que EMPIEZA por una seccion type anidada: la published implicita
  // acaba en la primera palabra de visibilidad, y el metodo va detras de los tipos (no tenia prueba)
  var UTP := Unidad('UTipoPrimero', '''
    unit UTipoPrimero;

    interface

    uses
      System.Classes;

    type
      TConTipo = class(TComponent)
      type
        TModo = (mUno, mDos);
      public
        procedure Base;
      end;

    implementation

    procedure TConTipo.Base;
    begin
    end;

    end.

    ''');
  // ...y su designer: C17 mide la published IMPLICITA (la de una form), y desde la 1.34 (C2) solo la clase raiz de un designer
  // de su unidad la tiene; sin el, se crea la seccion (test_published_134)
  EscribeDos(UTP.Substring(0, Length(UTP) - 4) + '.dfm', 'object ConTipo: TConTipo'#10'end'#10);
  R := Llama('delphi_edit', ['path', UTP, 'insert', 'metodo', 'inclass', 'TConTipo', 'visibility', 'published', 'code',
    'procedure Nuevo;'#10'begin'#10'end;']);
  U := TalCual(UTP);
  Check('C17 published en una clase que empieza por un type: detras de los tipos, antes de public',
    Abre(R, SK_EDIT_INSERT_METODO_DOS_MITADES_FMT) and
    (U.IndexOf('TModo = (mUno, mDos);') < U.IndexOf('procedure Nuevo;')) and
    (U.IndexOf('procedure Nuevo;') < U.IndexOf('  public')) and U.Contains('procedure TConTipo.Nuevo;'), Copy(R, 1, 300) +
    ' | ' + Copy(U, 1, 500));
  Compila := Construye(Srv, Dproj, Err);
  Check('C17b ...y el proyecto COMPILA', Compila, Err);
  Cierra(Srv);
  // su carpeta, con su copia del exe (revisor de baterias de la 1.27)
end;

initialization
  Apunta('lector_clases', 'lector-clases battery', TLectorClases);

end.
