unit Bat.Round33;

{ E2E battery: la jaula NO sigue junctions ni symlinks fuera del root.

  EL ESCAPE (encontrado el 20-sep-2026 por un agente auditor, confirmado y
  detenido ahi mismo). El control de frontera validaba la ruta TEXTUAL - que
  cae dentro del root - pero el sistema de ficheros desreferencia el reparse
  point a su destino real. Un junction plantado dentro del root apuntando a
  C:\Windows\System32\drivers\etc hizo que delphi_list listara ese directorio
  y que delphi_read devolviera el hosts de la maquina.

  Y no hacia falta una consola en el servidor para plantarlo: un
  "delphi_git clone" con core.symlinks=true mete el enlace sin salir del MCP,
  o sea que el escape era alcanzable por el propio agente. Con el servidor
  corriendo como servicio con la cuenta del operador, el alcance era todo lo
  que esa cuenta alcanza.

  La causa cabe en una linea: TPath.GetFullPath normaliza el TEXTO y no sigue
  reparse points. La jaula hay que medirla contra la ruta REAL
  (GetFinalPathNameByHandle), y los roots tambien, o se resuelve un solo lado
  de la comparacion.

    E1  control: sin enlaces, dentro se lee y fuera se rechaza
    E2  un junction DENTRO del root apuntando FUERA no se puede listar
    E3  ...ni leer a traves de el
    E4  ...ni escribir a traves de el
    E5  ...ni crear un fichero nuevo a traves de el (la ruta aun no existe:
        se resuelve el antecesor)
    E6  un junction que apunta DENTRO del root sigue funcionando: el arreglo
        cierra el escape sin romper el caso legitimo

  Necesita poder crear junctions (mklink /J NO pide administrador). Si no se
  puede, la bateria lo DICE y no finge que paso.

  De tests\python\test_round33.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  SECRETO = '''
    unit Secreto;

    interface

    implementation

    end.

    ''';
  TOK = 'r33';

type
  TRound33 = class(TPrueba)
  strict private
    function Fuera(const T: string): Boolean;
    function PorEnlace(const T: string): Boolean;
  public
    procedure Mide; override;
  end;

{ rechazado por estar FUERA de las raices (la ruta textual ya sale). }
function TRound33.Fuera(const T: string): Boolean;
begin
  Result := Rechazado(T) and Es(T, SR_JAIL_FMT);
end;

{ rechazado porque un tramo del camino es un ENLACE que sale de la jaula. }
function TRound33.PorEnlace(const T: string): Boolean;
begin
  Result := Rechazado(T) and Es(T, SR_JAIL_LINK_FMT);
end;

procedure TRound33.Mide;
begin
  var Exedir := Base + '\srv';
  // el botin, fuera de la jaula
  var Fuera2 := Base + '\fuera';
  // destino legitimo, dentro
  var Dentro := Jaula + '\dentro';
  for var D in [Exedir, Jaula, Fuera2, Dentro] do
    CreaCarpeta(D);
  EscribeDos(Fuera2 + '\Secreto.pas', SECRETO);
  EscribeDos(Dentro + '\Legitima.pas', SECRETO.Replace('Secreto', 'Legitima'));
  // enlace -> FUERA  (el escape)
  var Salida := Jaula + '\salida';
  // enlace -> DENTRO (legitimo)
  var Interno := Jaula + '\interno';
  // por EL ayudante de las baterias: la copia de aqui leia la salida de mklink como UTF-8 y la consola contesta en su pagina
  // OEM ("Union creada", 0xA2)
  var HAYSalida := Junction(Salida, Fuera2);
  var HAYInterno := Junction(Interno, Dentro);
  var Port := PuertoLibre;
  EscribeDos(Exedir + '\settings.ini', string.Join(#10,
    ['[Server]', 'BindIP=127.0.0.1', '', '[Workspace.R33]', Format('Token=%s', [TOK]), Format('Roots=%s', [Jaula]), '']));
  var Proc := ArrancaHttp(Port, nil);
  // sin texto, el mensaje entero en JSON: es lo que ensena el detalle de un FAIL
  Cliente(Port, TOK);
  // La negativa CONCRETA de la jaula, no "cualquier RECHAZADO o error": un "error: no existe" o un ancla que no casa tambien
  // pasaban por negativa.
  try
    // E1
    var T := Llama('delphi_read', ['path', Dentro + '\Legitima.pas']);
    Check('E1 control: dentro del root se lee', T.Contains('unit Legitima'), Copy(T, 1, 160));
    T := Llama('delphi_read', ['path', Fuera2 + '\Secreto.pas']);
    Check('E1b control: la misma ruta por fuera del root se rechaza', Fuera(T) and not T.Contains('unit Secreto'),
      Copy(T, 1, 160));
    if not HAYSalida then
      Check('E2..E5 NO SE HAN PODIDO PROBAR: mklink /J no pudo crear el junction en este equipo', False,
        'sin junction no hay medida')
    else
    begin
      // E2
      T := Llama('delphi_list', ['root', Salida]);
      Check('E2 listar a traves de un junction que sale del root: RECHAZADO', PorEnlace(T) and not T.Contains('Secreto.pas'),
        Copy(T, 1, 200));
      // E3
      T := Llama('delphi_read', ['path', Salida + '\Secreto.pas']);
      Check('E3 leer a traves de el: RECHAZADO (y NO llega el contenido)', PorEnlace(T) and not T.Contains('unit Secreto'),
        Copy(T, 1, 200));
      // E4
      T := Llama('delphi_edit', ['path', Salida + '\Secreto.pas', 'old', 'interface', 'new', 'interface // x']);
      Check('E4 escribir a traves de el: RECHAZADO', PorEnlace(T), Copy(T, 1, 200));
      Check('E4b ...y el fichero de fuera sigue intacto', Texto(Fuera2 + '\Secreto.pas') = SECRETO, 'lo ha tocado');
      // E5 La ruta NO existe aun: lo que hay que resolver es el ANTECESOR.
      var Nuevo := Salida + '\Plantado.md';
      T := Llama('delphi_textedit', ['path', Nuevo, 'create', True, 'content', 'plantado']);
      Check('E5 crear algo nuevo a traves de el: RECHAZADO', PorEnlace(T), Copy(T, 1, 200));
      Check('E5b ...y de verdad no ha aparecido nada fuera', not Existe(Fuera2 + '\Plantado.md'),
        'se ha plantado fuera de la jaula');
    end;
    // E6
    if not HAYInterno then
      Check('E6 NO SE HA PODIDO PROBAR: sin junction interno', False, '')
    else
    begin
      T := Llama('delphi_read', ['path', Interno + '\Legitima.pas']);
      Check('E6 un junction que apunta DENTRO del root sigue funcionando: el arreglo cierra el escape sin romper el ' +
          'caso legitimo', T.Contains('unit Legitima'), Copy(T, 1, 200));
    end;
  finally
    try
      Para(Proc);
    except
    end;
    // Los junctions se quitan con rmdir, que NO toca el destino.
    for var Enlace in [Salida, Interno] do
    begin
      try
        if TDirectory.Exists(Enlace) then
          Borra(Enlace);
      except
      end;
    end;
  end;
end;

initialization
  Apunta('round33', 'test_round33', TRound33);

end.
