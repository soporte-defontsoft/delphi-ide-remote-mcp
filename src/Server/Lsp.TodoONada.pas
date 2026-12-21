unit Lsp.TodoONada;

{ TODO O NADA: la foto de los ficheros que una operacion va a tocar
  (TFotoDeFicheros) y el envoltorio que la deshace si algo falla a medias
  (FicherosTodoONada): lo que devuelve los bytes, los atributos, las
  carpetas recien creadas y lo que no existia. La usan las tandas de
  ediciones, el changeset, los cambios de proyecto y el disenador.

  Sale de Lsp.Guard el 8-oct-2026 (la 1.18.0, la version de la limpieza),
  movida sin cambiar una linea. Va ENCIMA de la jaula: para deshacer
  pregunta a las puertas de escritura (EscrituraDenegada) y usa los
  escritores de Lsp.Guard y, para devolver unos bytes, el atomico de la
  jaula (Lsp.Puertas.EscribeBytes); nada de Lsp.Guard la usa a ella. }

interface

type
  { LA FOTO de unos ficheros ANTES de tocarlos, y su vuelta atras: el "todo
    o nada" de la tanda de edits, del commit de un changeset y de
    add-platform con sdk/perfil. Estaba escrita tres veces, solo una se
    protegia de una excepcion y ninguna de un deshacer que fallara (un
    fichero que otro proceso tiene abierto: el deshacer lanzaba y el
    changeset se quedaba colgado). Revision 27-sep-2026. }
  TFotoDeFicheros = record
  private
    FRutas: TArray<string>;
    FExistian: TArray<Boolean>;
    FBytes: TArray<TArray<Byte>>;
    // lo que dejo la operacion en cada ruta (Anota): lo UNICO que el deshacer
    // puede dar por suyo
    FAnotado: TArray<Boolean>;
    FExisteNuestro: TArray<Boolean>;
    FNuestros: TArray<TArray<Byte>>;
    // la huella de la foto (Lsp.ShaCache.DiskStamp, la de un enlace la SUYA): se
    // lee aunque otro proceso tenga el fichero abierto sin compartir, y dice si
    // cambio cuando los bytes no se pueden leer
    FSello: TArray<string>;
    // de una ruta que no existia: la primera carpeta que SI existia por
    // encima (lo que la operacion cree debajo, el deshacer lo quita si vacio)
    FAncestro: TArray<string>;
    // otro la cambio ENTRE dos pasos de la operacion (Vigila): el deshacer no
    // la toca, porque lleva trabajo ajeno mezclado
    FAjeno: TArray<Boolean>;
    // sus atributos en la foto: el deshacer devuelve el +R (un fichero
    // reescrito o que vuelve de un move lo perdia; decima revision)
    FAtrib: TArray<Cardinal>;
    // la ultima escritura de la llamada al tomarla (Lsp.Puertas.UltimaEscrituraDeLaLlamada):
    // el deshacer solo da por suyo lo que los escritores apuntaron DESPUES; -1 fuera de
    // una llamada (nadie apunta: el deshacer devuelve lo distinto, como antes)
    FDesde: Int64;
    // lo que el ultimo Restaura dejo como lo dejo otro: rutas que la operacion NUNCA escribio (una
    // fila por ruta, como las de SYS-018); su nota la pone Deshaz
    FDejados: string;
  public
    { Lee los bytes de cada ruta (la que no existe se apunta como tal). }
    procedure Toma(const ARutas: array of string);
    { Apunta como esta AHORA una ruta de la foto: lo que la operacion acaba de
      dejar en ella. Se llama tras cada paso hecho. Nunca lanza: si no puede
      leerla, la ruta queda sin apuntar (el deshacer la trata como siempre).
      Lo que hay y la llamada no dejo -distinto de lo ultimo que se sabia, sin
      que sus escritores lo apuntaran- es AJENO, como lo ve Vigila: la regla
      del deshacer (E01 de la auditoria diferencial de la 1.36.1). }
    procedure Anota(const ARuta: string);
    { Antes de cada paso: si el disco ya no es lo ultimo que se sabe de la
      ruta (la foto, o lo que dejo el paso anterior), otro la cambio entre
      medias - otro proceso, que el cerrojo solo ordena a los de este - y el
      paso siguiente lo absorberia como propio. Se marca y el deshacer la deja
      y lo dice (quinta revision: 15 de 15 veces se perdia). Nunca lanza.
      True si la ruta lleva trabajo ajeno: quien llama se PARA antes de
      escribirla (F10 de la auditoria externa de la 1.35). }
    function Vigila(const ARuta: string): Boolean;
    { Deja cada fichero como estaba en la foto, por la puerta de escritura:
      solo los que CAMBIARON, y el que no existia, fuera. Lo que otro cambio
      DESPUES de que la operacion lo escribiera (el disco ya no tiene lo
      apuntado) no se toca: se dice. Y lo que cambio sin que la operacion lo
      escribiera (sus escritores no lo apuntaron en la llamada: un paso que no
      llego a empezar, el IDE guardando) tampoco: es de otro, y se dice
      (F09 de la auditoria externa de la 1.35). Nunca lanza: lo que no volvio lo
      devuelve, uno por linea con su porque ('' = todo volvio). Perder una
      edicion ajena con OK es peor que un deshacer incompleto que lo dice
      (David, 27-sep-2026). Lo que la operacion NUNCA escribio (sus escritores no
      lo apuntaron tras la foto) y otro cambio no es un "no volvio": no queda nada
      suyo; va a Dejados (P3 del revisor de la 1.36.1). }
    function Restaura: string;
    { Deshace (Restaura) y compone lo que se contesta: lo de la operacion que no volvio manda
      (SYS-018 con su lista y ACausa); si todo volvio, ASiVuelve. Detras, en los dos casos, la
      nota de lo que se dejo como lo dejo otro (SN_FOTO_DEJADOS_FMT): ahi no queda nada de la
      operacion, asi que no es un deshacer incompleto y el agente solo tiene que releerlo (P3;
      el auditor de la 1.36.2: nombrar la ruta y decir que se dejo intacto). AVolvio: si todo lo
      de la operacion volvio. Se componia a mano en once sitios. }
    function Deshaz(const ASiVuelve, ACausa: string; out AVolvio: Boolean): string; overload;
    function Deshaz(const ASiVuelve, ACausa: string): string; overload;
    { Las filas de lo que el ultimo Restaura dejo como lo dejo otro (la nota de Deshaz). }
    function Dejados: string;
    function Cuantos: Integer;
    { Cuantas rutas de la foto son HOY distintas de como estaban (existir
      o no, o sus bytes). Una que no se puede leer cuenta como distinta.
      Para decir UNCHANGED cuando una operacion no cambio nada. }
    function Cambiados: Integer;
    { Si ARuta, una de la foto, es HOY distinta de como estaba (la misma
      pregunta que cuenta Cambiados); False si no es de la foto. Para juzgar
      solo lo que una operacion escribio (W2 del revisor de cierre de la
      1.18.2: un paso sin cambios hacia juzgar el form de una unidad que el
      lote no toco). }
    function Cambio(const ARuta: string): Boolean;
    { Los bytes de ARuta en la foto: nil si no existia o no es de la foto.
      Con ellos se juzga lo que una operacion TRAE a un form (la nota de los
      StyleLookup del changeset, V143 de la 1.23.1). }
    function Antes(const ARuta: string): TArray<Byte>;
    { ...y si ARuta existia en la foto (False si no es de ella). Con Antes, lo que el
      commit de un changeset compara con las huellas del preview: los MISMOS bytes que
      devolvera el deshacer (D03 de la auditoria diferencial de la 1.36.0). }
    function Existia(const ARuta: string): Boolean;
  private
    function CambioEn(I: Integer): Boolean;
    // el indice de ARuta en la foto (la primera vez), -1 si no es de ella
    function IndiceDe(const ARuta: string): Integer;
    // si la ruta I (hoy AExiste, con AAhora) ya no es lo ultimo que se sabe de ella: lo que
    // dejo el paso anterior (Anota), o la foto. La pregunta de Vigila, Anota y Restaura
    function DistintaDeLoSabido(I: Integer; AExiste: Boolean; const AAhora: TArray<Byte>): Boolean;
  end;

type
  { Lo que se hace bajo FicherosTodoONada: un exito, o un fallo (EsFallo). }
  TAccionTodoONada = reference to function: string;

{ Una operacion sobre varios ficheros TODO O NADA: la foto de ARutas antes,
  y si AAccion lanza o devuelve un fallo, cada fichero vuelve como estaba (lo
  que no pudo volver se dice, con el motivo del fallo). Estaba escrita en
  ProyectoTodoONada para el .dpr y el .dproj; el form y su unidad de
  delphi_designer insert/delete eran la segunda copia (1.17.0). }
function FicherosTodoONada(const ARutas: array of string;
  const AAccion: TAccionTodoONada): string;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  Lsp.Texts,
  Lsp.Codificacion,     // BytesIguales, el comparador
  Lsp.Puertas,          // EscribeBytes: el escritor atomico de la jaula, para devolver
  Lsp.Guard,            // las puertas de escritura y los escritores que deshacen
  Lsp.Rutas,            // IndiceDeRuta: donde esta una ruta en la foto
  Lsp.ShaCache;         // DiskStamp: la huella de la foto, la de todos

procedure TFotoDeFicheros.Toma(const ARutas: array of string);
var
  I: Integer;
begin
  SetLength(FRutas, Length(ARutas));
  SetLength(FExistian, Length(ARutas));
  SetLength(FBytes, Length(ARutas));
  SetLength(FAnotado, Length(ARutas));
  SetLength(FExisteNuestro, Length(ARutas));
  SetLength(FNuestros, Length(ARutas));
  SetLength(FSello, Length(ARutas));
  SetLength(FAncestro, Length(ARutas));
  SetLength(FAjeno, Length(ARutas));
  SetLength(FAtrib, Length(ARutas));
  FDesde := UltimaEscrituraDeLaLlamada;
  // una foto a medias no es una foto: si una ruta no se deja leer (otro
  // proceso la tiene sin compartir), la foto queda VACIA y se lanza. Con la
  // mitad tomada, el deshacer borraba lo que no llego a leer (FExistian en
  // falso) y vaciaba lo que leyo a medias (28-sep-2026)
  try
    for I := 0 to High(ARutas) do
    begin
      FRutas[I] := ARutas[I];
      FAnotado[I] := False;
      FAjeno[I] := False;
      FExistian[I] := TFile.Exists(ARutas[I]);
      FAtrib[I] := GetFileAttributes(PChar(ARutas[I]));
      if FExistian[I] then
      begin
        // el sello ANTES de los bytes: con uno de despues, un guardado entre los dos pasaria por lo
        // conocido y el escritor lo pisaria; asi, a lo sumo, se para sin escribir (SYS-047; revisor del
        // paisaje del punto 1 de la 1.37)
        FSello[I] := DiskStamp(ARutas[I], ehSuyo);
        FBytes[I] := TFile.ReadAllBytes(ARutas[I]);
      end
      else
      begin
        FBytes[I] := nil;
        FSello[I] := STAMP_GONE; // (el sello de lo que no esta: que no esta)
        FAncestro[I] := PrimerAncestroQueExiste(ExtractFileDir(ARutas[I]));
      end;
      // ...y su sello es lo primero que la llamada sabe de la ruta, si no sabia nada: la referencia
      // del escritor (Lsp.Puertas.CambioDesdeLoConocido). Una relectura del paso no la cambia: un
      // guardado ajeno tras la foto no pasa por propio (H1 del revisor de la 1.36.2)
      ApuntaSabidoEnLaLlamada(ARutas[I], FSello[I]);
    end;
  except
    SetLength(FRutas, 0);
    raise;
  end;
end;

procedure TFotoDeFicheros.Anota(const ARuta: string);
var
  I: Integer;
  Existe, Distinta: Boolean;
  Ahora: TArray<Byte>;
begin
  for I := 0 to High(FRutas) do
    if SameFileName(FRutas[I], ARuta) then
    try
      Existe := TFile.Exists(FRutas[I]);
      Ahora := nil;
      if Existe then
        Ahora := TFile.ReadAllBytes(FRutas[I]);
      // contra lo que se sabia ANTES de este paso: la foto, o lo que dejo el anterior
      Distinta := DistintaDeLoSabido(I, Existe, Ahora);
      FExisteNuestro[I] := Existe;
      FNuestros[I] := Ahora;
      FAnotado[I] := True;
      // lo releido tiene que ser lo que el paso ESCRIBIO (lo que apuntaron los escritores de la
      // llamada, Lsp.Puertas.LoDejadoPorLaLlamada): un guardado de otro entre esa escritura y
      // esta lectura pasaba por nuestro, el paso siguiente escribia encima y el deshacer se lo
      // llevaba contestando "ALL the files are back" - o el commit acababa con la mezcla y sin
      // decirlo (control de D02 de la auditoria diferencial de la 1.36.0: dos pasos sobre la
      // misma ruta, medido). Otro la cambio: ajena, como la ve Vigila
      case LoDejadoPorLaLlamada(FRutas[I], FDesde, Existe, Ahora) of
        ldOtroLoCambio:
          FAjeno[I] := True;
        // ...y lo que CAMBIO sin que la llamada lo escribiera, tambien (la regla del deshacer,
        // Restaura): el destino de un move que otro guardo tras el renombre, sin apuntar como
        // traido, era la base del paso siguiente - un delete lo mandaba a la papelera y, si el
        // lote se deshacia, la copia se purgaba contestando "ALL the files are back"; un edit lo
        // mezclaba con COMMIT COMPLETE (E01 de la auditoria diferencial de la 1.36.1, medido). Su
        // gemelo en delphi_edit: una entrada de tanda que no cambia nada, o un insert=metodo que
        // la clase ya declaraba, anotan sin haber escrito, y lo que otro guardo en ese momento
        // se deshacia o se mezclaba igual (test_carreras_edit_1362, medido). Lo que el paso no
        // toco y sigue como se sabia no es de nadie mas
        ldNoLoToco:
          if Distinta then
            FAjeno[I] := True;
      end;
    except
      // sin apuntar: el deshacer la trata como siempre
      FAnotado[I] := False;
    end;
end;

function TFotoDeFicheros.Vigila(const ARuta: string): Boolean;
var
  I: Integer;
  Existe: Boolean;
  Ahora: TArray<Byte>;
begin
  // True si la ruta lleva ya trabajo ajeno (de ahora o de antes): quien llama se PARA antes de
  // escribirla (F10 de la auditoria externa de la 1.35, SR_CAMBIADO_DURANTE_LA_ESCRITURA_FMT)
  Result := False;
  for I := 0 to High(FRutas) do
    if SameFileName(FRutas[I], ARuta) and not FAjeno[I] then
    try
      Existe := TFile.Exists(FRutas[I]);
      Ahora := nil;
      if Existe then
        Ahora := TFile.ReadAllBytes(FRutas[I]);
      FAjeno[I] := DistintaDeLoSabido(I, Existe, Ahora);
    except
      // no se puede leer: el paso fallara o no; el deshacer lo mirara
    end;
  for I := 0 to High(FRutas) do
    if SameFileName(FRutas[I], ARuta) and FAjeno[I] then
      Result := True;
end;

function TFotoDeFicheros.DistintaDeLoSabido(I: Integer; AExiste: Boolean;
  const AAhora: TArray<Byte>): Boolean;
var
  Esperado: Boolean;
  Sabido: TArray<Byte>;
begin
  // lo ultimo que se sabe de ella: lo que dejo el paso anterior, o la foto
  if FAnotado[I] then
  begin
    Esperado := FExisteNuestro[I];
    Sabido := FNuestros[I];
  end
  else
  begin
    Esperado := FExistian[I];
    Sabido := FBytes[I];
  end;
  Result := (AExiste <> Esperado) or (AExiste and not BytesIguales(AAhora, Sabido));
end;

function TFotoDeFicheros.Restaura: string;

  function Iguales(const A, B: TArray<Byte>): Boolean;
  begin
    Result := BytesIguales(A, B);
  end;

var
  I: Integer;
  NoVolvio: Boolean;

  { Las carpetas que la operacion creo por encima de una ruta que no existia
    (un create en a\b\c.txt): se quitaban el fichero y quedaban a y b vacias.
    RemoveDir solo quita una carpeta VACIA; por la puerta de escritura. }
  procedure QuitaCarpetasNuevas(AIx: Integer);
  begin
    QuitaCarpetasCreadas(ExtractFileDir(FRutas[AIx]), FAncestro[AIx]);
  end;

  function MismaHuella(AIx: Integer): Boolean;
  begin
    Result := HasStamp(FSello[AIx]) and (DiskStamp(FRutas[AIx], ehSuyo) = FSello[AIx]);
  end;

  { UNA ruta de la foto: '' si esta como en la foto (o volvio); si no, el
    motivo, y ADejado si la operacion nunca la escribio (no es un "no volvio").
    Lo que no existia se borra, salvo si algo no volvio (NoVolvio). }
  function Devuelve(AIx: Integer; out ADejado: Boolean): string;
  var
    Ahora: TArray<Byte>;
    Existe: Boolean;
    Veto, Ilegible: string;
  begin
    Result := '';
    ADejado := False;
    Existe := TFile.Exists(FRutas[AIx]);
    Ahora := nil;
    Ilegible := '';
    if Existe then
      try
        Ahora := TFile.ReadAllBytes(FRutas[AIx]);
      except
        on E: Exception do
          Ilegible := E.Message;
      end;
    // No se puede LEER (otro proceso lo tiene sin compartir): si su tamano
    // y su fecha son los de la foto, no cambio y no hay nada que devolver.
    // Se contaba como "no volvio" un fichero intacto (verificacion de la
    // tercera ronda, medido: 38 de 44). Si cambio, ni se comprueba ni se
    // escribe: se dice.
    if Ilegible <> '' then
    begin
      if not (FExistian[AIx] and MismaHuella(AIx)) then
        Result := Ilegible;
      Exit;
    end;
    // lo que no cambio no se toca: un fichero que otro proceso tiene
    // abierto y nadie modifico no hace fallar el deshacer
    if (Existe = FExistian[AIx]) and (not Existe or Iguales(Ahora, FBytes[AIx])) then
    begin
      if not FExistian[AIx] then
        QuitaCarpetasNuevas(AIx);
      Exit;
    end;
    // lo que la operacion NUNCA escribio (sus escritores no lo apuntaron tras la foto: un paso que no
    // llego a empezar, el que paro antes de pisar lo de otro, el IDE guardando) y otro cambio: se deja
    // y se dice, pero no es un "no volvio" - no queda nada de la operacion en el (P3 del revisor de la
    // 1.36.1: SYS-018 solo con una restauracion de verdad incompleta). Fuera de una llamada nadie
    // apunta: como antes (sigue abajo)
    var Lo := LoDejadoPorLaLlamada(FRutas[AIx], FDesde, Existe, Ahora);
    if Lo = ldNoLoToco then
    begin
      ADejado := True;
      Exit(MsgText(SF_FOTO_NO_LO_ESCRIBIO));
    end;
    // deshacer tambien escribe: por la misma puerta. Un camino que dejo de
    // ser escribible no se restaura por el, y se DICE (se saltaba callado)
    Veto := EscrituraDenegada(FRutas[AIx]);
    if Veto <> '' then
      Exit(Veto);
    // otro la cambio ENTRE dos pasos: lleva su trabajo mezclado con el de
    // la operacion, y deshacer se lo llevaria (Vigila)
    if FAjeno[AIx] then
      Exit(MsgText(SF_FOTO_CAMBIADO_DURANTE));
    // lo que hay NO es lo que dejo la operacion: alguien lo cambio despues
    // (otro proceso, el IDE guardando). Se queda como esta y se dice; el
    // deshacer borraba o pisaba su trabajo contestando "todo volvio"
    // (verificacion de la tercera revision, 27-sep-2026, medido)
    if FAnotado[AIx] and DistintaDeLoSabido(AIx, Existe, Ahora) then
      Exit(MsgText(SF_FOTO_CAMBIADO_POR_OTRO));
    // ...y por suyo, SOLO lo que los escritores de la llamada apuntaron despues de la foto
    // y sigue como lo dejaron (Lsp.Puertas.LoDejadoPorLaLlamada). Lo distinto que la
    // operacion no escribio - el fichero de un paso que no llego a empezar, el del paso
    // que fallo porque otro proceso lo tenia, el IDE guardando - es trabajo ajeno: se
    // devolvia a la foto y se perdia sin copia contestando "todo volvio" (F09 de la
    // auditoria externa de la 1.35, GPT Astra 6.3; medido en produccion). Anota y Vigila
    // siguen como segunda barrera. Fuera de una llamada nadie apunta: como antes
    // (ldNoLoToco ya salio arriba, como dejada)
    if Lo = ldOtroLoCambio then
      Exit(MsgText(SF_FOTO_CAMBIADO_POR_OTRO));
    // lo que la operacion dejo puede traer el +R de un original (un move,
    // una copia): se quita para borrarlo o reescribirlo, y el fichero
    // vuelve con el atributo de la foto (decima revision)
    if not FExistian[AIx] then
    begin
      // lo CREADO no se borra si algo que debia volver no volvio: puede ser la
      // UNICA copia - el destino de un move cuyo origen no se pudo devolver
      // (revisor de la noche, A-1: se borraba sin papelera y el contenido
      // solo quedaba en memoria)
      if NoVolvio then
        Exit(MsgText(SF_FOTO_LO_CREADO_SE_QUEDA));
      BorraLoNuestro(FRutas[AIx]);
      // el deshacer tambien es la llamada: una foto de fuera (un renombrado alrededor de
      // un changeset) lo ve como lo dejo ESTE, no como trabajo ajeno (invariante 3 de la
      // auditoria externa de la 1.35)
      ApuntaQuitadoEnLaLlamada(FRutas[AIx]);
      QuitaCarpetasNuevas(AIx);
      Exit;
    end;
    // una ruta tan larga que no cabe con su temporal (GUARD-028: anade 27
    // caracteres) se restaura con una escritura DIRECTA: la operacion ya se
    // llevo el original y no devolverlo es peor (revisor de la noche, A-1 y
    // M-1); la puerta ya la aprobo arriba (Veto). Pero un ENLACE DURO no se
    // escribe en sitio: los bytes cambiarian bajo TODOS sus nombres y uno puede
    // estar fuera de la jaula (GUARD-043, el escritor atomico de abajo rompe el
    // enlace con su renombre, pero la directa no); se dice y no se toca -ni el
    // +R, por eso ANTES de QuitaSoloLectura-. Segunda barrera: el escritor que
    // acorta (AtomicWrite) ya niega la ruta larga (GUARD-028), asi que la unica
    // escritura directa de una larga es esta.
    var Larga := RutaLargaDenegada(FRutas[AIx]) <> '';
    if Larga then
    begin
      var Dura := EscrituraEnElFicheroDenegada(FRutas[AIx]);
      if Dura <> '' then
        Exit(Dura);
    end;
    QuitaSoloLectura(FRutas[AIx]);
    try
      // entero o nada, por EL escritor de la jaula (el temporal al lado y el
      // renombre, con su puerta y su cerrojo): WriteAllBytes truncaba y
      // escribia encima, y un fallo a medias (disco lleno, otro proceso)
      // dejaba a medias justo el fichero que se queria devolver (P4 de la
      // 1.18.0). La larga, directa (ya aprobada arriba y sin enlace duro)
      if Larga then
      begin
        TFile.WriteAllBytes(FRutas[AIx], FBytes[AIx]);
        ApuntaEscritoEnLaLlamada(FRutas[AIx], FBytes[AIx]); // el otro, EscribeBytes, lo apunta el
      end
      else
        EscribeBytes(FRutas[AIx], FBytes[AIx], ltJaula);
    finally
      // el +R de la foto vuelve tambien si la escritura fallo (B-10), por la inversa de
      // QuitaSoloLectura y con sus reglas: ni un enlace ni un enlace duro (J6 de la 1.34)
      if (FAtrib[AIx] <> INVALID_FILE_ATTRIBUTES) and ((FAtrib[AIx] and FILE_ATTRIBUTE_READONLY) <> 0) then
        PonSoloLectura(FRutas[AIx]);
    end;
  end;

begin
  Result := '';
  FDejados := '';
  NoVolvio := False;
  // primero lo que EXISTIA (se devuelve), despues lo que la operacion creo (se
  // borra): asi, si algo no volvio, lo creado se queda (A-1)
  for var Pasada := 0 to 1 do
    for I := 0 to High(FRutas) do
    begin
      if FExistian[I] <> (Pasada = 0) then
        Continue;
      var Motivo := '';
      var Dejado := False;
      try
        Motivo := Devuelve(I, Dejado);
      except
        on E: Exception do
          Motivo := E.Message;
      end;
      if (Motivo <> '') and Dejado then
        AnadeLineaDeRuta(FDejados, FRutas[I], Motivo)
      else if Motivo <> '' then
      begin
        AnadeLineaDeRuta(Result, FRutas[I], Motivo);
        if Pasada = 0 then
          NoVolvio := True;
      end;
    end;
end;

function TFotoDeFicheros.Deshaz(const ASiVuelve, ACausa: string; out AVolvio: Boolean): string;
begin
  var NoVolvio := Restaura;
  AVolvio := NoVolvio = '';
  if AVolvio then
    Result := ASiVuelve
  else
    Result := MsgFmt(SR_FOTO_NO_VOLVIO_FMT, [NoVolvio, ACausa]);
  if FDejados <> '' then
    Result := Result + #10 + MsgFmt(SN_FOTO_DEJADOS_FMT, [FDejados]);
end;

function TFotoDeFicheros.Deshaz(const ASiVuelve, ACausa: string): string;
var
  Volvio: Boolean;
begin
  Result := Deshaz(ASiVuelve, ACausa, Volvio);
end;

function TFotoDeFicheros.Dejados: string;
begin
  Result := FDejados;
end;

function TFotoDeFicheros.Cuantos: Integer;
begin
  Result := Length(FRutas);
end;

function TFotoDeFicheros.CambioEn(I: Integer): Boolean;
begin
  if FExistian[I] <> TFile.Exists(FRutas[I]) then
    Exit(True);
  if not FExistian[I] then
    Exit(False);
  try
    Result := not BytesIguales(TFile.ReadAllBytes(FRutas[I]), FBytes[I]);
  except
    Result := True; // no se puede leer: no se da por igual
  end;
end;

function TFotoDeFicheros.Cambiados: Integer;
begin
  Result := 0;
  for var I := 0 to High(FRutas) do
    if CambioEn(I) then
      Inc(Result);
end;

function TFotoDeFicheros.IndiceDe(const ARuta: string): Integer;
begin
  // por EL elector de una ruta en una lista (Lsp.Rutas; A10 de la 1.35)
  Result := IndiceDeRuta(ARuta, FRutas);
end;

function TFotoDeFicheros.Cambio(const ARuta: string): Boolean;
begin
  var I := IndiceDe(ARuta);
  Result := (I >= 0) and CambioEn(I);
end;

function TFotoDeFicheros.Antes(const ARuta: string): TArray<Byte>;
begin
  var I := IndiceDe(ARuta);
  if I < 0 then
    Exit(nil);
  Result := FBytes[I];
end;

function TFotoDeFicheros.Existia(const ARuta: string): Boolean;
begin
  var I := IndiceDe(ARuta);
  Result := (I >= 0) and FExistian[I];
end;

function FicherosTodoONada(const ARutas: array of string;
  const AAccion: TAccionTodoONada): string;
var
  Foto: TFotoDeFicheros;
begin
  Foto.Toma(ARutas);
  try
    Result := AAccion();
  except
    on E: Exception do
    begin
      // la excepcion sigue tal cual si todo volvio y nada se dejo de otro; si no, lo que diga Deshaz
      var Dicho := Foto.Deshaz(E.Message, MsgExcepcion(E.ClassName, E.Message));
      if Dicho <> E.Message then
        raise Exception.Create(Dicho);
      raise;
    end;
  end;
  if EsFallo(Result) then
    Result := Foto.Deshaz(Result, Result);
end;

end.