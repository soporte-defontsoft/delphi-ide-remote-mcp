unit Bat.OrdenAlineados132;

{ 1.32.0 (P6 del cierre): set before= / after= / index= de un control ALINEADO por su posicion lo pone ahi
  tambien a la vista.

  Medido el 7-dic-2026 (y en un informe de campo): tres TButton Align=Right en un TLayout; set index=3 del primero
  movia su bloque y el layout no cambiaba - entre los alineados del mismo grupo el orden lo da su posicion (FMX.Types
  AlignObjects/InsertBefore; la VCL igual), no el fichero -, y la respuesta decia que se coloco. Ahora las claves de
  todo el grupo se empatan en la propuesta, el empate lo deshace el orden del fichero, el juez de la carga escribe
  donde quedan y sus cajas lo comprueban.

    A1 FMX, tres Align=Right: set index=3 del primero y a la vista quedan en el orden del fichero (ROJO contra la
       1.31: el layout no cambiaba)
    A2 ...y la respuesta lo dice: alignedOrder de izquierda a derecha y DSGN-222
    A3 FMX, tres Align=Top: set before= del ultimo delante del primero, arriba del todo a la vista
    A4 VCL, tres alLeft: set after= y a la vista, de izquierda a derecha, el orden del fichero
    A4b ...y la nota DSGN-222 nombra a quien se movio (P2), no a quien solo cambio de orden con el (P3)
    A5 (guarda, regla 7) dos sin alinear: el orden del fichero como antes, sin alignedOrder
    A6 VCL, un TStatusBar entre dos alBottom: su Align es el DEFECTO de su clase y el form no lo escribe; el grupo lo
       cuenta igual (el Align de la clase cargada, ALIGNED=) y a la vista queda donde el fichero (B4 del revisor de la
       1.32.0; ROJO contra la candidata anterior: el grupo salia sin el). Un TSplitter no vale aqui: es grafico, y la
       VCL lo guarda siempre delante de los de ventana (DSGN-136, medido)
    A7 VCL, un TSplitter que a la vista va DETRAS de un panel alLeft: set before= de otro panel lo coloca junto a su
       vecino POR SU POSICION y los demas guardan su orden entre ellos (DSGN-241). El empate lo llevaba al borde (graficos
       delante en el fichero) y la respuesta decia DSGN-222 (revisor del diff de la 1.32.0, medido el 8-dic-2026; ROJO
       contra la r5). La primera version se negaba y dejaba el Left a mano: Hermes fallo el numero dos de dos
    A7b ...con index= no hay vecino: DSGN-239, que manda a before=/after=, y el fichero igual (ROJO contra la r5)
    A8 ...y con after=, igual. Las dos notas nombran los que cruzo ("moving past S"): cuatro clientes Haiku de seis
       leian el cambio de vecino del splitter como un salto que la nota callaba
    A9 (guarda, regla 7) un TLabel alTop que a la vista ya va el primero: set before= entre dos paneles alTop coloca
       como antes (alignedOrder con el label delante)

  Lo que encontro el revisor del diff de la r9 (8-dic-2026, medido en produccion): las puertas del orden del FICHERO
  iban antes que la colocacion a la vista.
    A10 FMX, tres Align=Right que el insert deja de derecha a izquierda: set after= del que en el fichero YA va detras
        lo coloca a la vista (ROJO contra la r9: DSGN-141 "already at position", y a la vista seguia delante)
    A10b ...y la nota DSGN-222 nombra los que cambiaron de sitio (tres clientes Haiku de tres no lo veian)
    A11 ...y repetido, ya en su sitio en el fichero Y a la vista: DSGN-244 (ya esta a la vista) y el fichero igual
    A12 VCL, grupo mixto: set after=S del panel que en el fichero ya va detras del TSplitter (ROJO contra la r9:
        DSGN-141)
    A13 VCL, el propio TSplitter: set S after= de un panel lo coloca por su posicion y el fichero lo deja delante, como
        lo escribe el IDE (ROJO contra la r9: DSGN-136); la nota no se cita a si misma como "and S, a graphic control"
    A13b/A13c ...al borde con before= del primero, y de vuelta entre los paneles con after=: el grafico detras de uno
        de ventana esta en el orden PEDIDO, no en el de antes (ROJO contra el primer corte del arreglo)
    A13d ...y otra vez, ya ahi a la vista: DSGN-244 y nada escrito (decia DSGN-241 "placed"; en vivo)
    A14 VCL, un vecino que no se alinea igual: DSGN-242, que lo nombra, y nada escrito (ROJO contra la r9: DSGN-239)
    A14b (guarda) ...y ya en su sitio en el fichero respecto a ese vecino: DSGN-141, como antes
    A15 VCL alBottom, un TSplitter entre paneles: la clave por el borde de abajo (guarda de la rama por posicion)
    A16 VCL, posiciones viejas en el texto (los Left de los paneles a 0, escritos a mano): coloca igual, porque cada uno
        toma la posicion que mide su caja (revisor: solo el control la tomaba)

  De tests\python\test_orden_alineados_132.py. }

interface

implementation

uses
  System.SysUtils, System.RegularExpressions, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TOrdenAlineados132 = class(TPrueba)
  strict private
    function D(const Kw: array of const): string;
    function ALaVista(const Path: string; const LosNombres: TArray<string>; const Eje: string): TArray<string>;
    function EnFichero(const Path: string; const LosNombres: TArray<string>): TArray<string>;
    function Pedido(const Vista: TArray<string>; const Quien: string; const Vecino: string; Detras: Boolean): TArray<string>;
    function TresPaneles(const AForm: string): string;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TOrdenAlineados132.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TOrdenAlineados132.D(const Kw: array of const): string;
begin
  Result := Llama('delphi_designer', Kw, 300);
end;

{ Los nombres, ordenados por su sitio en el layout (eje 'x' o 'y'); None si alguno no esta (un layout que falla devolvia la lista tal como se le pasa, que en A6 y A10 es la esperada: revisor de baterias de la 1.38). }
function TOrdenAlineados132.ALaVista(const Path: string; const LosNombres: TArray<string>; const Eje: string): TArray<string>;
begin
  var Cajas := PorClave(TJson.De(D(['command', 'layout', 'path', Path]))['boxes'].Lista, 'name');
  Result := nil;
  for var N in LosNombres do
    if not Cajas[N].Trae(Eje) then
      Exit(nil);
  for var N in LosNombres do
  begin
    // detras del ultimo que no va despues que el
    var I := Length(Result);
    while (I > 0) and (Flotante(Cajas[Result[I - 1]][Eje].Txt) > Flotante(Cajas[N][Eje].Txt)) do
      Dec(I);
    Insert([N], Result, I);
  end;
end;

function TOrdenAlineados132.EnFichero(const Path: string; const LosNombres: TArray<string>): TArray<string>;
begin
  // los objetos del fichero, en su orden
  Result := LosQue(Todas(TalCual(Path), 'object (\w+):'), function(const N: string): Boolean
begin
  Result := MatchStr(N, LosNombres);
end);
  if Length(Result) <> Length(LosNombres) then
    Result := nil;
end;

{ El orden a la vista que se pide: el de antes, con quien junto a su vecino. }
function TOrdenAlineados132.Pedido(const Vista: TArray<string>; const Quien: string; const Vecino: string; Detras: Boolean): TArray<string>;
begin
  var O := LosQue(Vista, function(const N: string): Boolean
begin
  Result := (N <> Quien);
end);
  Insert([Quien], O, IndexStr(Vecino, O) + (if Detras then 1 else 0));
  Result := O;
end;

{ P1, P2 y P3, alLeft: en el fichero en ese orden y a la vista P1, P3, P2. Asi los dejaba el insert en lote hasta la 1.41
  (V30: los colocaba revueltos); desde ella salen en su orden, y P2 y P3 se cruzan aqui, en el texto. }
function TOrdenAlineados132.TresPaneles(const AForm: string): string;
const
  LOS_TRES = 'Left=10;Align=alLeft;Width=60';
  EL_LEFT = '(object %s: TPanel\r\n +Left = )\d+';
begin
  Result := D(['command', 'insert', 'path', AForm, 'items',
    Lista([Obj(['classname', 'TPanel', 'component', 'P1', 'props', LOS_TRES]),
    Obj(['classname', 'TPanel', 'component', 'P2', 'props', LOS_TRES]),
    Obj(['classname', 'TPanel', 'component', 'P3', 'props', LOS_TRES])])]);
  var T := Crudo(AForm);
  T := TRegEx.Replace(T, Format(EL_LEFT, ['P2']), '${1}120');
  T := TRegEx.Replace(T, Format(EL_LEFT, ['P3']), '${1}60');
  EscribeCrudo(AForm, T);
end;

procedure TOrdenAlineados132.Mide;
begin
  var FMX := Jaula + '\fmx';
  var VCL := Jaula + '\vcl';
  for var C in [FMX, VCL] do
    CreaCarpeta(C);
  Arranca([], 300);
  for var Fw in ['vcl', 'fmx'] do
  begin
    var RLeido := EsperaTabla(Srv, Fw);
    Check(Format('fixture: tabla del disenador %s lista', [Fw]), TablaLista(RLeido), Copy(RLeido, 1, 200));
  end;
  Llama('delphi_create', ['kind', 'project-fmx', 'name', 'Al', 'dir', FMX]);
  var F := Ficheros(FMX, '*.fmx')[0];
  var R := D(['command', 'insert', 'path', F, 'items',
    Lista([Obj(['classname', 'TLayout', 'component', 'Barra', 'props', 'Align=Top;Height=50']),
    Obj(['classname', 'TButton', 'component', 'B1', 'parent', 'Barra', 'props', 'Align=Right']),
    Obj(['classname', 'TButton', 'component', 'B2', 'parent', 'Barra', 'props', 'Align=Right']),
    Obj(['classname', 'TButton', 'component', 'B3', 'parent', 'Barra', 'props', 'Align=Right']),
    Obj(['classname', 'TLayout', 'component', 'T1', 'props', 'Align=Top;Height=30']),
    Obj(['classname', 'TLayout', 'component', 'T2', 'props', 'Align=Top;Height=30']),
    Obj(['classname', 'TLayout', 'component', 'T3', 'props', 'Align=Top;Height=30'])])]);
  var B: TArray<string> := ['B1', 'B2', 'B3'];
  Check('fixture FMX: tres Align=Right que a la vista NO estan en el orden del fichero (el insert pone cada nuevo a la ' +
      'izquierda)', not Fallo(R) and not Iguales(ALaVista(F, B, 'x'), EnFichero(F, B)),
    Dice([Copy(R, 1, 200), Junta(ALaVista(F, B, 'x')), Junta(EnFichero(F, B))]));
  // A1 / A2
  R := D(['command', 'set', 'path', F, 'component', 'B1', 'index', 3]);
  var J := TJson.De(R);
  Check('A1 FMX Align=Right: set index=3 del primero y a la vista, de izquierda a derecha, el orden del fichero (ROJO ' +
      'contra la 1.31: el layout no cambiaba)', not Fallo(R) and Iguales(EnFichero(F, B), ['B2', 'B3', 'B1']) and
    Iguales(ALaVista(F, B, 'x'), ['B2', 'B3', 'B1']),
    Dice([Copy(R, 1, 400), Junta(ALaVista(F, B, 'x')), Junta(EnFichero(F, B))]));
  Check('A2 ...y la respuesta lo dice: alignedOrder de izquierda a derecha y DSGN-222',
    Iguales(J['alignedOrder'].Textos, ['B2', 'B3', 'B1']) and Es(J['alignedNote'].Txt, SN_DESIGNER_ORDEN_ALINEADO_FMT),
    Copy(R, 1, 500));
  // A3
  var T_2: TArray<string> := ['T1', 'T2', 'T3'];
  R := D(['command', 'set', 'path', F, 'component', 'T3', 'before', 'T1']);
  Check('A3 FMX Align=Top: set before= del ultimo delante del primero, y a la vista arriba del todo', not Fallo(R) and
    (ALaVista(F, T_2, 'y')[0] = 'T3') and Iguales(ALaVista(F, T_2, 'y'), EnFichero(F, T_2)),
    Dice([Copy(R, 1, 400), Junta(ALaVista(F, T_2, 'y')), Junta(EnFichero(F, T_2))]));
  // A4
  Llama('delphi_create', ['kind', 'project-vcl', 'name', 'Av', 'dir', VCL]);
  var V := Ficheros(VCL, '*.dfm')[0];
  var P: TArray<string> := ['P1', 'P2', 'P3'];
  R := TresPaneles(V);
  var AntesVista := ALaVista(V, P, 'x');
  R := D(['command', 'set', 'path', V, 'component', 'P1', 'after', 'P3']);
  Check('A4 VCL alLeft: set after= del primero detras del ultimo, y a la vista de izquierda a derecha el orden del fichero',
    not Fallo(R) and Iguales(EnFichero(V, P), ['P2', 'P3', 'P1']) and Iguales(ALaVista(V, P, 'x'), ['P2', 'P3', 'P1']),
    Dice([Copy(R, 1, 400), Junta(AntesVista), Junta(ALaVista(V, P, 'x')), Junta(EnFichero(V, P))]));
  var Nota := TJson.De(R)['alignedNote'].Txt;
  Check('A4b ...y la nota nombra a P2, que paso del borde derecho al izquierdo, y no a P3, que no se movio de su sitio ' +
      '(a la vista antes P1, P3, P2; un cliente Haiku leyo "P3 changed places" de uno que seguia en x=60)',
    Iguales(AntesVista, ['P1', 'P3', 'P2']) and Nota.Contains('(P2 moved too'), Dice([Junta(AntesVista), Copy(Nota, 1, 400)]));
  // A5 (guarda)
  R := D(['command', 'insert', 'path', V, 'items',
    Lista([Obj(['classname', 'TButton', 'component', 'S1', 'props', 'Left=300;Top=10']),
    Obj(['classname', 'TButton', 'component', 'S2', 'props', 'Left=300;Top=60'])])]);
  R := D(['command', 'set', 'path', V, 'component', 'S2', 'before', 'S1']);
  J := TJson.De(R);
  Check('A5 (guarda) dos sin alinear: el orden del fichero como antes (DSGN-142), sin alignedOrder', not Fallo(R) and
    Iguales(EnFichero(V, ['S1', 'S2']), ['S2', 'S1']) and not J.Trae('alignedOrder') and
    Es(J['note'].Txt, SN_DESIGNER_ORDEN_NOTA), Copy(R, 1, 400));
  // A6
  R := D(['command', 'insert', 'path', V, 'items',
    Lista([Obj(['classname', 'TPanel', 'component', 'D1', 'props', 'Align=alBottom;Height=30']),
    Obj(['classname', 'TPanel', 'component', 'D2', 'props', 'Align=alBottom;Height=30']),
    Obj(['classname', 'TStatusBar', 'component', 'SB'])])]);
  var T := TalCual(V);
  var Bloque: string;
  if T.Contains('object SB:') then
    Bloque := (T.Split(['object SB: TStatusBar'])[1]).Split(['end'])[0]
  else
    Bloque := '';
  Check('fixture: un TStatusBar insertado, sin linea Align (alBottom es el defecto de su clase)', not Fallo(R) and
    (Bloque <> '') and not Bloque.Contains('Align'), Dice([Copy(R, 1, 300), Bloque]));
  R := D(['command', 'set', 'path', V, 'component', 'SB', 'after', 'D1']);
  J := TJson.De(R);
  var G: TArray<string> := ['D1', 'SB', 'D2'];
  Check('A6 VCL: el TStatusBar (alBottom por defecto) cuenta en el grupo: alignedOrder lo lleva y a la vista, de arriba ' +
      'abajo, queda donde el fichero (ROJO contra la candidata anterior)', not Fallo(R) and
    Iguales(J['alignedOrder'].Textos, G) and Iguales(EnFichero(V, G), G) and Iguales(ALaVista(V, G, 'y'), G),
    Dice([Copy(R, 1, 500), Junta(EnFichero(V, G)), Junta(ALaVista(V, G, 'y'))]));
  // A7 / A8 (un proyecto VCL aparte: el grupo de A4 no lleva graficos)
  var VM := Jaula + '\vclm';
  CreaCarpeta(VM);
  Llama('delphi_create', ['kind', 'project-vcl', 'name', 'Am', 'dir', VM]);
  var M := Ficheros(VM, '*.dfm')[0];
  R := TresPaneles(M);
  var R2 := D(['command', 'insert', 'path', M, 'classname', 'TSplitter', 'component', 'S', 'props', 'Left=90']);
  G := ['P1', 'P2', 'P3', 'S'];
  var V0 := ALaVista(M, G, 'x');
  Check('fixture: un TSplitter (alLeft por defecto) que a la vista va detras de algun panel', not Fallo(R) and
    not Fallo(R2) and (V0[0] <> 'S'), Dice([Copy(R, 1, 200), Copy(R2, 1, 300), Junta(V0)]));
  var Antes := Crudo(M);
  // A7b primero, con el form sin tocar. En el fichero S va el primero (grafico): index=3 de P3 lo deja delante de P2, un orden
  // que el escritor del IDE si guarda
  R := D(['command', 'set', 'path', M, 'component', 'P3', 'index', 3]);
  Check('A7b VCL: index= con un grafico detras de un panel: DSGN-239, que manda a before=/after=, y el fichero igual ' +
      '(ROJO contra la r5)', Abre(R, SR_DESIGNER_ORDEN_ALINEADO_GRAFICO_FMT) and R.Contains('before= or after=') and
    (Crudo(M) = Antes), Dice([Copy(R, 1, 500), Junta(ALaVista(M, G, 'x')), Junta(V0)]));
  var Esperado := Pedido(V0, 'P3', 'P2', False);
  R := D(['command', 'set', 'path', M, 'component', 'P3', 'before', 'P2']);
  J := TJson.De(R);
  Check('A7 VCL: set before= de un panel con un TSplitter detras de otro a la vista: P3 junto a P2 por su posicion y ' +
      'los demas en su orden (DSGN-241; ROJO contra la r5: el splitter saltaba al borde con DSGN-222)', not Fallo(R) and
    Iguales(J['alignedOrder'].Textos, Esperado) and Iguales(ALaVista(M, G, 'x'), Esperado) and
    Es(J['alignedNote'].Txt, SN_DESIGNER_ORDEN_ALINEADO_POSICION_FMT) and J['alignedNote'].Txt.Contains('moving past S;'),
    Dice([Copy(R, 1, 600), Junta(V0), Junta(ALaVista(M, G, 'x')), Junta(Esperado)]));
  var V1 := ALaVista(M, G, 'x');
  Esperado := Pedido(V1, 'P1', 'P3', True);
  R := D(['command', 'set', 'path', M, 'component', 'P1', 'after', 'P3']);
  J := TJson.De(R);
  Check('A8 ...y con after=: P1 justo detras de P3 y los demas en su orden', not Fallo(R) and
    Iguales(J['alignedOrder'].Textos, Esperado) and Iguales(ALaVista(M, G, 'x'), Esperado) and
    J['alignedNote'].Txt.Contains('moving past S, P3;'),
    Dice([Copy(R, 1, 600), Junta(V1), Junta(ALaVista(M, G, 'x')), Junta(Esperado)]));
  // A9 (guarda)
  R := D(['command', 'insert', 'path', M, 'items',
    Lista([Obj(['classname', 'TPanel', 'component', 'T1', 'props', 'Align=alTop;Height=30']),
    Obj(['classname', 'TPanel', 'component', 'T2', 'props', 'Align=alTop;Height=30']),
    Obj(['classname', 'TLabel', 'component', 'L', 'props', 'Align=alTop'])])]);
  R2 := D(['command', 'set', 'path', M, 'component', 'L', 'prop', 'Top', 'value', '0']);
  G := ['L', 'T1', 'T2'];
  Check('fixture: un TLabel alTop que a la vista va el primero del grupo', not Fallo(R) and not Fallo(R2) and
    (ALaVista(M, G, 'y')[0] = 'L'), Dice([Copy(R, 1, 200), Copy(R2, 1, 200), Junta(ALaVista(M, G, 'y'))]));
  R := D(['command', 'set', 'path', M, 'component', 'T2', 'before', 'T1']);
  J := TJson.De(R);
  Check('A9 (guarda) el grafico ya va el primero: set before= entre dos paneles alTop coloca como antes (DSGN-222)',
    not Fallo(R) and Iguales(J['alignedOrder'].Textos, ['L', 'T2', 'T1']) and
    Iguales(ALaVista(M, G, 'y'), ['L', 'T2', 'T1']) and Es(J['alignedNote'].Txt, SN_DESIGNER_ORDEN_ALINEADO_FMT),
    Dice([Copy(R, 1, 500), Junta(ALaVista(M, G, 'y'))]));
  // A10 / A11 (FMX: una barra nueva, la de A1 ya esta en el orden del fichero)
  R := D(['command', 'insert', 'path', F, 'items',
    Lista([Obj(['classname', 'TLayout', 'component', 'Barra2', 'props', 'Align=Top;Height=50']),
    Obj(['classname', 'TButton', 'component', 'C1', 'parent', 'Barra2', 'props', 'Align=Right']),
    Obj(['classname', 'TButton', 'component', 'C2', 'parent', 'Barra2', 'props', 'Align=Right']),
    Obj(['classname', 'TButton', 'component', 'C3', 'parent', 'Barra2', 'props', 'Align=Right'])])]);
  var C_2: TArray<string> := ['C1', 'C2', 'C3'];
  Check('fixture FMX: en el fichero C1, C2, C3 y a la vista C3, C2, C1', not Fallo(R) and Iguales(EnFichero(F, C_2), C_2) and
    Iguales(ALaVista(F, C_2, 'x'), ['C3', 'C2', 'C1']),
    Dice([Copy(R, 1, 200), Junta(EnFichero(F, C_2)), Junta(ALaVista(F, C_2, 'x'))]));
  R := D(['command', 'set', 'path', F, 'component', 'C2', 'after', 'C1']);
  J := TJson.De(R);
  Check('A10 FMX: set after= del que en el fichero ya va detras lo coloca a la vista (ROJO contra la r9: DSGN-141 y C2 ' +
      'seguia a la izquierda de C1)', not Fallo(R) and Iguales(J['alignedOrder'].Textos, C_2) and
    Iguales(ALaVista(F, C_2, 'x'), C_2) and Iguales(EnFichero(F, C_2), C_2),
    Dice([Copy(R, 1, 500), Junta(ALaVista(F, C_2, 'x')), Junta(EnFichero(F, C_2))]));
  Check('A10b ...y la nota nombra los que cambiaron de sitio para seguir el orden del fichero (C1 y C3 cambian de ' +
      'extremo: tres clientes Haiku de tres no lo veian en ella)', J['alignedNote'].Txt.Contains('(C1, C3 moved too'),
    Copy(J['alignedNote'].Txt, 1, 400));
  Antes := Crudo(F);
  R := D(['command', 'set', 'path', F, 'component', 'C2', 'after', 'C1']);
  Check('A11 ...y otra vez, ya en su sitio en el fichero y a la vista: DSGN-244 (ya esta a la vista) y el fichero igual',
    Es(R, SN_DESIGNER_ORDEN_YA_ESTA_A_LA_VISTA_FMT) and (Crudo(F) = Antes), Copy(R, 1, 300));
  // A12 / A13 / A14 (VCL mixto, un proyecto nuevo: tras A8 el splitter de Am va el primero a la vista)
  var VX := Jaula + '\vclx';
  CreaCarpeta(VX);
  Llama('delphi_create', ['kind', 'project-vcl', 'name', 'Ax', 'dir', VX]);
  var MX := Ficheros(VX, '*.dfm')[0];
  R := TresPaneles(MX);
  R2 := D(['command', 'insert', 'path', MX, 'classname', 'TSplitter', 'component', 'S', 'props', 'Left=90']);
  G := ['P1', 'P2', 'P3', 'S'];
  var VLeido := ALaVista(MX, G, 'x');
  Check('fixture: en el fichero S, P1, P2, P3 y a la vista P1, P3, S, P2 (medido en produccion el 8-dic-2026)',
    not Fallo(R) and not Fallo(R2) and Iguales(EnFichero(MX, G), ['S', 'P1', 'P2', 'P3']) and
    Iguales(VLeido, ['P1', 'P3', 'S', 'P2']), Dice([Copy(R, 1, 200), Copy(R2, 1, 300), Junta(EnFichero(MX, G)),
    Junta(VLeido)]));
  Esperado := Pedido(VLeido, 'P1', 'S', True);
  R := D(['command', 'set', 'path', MX, 'component', 'P1', 'after', 'S']);
  J := TJson.De(R);
  Check('A12 VCL: set P1 after=S, que en el fichero ya va detras del TSplitter, lo coloca a la vista (ROJO contra la ' +
      'r9: DSGN-141)', not Fallo(R) and Iguales(J['alignedOrder'].Textos, Esperado) and
    Iguales(ALaVista(MX, G, 'x'), Esperado) and Es(J['alignedNote'].Txt, SN_DESIGNER_ORDEN_ALINEADO_POSICION_FMT),
    Dice([Copy(R, 1, 600), Junta(VLeido), Junta(ALaVista(MX, G, 'x')), Junta(Esperado)]));
  VLeido := ALaVista(MX, G, 'x');
  Esperado := Pedido(VLeido, 'S', 'P1', True);
  R := D(['command', 'set', 'path', MX, 'component', 'S', 'after', 'P1']);
  J := TJson.De(R);
  Nota := J['alignedNote'].Txt;
  Check('A13 VCL: set S after=P1 coloca el propio TSplitter por su posicion y el fichero lo deja delante, como lo ' +
      'escribe el IDE (ROJO contra la r9: DSGN-136); la nota no dice "and S, a graphic control"', not Fallo(R) and
    Iguales(J['alignedOrder'].Textos, Esperado) and Iguales(ALaVista(MX, G, 'x'), Esperado) and
    (EnFichero(MX, G)[0] = 'S') and Es(Nota, SN_DESIGNER_ORDEN_ALINEADO_POSICION_FMT) and
    not Nota.Contains('and S, a graphic') and Nota.Contains('(S, among window controls)'),
    Dice([Copy(R, 1, 700), Junta(VLeido), Junta(ALaVista(MX, G, 'x')), Junta(Esperado), Junta(EnFichero(MX, G))]));
  VLeido := ALaVista(MX, G, 'x');
  Esperado := Pedido(VLeido, 'S', VLeido[0], False);
  R := D(['command', 'set', 'path', MX, 'component', 'S', 'before', VLeido[0]]);
  J := TJson.De(R);
  Check('A13b VCL: set S before= del primero lo lleva al borde, por su posicion', not Fallo(R) and
    Iguales(J['alignedOrder'].Textos, Esperado) and Iguales(ALaVista(MX, G, 'x'), Esperado),
    Dice([Copy(R, 1, 600), Junta(VLeido), Junta(ALaVista(MX, G, 'x')), Junta(Esperado)]));
  VLeido := ALaVista(MX, G, 'x');
  Esperado := Pedido(VLeido, 'S', VLeido[1], True);
  R := D(['command', 'set', 'path', MX, 'component', 'S', 'after', VLeido[1]]);
  J := TJson.De(R);
  Check('A13c VCL: y desde el borde, set S after= del primer panel lo devuelve entre los paneles: el grafico detras de ' +
      'uno de ventana esta en el orden PEDIDO, no en el de antes (ROJO contra el primer corte del arreglo: DSGN-136)',
    not Fallo(R) and Iguales(J['alignedOrder'].Textos, Esperado) and Iguales(ALaVista(MX, G, 'x'), Esperado),
    Dice([Copy(R, 1, 600), Junta(VLeido), Junta(ALaVista(MX, G, 'x')), Junta(Esperado)]));
  VLeido := ALaVista(MX, G, 'x');
  Antes := Crudo(MX);
  R := D(['command', 'set', 'path', MX, 'component', 'S', 'after', VLeido[IndexStr('S', VLeido) - 1]]);
  Check('A13d ...y otra vez, ya detras de ese panel a la vista: DSGN-244, nada escrito (decia DSGN-241 "placed" sin ' +
      'cambiar nada; en vivo, 8-dic-2026)', Es(R, SN_DESIGNER_ORDEN_YA_ESTA_A_LA_VISTA_FMT) and (Crudo(MX) = Antes),
    Dice([Junta(VLeido), Copy(R, 1, 400)]));
  R := D(['command', 'insert', 'path', MX, 'classname', 'TButton', 'component', 'Bx', 'props', 'Left=500;Top=200']);
  Antes := Crudo(MX);
  R := D(['command', 'set', 'path', MX, 'component', 'P1', 'before', 'Bx']);
  Check('A14 VCL: un vecino que no se alinea igual: DSGN-242, que lo nombra, y nada escrito (ROJO contra la r9: ' +
      'DSGN-239, que no lo nombraba y mandaba a before=/after=)', Abre(R, SR_DESIGNER_ORDEN_ALINEADO_VECINO_FMT) and
    R.Contains('Bx') and (Crudo(MX) = Antes), Dice([Copy(R, 1, 500), Junta(ALaVista(MX, G, 'x'))]));
  var Ultimo := EnFichero(MX, G)[High(EnFichero(MX, G))];
  R := D(['command', 'set', 'path', MX, 'component', Ultimo, 'before', 'Bx']);
  Check('A14b (guarda) ...y el que ya va justo delante de Bx en el fichero: DSGN-141, como antes, sin realinear su ' +
      'grupo por una orden que no era de el', Es(R, SN_DESIGNER_ORDEN_YA_ESTA_FMT) and (Crudo(MX) = Antes),
    Dice([Ultimo, Copy(R, 1, 400)]));
  // A15 (alBottom: la clave por el borde de abajo, otro proyecto)
  var VB := Jaula + '\vclb';
  CreaCarpeta(VB);
  Llama('delphi_create', ['kind', 'project-vcl', 'name', 'Ab', 'dir', VB]);
  var MB := Ficheros(VB, '*.dfm')[0];
  R := D(['command', 'insert', 'path', MB, 'items',
    Lista([Obj(['classname', 'TPanel', 'component', 'Q1', 'props', 'Align=alBottom;Height=40']),
    Obj(['classname', 'TPanel', 'component', 'Q2', 'props', 'Align=alBottom;Height=40']),
    Obj(['classname', 'TPanel', 'component', 'Q3', 'props', 'Align=alBottom;Height=40'])])]);
  R2 := D(['command', 'insert', 'path', MB, 'classname', 'TSplitter', 'component', 'S2', 'props', 'Align=alBottom;Top=380']);
  G := ['Q1', 'Q2', 'Q3', 'S2'];
  VLeido := ALaVista(MB, G, 'y');
  var Ventanas := LosQue(VLeido, function(const N: string): Boolean
begin
  Result := (N <> 'S2');
end);
  Check('fixture: un TSplitter alBottom que a la vista va detras (debajo) de algun panel', not Fallo(R) and not Fallo(R2) and
    (VLeido[0] <> 'S2'), Dice([Copy(R, 1, 200), Copy(R2, 1, 300), Junta(VLeido)]));
  Esperado := Pedido(VLeido, Ventanas[High(Ventanas)], Ventanas[0], False);
  R := D(['command', 'set', 'path', MB, 'component', Ventanas[High(Ventanas)], 'before', Ventanas[0]]);
  J := TJson.De(R);
  Check('A15 VCL alBottom: el de mas abajo delante del de mas arriba, por su posicion (la clave por el borde de abajo)',
    not Fallo(R) and Iguales(J['alignedOrder'].Textos, Esperado) and Iguales(ALaVista(MB, G, 'y'), Esperado),
    Dice([Copy(R, 1, 600), Junta(VLeido), Junta(ALaVista(MB, G, 'y')), Junta(Esperado)]));
  // A16 (posiciones viejas: los Left de los paneles a 0, escritos a mano, como un form hecho fuera del IDE)
  G := ['P1', 'P2', 'P3', 'S'];
  T := TalCual(MX);
  var Trozos := T.Split(['object ']);
  for var I := 0 to High(Trozos) do
  begin
    var Tr := Trozos[I];
    if Tr.StartsWith('P1:') or Tr.StartsWith('P2:') or Tr.StartsWith('P3:') then
      Trozos[I] := TRegEx.Create('(?m)^(\s+Left = )\d+').Replace(Tr, '${1}0', 1);
  end;
  EscribeCrudo(MX, #$EF#$BB#$BF + AUtf8(string.Join('object ', Trozos)));
  VLeido := ALaVista(MX, G, 'x');
  Ventanas := LosQue(VLeido, function(const N: string): Boolean
begin
  Result := (N <> 'S');
end);
  Check('fixture: los Left de los paneles a 0 en el texto, y el splitter detras de algun panel a la vista',
    (Length(Todas(TalCual(MX), '(?m)^    Left = 0\r?$')) >= 3) and (VLeido[0] <> 'S'), Dice([Junta(VLeido)]));
  Esperado := Pedido(VLeido, Ventanas[High(Ventanas)], Ventanas[0], False);
  R := D(['command', 'set', 'path', MX, 'component', Ventanas[High(Ventanas)], 'before', Ventanas[0]]);
  J := TJson.De(R);
  Check('A16 VCL: con posiciones viejas en el texto coloca igual: cada uno toma la que mide su caja', not Fallo(R) and
    Iguales(J['alignedOrder'].Textos, Esperado) and Iguales(ALaVista(MX, G, 'x'), Esperado),
    Dice([Copy(R, 1, 600), Junta(VLeido), Junta(ALaVista(MX, G, 'x')), Junta(Esperado)]));
end;

initialization
  Apunta('orden_alineados_132', '1.32.0: el orden de los alineados, tambien a la vista', TOrdenAlineados132);

end.
