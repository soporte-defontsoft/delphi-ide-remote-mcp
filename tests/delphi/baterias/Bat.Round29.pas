unit Bat.Round29;

{ Round 29 - firmas MULTILINEA y comentario de documentacion en insert
  (campo 18-sep, construyendo el nodo Linux con el propio MCP):

    1) La firma que ocupa VARIAS lineas se escribia TRUNCADA en la clase: solo
       la primera linea. Y como esa linea acaba en ';' (separador de grupos de
       parametros), la comprobacion de cierre la daba por buena y el informe
       anunciaba "las DOS mitades". El compilador contestaba E2029 + E2037 +
       cascada de "identificador no declarado" LEJOS del sitio real.
    2) Un bloque con comentario de documentacion encima -el estilo de la casa-
       se rechazaba entero ("no empieza por una firma de rutina").

  Desde v0.95 la firma se lee hasta el ';' que la cierra contando parentesis,
  y se admite comentario previo (que va con la implementacion, no a la clase).

  De tests\python\test_round29.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  LA_CRLF = #13#10;

type
  TRound29 = class(TPrueba)
  strict private
    Original: string;
    DIR: string;
    function Fresh(const Name: string; const Content: string = ''): string;
    function Leer(const Pas: string): string;
    function ClaseDe(const Txt: string): string;
  public
    procedure Mide; override;
  end;

function TRound29.Fresh(const Name: string; const Content: string = ''): string;
begin
  var Suyo := Content;
  if Suyo = '' then
    Suyo := Original;
  var Pas := DIR + '\' + Name;
  Escribe(Pas, Suyo);
  Result := Pas;
end;

function TRound29.Leer(const Pas: string): string;
begin
  Result := DeUtf8(Crudo(Pas));
end;

{ El cuerpo de la clase, donde vive la declaracion. }
function TRound29.ClaseDe(const Txt: string): string;
begin
  var A := Txt.IndexOf('TCosa = class');
  var B := Txt.IndexOf('  end;', A);
  Result := Txt.Substring(A, B - (A));
end;

procedure TRound29.Mide;
begin
  // su propia copia, fuera de la jaula: el compilado no se ejecuta en su sitio
  DIR := Base + '\jail';
  CreaCarpeta(DIR);
  Original := string.Join(LA_CRLF, ['unit Round29;', '', 'interface', '', 'type', '  TCosa = class', '  private',
    '    FValor: Integer;', '  public', '    procedure Existente;', '    procedure Preparada(Sender: TObject);', '  end;', '',
    'implementation', '', 'procedure TCosa.Existente;', 'begin', '  FValor := 1;', 'end;', '', 'end.', '']);
  Arranca(['DELPHI_MCP_ROOTS=' + DIR]);
  // 1. multilinea
  var Pas := Fresh('multi.pas');
  var Firma := 'function Llamar(const ADestino, ARuta: string;' + LA_CRLF +
    '  const AArgs: array of string; out ARespuesta: Pointer): Boolean;';
  var R := Llama('delphi_edit', ['path', Pas, 'insert', 'metodo', 'inclass', 'TCosa', 'visibility', 'public', 'code', Firma +
    LA_CRLF + 'begin' + LA_CRLF + '  Result := False;' + LA_CRLF + 'end;']);
  var T := Leer(Pas);
  var Cl := ClaseDe(T);
  Check('multilinea: aceptada', not Fallo(R), R);
  Check('multilinea: la clase recibe la firma ENTERA',
    Cl.Contains('const AArgs: array of string; out ARespuesta: Pointer): Boolean;'), Cola(Cl, 300));
  Check('multilinea: la declaracion NO queda partida', (Veces('function Llamar(', Cl) = 1) and Cl.Contains('Boolean;'),
    Cola(Cl, 300));
  Check('multilinea: implementacion cualificada una sola vez', (Veces('function TCosa.Llamar(', T) = 1),
    IntToStr(Veces('function TCosa.Llamar(', T)));
  Check('multilinea: la firma cualificada conserva sus dos lineas',
    T.Contains('function TCosa.Llamar(const ADestino, ARuta: string;') and T.Contains('out ARespuesta: Pointer): Boolean;'),
    'falta una mitad');
  Check('multilinea: el informe no miente sobre las dos mitades', R.Contains('BOTH halves') and R.Contains('ARespuesta'),
    Copy(R, 1, 200));
  // 2. comentario encima
  Pas := Fresh('coment.pas');
  R := Llama('delphi_edit', ['path', Pas, 'insert', 'metodo', 'inclass', 'TCosa', 'visibility', 'public', 'code',
    '{ Documenta lo que hace, como el estilo de la casa. }' + LA_CRLF + 'procedure Documentada;' + LA_CRLF + 'begin' +
    LA_CRLF + '  FValor := 7;' + LA_CRLF + 'end;']);
  T := Leer(Pas);
  Cl := ClaseDe(T);
  Check('comentario: aceptado', not Fallo(R), R);
  Check('comentario: la clase recibe SOLO la firma', Cl.Contains('procedure Documentada;') and
    not Cl.Contains('Documenta lo que hace'), Cola(Cl, 260));
  Check('comentario: el comentario viaja con la implementacion',
    T.Contains('{ Documenta lo que hace, como el estilo de la casa. }') and T.Contains('procedure TCosa.Documentada;'),
    'no esta junto a la implementacion');
  // 3. firma sin cerrar: rechazada
  Pas := Fresh('abierta.pas');
  R := Llama('delphi_edit', ['path', Pas, 'insert', 'metodo', 'inclass', 'TCosa', 'visibility', 'public', 'code',
    'procedure SinCerrar(A: Integer' + LA_CRLF + 'begin' + LA_CRLF + '  FValor := A;' + LA_CRLF + 'end;']);
  Check('sin cerrar: rechazada con motivo claro', Rechazado(R) and Es(R, SR_EDIT_FIRMA_NO_CIERRA_FMT), Copy(R, 1, 200));
  Check('sin cerrar: el fichero NO se toca', Leer(Pas) = Original, 'fichero modificado');
  // 4. una linea sigue funcionando
  Pas := Fresh('simple.pas');
  R := Llama('delphi_edit', ['path', Pas, 'insert', 'metodo', 'inclass', 'TCosa', 'visibility', 'public', 'code',
    'procedure Sencilla;' + LA_CRLF + 'begin' + LA_CRLF + '  FValor := 2;' + LA_CRLF + 'end;']);
  T := Leer(Pas);
  Check('una linea: sigue haciendo las dos mitades', ClaseDe(T).Contains('procedure Sencilla;') and
    T.Contains('procedure TCosa.Sencilla;'), Copy(R, 1, 200));
  // 5. cualificada sigue rechazandose (no se rompio)
  Pas := Fresh('cual.pas');
  R := Llama('delphi_edit', ['path', Pas, 'insert', 'metodo', 'inclass', 'TCosa', 'visibility', 'public', 'code',
    'procedure TCosa.Cualificada;' + LA_CRLF + 'begin' + LA_CRLF + '  FValor := 3;' + LA_CRLF + 'end;']);
  Check('cualificada: se sigue rechazando', Rechazado(R) and Es(R, SR_EDIT_FIRMA_VIENE_CUALIFICADA_CLASE), Copy(R, 1, 160));
  // 6. rutina-global visible: interface con firma ENTERA
  var UnitG := string.Join(LA_CRLF, ['unit Round29g;', '', 'interface', '', 'implementation', '', 'end.', '']);
  Pas := Fresh('global.pas', UnitG);
  R := Llama('delphi_edit', ['path', Pas, 'insert', 'rutina-global', 'visible', True, 'code',
    'function Sumar(const A: Integer;' + LA_CRLF + '  const B: Integer): Integer;' + LA_CRLF + 'begin' + LA_CRLF +
    '  Result := A + B;' + LA_CRLF + 'end;']);
  T := Leer(Pas);
  var Inter := T.Substring(T.IndexOf('interface'), T.IndexOf('implementation') - (T.IndexOf('interface')));
  Check('global visible: la interface recibe la firma ENTERA', Inter.Contains('const B: Integer): Integer;'), Cola(Inter, 200));
  Cierra(Srv);
end;

initialization
  Apunta('round29', 'round29', TRound29);

end.
