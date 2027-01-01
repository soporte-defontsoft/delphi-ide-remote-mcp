unit Bat.RenameSuProyecto128;

{ Un parecido de OTRO proyecto lo juzga el motor de SU proyecto (B1 de la 1.28).

  Hermes (luna y Qwen, 4-nov-2026) renombraba FormMain con dos proyectos de nombres por defecto, el
  segundo en una subcarpeta del primero: rename lo negaba con RENAME-017, porque el motor del
  objetivo resolvia los FormMain del otro proyecto a su propia declaracion y "podian ser este, visto
  desde su proyecto". EL juez de eso es el motor del proyecto del parecido (medido el 5-nov: dice lo
  mismo). Y el caso de campo del 25-ago-2026: una llamada de OTRO proyecto que el motor del objetivo
  resuelve a otra definicion (una UAyuda de su proyecto con el mismo Doble) y el de su proyecto, que
  es lo que compila, al objetivo.

    P1 (Hermes) rename preview de Doble en Uno: aplicable, sin RENAME-017 y con RENAME-024 por los
       Doble de Dos, que no salen en lookalikes (ROJA contra la 1.27.1: RENAME-017)
    P2 references de ese Doble: los dos de Dos en rejected, cada uno con su project (Dos.dproj), y
       rejectedByTheirProject 2
    P3 rename apply: escribe el UCalc de Uno, no toca el de Dos, y los dos proyectos compilan
    C1 (campo) references de Doble en Uno: la llamada de Tres\UUsa sale CONFIRMADA con su project
       (Tres.dproj) (ROJA: rechazada, resuelta a la UAyuda de Uno)
    C2 rename preview: la llamada de Tres en changes; los dos Doble de la UAyuda de Uno, del MISMO
       proyecto, negaban (RENAME-017: un solo juez) hasta la 1.37, y desde la 1.38 el COMPILADOR dice
       que van a otra declaracion (RENAME-046): aplicable, sin lookalikes
    T1 (al reves, medido en vivo el 5-nov) Tres compila SU copia de UCalc: el motor de Uno da su
       llamada a Doble por nuestra y el de Tres, por la suya. references: la llamada NO sale
       confirmada; sale en rejected con su project (ROJA contra el primer arreglo: confirmada)
    T2 rename apply: el UCalc de Uno renombrado, la llamada de Tres intacta, y Tres compila (ROJA:
       la renombraba, y Tres no compilaria)

  Desde la 1.38 un rename alcanza a su proyecto y a los de su project group, y a nada mas (hasta la 1.37 habia un
  allroots=true): los de aqui van cada par en un grupo, y cada uno lo sigue juzgando el motor del suyo.

  De tests\python\test_rename_su_proyecto_128.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  DOBLE = '''
    unit %s;

    interface

    function Doble(X: Integer): Integer;

    implementation

    function Doble(X: Integer): Integer;
    begin
      Result := %s;
    end;

    end.

    ''';
  AYUDA_TRES = '''
    unit UAyuda;

    interface

    const
      Base = 1;

    implementation

    end.

    ''';
  USA = '''
    unit UUsa;

    interface

    function Cuatro: Integer;

    implementation

    uses
      UCalc, UAyuda;

    function Cuatro: Integer;
    begin
      Result := Doble(Base + Base);
    end;

    end.

    ''';

type
  TRenameSuProyecto128 = class(TPrueba)
  strict private
    function Proyecto(const Nombre: string; const Dir: string): string;
    procedure Unidad(const Dproj: string; const Nombre: string; const Contenido: string);
    function Compila(const Dproj: string): Boolean;
    function Preview(const Path: string): TJson;
    function Refs(const Path: string): TJson;
    function De(const Hits: TArray<TJson>; const Fichero: string): TArray<TJson>;
    function Suyo(const H: TJson; const Dproj: string): Boolean;
  public
    procedure Mide; override;
  end;

function TRenameSuProyecto128.Proyecto(const Nombre: string; const Dir: string): string;
begin
  Llama('delphi_create', ['kind', 'project-console', 'name', Nombre, 'dir', Dir]);
  Result := Dir + '\' + Nombre + '.dproj';
end;

procedure TRenameSuProyecto128.Unidad(const Dproj: string; const Nombre: string; const Contenido: string);
begin
  Llama('delphi_create', ['kind', 'unit', 'name', Nombre, 'project', Dproj, 'content', Contenido]);
end;

function TRenameSuProyecto128.Compila(const Dproj: string): Boolean;
begin
  Result := TJson.De(Llama('delphi_build', ['project', Dproj], 600))['success'].Si;
end;

{ rename de Doble, repetido mientras el motor (frio) deje algo sin verificar. }
function TRenameSuProyecto128.Preview(const Path: string): TJson;
begin
  var J := TJson.De('{}');
  for var X := 0 to 3 do
  begin
    J := TJson.De(Llama('delphi_rename_symbol', ['path', Path, 'line', 4, 'character', 10, 'newname', 'Duplica'], 300));
    if not (J['unverifiedCount'].Algo) then
      Break;
  end;
  Result := J;
end;

function TRenameSuProyecto128.Refs(const Path: string): TJson;
begin
  var R := TJson.De('{}');
  for var X := 0 to 3 do
  begin
    R := TJson.De(Llama('delphi_references', ['path', Path, 'line', 4, 'character', 10], 300));
    if not (R['unverified'].Algo) then
      Break;
  end;
  Result := R;
end;

{ Los aciertos de ese fichero (carpeta\nombre, en minusculas: las rutas vuelven enmascaradas). }
function TRenameSuProyecto128.De(const Hits: TArray<TJson>; const Fichero: string): TArray<TJson>;
begin
  Result := LosQue(Hits, function(const H: TJson): Boolean
begin
  Result := H['path'].Txt.ToLower.EndsWith('\' + Fichero);
end);
end;

function TRenameSuProyecto128.Suyo(const H: TJson; const Dproj: string): Boolean;
begin
  Result := H['project'].Txt.ToLower.EndsWith(Dproj);
end;

procedure TRenameSuProyecto128.Mide;
begin
  Arranca([], 300);
  // una unidad con Doble en la linea 4 (0-based), columna 9: la declaracion del interface
  // el caso de Hermes: Dos en una subcarpeta de Uno, cada uno con su Doble
  var H := Jaula + '\h';
  var UNO := Proyecto('Uno', H);
  var DOS := Proyecto('Dos', H + '\Dos');
  Unidad(UNO, 'UCalc', Format(DOBLE, ['UCalc', 'X * 2']));
  Unidad(DOS, 'UCalc', Format(DOBLE, ['UCalc', 'X + X']));
  var PAS := H + '\UCalc.pas';
  var PASDOS := H + '\Dos\UCalc.pas';
  Check('preparacion: Uno y Dos compilan, y van en un project group', Compila(UNO) and Compila(DOS) and
    not Fallo(Agrupa(Srv, H + '\Los2.groupproj', [UNO, DOS])));
  var J := Preview(PAS);
  var Bl := string.Join(' ', J['blockers'].Textos);
  var Av := string.Join(' ', J['warnings'].Textos);
  Check('P1 rename de Doble en Uno: aplicable, sin RENAME-017 y con RENAME-024 por los de Dos (fuera de lookalikes)',
    J['applicable'].Si and not Es(Bl, SR_RENAME_HOMONYMS_FMT) and Es(Av, SN_RENAME_HOMONIMOS_DE_SU_PROYECTO_FMT) and
    not (J['lookalikes'].Algo), Copy(J.Txt, 1, 900));
  var R := Refs(PAS);
  var DosLeido := De(Aciertos(R, 'rejected'), 'dos\ucalc.pas');
  Check('P2 references: los dos Doble de Dos en rejected, cada uno con su project, y rejectedByTheirProject 2',
    (Length(DosLeido) = 2) and Todos(DosLeido, function(const XLeido: TJson): Boolean
begin
  Result := Suyo(XLeido, 'dos.dproj');
end) and (R['rejectedByTheirProject'].Num = 2), Copy(R.Txt, 1, 900));
  J := TJson.De(Llama('delphi_rename_symbol', ['path', PAS, 'line', 4, 'character', 10, 'newname', 'Duplica', 'mode', 'apply'],
    300));
  var UnoTxt := TextoUtf8(PAS);
  var DosTxt := TextoUtf8(PASDOS);
  Check('P3 apply: el UCalc de Uno renombrado, el de Dos intacto, y los dos compilan', (Veces('Duplica', UnoTxt) = 2) and
    not UnoTxt.Contains('Doble') and (Veces('Doble', DosTxt) = 2) and not DosTxt.Contains('Duplica') and Compila(UNO) and
    Compila(DOS), Cola(J.Txt, 600));
  // el caso de campo: Tres (subcarpeta) compila el UCalc de Uno, y la UAyuda que ve su UUsa es la suya, sin Doble; el motor de
  // Uno le resuelve UAyuda a la de Uno, que si tiene uno
  var C := Jaula + '\c';
  var UNOC := Proyecto('Uno', C);
  var Tres := Proyecto('Tres', C + '\Tres');
  Unidad(UNOC, 'UCalc', Format(DOBLE, ['UCalc', 'X * 2']));
  Unidad(UNOC, 'UAyuda', Format(DOBLE, ['UAyuda', 'X + X']));
  var PASC := C + '\UCalc.pas';
  Llama('delphi_config', ['command', 'add-unit', 'project', Tres, 'path', PASC]);
  Unidad(Tres, 'UAyuda', AYUDA_TRES);
  Unidad(Tres, 'UUsa', USA);
  Check('preparacion: Uno y Tres compilan, y van en un project group', Compila(UNOC) and Compila(Tres) and
    not Fallo(Agrupa(Srv, C + '\Los2.groupproj', [UNOC, Tres])));
  R := Refs(PASC);
  var UsaLeido := De(Aciertos(R, 'confirmed'), 'tres\uusa.pas');
  Check('C1 references: la llamada de Tres\UUsa sale CONFIRMADA, con su project (Tres.dproj)', (Length(UsaLeido) = 1) and
    Suyo(UsaLeido[0], 'tres.dproj') and (De(Aciertos(R, 'rejected'), 'tres\uusa.pas') = nil), Copy(R.Txt, 1, 900));
  J := Preview(PASC);
  var Look := Aciertos(J, 'lookalikes');
  // (siguen listados: se quedan con el nombre viejo, y la respuesta dice donde se declara cada uno)
  Check('C2 rename: la llamada de Tres en changes, y los dos Doble de la UAyuda de Uno ya no niegan: el compilador dice ' +
      'que son otro (RENAME-046; hasta la 1.37, RENAME-017)', (Length(De(Aciertos(J, 'changes'), 'tres\uusa.pas')) = 1) and
    J['applicable'].Si and not Es(string.Join(' ', J['blockers'].Textos), SR_RENAME_HOMONYMS_FMT) and (Length(Look) = 2) and
    Todos(Look, function(const XLeido: TJson): Boolean
begin
  Result := XLeido['path'].Txt.ToLower.EndsWith('uayuda.pas') and XLeido['resolvedTo'].Algo;
end) and Es(string.Join(' ', J['warnings'].Textos), SN_RENAME_RESUELTOS_FMT), Copy(J.Txt, 1, 900));
  // al reves: Tres (subcarpeta) compila su PROPIA copia de UCalc; el motor de Uno le resuelve UCalc a la de Uno
  var T := Jaula + '\t';
  var UNOT := Proyecto('Uno', T);
  var TresT := Proyecto('Tres', T + '\Tres');
  Unidad(UNOT, 'UCalc', Format(DOBLE, ['UCalc', 'X * 2']));
  Unidad(TresT, 'UCalc', Format(DOBLE, ['UCalc', 'X * 3']));
  Unidad(TresT, 'UAyuda', AYUDA_TRES);
  Unidad(TresT, 'UUsa', USA);
  var PAST := T + '\UCalc.pas';
  var USAT := T + '\Tres\UUsa.pas';
  Check('preparacion: Uno y Tres (con su UCalc) compilan, y van en un project group', Compila(UNOT) and Compila(TresT) and
    not Fallo(Agrupa(Srv, T + '\Los2.groupproj', [UNOT, TresT])));
  R := Refs(PAST);
  var Rej := De(Aciertos(R, 'rejected'), 'tres\uusa.pas');
  Check('T1 references: la llamada de Tres, que compila su UCalc, NO sale confirmada: sale en rejected con su project',
    (De(Aciertos(R, 'confirmed'), 'tres\uusa.pas') = nil) and (Length(Rej) = 1) and Suyo(Rej[0], 'tres.dproj'),
    Copy(R.Txt, 1, 900));
  // los motores calientes antes de escribir (preview ya repite)
  Preview(PAST);
  J := TJson.De(Llama('delphi_rename_symbol', ['path', PAST, 'line', 4, 'character', 10, 'newname', 'Duplica', 'mode',
    'apply'], 300));
  UnoTxt := TextoUtf8(PAST);
  var UsaTxt := TextoUtf8(USAT);
  Check('T2 apply: el UCalc de Uno renombrado, la llamada de Tres intacta, y los dos compilan',
    (Veces('Duplica', UnoTxt) = 2) and UsaTxt.Contains('Doble(Base + Base)') and not UsaTxt.Contains('Duplica') and
    Compila(UNOT) and Compila(TresT), Cola(J.Txt, 600));
end;

initialization
  Apunta('rename_su_proyecto_128', 'un parecido de otro proyecto lo juzga el motor de su proyecto 1.28 (B1)',
    TRenameSuProyecto128);

end.
