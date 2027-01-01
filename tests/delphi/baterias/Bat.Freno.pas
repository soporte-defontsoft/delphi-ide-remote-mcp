unit Bat.Freno;

{ El freno del borrado de las baterias: Borra solo borra DENTRO de su carpeta del temporal, y nunca a traves de un enlace.

  David, 28-dic-2026: que una bateria o un guion borre "me da mas miedo que una caja de bombas". Y tenia motivo: Borra borraba
  cualquier ruta que le dieran.

  A las rutas de verdad SOLO se les pregunta al juez (PorQueNoSeBorra, que no toca nada): si el freno fallara, una bateria que
  mandase borrar la raiz del disco para ver como se niega seria ella el accidente. Borra solo se llama con lo de esta bateria. }

interface

implementation

uses
  Winapi.Windows, System.SysUtils, Bat.Arnes, Bat.Prueba, Bat.Dejado;

type
  TFreno = class(TPrueba)
  public
    procedure Mide; override;
  end;

  { Bat.Dejado: ver, leer y quitar lo que dejan las baterias. Se le pide a otro proceso de este programa, con SU temporal dentro de la carpeta de
    esta bateria: la de verdad no se le da nunca. }
  TLimpieza = class(TPrueba)
  strict private
    Temporal, Raiz: string;
    function Pide(const AOrden: TArray<string>): TSalida;
    function Foto: string;
  public
    procedure Mide; override;
  end;

{ Lo de fuera del temporal: en la carpeta de red que se le da a una bateria, solo lo que ha creado ella. Aqui hace de unidad de red una del temporal. }
procedure DeRed(const ATemporal: string);
begin
  var Antes := GetEnvironmentVariable(VARIABLE_DE_RED);
  var Neta := Format('%s\bateria-freno-%d', [ATemporal, GetCurrentProcessId]);
  CreaCarpeta(Neta + '\ajena');
  SetEnvironmentVariable(VARIABLE_DE_RED, PChar(Neta));
  try
    var Mia := CarpetaDeRed('freno');
    EscribeCrudo(Mia + '\sub\uno.txt', 'x');
    Check('F11 en la unidad de red: ni la carpeta que se da, ni la de al lado, ni lo de dentro de ella, ni una que empieza igual', (PorQueNoSeBorra(Neta) <> '') and
      (PorQueNoSeBorra(Neta + '\ajena') <> '') and (PorQueNoSeBorra(Neta + '\ajena\x.txt') <> '') and (PorQueNoSeBorra(Mia + '\..\ajena') <> '') and
      (PorQueNoSeBorra(Mia + '0') <> ''));
    Check('F12 (control) la que ha creado ella, y lo de dentro, si', (PorQueNoSeBorra(Mia) = '') and (PorQueNoSeBorra(Mia + '\sub\uno.txt') = ''));
    var Dice := '';
    try
      CarpetaDeRed('freno');
    except
      on E: EBateria do
        Dice := E.Message;
    end;
    Check('F13 una que ya esta alli no es suya: ni la usa', Dice.Contains(Mia), Dice);
    Borra(Mia);
    Check('F14 (control) ...y la suya se borra', not Existe(Mia) and Existe(Neta + '\ajena'));
  finally
    SetEnvironmentVariable(VARIABLE_DE_RED, if Antes = '' then nil else PChar(Antes));
    QuitaCarpeta(Neta + '\ajena');
    QuitaCarpeta(Neta);
  end;
end;

procedure TFreno.Mide;
begin
  var Casa := ExtractFileDir(Base);
  var Disco := ExtractFileDrive(Base) + '\';
  Check('F1 la raiz del disco, la carpeta del usuario, la del temporal y la de Windows: no se borran',
    (PorQueNoSeBorra(Disco) <> '') and (PorQueNoSeBorra(GetEnvironmentVariable('USERPROFILE')) <> '') and
    (PorQueNoSeBorra(ExtractFileDir(Casa)) <> '') and (PorQueNoSeBorra(GetEnvironmentVariable('SystemRoot')) <> ''));
  Check('F2 la propia carpeta de todas las baterias, con barra y sin ella: no se borra', (PorQueNoSeBorra(Casa) <> '') and
    (PorQueNoSeBorra(Casa + '\') <> ''));
  Check('F3 una hermana cuyo nombre empieza igual: no es la suya', PorQueNoSeBorra(Casa + '-de-otro\algo') <> '');
  Check('F4 salirse por un camino con puntos: no se borra', (PorQueNoSeBorra(Base + '\..\..\algo') <> '') and
    (PorQueNoSeBorra(Base + '\..') <> ''));
  Check('F5 vacia, un blanco, una relativa o una sin unidad: no se borra', (PorQueNoSeBorra('') <> '') and
    (PorQueNoSeBorra(' ') <> '') and (PorQueNoSeBorra('algo') <> '') and (PorQueNoSeBorra('\algo') <> ''));
  // lo que hay al otro lado de un enlace: la victima es otra carpeta de esta bateria
  var Victima := OtraCarpeta('freno-victima');
  EscribeCrudo(Victima + '\intacto.txt', 'intacto');
  var Enlace := Base + '\enlace';
  Exige(Junction(Enlace, Victima), 'el enlace');
  Check('F6 un fichero al que se llega cruzando un enlace: no se borra, y lo dice',
    PorQueNoSeBorra(Enlace + '\intacto.txt').Contains('enlace'), PorQueNoSeBorra(Enlace + '\intacto.txt'));
  Borra(Enlace);
  Check('F7 el enlace se quita como enlace: lo de detras sigue', not EstaElNombre(Enlace) and
    (Crudo(Victima + '\intacto.txt') = 'intacto'));
  CreaCarpeta(Base + '\arbol');
  Exige(Junction(Base + '\arbol\enlace', Victima), 'el enlace de dentro del arbol');
  Borra(Base + '\arbol');
  Check('F8 un arbol con un enlace dentro se borra entero, y lo de detras sigue', not Existe(Base + '\arbol') and
    (Crudo(Victima + '\intacto.txt') = 'intacto'));
  EscribeCrudo(Base + '\de verdad\uno.txt', 'x');
  Check('F9 (control) lo suyo si se puede, tambien por su nombre corto', (PorQueNoSeBorra(Base + '\de verdad') = '') and
    (PorQueNoSeBorra(Corta(Base + '\de verdad')) = ''), PorQueNoSeBorra(Corta(Base + '\de verdad')));
  Borra(Base + '\de verdad');
  Check('F10 (control) ...y se borra', not Existe(Base + '\de verdad'));
  DeRed(ExtractFileDir(Casa));
end;

function TLimpieza.Pide(const AOrden: TArray<string>): TSalida;
begin
  Result := Ejecuta([ParamStr(0)] + AOrden, '', ['TMP=' + Temporal, 'TEMP=' + Temporal]);
end;

function TLimpieza.Foto: string;
begin
  Result := string.Join('|', Entradas(Temporal, '*'));
end;

procedure TLimpieza.Mide;
begin
  Temporal := Base + '\tmp';
  Raiz := Temporal + '\' + ExtractFileName(RaizDeLasBaterias);
  var Victima := OtraCarpeta('limpieza-victima');
  EscribeCrudo(Victima + '\intacto.txt', 'intacto');
  // lo que NO es suyo: al lado de su carpeta, y dentro de ella (roja_de_... empieza casi igual que las suyas)
  var Ajeno: TArray<string> := [Temporal + '\de otro\algo.txt', Raiz + '\roja_de_python\log.txt', Raiz + '\_cache_servidor\tabla.txt',
    Raiz + '\suelto.txt'];
  for var F in Ajeno do
    EscribeCrudo(F, 'ajeno');
  // lo suyo: una que murio a medias, la de una roja, y un enlace con el nombre de una
  EscribeCrudo(Raiz + '\d_a_medias\sub\uno.txt', 'x');
  EscribeCrudo(Raiz + '\roja_d_caida\srv\logs\actual.log', 'LO QUE DIJO EL SERVIDOR'#13#10);
  EscribeCrudo(Raiz + '\roja_d_caida\otro.txt', 'ESTO NO ES UN LOG');
  Exige(Junction(Raiz + '\d_enlace', Victima), 'el enlace');
  var Antes := Foto;
  var S := Pide([OPCION_DEJADO]);
  // si su raiz no fuera la de mentira no se le pide que limpie nada
  Exige(MismaCarpeta(Lineas(S.Texto)[0], Raiz), 'su raiz no es la de esta prueba: ' + S.Texto);
  Check('L1 --dejado dice las tres que quitaria', (S.Codigo = 0) and S.Texto.Contains('se quitaria: d_a_medias (1 ficheros') and
    S.Texto.Contains('se quitaria: roja_d_caida (2 ficheros') and S.Texto.Contains('se quitaria: d_enlace (un enlace)') and
    S.Texto.Contains('== 3 que quitaria'), S.Texto);
  Check('L1 ...y las que se quedan', S.Texto.Contains('se queda: roja_de_python') and S.Texto.Contains('se queda: _cache_servidor') and
    S.Texto.Contains('se queda: suelto.txt'), S.Texto);
  Check('L1 ...y no toca nada', Foto = Antes, Foto);
  S := Pide([OPCION_LOG, 'caida']);
  Check('L2 --log de una roja: el log de su servidor, y no lo demas de su carpeta', (S.Codigo = 0) and
    S.Texto.Contains('LO QUE DIJO EL SERVIDOR') and S.Texto.Contains('== 1 logs en roja_d_caida ==') and
    not S.Texto.Contains('ESTO NO ES UN LOG'), S.Texto);
  S := Pide([OPCION_LOG, 'a_medias\..\roja_d_caida']);
  Check('L3 --log de una que no esta, aunque componga una ruta que si: lo niega y dice las que hay', (S.Codigo <> 0) and
    S.Texto.Contains('roja_d_caida') and not S.Texto.Contains('LO QUE DIJO EL SERVIDOR'), S.Texto);
  // una bateria viva: esta misma, que tiene su nombre
  var Viva := Raiz + '\' + ExtractFileName(Base);
  EscribeCrudo(Viva + '\viva.txt', 'x');
  Antes := Foto;
  S := Pide([OPCION_LIMPIA]);
  Check('L4 --limpia con una bateria en marcha: lo dice y no quita NINGUNA', (S.Codigo <> 0) and S.Texto.Contains('bateria en marcha') and
    (Foto = Antes), Dice([S.Texto, Foto]));
  Borra(Viva);
  Antes := Foto;
  EnExclusiva(Raiz,
    procedure
    begin
      S := Pide([OPCION_LIMPIA]);
    end, 'la raiz de mentira es solo de esta prueba');
  Check('L5 --limpia con una pasada en marcha en esa carpeta: lo dice y no quita nada', (S.Codigo <> 0) and
    S.Texto.Contains('hay una pasada') and (Foto = Antes), Dice([S.Texto, Foto]));
  S := Pide([OPCION_LIMPIA]);
  Check('L6 --limpia quita las tres, y las dice', (S.Codigo = 0) and S.Texto.Contains('quitada: d_a_medias') and
    S.Texto.Contains('quitada: roja_d_caida') and S.Texto.Contains('quitada: d_enlace') and not EstaElNombre(Raiz + '\d_a_medias') and
    not EstaElNombre(Raiz + '\roja_d_caida') and not EstaElNombre(Raiz + '\d_enlace'), Dice([S.Texto, Foto]));
  Check('L6 ...el enlace, como enlace: lo de detras sigue', Existe(Victima + '\intacto.txt') and
    (Crudo(Victima + '\intacto.txt') = 'intacto'));
  Check('L7 lo que no es suyo sigue entero, dentro de la carpeta y al lado', Todos(Ajeno, function(const F: string): Boolean
    begin
      Result := Existe(F) and (Crudo(F) = 'ajeno');
    end), Foto);
  S := Pide([OPCION_LIMPIA]);
  Check('L8 otra vez, sin nada que quitar: va bien y no dice que quite', (S.Codigo = 0) and not S.Texto.Contains('quitada:') and
    S.Texto.Contains('== 0 que quitaria'), S.Texto);
  // una que no se puede quitar: otro programa tiene un fichero suyo. Las demas, si: el 30-dic-2026 una sola paraba la limpieza y quedaban 13 GB
  EscribeCrudo(Raiz + '\d_cogida\f.txt', 'x');
  EscribeCrudo(Raiz + '\d_despues\f.txt', 'x');
  var Quien := Cogido(Raiz + '\d_cogida\f.txt');
  try
    S := Pide([OPCION_LIMPIA]);
  finally
    Quien.Free;
  end;
  Check('L9 una que no se deja quitar: es un error y la nombra, no "quitada"; y las demas se quitan', (S.Codigo <> 0) and
    S.Texto.Contains('no puedo quitar') and S.Texto.Contains('d_cogida') and not S.Texto.Contains('quitada: d_cogida') and
    S.Texto.Contains('quitada: d_despues') and not EstaElNombre(Raiz + '\d_despues'), S.Texto);
  // una con una carpeta dentro que no deja mirar: la cerro una bateria que no llego a abrirla
  EscribeCrudo(Raiz + '\d_cerrada\sub\f.txt', 'x');
  Ilegible(Raiz + '\d_cerrada\sub', True);
  S := Pide([OPCION_LIMPIA]);
  Check('L10 una con una carpeta cerrada dentro: se abre y se quita', (S.Codigo = 0) and S.Texto.Contains('quitada: d_cerrada') and
    not EstaElNombre(Raiz + '\d_cerrada'), S.Texto);
end;

initialization
  Apunta('limpieza', 'ver, leer y quitar lo que dejan las baterias', TLimpieza);
  Apunta('freno', 'el freno del borrado de las baterias', TFreno);

end.
