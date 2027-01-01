unit Bat.MascaraOpcion127;

{ A8 de la 1.27: una unidad pegada a una opcion de una linea de ordenes sale enmascarada.

  Medido el 3-nov-2026 en produccion: la linea de dcc64 de un delphi_build verbosity=verbose lleva
  -LEC:\..., -LNC:\..., -NBC:\... y -NHC:\... sin comillas (las carpetas de .bpl, .dcp y .hpp de la
  instalacion), y salian con la letra REAL: el barrido de las letras del enmascarador solo empezaba una
  unidad detras de algo que no fuera letra ni cifra, y la C: va detras de la E. Las rutas de red ya
  tenian esa regla (una opcion pegada, -U\\nas\lib); ahora es UNA (Lsp.Lugares.OpcionPegada) para las
  dos y para la casa. Lo fino (JSON, la casa pegada, los controles) lo mide LspTests.Rutas.

    M1 build verbose de una consola Win64: compila (premisa)
    M2 la linea de dcc64 trae -LE, -LN, -NB y -NH con una ruta pegada (premisa: lo medido existe)
    M3 ninguna de esas opciones lleva pegada una unidad REAL, todas srvX: (ROJA contra la 1.26.1)

  De tests\python\test_mascara_opcion_127.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TMascaraOpcion127 = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure TMascaraOpcion127.Mide;
begin
  Arranca([], 600);
  var D := Jaula + '\cons';
  var R := Llama('delphi_create', ['kind', 'project-console', 'name', 'Cons', 'dir', D]);
  Check('fixture creada (delphi_create)', Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 200));
  var Rb := Llama('delphi_build', ['project', D + '\Cons.dproj', 'platform', 'Win64', 'config', 'Release', 'verbosity',
    'verbose'], 600);
  var J := TJson.De(Rb);
  Check('M1 build verbose de una consola Win64: compila', J['success'].Si, Copy(Rb, 1, 300));
  var LaCola := J['outputTail'];
  var Pegadas := Todas(LaCola.Txt, ' -((?:LE|LN|NB|NH)\S+)');
  Check('M2 la linea de dcc64 trae -LE, -LN, -NB y -NH con una ruta pegada', Mismos(Cada(Pegadas, function(P: string): string
    begin
      Result := Copy(P, 1, 2);
    end),
    ['LE', 'LN', 'NB', 'NH']), Junta(Pegadas));
  // con comillas o sin ellas: -LE"C:\..." tambien es una unidad real pegada a la opcion
  var Reales := Todas(LaCola.Txt, ' -(?:LE|LN|NB|NH)"?[A-Za-z]:[\\/]');
  Check('M3 ninguna lleva pegada una unidad REAL: todas srvX:', (Pegadas <> nil) and (Reales = nil) and
    Todos(Pegadas, function(const P: string): Boolean
    begin
      Result := EsVirtual(P.Substring(2));
    end),
    Copy(UnoUOtro(Junta(Reales), Junta(Pegadas)), 1, 300));
end;

initialization
  Apunta('mascara_opcion_127', 'una unidad pegada a una opcion de una linea de ordenes 1.27 (A8)', TMascaraOpcion127);

end.
