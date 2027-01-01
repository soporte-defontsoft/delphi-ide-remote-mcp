unit Bat.Round32;

{ E2E battery for ReadOnlyPaths - carpetas de DENTRO de la jaula que se leen
  pero no se escriben.

  Nace de un caso real (20-sep-2026). Al estrechar la jaula de este repo al
  propio repo, entraron con permiso de escritura dos clones de referencia que
  viven dentro y tienen su PROPIO git (gdk-mcp, skybuck-mcp). Sacarlos fuera no
  vale: lo relacionado con el proyecto vive en la carpeta del proyecto, que es
  lo que encuentra quien lo clona. Y como son repos aparte, una escritura por
  descuido ni siquiera sale en el "git status" del principal - puede pasar una
  sesion entera sin que nadie se entere.

  El servidor ya tenia esta semantica exacta para la zona de biblioteca del IDE
  ("reading tools may enter it; writing tools never can"), pero cableada. Esto
  la abre al settings.ini.

    L1  leer dentro de un ReadOnlyPaths SI se puede (no es la jaula)
    L2  buscar dentro tambien
    L3  editar NO, y la negativa lo distingue de la jaula y nombra la clave
    L4  tras la negativa el fichero esta byte a byte como estaba
    L5  textedit, create y delete tampoco entran
    L6  fuera de esa carpeta se escribe igual que siempre (la regla no se
        desborda)
    L7  una entrada ABSOLUTA vale igual que una relativa

  De tests\python\test_round32.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  LA_UNIT = '''
    unit Ajena;

    interface

    procedure Saluda;

    implementation

    procedure Saluda;
    begin
    end;

    end.

    ''';
  TOK = 'r32';

type
  TRound32 = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure TRound32.Mide;
begin
  var Exedir := Base + '\srv';
  // relativa al root
  var Vendor := Jaula + '\vendor';
  // absoluta, y FUERA del root
  var Ajeno := Base + '\otro';
  var MIO := Jaula + '\mio';
  for var D in [Exedir, Vendor, MIO, Ajeno] do
    CreaCarpeta(D);
  var Ajena := Vendor + '\Ajena.pas';
  EscribeDos(Ajena, LA_UNIT);
  EscribeDos(Vendor + '\LEEME.md', '''
    # ajeno

    no tocar

    ''');
  var MIA := MIO + '\Mia.pas';
  EscribeDos(MIA, LA_UNIT.Replace('Ajena', 'Mia'));
  // La carpeta absoluta esta FUERA del root a proposito: asi se comprueba que la jaula sigue mandando y que ReadOnlyPaths no
  // es una puerta de entrada.
  EscribeDos(Ajeno + '\Fuera.pas', LA_UNIT.Replace('Ajena', 'Fuera'));
  var Port := PuertoLibre;
  EscribeDos(Exedir + '\settings.ini', string.Join(#10,
    ['[Server]', 'BindIP=127.0.0.1', '', '[Workspace.R32]', Format('Token=%s', [TOK]), Format('Roots=%s', [Jaula]),
    Format('ReadOnlyPaths=vendor;%s', [Ajeno]), '']));
  ArrancaHttp(Port, nil);
  // sin texto, el mensaje entero en el detalle (como siempre en esta bateria)
  Cliente(Port, TOK);
  var Antes := Crudo(Ajena);
  // L1/L2
  var T := Llama('delphi_read', ['path', Ajena]);
  Check('L1 leer dentro de ReadOnlyPaths SI se puede (no es la jaula)', T.Contains('procedure Saluda'), Copy(T, 1, 200));
  T := Llama('delphi_search', ['root', Jaula, 'query', 'Saluda']);
  Check('L2 buscar entra igual: aparece el fichero de vendor', T.Contains('Ajena.pas'), Copy(T, 1, 200));
  // L3
  T := Llama('delphi_edit', ['path', Ajena, 'old', 'procedure Saluda;', 'new', 'procedure Saludado;', 'atline', 5]);
  Check('L3 editar dentro se RECHAZA', Rechazado(T) and Es(T, SR_READONLY_PATH_FMT), Copy(T, 1, 200));
  Check('L3b la negativa nombra la clave que lo decide', T.Contains('ReadOnlyPaths'), Copy(T, 1, 250));
  Check('L3c y lo distingue de la jaula: dice que leer SI puede', Es(T, SR_READONLY_PATH_FMT) and T.Contains('delphi_read'),
    Copy(T, 1, 250));
  // L4
  Check('L4 tras la negativa el fichero sigue byte a byte igual', Crudo(Ajena) = Antes, 'cambio en disco');
  // L5
  T := Llama('delphi_textedit', ['path', Vendor + '\LEEME.md', 'old', 'no tocar', 'new', 'tocado']);
  Check('L5 textedit tampoco entra', Rechazado(T) and Es(T, SR_READONLY_PATH_FMT), Copy(T, 1, 200));
  T := Llama('delphi_textedit', ['path', Vendor + '\Nuevo.md', 'create', True, 'content', 'x']);
  Check('L5b crear dentro tampoco', Rechazado(T) and Es(T, SR_READONLY_PATH_FMT), Copy(T, 1, 200));
  Check('L5c ...y de verdad no se ha creado', not Existe(Vendor + '\Nuevo.md'), 'existe');
  T := Llama('delphi_delete', ['path', Ajena]);
  Check('L5d borrar dentro tampoco', Rechazado(T) and Es(T, SR_READONLY_PATH_FMT), Copy(T, 1, 200));
  Check('L5e ...y el fichero sigue ahi', Existe(Ajena), 'no esta');
  // L6
  T := Llama('delphi_edit', ['path', MIA, 'old', 'procedure Saluda;', 'new', 'procedure Saludado;', 'atline', 5]);
  Check('L6 fuera de esa carpeta se escribe igual que siempre: la regla no se desborda al resto de la jaula', not Fallo(T) and
    Texto(MIA).Contains('Saludado'), Copy(T, 1, 200));
  // L7 La entrada ABSOLUTA esta fuera del root: manda la jaula, y la negativa tiene que ser la de la jaula, no la de solo
  // lectura. ReadOnlyPaths NO es una puerta de entrada. La negativa CONCRETA de la jaula (JaulaDenegada, al leer), y ni una
  // linea del fichero: antes valia cualquier texto con "error" - un envoltorio JSON-RPC de error, o un RECHAZADO por otro
  // motivo, pasaban.
  T := Llama('delphi_read', ['path', Ajeno + '\Fuera.pas']);
  Check('L7 una ReadOnlyPaths absoluta FUERA del root no abre nada: sigue mandando la jaula', Rechazado(T) and
    Es(T, SR_JAIL_FMT) and not T.Contains('ReadOnlyPaths') and not T.Contains('procedure Saluda'), Copy(T, 1, 250));
end;

initialization
  Apunta('round32', 'test_round32', TRound32);

end.
