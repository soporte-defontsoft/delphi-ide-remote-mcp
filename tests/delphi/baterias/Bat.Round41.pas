unit Bat.Round41;

{ E2E battery: un nombre escrito en un comentario no es una referencia.

  delphi_references validaba cada candidato preguntandole al motor donde esta
  definido. Sobre un comentario o dentro de una cadena el motor contesta lo
  mismo que cuando la validacion se queda sin presupuesto -nada- y las dos
  cosas caian en el mismo saco, "unverified".

  No es el mismo saco: "no lo se" y "se que no" se arreglan distinto. Y se
  pagaba caro, porque delphi_rename_symbol bloquea el rename con UN solo
  unverified: documentar un identificador dejaba esa tool inservible sobre el.
  Medido el 2026-09-21 sobre MaskDriveText del propio repo del servidor: 18
  confirmadas y 6 unverified, las SEIS comentarios.

  Las dos trampas que separan una implementacion correcta de una ingenua, y
  que van medidas aqui:

    M5  'http://x' NO abre un comentario: la llamada que va detras en la
        misma linea sigue siendo codigo
    M6  'don''t' es una comilla escapada, no el final de la cadena: la
        llamada que va detras sigue siendo codigo

  De tests\python\test_round41.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  DPR = '''
    program P41;

    uses
      Men in 'Men.pas',
      Com in 'Com.pas';

    begin
    end.

    ''';
  DPROJ = '''
    <?xml version="1.0" encoding="utf-8"?>
    <Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">
      <PropertyGroup>
        <MainSource>P41.dpr</MainSource>
        <Platform>Win32</Platform>
        <DCC_UnitSearchPath>.</DCC_UnitSearchPath>
      </PropertyGroup>
    </Project>

    ''';
  TOK = 'r41';

type
  TRound41 = class(TPrueba)
  strict private
    Cli: TCliente;
    function Call(const Tool: string; const Args: array of const): TJson;
    function Linea0(const LasLineas: TArray<string>; const ElTexto: string): Integer;
    function Anclas(const LaLista: TArray<TJson>): TArray<string>;
  public
    procedure Mide; override;
  end;

function TRound41.Call(const Tool: string; const Args: array of const): TJson;
begin
  // esta bateria quiere el JSON de la tool, o {'error': ...} si no lo hay
  var T := Cli.Call(Tool, Args);
  try
    Exit(TJson.Cargado(T));
  except
    Exit(TJson.De(EnJson(Obj(['error', Copy(T, 1, 300)]))));
  end;
end;

function TRound41.Linea0(const LasLineas: TArray<string>; const ElTexto: string): Integer;
begin
  for var I := 0 to Length(LasLineas) - 1 do
  begin
    if LasLineas[I].Trim = ElTexto then
      Exit(I);
  end;
  raise EBateria.Create('no encuentro ' + ElTexto);
end;

function TRound41.Anclas(const LaLista: TArray<TJson>): TArray<string>;
begin
  // la linea tal cual (1.15.0: text, sin anchor)
  Result := Cada(LaLista, function(const C: TJson): string
begin
  Result := C['text'].Txt;
end);
end;

procedure TRound41.Mide;
begin
  var Exedir := Base + '\srv';
  CreaCarpeta(Exedir);
  // El identificador se hace UNICO en cada pasada, y no por gusto: el indice del motor sobrevive al reinicio del servidor y se
  // pega al NOMBRE. Medido el 2026-09-21: preguntando por "Pinta" en esta jaula, la definicion resolvia a un Pinta de la jaula
  // de otra bateria; al borrar ese fichero, caia en el de una tercera. El servidor ya lo corta (SR_REFS_TARGET_OUTSIDE_FMT),
  // pero una bateria que reutilice un nombre comun se mide a si misma contra la basura que dejo la anterior. Cualquier bateria
  // nueva que toque delphi_references deberia hacer lo mismo.
  var SUF := Copy(TGUID.NewGuid.ToString.Replace('{', '').Replace('-', '').ToLower, 1, 8);
  var PIN := 'Pinta' + SUF;
  var DIB := 'Dibuja' + SUF;
  // 5 veces en CODIGO y 5 en prosa, contadas a mano: codigo    la declaracion, la implementacion y tres llamadas prosa     dos
  // lineas del bloque { }, una de (* *), un // y una cadena
  var MEN := '''
    unit Men;

    interface

    type
      TCosa = class
        procedure Pinta;
      end;

    implementation

    { Un comentario de bloque que nombra Pinta
      y que en su segunda linea vuelve a decir Pinta. }

    (* Otro estilo de comentario, con Pinta dentro. *)

    procedure TCosa.Pinta;  // y el comentario de al lado dice Pinta
    begin
    end;

    procedure Usa;
    var
      C: TCosa;
      S: string;
    begin
      C := TCosa.Create;
      C.Pinta;
      S := 'Pinta escrito dentro de una cadena';
      if S = 'http://x' then C.Pinta;
      if S = 'don''t' then C.Pinta;
      C.Free;
    end;

    end.

    ''';
  // Sin ninguna cadena: el literal tiene su propio bloqueo en el rename (StringLiteralHits) y no es el que se mide aqui. Aqui
  // solo comentarios, uno de ellos en la MISMA linea que una llamada de verdad.
  var COM := '''
    unit Com;

    interface

    type
      TOtra = class
        procedure Dibuja;
      end;

    implementation

    // Este comentario nombra Dibuja y no deberia bloquear nada.

    procedure TOtra.Dibuja;
    begin
    end;

    procedure Usa2;
    var
      O: TOtra;
    begin
      O := TOtra.Create;
      O.Dibuja;   { y este bloque tambien nombra Dibuja }
      O.Free;
    end;

    end.

    ''';
  MEN := MEN.Replace('Pinta', PIN);
  COM := COM.Replace('Dibuja', DIB);
  // Las units van con su PROYECTO. No es decoracion: sin un .dproj al lado la unit va SIN CONFIGURAR y el motor resuelve la
  // declaracion y poco mas, con lo que las llamadas caen en "unverified" por un motivo que no tiene nada que ver con lo que
  // mide esta bateria. Antes del 2026-09-21 esto colaba igual porque la busqueda de configuracion subia OCHO niveles sin mirar
  // la jaula y adoptaba un "fuera-de-la-jaula.dproj" de 10 bytes que se habia quedado en %TEMP%: la bateria pasaba en verde
  // montada en un fichero suelto de otra. Al cerrar aquello (PuedoSubirA) quedo a la vista.
  CreaCarpeta(Jaula + '\u');
  EscribeDos(Jaula + '\u\P41.dpr', DPR);
  EscribeDos(Jaula + '\u\P41.dproj', DPROJ);
  var PAS := Jaula + '\u\Men.pas';
  var Pas2 := Jaula + '\u\Com.pas';
  EscribeDos(PAS, MEN);
  EscribeDos(Pas2, COM);
  var LM := MEN.Split([#10]);
  var LC := COM.Split([#10]);
  var Port := PuertoLibre;
  EscribeDos(Exedir + '\settings.ini', string.Join(#10,
    ['[Server]', 'BindIP=127.0.0.1', '', '[Workspace.R41]', Format('Token=%s', [TOK]), Format('Roots=%s', [Jaula]), '']));
  ArrancaHttp(Port, nil);
  Cli := Cliente(Port, TOK, 300, 'r41');
  // La declaracion dentro de la clase: desde ahi se pregunta.
  var Decl := Linea0(LM, Format('procedure %s;', [PIN]));
  var Col := LM[Decl].ToLower.IndexOf(PIN.ToLower);
  var J := Call('delphi_references', ['path', PAS, 'line', Decl, 'character', Col]);
  var Conf := Anclas(Aciertos(J, 'confirmed'));
  var Ment := Anclas(Aciertos(J, 'mentions'));
  // M1
  Check('M1 las 5 apariciones en prosa se cuentan aparte', J['mentionsCount'].Num = 5,
    Format('mentionsCount=%s mentions=%s', [J['mentionsCount'].Txt, Junta(Ment)]));
  // M2 EL ARREGLO: antes las cinco estaban aqui, y con una sola el rename contestaba que no se puede.
  Check('M2 ...y ninguna cae ya en "unverified"', J['unverified'].Vacia, Copy(J['unverified'].Txt, 1, 260));
  // M3
  Check('M3 el comentario de bloque cuenta por sus DOS lineas', Length(LosQue(Ment, function(const A: string): Boolean
begin
  Result := A.Contains('comentario de bloque') or A.Contains('segunda linea');
end)) = 2, Junta(Ment));
  Check('M3b ...y el estilo (* *) tambien', Alguno(Ment, function(const A: string): Boolean
begin
  Result := A.Contains('Otro estilo');
end), Junta(Ment));
  Check('M3c ...y el // que va detras de codigo en la misma linea', Alguno(Ment, function(const A: string): Boolean
begin
  Result := A.Trim.StartsWith(Format('procedure TCosa.%s;', [PIN]));
end), Junta(Ment));
  // M4
  Check('M4 una cadena que nombra el simbolo es mencion, no referencia', Alguno(Ment, function(const A: string): Boolean
begin
  Result := A.Contains('escrito dentro de una cadena');
end) and not Alguno(Conf, function(const A: string): Boolean
begin
  Result := A.Contains('escrito dentro de una cadena');
end), Junta(Ment));
  // M5
  Check('M5 ''http://x'' no abre un comentario: la llamada de detras es codigo', Alguno(Conf, function(const A: string): Boolean
begin
  Result := A.Contains('http://x');
end), Format('confirmed=%s', [Junta(Conf)]));
  // M6
  Check('M6 la comilla escapada '''' no deja la cadena abierta', Alguno(Conf, function(const A: string): Boolean
begin
  Result := A.Contains('don''''t');
end), Format('confirmed=%s', [Junta(Conf)]));
  // M7
  Check('M7 la respuesta dice que las menciones no bloquean un rename', Es(J['mentionsNote'].Txt, SN_REFS_MENTIONS_FMT),
    Copy(J['mentionsNote'].Txt, 1, 200));
  // M8 El pago real del arreglo: el rename vuelve a ser posible sobre un simbolo que esta documentado.
  var D := Linea0(LC, Format('procedure %s;', [DIB]));
  var Dc := LC[D].ToLower.IndexOf(DIB.ToLower);
  var Rn := Call('delphi_rename_symbol', ['path', Pas2, 'line', D, 'character', Dc, 'newname', DIB + 'Todo']);
  Check('M8 un simbolo nombrado en comentarios se puede renombrar', Rn['applicable'].Si,
    Format('blockers=%s', [Copy(Rn['blockers'].Txt, 1, 260)]));
  // el nombre de references (1.15.0)
  Check('M8b ...con las menciones contadas y avisadas, no escondidas', (Rn['mentionsCount'].Num = 2) and
    Alguno(Rn['warnings'].Textos, function(const W: string): Boolean
begin
  Result := Es(W, SN_RENAME_MENTIONS_FMT);
end), Format('mentionsCount=%s warnings=%s', [Rn['mentionsCount'].Txt, Rn['warnings'].Txt]));
end;

initialization
  Apunta('round41', 'test_round41', TRound41);

end.
