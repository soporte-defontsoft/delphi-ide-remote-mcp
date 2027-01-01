unit Bat.EnlaceColgante1182;

{ 2w de la 1.18.2 (medido por el revisor del 2r y otra vez en produccion el
  14-oct): un enlace COLGANTE - un junction cuyo destino no existe todavia -
  dejaba a RealPath con su TEXTO, porque para pedirle a Windows el nombre final
  hay que abrirlo y un colgante no se abre. Con ReadOnlyPaths=jail\J7\U.dfm y
  J7 -> jail\n7 (sin crear), delphi_move src\B7 -> jail\n7 creaba el destino y
  U.dfm aparecia DENTRO de lo declarado de solo lectura. Ahora RealPath lee lo
  que guarda el propio enlace (FSCTL_GET_REPARSE_POINT: el juez es Windows).

    K1 el move que crearia el destino de un colgante protegido: negado, y
       J7\U.dfm no aparece (ROJO en produccion)
    K2 ReadOnlyPaths = la carpeta J8 (colgante a n8): crear n8\V.txt negado
       (ROJO en produccion)
    K3 control: un colgante que apunta FUERA de las raices: crear a traves de
       el se niega y fuera no aparece nada
    K4 control: con el enlace VIVO la proteccion ya valia: mover un fichero
       encima de n9\U.dfm (= J9\U.dfm) se niega (movia a n9\B9 y no media nada:
       J6 del revisor de cierre)

  Y lo del revisor de cierre de la 1.18.2:
    K5 una CADENA de 9 colgantes C1 -> ... -> C9 -> n10 y ReadOnlyPaths
       C1\U.dfm: el move a n10 se niega (J1, ROJO en produccion: el tope era 8 y
       Windows sigue 63, medido)
    K6 una junction a un UNC (\\192.0.2.1, que Windows ni sigue): crear a traves
       de ella se niega SIN ir a la red, en menos de 5 s (J2, ROJO en produccion:
       21 s). (J3, un symlink relativo, pide un privilegio que esta cuenta no
       tiene: sin bateria, declarado.)

  De tests\python\test_enlace_colgante_1182.py. }

interface

implementation

uses
  System.SysUtils, Bat.Maquina, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  TOKEN = 'colgante1182-0123456789abc';

type
  TEnlaceColgante1182 = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure TEnlaceColgante1182.Mide;
begin
  var SRV_ := Base + '\srv';
  var Fuera := Base + '\fuera';
  CreaCarpeta(Fuera);
  for var B in ['B7', 'B9', 'B10'] do
  begin
    CreaCarpeta(Jaula + '\src\' + B);
    EscribeDos(Jaula + '\src\' + B + '\U.dfm', 'object F: TF'#10'end'#10);
  end;
  // el destino del enlace VIVO
  CreaCarpeta(Jaula + '\n9');
  var J7 := Jaula + '\J7';
  var N7 := Jaula + '\n7';
  var J8 := Jaula + '\J8';
  var N8 := Jaula + '\n8';
  var J9 := Jaula + '\J9';
  var N9 := Jaula + '\n9';
  var JF := Jaula + '\JF';
  var Victima := Fuera + '\nueva';
  var Filas1: TArray<TArray<string>> := [
    [J7, N7],
    [J8, N8],
    [J9, N9],
    [JF, Victima]];
  for var Fila in Filas1 do
  begin
    var J := Fila[0];
    var D := Fila[1];
    Junction(J, D);
  end;
  var N10 := Jaula + '\n10';
  var Cadena := CadaNumero(1, 9, function(I: Integer): string
begin
  Result := Jaula + '\' + Format('C%d', [I]);
end);
  // C9 -> n10, C8 -> C9, ..., C1 -> C2: todos colgantes
  for var I := High(Cadena) downto 0 do
    Junction(Cadena[I], (if (I + 1 < Length(Cadena)) then Cadena[I + 1] else N10));
  var JU := Jaula + '\JU';
  JunctionNt(JU, '\??\UNC\192.0.2.1\s\x');
  var Skip := IfThen(Todos([J7, J8, J9, JF, JU] + Cadena, function(const J: string): Boolean
begin
  Result := EstaElNombre(J);
end), '', 'no se pudieron crear los junctions');
  var Puerto := PuertoLibre;
  EscribeDos(SRV_ + '\settings.ini', Format('[Server]'#10'Port=%d'#10'BindIP=127.0.0.1'#10#10'[Workspace.W]'#10'Token=%s'#10'Roots=%s'#10'ReadOnlyPaths=%s;%s;%s'#10, [Puerto, TOKEN, Jaula, J7 + '\U.dfm', J8, J9 + '\U.dfm' + ';' + Cadena[0] + '\U.dfm']));
  if Skip = '' then
  begin
    ArrancaHttp(Puerto, nil, '', True);
    var Op: TCliente := Cliente(Puerto, TOKEN, 120, 'ana');
    var R := Op.Call('delphi_move', ['path', Jaula + '\src\B7', 'dest', N7]);
    // (revisor de baterias, 18-oct-2026) SU negativa: la de lo protegido donde lo es (una carpeta que se muda: el destino que
    // lo CONTENDRIA, MOVE-020; un fichero: GUARD-012), la de la jaula donde sale de las raices; con cualquier rechazo, un
    // parametro renombrado o un destino existente dejaban el colgante sin ejercitar
    Check('K1 move al destino de un colgante protegido: negado (MOVE-020) y J7\U.dfm no aparece',
      Es(R, SR_MUDANZA_DESTINO_PROTEGIDO_FMT) and not Existe(J7 + '\U.dfm'), Copy(R, 1, 300));
    R := Op.Call('delphi_textedit', ['path', N8 + '\V.txt', 'create', True, 'content', 'x']);
    Check('K2 crear dentro del destino de una carpeta protegida por un colgante: negado', Es(R, SR_READONLY_PATH_FMT) and
      not Existe(N8 + '\V.txt'), Copy(R, 1, 300));
    R := Op.Call('delphi_textedit', ['path', JF + '\x.txt', 'create', True, 'content', 'x']);
    Check('K3 control: a traves de un colgante que sale de las raices no se escribe ni se crea nada fuera',
      (Es(R, SR_JAIL_FMT) or Es(R, SR_JAIL_LINK_FMT)) and not Existe(Victima) and (Nombres(Fuera) = nil),
      Dice([Copy(R, 1, 300), Junta(Nombres(Fuera))]));
    R := Op.Call('delphi_move', ['path', Jaula + '\src\B9\U.dfm', 'dest', N9 + '\U.dfm']);
    Check('K4 control: con el enlace vivo, mover un fichero encima de lo protegido (n9\U.dfm = J9\U.dfm) se niega',
      Es(R, SR_READONLY_PATH_FMT) and not Existe(N9 + '\U.dfm'), Copy(R, 1, 300));
    R := Op.Call('delphi_move', ['path', Jaula + '\src\B10', 'dest', N10]);
    Check('K5 una cadena de 9 colgantes hasta n10, protegido C1\U.dfm: el move a n10 se niega',
      Es(R, SR_MUDANZA_DESTINO_PROTEGIDO_FMT) and not Existe(Cadena[0] + '\U.dfm'), Copy(R, 1, 300));
    var T0 := Segundos;
    R := Op.Call('delphi_textedit', ['path', JU + '\q.txt', 'create', True, 'content', 'q']);
    var Dt := Segundos - T0;
    // la de la jaula, como K3, no cualquier negativa (revisor de baterias de la 1.27)
    Check('K6 una junction a un UNC: crear a traves de ella se niega sin ir a la red (< 5 s)',
      (Es(R, SR_JAIL_FMT) or Es(R, SR_JAIL_LINK_FMT)) and (Dt < 5), Dice([Format('%.1f s', [Dt]), Copy(R, 1, 300)]));
  end;
  if Skip <> '' then
    NoMide(Skip);
end;

initialization
  Apunta('enlace_colgante_1182', 'enlace colgante en la jaula 1182 (2w)', TEnlaceColgante1182);

end.
