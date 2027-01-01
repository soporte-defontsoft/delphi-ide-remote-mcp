unit Bat.PuertaEscribir;

{ La PUERTA DE ESCRIBIR (bloque de las puertas de la 1.18.0, P3): lo que el
  servidor escribe en SUS lugares - la casa: los informes, las caches - pasa por
  Lsp.Puertas.EscribeTexto, que pregunta el lugar por su forma larga y sin enlaces
  en el camino. Cada caso planta una UNION hacia una victima de FUERA de las
  raices: la victima tiene que salir intacta (CLAUDE.md, "Nothing outside the
  workspace").

  R1 un informe de un agente cuya carpeta (reports\<workspace>\<agente>) es una union:
     GUARD-034 ANTES de crear nada, y nada en la victima. El lugar MISMO
     (reports\) puede ser una union - es decision del operador, como mover la
     cache a otro disco -; lo que no, un enlace DENTRO. (Desde este entorno,
     crear un fichero NUEVO por una union da ERROR_FILE_EXISTS, medido el
     9-oct-2026: la reserva del nombre del binario viejo no llegaba a escribir
     detras; el rojo contra el viejo es que no decia GUARD-034.)
  C1 la cache de las tablas del disenador (designer\) que es una union: la
     generacion falla con su motivo (DSGN-053 con el GUARD-034) y nada en la
     victima (hasta 4f10790 las tablas se escribian detras).
  R2 el control: sin la union, el informe se escribe entero, en UTF-8 con BOM.
  W3 (S9 del 7-dic-2026) delphi_upload por la union de W1, offset=0: la negativa de
     la puerta de "sustituir un fichero" de los demas escritores (SustitucionDenegada,
     GUARD-037), y nada cambia detras. upload componia su puerta a mano: la negativa
     salia tarde, de la papelera (GUARD-001 envuelto en el fallo de la copia). ROJA
     contra la 1.31.0
  W4 (S9b del cierre de la 1.32.0) delphi_package con outfile por esa union: la negativa de colocar antes de
     empaquetar; su intermedio nacia en la carpeta REAL (la victima) y solo la colocacion lo negaba.
  W3b lo mismo con offset>0: sin copia de por medio, upload escribia a traves de la
     union (el enlace de vuelta llevaba los bytes al fichero de la raiz). ROJA contra
     la 1.31.0
  W2c (A1 del revisor del paisaje de la 1.35) la forma de W2 con una UNION de vuelta y la ruta con BARRA
     FINAL: move y delete negados y la victima sigue con su union (ROJA contra 78a0b9d2 y la 1.34.0: el
     move sacaba la union de la victima); sin la barra, GUARD-038 (control)

  De tests\python\test_puerta_escribir.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  AGENTE = 'por-union';

type
  TPuertaEscribir = class(TPrueba)
  strict private
    Victima: string;
    Fin: ISuceso;
    V: string;
    Visto: TArray<string>;
    Donde: string;
    function Detras: TArray<string>;
    procedure Vigila;
  public
    procedure Mide; override;
  end;

{ Lo que haya llegado a la victima. }
function TPuertaEscribir.Detras: TArray<string>;
begin
  Result := Cada(Debajo(Victima), function(Ruta: string): string
begin
  Result := Ruta;
end);
end;

procedure TPuertaEscribir.Vigila;
begin
  while not Fin.Puesto do
  begin
    try
      Visto := SinRepetir(Visto + Nombres(Donde));
    except
    end;
    Sleep(2);
  end;
end;

procedure TPuertaEscribir.Mide;
var
  HayE: Boolean;
  HayEnlace: Boolean;
  R1: string;
  R2: string;
begin
  // FUERA de la raiz del servidor
  Victima := OtraCarpeta('puerta-escribir-victima');
  // su LOCALAPPDATA: su cache, solo suya
  var Local := OtraCarpeta('puerta-escribir-local');
  var RaizSRV := Base + '\raiz';
  CreaCarpeta(RaizSRV);
  var Srvdir := ExtractFileDir(Exe);
  // el del proceso local
  var UnionR := Buzon(Srvdir + '\' + INFORMES, AGENTE);
  CreaCarpeta(ExtractFileDir(UnionR));
  var UnionD := Local + '\DelphiLspMcp\designer';
  CreaCarpeta(ExtractFileDir(UnionD));
  Check('R0 la union de reports\<workspace>\<agente> se planta', Junction(UnionR, Victima), UnionR);
  Check('C0 la union de la cache del disenador se planta', Junction(UnionD, Victima), UnionD);
  var Srv_: TCliente := Arranca(['DELPHI_MCP_ROOTS=' + RaizSRV, 'LOCALAPPDATA=' + Local], 120, '', '', 'puerta-escribir');
  try
    var R := Srv_.Call('delphi_report', ['message', 'por la union', 'kind', 'bug', 'agent', AGENTE]);
    Check('R1 un informe cuya carpeta es una union: GUARD-034, y nada detras', Es(R, SR_GUARD_FUERA_DE_LUGARES_FMT) and
      (Detras = nil), Dice([Junta(Detras), Copy(R, 1, 300)]));
    R := EsperaInfoQue(Srv_, Dic(['command', 'info', 'classname', 'TButton', 'framework', 'vcl']), function(const X: string): Boolean
begin
  Result := Es(X, SR_DESIGNER_TABLA_FALLO_FMT);
end);
    Check('C1 la cache de tablas que es una union: la generacion falla con su motivo, y nada detras',
      Es(R, SR_DESIGNER_TABLA_FALLO_FMT) and Es(R, SR_GUARD_FUERA_DE_LUGARES_FMT) and (Detras = nil),
      Dice([Junta(Detras), Copy(R, 1, 300)]));
    // P4-a de la 1.18.0: el ESCRITOR de la jaula juzga tambien DONDE nace su temporal (la carpeta real + el nombre,
    // RutaDelEnlace). Una carpeta de la raiz que es una union a la victima, con un ENLACE DE FICHERO dentro que vuelve a la
    // raiz: la ruta real del fichero esta dentro y pasaba, el temporal nacia en la victima y el renombre dejaba alli lo
    // escrito. Un enlace de fichero pide el privilegio o el modo desarrollador: sin el, no se mide (NOTA)
    var Real_ := RaizSRV + '\real';
    CreaCarpeta(Real_);
    var U := Real_ + '\U.pas';
    EscribeCrudo(U, 'unit U;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10);
    V := Victima + '\v';
    CreaCarpeta(V);
    var J := RaizSRV + '\j';
    try
      Exige(Symlink(V + '\U.pas', U), 'el enlace simbolico');
      HayEnlace := True;
    except
      HayEnlace := False;
    end;
    var HayUnion := HayEnlace and Junction(J, V);
    if HayUnion then
    begin
      R := Srv_.Call('delphi_edit', ['path', J + '\U.pas', 'old', 'interface', 'new', 'interface // por la union']);
      Check('W1 un fichero de la raiz por una union afuera con un enlace de vuelta: GUARD-037 y la victima sigue con su ' +
          'enlace', Abre(R, SR_SUSTITUCION_CARPETA_REAL_FMT) and EsEnlace(V + '\U.pas') and
        not Crudo(U).Contains('por la union'), Copy(R, 1, 300));
      // W3/W3b (S9): delphi_upload por la MISMA union, con offset=0 (sustituye) y con offset>0 (continua el fichero): la
      // puerta de "sustituir" de los demas escritores, antes de copiar ni abrir nada
      var AntesU := Crudo(U);
      var Sube := DeUtf8(EnBase64('SUBIDO POR LA UNION'));
      // offset>0 en el FINAL del fichero, el de continuar una subida: uno dentro se niega por otra cosa (UPLOAD-001)
      var LosEt1: TArray<string> := ['W3 offset=0', 'W3b offset>0'];
      var LosOff1: TArray<Integer> := [0, Length(AntesU)];
      for var N1 := 0 to 1 do
      begin
        var Et := LosEt1[N1];
        var Off := LosOff1[N1];
        R := Srv_.Call('delphi_upload', ['path', J + '\U.pas', 'offset', Off, 'chunkbase64', Sube]);
        Check(Format('%s: delphi_upload de un fichero de la raiz por una union afuera con un enlace de vuelta da la ' +
            'negativa de SustitucionDenegada (%s), y nada cambia: ni el fichero de la raiz ni la victima. ROJA contra ' +
            'la 1.31.0', [Et, Etiqueta(SR_SUSTITUCION_CARPETA_REAL_FMT)]), Abre(R, SR_SUSTITUCION_CARPETA_REAL_FMT) and
          (Crudo(U) = AntesU) and EsEnlace(V + '\U.pas') and Iguales(Nombres(V), ['U.pas']), Copy(R, 1, 300));
      end;
      // W4 (S9b del cierre de la 1.32.0): delphi_package con outfile= por la MISMA union, a un .zip de la raiz (un enlace de
      // fichero de vuelta). Su intermedio nace en la carpeta REAL del destino - la victima - y solo la colocacion final
      // preguntaba la puerta de sustituir: el zip se armaba FUERA de las raices. Ahora la pregunta de colocar va antes de
      // empaquetar (ColocacionDenegada)
      var Zip := Real_ + '\P.zip';
      EscribeCrudo(Zip, 'PK'#5#6 + StringOfChar(#0, 18));
      // un paquete que tarde en armarse (bytes que no se comprimen): mientras dura la llamada se mira la victima, y lo que
      // aparezca en ella aunque luego se quite es una escritura FUERA de las raices
      var Pk := RaizSRV + '\pk';
      CreaCarpeta(Pk);
      for var I := 0 to 149 do
        EscribeCrudo(Pk + '\' + Format('a%.3d.bin', [I]), Azar(40000));
      try
        Exige(Symlink(V + '\P.zip', Zip), 'el enlace simbolico');
        var AntesZ := Crudo(Zip);
        Visto := nil;
        Donde := V;
        Fin := Suceso;
        var Hilo := EnHilo(procedure
begin
  Vigila;
end);
        Hilo.Start;
        R := Srv_.Call('delphi_package', ['dir', Pk, 'outfile', J + '\P.zip'], 300);
        Fin.Pon;
        Hilo.Espera;
        Check('W4 delphi_package con outfile por una union afuera con un enlace de vuelta: la negativa de colocar ANTES ' +
            'de empaquetar (GUARD-001 de la carpeta), el zip de la raiz igual y NADA en la victima en ningun momento ' +
            '(ROJA contra la 1.32.0 de antes: su intermedio nacia en ella)', Rechazado(R) and
          (Abre(R, SR_JAIL_LINK_FMT) or Abre(R, SR_SUSTITUCION_CARPETA_REAL_FMT)) and (Crudo(Zip) = AntesZ) and
          (Menos(Visto, ['P.zip', 'U.pas']) = nil) and Iguales(Nombres(V), ['P.zip', 'U.pas']),
          Dice([Copy(R, 1, 200), Junta(Ordena(Visto))]));
      finally
        if EstaElNombre(V + '\P.zip') then
        begin
          // el enlace, no lo de detras
          Borra(V + '\P.zip');
        end;
      end;
      Borra(J);
    end
    else if not HayEnlace then
      Writeln('NOTA W1 (P4-a) no se mide: esta cuenta no puede crear un enlace de FICHERO (privilegio o modo ' +
          'desarrollador); el caso lo cierra Lsp.Guard.SustitucionDenegada con RutaDelEnlace')
    else
      Check('W1 la union de la prueba se planta', False, J);
    for var F in [V + '\U.pas'] do
    begin
      if EstaElNombre(F) then
      begin
        // el enlace, no lo de detras
        Borra(F);
      end;
    end;
    // W2 (revisor 4.8 de la 1.18.0, M2): borrar y mover QUITAN una entrada de su carpeta. La forma de W1 - la carpeta j es una
    // union a la victima con un ENLACE DE FICHERO de vuelta a la raiz -: la ruta real del fichero esta dentro y pasaba, y
    // delete, move y el delete de un changeset quitaban el enlace de la carpeta de FUERA. Ahora GUARD-038 y la victima sigue
    // con su enlace. Sin el privilegio de crear el enlace, no se mide (NOTA)
    var E := Real_ + '\E.txt';
    EscribeDos(E, 'dentro');
    var Ve := V + '\E.txt';
    try
      Exige(Symlink(Ve, E), 'el enlace simbolico');
      HayE := True;
    except
      HayE := False;
    end;
    if HayE and Junction(J, V) then
    begin
      var Por := J + '\E.txt';
      R1 := Srv_.Call('delphi_delete', ['path', Por]);
      R2 := Srv_.Call('delphi_move', ['path', Por, 'dest', RaizSRV + '\movido.txt']);
      var Cid := IdDeChangeset(Srv_.Call('delphi_changeset', ['command', 'begin']));
      var Rs := Srv_.Call('delphi_changeset', ['command', 'stage', 'id', Cid, 'kind', 'delete', 'path', Por]);
      Check('W2 delete, move y el delete de un changeset por una union afuera con un enlace de vuelta: GUARD-038 y la ' +
          'victima sigue con su enlace', Todos([R1, R2, Rs], function(const X: string): Boolean
begin
  Result := Es(X, SR_ENTRADA_CARPETA_REAL_FMT);
end) and EsEnlace(Ve) and Existe(E), Dice([Copy(R1, 1, 200), Copy(R2, 1, 200), Copy(Rs, 1, 200)]));
      Borra(J);
    end
    else if not HayE then
      Writeln('NOTA W2 (M2 de 4.8) no se mide: esta cuenta no puede crear un enlace de FICHERO (privilegio o modo ' +
          'desarrollador); lo cierra Lsp.Guard.EntradaDenegada con RutaDelEnlace')
    else
      Check('W2 la union de la prueba se planta', False, J);
    if EstaElNombre(Ve) then
    begin
      // el enlace, no lo de detras
      Borra(Ve);
    end;
    // W2c (A1 del revisor del paisaje de la 1.35, MEDIDO tambien en la 1.34.0): la forma de W2 con un enlace de CARPETA de
    // vuelta (una union: sin privilegio) y la ruta con BARRA FINAL. RutaDelEnlace tomaba la carpeta de 'j\L\' como 'j\L' y
    // juzgaba el DESTINO de L (dentro): delphi_move sacaba L de la victima
    var W := RaizSRV + '\W';
    CreaCarpeta(W);
    EscribeDos(W + '\w.txt', 'dentro');
    var Vl := V + '\L';
    var Movido := RaizSRV + '\movido-l';
    if Junction(Vl, W) and Junction(J, V) then
    begin
      R1 := Srv_.Call('delphi_move', ['path', J + '\L' + '\', 'dest', Movido]);
      R2 := Srv_.Call('delphi_delete', ['path', J + '\L' + '\']);
      var R3 := Srv_.Call('delphi_move', ['path', J + '\L', 'dest', Movido]);
      Check('W2c move y delete de una union de vuelta por una union afuera, con BARRA FINAL: negados y la victima sigue ' +
          'con su union (ROJA contra 78a0b9d2 y la 1.34.0: el move la sacaba); sin la barra, GUARD-038 (control)',
        Es(R1, SR_ENTRADA_CARPETA_REAL_FMT) and Rechazado(R2) and Es(R3, SR_ENTRADA_CARPETA_REAL_FMT) and EstaElNombre(Vl) and
        not EstaElNombre(Movido) and Existe(W + '\w.txt'), Dice([Copy(R1, 1, 200), Copy(R2, 1, 200), Copy(R3, 1, 200)]));
      Borra(J);
    end
    else
      Check('W2c las uniones de la prueba se plantan', False, Dice([Vl, J]));
    for var P in [Movido, Vl] do
    begin
      if EstaElNombre(P) then
      begin
        // la union, no lo de detras
        QuitaCarpeta(P);
      end;
    end;
    // el control: la misma escritura sin la union
    Borra(UnionR);
    R := Srv_.Call('delphi_report', ['message', 'sin union: acentuación', 'kind', 'bug', 'title', 'control', 'agent', AGENTE]);
    var Escritos: TArray<string>;
    if TDirectory.Exists(UnionR) then
      Escritos := Cada(Nombres(UnionR), function(FLeido: string): string
begin
  Result := UnionR + '\' + FLeido;
end)
    else
      Escritos := nil;
    var Cuerpo: string;
    if Length(Escritos) = 1 then
      Cuerpo := Crudo(Escritos[0])
    else
      Cuerpo := '';
    Check('R2 sin la union, el informe se escribe entero en UTF-8 con BOM', (Length(Escritos) = 1) and
      Cuerpo.StartsWith('ï»¿') and SinMarca(DeUtf8(Cuerpo)).Contains('acentuación'), Dice([Copy(R, 1, 200), Junta(Escritos)]));
  finally
    Cierra(Srv_);
    // las uniones como uniones: lo de detras no se toca
    Borra(UnionR);
    Borra(UnionD);
    Recoge;
  end;
  // W2: ...y una RAIZ declarada por una union (decision del operador, como mover la cache a otro disco) se sigue escribiendo:
  // la pregunta de P4-a compara la ruta REAL de la carpeta con la ruta real de cada raiz. Su primera version la pasaba por la
  // puerta de TEXTO, que la compara con la raiz DECLARADA, y negaba todo (GUARD-002, medido el 10-oct-2026 con la sonda: crear
  // y editar). El crear, que este entorno deja hacer por una union (P3-L4), es el que la mide
  var Base2 := OtraCarpeta('puerta-escribir-raiz-union');
  var T2 := Base2 + '\destino';
  var J2 := Base2 + '\raiz-union';
  CreaCarpeta(T2);
  Check('W2 la union de la raiz se planta', Junction(J2, T2), J2);
  var Srv2: TCliente := Arranca(['DELPHI_MCP_ROOTS=' + J2], 120, '', CopiaExe(Base2 + '\srv', []),
    'puerta-escribir-raiz-union');
  try
    var R := Srv2.Call('delphi_textedit', ['path', J2 + '\nota.txt', 'create', True, 'content', 'hola']);
    Check('W2 en una raiz declarada por una union se crea un fichero (no GUARD-002)', not Fallo(R) and
      Existe(T2 + '\nota.txt'), Copy(R, 1, 300));
  finally
    Cierra(Srv2);
    if TDirectory.Exists(J2) then
    begin
      // la union como union
      QuitaCarpeta(J2);
    end;
  end;
end;

initialization
  Apunta('puerta_escribir', 'puerta de escribir', TPuertaEscribir);

end.
