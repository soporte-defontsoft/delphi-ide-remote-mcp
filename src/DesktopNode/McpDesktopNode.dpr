program McpDesktopNode;

{$APPTYPE CONSOLE}

{ UN NODO, DOS ESCRITORIOS. El mismo programa y las MISMAS ordenes sirven en
  Linux y en Windows; lo que cambia es con quien habla por debajo:
    Linux   -> portal XDG + libei + X11, cargados en caliente ([Mld.DBus],
               [Mld.Eis], [Mld.X11]). Hoy GNOME.
    Windows -> GDI y SendInput, que ya vienen con el sistema ([Mld.Win]).
  El escritor de PNG y el contrato de salida (CAPTURE=<ruta>) son comunes. }

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  System.Types,
  System.Classes,
  Mld.Textos in 'Mld.Textos.pas', // EL catalogo de mensajes del nodo
  Lsp.Png in '..\Server\Lsp.Png.pas', // LA cabecera de un PNG: la del servidor, la misma
  Lsp.TextoDelNodo in '..\Server\Lsp.TextoDelNodo.pas', // el texto que manda el servidor: su inversa
  Lsp.Pascal in '..\Server\Lsp.Pascal.pas', // SinMayusculas: el pliegue de TituloCasa (raise, 1.30)
{$IFDEF MSWINDOWS}
  Winapi.Windows,
  Mld.Captura in 'Mld.Captura.pas',
  Mld.Win in 'Mld.Win.pas';
{$ELSE}
  Mld.Dyn in 'Mld.Dyn.pas',
  Mld.DBus in 'Mld.DBus.pas',
  Mld.Teclado in 'Mld.Teclado.pas',
  Mld.Eis in 'Mld.Eis.pas',
  Mld.X11 in 'Mld.X11.pas',
  Mld.Sesion in 'Mld.Sesion.pas';
{$ENDIF}

const
{$I NodeKey.inc}
{$I NodeProtocolo.inc}
{$I NodeMano.inc}
  // donde deja el nodo su captura, junto a el: la que el servidor se trae
  NOMBRE_DE_LA_CAPTURA = 'captura.png';

{ Los argumentos van DESPLAZADOS uno: el primero es la clave que prueba que
  llama el servidor MCP, y las ordenes empiezan detras. Todo el reparto de
  abajo habla por estas dos funciones y no se entera. }
function Arg(AIndice: Integer): string;
begin
  Result := ParamStr(AIndice + 1);
end;

function Args: Integer;
begin
  Result := ParamCount - 1;
  if Result < 0 then
    Result := 0;
end;

{ La orden pedida, como la comparan los dos repartos (se leia a mano en tres
  sitios: R15 de la 1.29.4). }
function OrdenPedida: string;
begin
  Result := LowerCase(Arg(1));
end;

{ El texto de una orden, de AInicio al final, espacios incluidos, como lo mando
  el servidor (TextoDelServidor: la comilla viaja codificada). Lo armaban a mano
  las cuatro ordenes que escriben (revisor del paisaje de la 1.26, C). }
function TextoDesde(AInicio: Integer): string;
begin
  Result := '';
  for var I := AInicio to Args do
    Result := Result + IfThen(Result = '', '', ' ') + Arg(I);
  Result := TextoDelServidor(Result);
end;

{ Si S son solo cifras (y alguna): un numero escrito como tal, sin signo ni prefijo }
function SoloCifras(const S: string): Boolean;
begin
  Result := S <> '';
  for var C in S do
    if not CharInSet(C, ['0'..'9']) then
      Exit(False);
end;

{ Las muescas de la orden de la rueda, en los dos escritorios: un entero con
  signo y sin prefijos (StrToIntDef acepta $ y x, R2 de la 1.29), distinto de
  0 y dentro del tope del protocolo. '' = valen; si no, el motivo. }
function MuescasDeLaRueda(const S: string; out AClics: Integer): string;
var
  Cifras: string;
begin
  AClics := 0;
  Cifras := S;
  if Cifras.StartsWith('-') then
    Cifras := Cifras.Substring(1);
  if SoloCifras(Cifras) and (Length(Cifras) <= 3) then
    AClics := StrToInt(S);
  if (AClics = 0) or (Abs(AClics) > NODO_RUEDA_MAX) then
    Result := MsgFmt(SF_NODE_RUEDA_FUERA_FMT, [NODO_RUEDA_MAX, NODO_RUEDA_MAX, S])
  else
    Result := '';
end;

{ El camino de la orden arrastra (NodeProtocolo.inc), en los dos escritorios: donde
  pulsa, los puntos por los que pasa y, al final, donde suelta; en AEspera, los ms que
  se queda quieto tras pulsar. }
function CaminoDeArrastra(out AEspera: Integer): TArray<TPoint>;

  function Punto(AIndice: Integer): TPoint;
  begin
    Result := Point(StrToIntDef(Arg(AIndice), -1), StrToIntDef(Arg(AIndice + 1), -1));
  end;

var
  I: Integer;
begin
  AEspera := StrToIntDef(Arg(6), 0);
  if AEspera <= 0 then
    AEspera := PAUSA_BOTON_ABAJO;
  Result := [Punto(2)];
  I := 7;
  while I < Args do
  begin
    Result := Result + [Punto(I)];
    Inc(I, 2);
  end;
  Result := Result + [Punto(4)];
end;

{ ...y lo que se dice de un arrastre hecho }
function ArrastreHecho(const ACamino: TArray<TPoint>; AEspera: Integer): string;
begin
  Result := '';
  if Length(ACamino) > 2 then
    Result := MsgFmt(SF_NODE_PASANDO_POR_FMT, [Length(ACamino) - 2]);
  Result := MsgFmt(SK_NODE_ARRASTRADO_FMT, [ACamino[0].X, ACamino[0].Y,
    ACamino[High(ACamino)].X, ACamino[High(ACamino)].Y, AEspera, Result]);
end;

{ El hover en los dos escritorios (D20 de la 1.29.3): lleva el puntero a
  (AX, AY) SIN pulsar, en cuatro movimientos entre el punto y su vecino y el
  ultimo en el punto, como una mano. Uno solo podia no bastar: el tooltip
  nativo de FMX en Windows mira el raton desde que se activa, y se activa al
  ver el raton encima (FMX.Controls.Win, TWindowsHint con TTF_SUBCLASS; por
  medir en vivo). AMueve es el Mover de cada escritorio. }
function PasaComoUnaMano(const AMueve: TFunc<Integer, Integer, Boolean>; AX, AY: Integer): Boolean;
var
  VX: Integer;
begin
  // el vecino, dentro de la captura
  if AX > 0 then
    VX := AX - 1
  else
    VX := AX + 1;
  Result := AMueve(VX, AY);
  for var I := 1 to 3 do
    if Result then
    begin
      Sleep(PAUSA_ENTRE_MOVIMIENTOS);
      if Odd(I) then
        Result := AMueve(AX, AY)
      else
        Result := AMueve(VX, AY);
    end;
end;

type
  { Una tecla por su NOMBRE en el escritorio de cada sistema: True y su codigo, o
    False y por que no ('' si no hay mas que decir) }
  TTeclaPorNombre = reference to function(const ANombre: string; out ACodigo: Cardinal;
    out AMotivo: string): Boolean;

{ Las teclas de la orden tecla (argumentos 2..), leidas IGUAL en los dos
  escritorios: cada reparto las leia a su modo y la misma tecla desconocida daba
  NODE-010 en Windows y NODE-011 en Linux (N1 de la 1.31). Cada una es el CODIGO
  del sistema en cifras (SoloCifras: sin signo ni prefijos; StrToIntDef acepta
  '0x1B', y Linux lo pulsaba como la evdev 27) o un NOMBRE, que resuelve
  APorNombre. Lo unico que es de cada sistema es una cifra SOLA, y lo dice
  ACifraSolaEsNombre: en Windows la tool manda la tecla por su nombre y '5' es la
  tecla 5 (Mld.Win.TeclaPorNombre); en Linux es el codigo evdev 5. ACodigoMax es
  lo que cabe en el codigo del sistema (en Windows un Word: 65536 se truncaba a
  0 y 65537 a 1, un boton del raton). '' = todas valen, en ACodigos; si no, la
  linea NODE-010 de la primera que no, y no se pulsa nada. }
function TeclasPedidas(const APorNombre: TTeclaPorNombre; ACifraSolaEsNombre: Boolean;
  ACodigoMax: Cardinal; out ACodigos: TArray<Cardinal>): string;
var
  Codigo: Cardinal;
  Motivo: string;
begin
  Result := '';
  ACodigos := nil;
  for var I := 2 to Args do
  begin
    var A := Arg(I);
    Codigo := 0;
    Motivo := '';
    // un numero que no cabe da 0, y 0 no es ninguna tecla
    if SoloCifras(A) and not (ACifraSolaEsNombre and (Length(A) = 1)) then
      Codigo := Cardinal(StrToIntDef(A, 0))
    else if not APorNombre(A, Codigo, Motivo) then
      Codigo := 0;
    if (Codigo = 0) or (Codigo > ACodigoMax) then
      Exit(MsgFmt(SR_NODE_NO_CONOZCO_TECLA_FMT, [A,
        IfThen(Motivo <> '', MsgFmt(SF_NODE_TECLA_MOTIVO_FMT, [Motivo]), '')]));
    ACodigos := ACodigos + [Codigo];
  end;
end;

{ El eco de una rueda que giro, el mismo en los dos escritorios }
function EcoDeLaRueda(AClics, AX, AY: Integer): string;
begin
  Result := MsgFmt(SK_NODE_RUEDA_FMT, [Abs(AClics),
    IfThen(AClics > 0, MsgText(SF_NODE_RUEDA_ABAJO), MsgText(SF_NODE_RUEDA_ARRIBA)), AX, AY]);
end;

{ El pestillo: sin la clave del servidor, el nodo no mira ni toca nada.
  Ver NodeKey.inc para lo que esto protege de verdad (y lo que no). }
function LlamaElServidor: Boolean;
begin
  Result := ParamStr(1) = NODE_KEY;
end;

{ La linea que el servidor lee como el motivo de un fallo
  (Lsp.RemoteRun.MotivoDelNodo): toda salida del nodo que no pudo, por aqui.
  Estaba a mano en cinco sitios y el sexto, NODE-028 (sin bus de sesion), se
  escribia sin la marca: el servidor contestaba DESK-018 "el nodo no dijo por
  que" (C13 de los revisores de la 1.19.0; V26 de la 1.23). Y si fue Windows
  quien dijo que no, su codigo detras (NODO_CODIGO_WIN): el servidor juzga por
  el y no por la frase, que sale en el idioma del destino (V85 de la 1.23.1). }
procedure NoPude(const AMotivo: string; ACodigo: Cardinal = 0);
begin
  // en UNA linea, la que el servidor lee tras NODO_NO_PUDE (R6 del revisor
  // del paisaje de la 1.29)
  Writeln('  ', NODO_NO_PUDE, ' ', TextoEnUnaLinea(AMotivo));
  if ACodigo <> 0 then
    Writeln('  ', NODO_CODIGO_WIN, ACodigo);
end;

{$IFDEF MSWINDOWS}
{ ------------------------------------------------------------- WINDOWS --- }
procedure EjecutarWindows;
var
  Escritorio: TEscritorioWin;
  Ruta, Orden, Frase: string;
  ObjX, ObjY: Integer;
  Hizo: Boolean;
  { la pantalla de ANTES del gesto, solo en memoria, y si salio por BitBlt: la de
    despues se compara con ella (W23 de la 1.35) }
  Antes: TArray<Byte>;
  AntesBien: Boolean;

  procedure Instantanea;
  var
    Lista: TArray<TVentanaWin>;
    V: TVentanaWin;
  begin
    if Escritorio.Capturar(Ruta) then
    begin
      Writeln(NODO_CAPTURA, Ruta);
      { El camino normal (BitBlt del escritorio) fallo y la captura salio por
        el de respaldo: se dice, porque le faltan el cursor y el fondo. }
      if Escritorio.Respaldo <> '' then
        Writeln(MsgFmt(SN_NODE_RESPALDO_FMT, [Escritorio.Respaldo]));
      { Lo que el gesto cambio en la pantalla, de la de antes a esta (W23 de la
        1.35: un agente repetia un toque sin saber si el primero hizo algo), y
        solo si las dos salieron por BitBlt: la del respaldo no lleva el fondo. }
      if Hizo and AntesBien and (Escritorio.Respaldo = '') then
      begin
        var Despues := Escritorio.Pixeles;
        if Length(Despues) = Length(Antes) then
        begin
          var Cambio := CambioEntrePixeles(@Antes[0], @Despues[0], Escritorio.Ancho, Escritorio.Alto,
            Escritorio.Ancho * 4, 4, 3);
          Writeln(LineaDeCambio(Cambio.Pixeles, Cambio.X, Cambio.Y, Cambio.Ancho, Cambio.Alto));
        end;
      end;
      { La lista de ventanas viaja CON cada captura (David, 24-sep), en
        pixeles de la imagen. PROTEGIDA: si falla, falla la lista y se
        dice; la captura ya esta escrita y no se pierde por esto. }
      try
        Lista := Escritorio.Ventanas;
        // por EL compositor de la lista (Lsp.TextoDelNodo; E7 de la 1.28)
        Writeln(CabeceraDeVentanas(Length(Lista)));
        for V in Lista do
          Writeln(LineaDeVentana(V.X, V.Y, V.Ancho, V.Alto, V.Titulo));
      except
        on E: Exception do
          Writeln(MsgFmt(SN_NODE_VENTANAS_FALLO_LISTA_FMT, [E.Message]));
      end;
    end
    else
      NoPude(Escritorio.Error, Escritorio.Codigo);
  end;

begin
  { La salida va a un fichero que el servidor lee como UTF-8 estricto o, si
    no lo es, como CP1252: en ANSI un titulo con acento salia bien solo por
    ese respaldo. En UTF-8, como el nodo Linux, no depende de adivinar. }
  SetTextCodePage(Output, CP_UTF8);
  Ruta := TPath.Combine(TPath.GetDirectoryName(ParamStr(0)), NOMBRE_DE_LA_CAPTURA);
  Escritorio := TEscritorioWin.Create;
  try
    Writeln(MsgText(SN_NODE_CONTROL_ESCRITORIO_WINDOWS));
    Writeln('  ', TOSVersion.ToString);
    Writeln(MsgFmt(SN_NODE_ESCRITORIO_PIXELES_ESCALA_FMT,
      [Escritorio.Ancho, Escritorio.Alto, NumeroEnTexto(Escritorio.Escala)]));
    { Siempre, no solo al fallar: la captura del DC de pantalla se niega a
      ratos sin causa conocida (2026-09-22) y hay que poder comparar el
      estado de los casos buenos con el de los malos. }
    Writeln(MsgFmt(SF_NODE_ESTADO_FMT, [EstadoDelEscritorio]));
    Writeln;

    { Mismas ordenes que en Linux y mismas coordenadas: las de LA CAPTURA. }
    Orden := OrdenPedida;
    Hizo := False;
    // la de ANTES, solo en memoria (W23), y solo si hay un gesto que medir: 'ventanas' no hace
    // ninguno, y sin orden (la captura sola) tampoco: era una captura de mas en cada una
    // (revisor de correccion de la 1.35)
    AntesBien := (Orden <> '') and (Orden <> NODO_ORDEN_VENTANAS) and Escritorio.Capturar('') and
      (Escritorio.Respaldo = '') and (Length(Escritorio.Pixeles) > 0);
    if AntesBien then
      Antes := Escritorio.Pixeles;
    if Orden = NODO_ORDEN_VENTANAS then
    begin
      { En Windows no hace falta pedirle al escritorio que las ensene: la
        lista con titulo y sitio va CON CADA captura (24-sep), asi que esta
        orden solo vuelve a capturar, y con ella la lista al dia. }
      Writeln(MsgText(SN_NODE_VENTANAS_LISTA_CAPTURA));
      Hizo := True;
    end
    else if (Orden = NODO_ORDEN_ESCRIBE) and (Args >= 4) then
    begin
      ObjX := StrToIntDef(Arg(2), -1);
      ObjY := StrToIntDef(Arg(3), -1);
      Frase := TextoDesde(4);
      Hizo := Escritorio.Pulsar(ObjX, ObjY);
      if not Hizo then
        Writeln(MsgFmt(SR_NODE_NO_PUDE_PULSAR_CAMPO_FMT, [Escritorio.Error]))
      else
      begin
        Sleep(PAUSA_ANTES_DE_ESCRIBIR);
        Hizo := Escritorio.Escribir(Frase);
        if Hizo then
          Writeln(MsgFmt(SK_NODE_ESCRITO_EN_PIXEL_FMT, [TextoEnUnaLinea(Frase), ObjX, ObjY]))
        else
          Writeln(MsgFmt(SR_NODE_PULSE_BIEN_NO_ESCRIBIR_FMT, [Escritorio.Error]));
      end;
    end
    else if (Orden = NODO_ORDEN_TEXTO) and (Args >= 2) then
    begin
      Frase := TextoDesde(2);
      Hizo := Escritorio.Escribir(Frase);
      if Hizo then
        Writeln(MsgFmt(SK_NODE_ESCRITO_TECLEADO_FMT, [TextoEnUnaLinea(Frase)]))
      else
        Writeln(MsgFmt(SR_NODE_NO_PUDE_ESCRIBIR_FMT, [Escritorio.Error]));
    end
    else if (Orden = NODO_ORDEN_TECLA) and (Args >= 2) then
    begin
      { Por NOMBRE ('escape', 'enter'), que es lo mismo en los dos sistemas;
        una cifra sola es su tecla, y un numero de dos o mas cifras se toma
        como codigo virtual de Windows (TeclasPedidas, la lectura de los dos).
        VARIAS = una combinacion: se pulsan en orden y se sueltan al reves, asi
        que los modificadores van delante (tecla ctrl k = Ctrl+K). }
      var Codigos: TArray<Cardinal>;
      var Desconocida := TeclasPedidas(
        function(const ANombre: string; out ACodigo: Cardinal; out AMotivo: string): Boolean
        begin
          ACodigo := TeclaPorNombre(ANombre);
          AMotivo := '';
          Result := ACodigo <> 0;
        end, True, High(Word), Codigos);
      if Desconocida <> '' then
        Writeln(Desconocida)
      else
      begin
        var Teclas: TArray<Word> := nil;
        for var C in Codigos do
          Teclas := Teclas + [Word(C)];
        Hizo := Escritorio.Combinacion(Teclas);
        if Hizo then
          // en Windows la tecla va por su NOMBRE: el eco ya dice cual es
          Writeln(MsgFmt(SK_NODE_TECLA_ENVIADA_FMT, [Arg(Args),
            IfThen(Args > 2, MsgFmt(SF_NODE_CON_MODIFICADORES_FMT, [Args - 2]), ''), '']))
        else
          Writeln(MsgFmt(SR_NODE_NO_ENVIAR_TECLA_FMT, [Escritorio.Error]));
      end;
    end
    else if (Orden = NODO_ORDEN_ARRASTRA) and (Args >= 5) then
    begin
      { pulsa, se mueve y suelta: la barra de titulo mueve una ventana, su
        borde o su esquina la redimensiona }
      var Espera: Integer;
      var Camino := CaminoDeArrastra(Espera);
      Hizo := Escritorio.Arrastrar(Camino, Espera);
      if Hizo then
        Writeln(ArrastreHecho(Camino, Espera))
      else
        Writeln(MsgFmt(SR_NODE_NO_PUDE_ARRASTRAR_FMT, [Escritorio.Error]));
    end
    else if Orden = NODO_ORDEN_ALTAB then
    begin
      Hizo := Escritorio.Combinacion([TeclaPorNombre('alt'), TeclaPorNombre('tab')]);
      if Hizo then
        Writeln(MsgText(SK_NODE_ALT_TAB_ENVIADO))
      else
        Writeln(MsgFmt(SR_NODE_NO_ENVIAR_ALT_TAB_FMT, [Escritorio.Error]));
    end
    else if (Orden = NODO_ORDEN_PASA) and (Args >= 3) then
    begin
      { el hover: solo mueve el puntero, y espera lo que Windows dice que tarda
        un tooltip (FMX no le pone otro: no manda TTM_SETDELAYTIME) }
      ObjX := StrToIntDef(Arg(2), -1);
      ObjY := StrToIntDef(Arg(3), -1);
      Hizo := (ObjX >= 0) and (ObjY >= 0) and PasaComoUnaMano(
        function(X, Y: Integer): Boolean begin Result := Escritorio.Mover(X, Y); end, ObjX, ObjY);
      if Hizo then
      begin
        Sleep(GetDoubleClickTime);
        Writeln(MsgFmt(SK_NODE_PASA_FMT, [ObjX, ObjY]));
      end
      else
        Writeln(MsgFmt(SR_NODE_NO_PUDE_PASAR_FMT, [Escritorio.Error]));
    end
    else if (Orden = NODO_ORDEN_RUEDA) and (Args >= 4) then
    begin
      { la rueda: lleva el puntero alli y gira n muescas (D19 de la 1.29.3) }
      var Clics: Integer;
      ObjX := StrToIntDef(Arg(2), -1);
      ObjY := StrToIntDef(Arg(3), -1);
      var Motivo := MuescasDeLaRueda(Arg(4), Clics);
      Hizo := (Motivo = '') and Escritorio.Rueda(ObjX, ObjY, Clics);
      if Hizo then
        Writeln(EcoDeLaRueda(Clics, ObjX, ObjY))
      else
        Writeln(MsgFmt(SR_NODE_NO_PUDE_RODAR_FMT, [IfThen(Motivo <> '', Motivo, Escritorio.Error)]));
    end
    else if (Orden = NODO_ORDEN_DOBLE) and (Args >= 3) then
    begin
      { el doble clic: dos pulsaciones en el mismo punto, dentro de su intervalo }
      ObjX := StrToIntDef(Arg(2), -1);
      ObjY := StrToIntDef(Arg(3), -1);
      Hizo := (ObjX >= 0) and (ObjY >= 0) and Escritorio.Pulsar(ObjX, ObjY, 2);
      if Hizo then
        Writeln(MsgFmt(SK_NODE_DOBLE_CLIC_EN_PIXEL_FMT, [ObjX, ObjY]))
      else
        Writeln(MsgFmt(SR_NODE_NO_PUDE_PULSAR_FMT, [Escritorio.Error]));
    end
    else if (Orden = NODO_ORDEN_SUBE) and (Args >= 2) then
    begin
      { raise: la primera de la lista cuyo titulo casa (TituloCasa, el juez de
        window= en el servidor), al frente y con el foco (Mld.Win.Subir) }
      Frase := TextoDesde(2);
      var Hallada := False;
      for var V in Escritorio.Ventanas do
        if TituloCasa(V.Titulo, Frase) then
        begin
          Hallada := True;
          Hizo := Escritorio.Subir(V);
          if Hizo then
            Writeln(MsgFmt(SK_NODE_SUBIDA_FMT, [TextoEnUnaLinea(V.Titulo)]))
          else
            Writeln(MsgFmt(SR_NODE_NO_SUBIDA_FMT, [TextoEnUnaLinea(V.Titulo), Escritorio.Error]));
          Break;
        end;
      if not Hallada then
        Writeln(MsgFmt(SR_NODE_SIN_VENTANA_FMT, [TextoEnUnaLinea(Frase)]));
    end
    else if Args >= 2 then
    begin
      ObjX := StrToIntDef(Arg(1), -1);
      ObjY := StrToIntDef(Arg(2), -1);
      if (ObjX >= 0) and (ObjY >= 0) then
      begin
        Hizo := Escritorio.Pulsar(ObjX, ObjY);
        if Hizo then
          Writeln(MsgFmt(SK_NODE_CLIC_EN_PIXEL_FMT, [ObjX, ObjY]))
        else
          Writeln(MsgFmt(SR_NODE_NO_PUDE_PULSAR_FMT, [Escritorio.Error]));
      end;
    end
    else
    begin
      Writeln(MsgText(SN_NODE_USO_ENUMERA_VENTANAS));
    end;

    if Hizo then
      Sleep(PAUSA_TRAS_EL_GESTO);
    Instantanea;
    Writeln;
    Writeln(MsgText(SN_NODE_NODO_LISTO));
  finally
    Escritorio.Free;
  end;
end;
{$ENDIF}

{$IFDEF LINUX}
function RecogerCaptura(const AOrigen: string): string;
begin
  { El portal escribe en ~/Imagenes del operador. El nodo se la lleva a SU
    carpeta (dentro del area de PAServer, de donde el servidor puede
    traersela) y borra la original: ni ensucia las carpetas del usuario ni
    deja copias sueltas. }
  Result := TPath.Combine(TPath.GetDirectoryName(ParamStr(0)), NOMBRE_DE_LA_CAPTURA);
  try
    TFile.Copy(AOrigen, Result, True);
    TFile.Delete(AOrigen);
  except
    on E: Exception do
    begin
      Writeln(MsgFmt(SN_NODE_NO_RECOGER_CAPTURA_FMT, [E.Message]));
      Result := AOrigen;
    end;
  end;
end;

{ Ancho y alto de un PNG: lo que mide la captura, para convertir a sus
  pixeles lo que X11 cuenta. La cabecera la lee Lsp.Png, la misma que el
  servidor (11-oct-2026: aqui solo se miraban las letras de la firma). }
function TamanoPng(const ARuta: string; out AAncho, AAlto: Integer): Boolean;
var
  B: TBytes;
begin
  AAncho := 0;
  AAlto := 0;
  Result := False;
  try
    B := TFile.ReadAllBytes(ARuta);
  except
    Exit;
  end;
  Result := TamanoPngBytes(B, AAncho, AAlto);
end;

{ Sonda: abre una libreria del sistema y resuelve una muestra de simbolos.
  Es la prueba de que el nodo puede hablar con el escritorio sin enlazar
  nada en compilacion ni instalar nada en la maquina destino. }
procedure Sondear(const ALib: string; const ASimbolos: array of string);
var
  L: TLibreria;
  S: string;
  P: Pointer;
  Buenos, Total: Integer;
begin
  L := TLibreria.Create;
  try
    if not L.Abrir(ALib) then
    begin
      Writeln(MsgFmt(SN_NODE_NO_SE_PUDO_ABRIR_FMT, [ALib, L.Error]));
      Exit;
    end;
    Buenos := 0;
    Total := 0;
    for S in ASimbolos do
    begin
      Inc(Total);
      if L.Simbolo(S, P) then
        Inc(Buenos)
      else
        Writeln(MsgFmt(SF_NODE_AUSENTE_FMT, [S, L.Error]));
    end;
    Writeln(MsgFmt(SN_NODE_ABIERTA_SIMBOLOS_FMT, [ALib, Buenos, Total]));
  finally
    L.Free;
  end;
end;

{ --------------------------------------------------------------- LINUX --- }
procedure EjecutarLinux;
var
  Bus: TConexionBus;
  Manos: TManos;
  Pantallas: TArray<TPantalla>;
  Escala: Double;
  EscalaDelEscritorio: Boolean; // la dijo el escritorio (Mutter); si no, se mide
  CapW, CapH: Integer;
  Captura, RutaSesion, RutaSc, Stream: string;
  AntesPng: TArray<Byte>; // la captura de antes del gesto, tal cual (W23 de la 1.35)
  Descriptor, ObjX, ObjY: Integer;
  Orden, Frase: string;
  Sesion: TSesionGrafica;
  Hizo: Boolean;
  Ojos: TOjos;
  SinOjos: Boolean;
  Bloqueada: Boolean;

  { La lista de ventanas que viaja CON la captura (David, 24-sep): detras de
    cada CAPTURE=, en el mismo formato que el nodo Windows y en pixeles de
    la imagen. Son los ojos X11: bajo Wayland ven lo que corre por Xwayland
    (toda aplicacion FMX), no las ventanas nativas Wayland. PROTEGIDA: si
    los ojos fallan, falla la lista y se dice; la captura ya esta escrita y
    no se pierde por esto. }
  procedure ListarVentanas(const ACaptura: string);
  var
    Lista: TArray<TVentana>;
    V: TVentana;
    RaizW, RaizH, CapW, CapH: Integer;
    FX, FY: Double;
  begin
    if SinOjos then
      Exit;
    try
      if Ojos = nil then
      begin
        Ojos := TOjos.Create;
        if not Ojos.Abrir then
        begin
          Writeln(MsgFmt(SN_NODE_VENTANAS_SIN_OJOS_FMT, [Ojos.Error]));
          SinOjos := True;
          Exit;
        end;
      end;
      if not Ojos.Principales(Lista) or not Ojos.TamanoRaiz(RaizW, RaizH) then
      begin
        Writeln(MsgFmt(SN_NODE_VENTANAS_NO_ENUMERARLAS_FMT, [Ojos.Error]));
        Exit;
      end;
      FX := 1;
      FY := 1;
      if TamanoPng(ACaptura, CapW, CapH) then
      begin
        FX := CapW / RaizW;
        FY := CapH / RaizH;
      end
      else
        Writeln(MsgText(SN_NODE_VENTANAS_SIN_CONVERTIR));
      Writeln(CabeceraDeVentanas(Length(Lista)));
      Writeln(MsgText(SN_NODE_NATIVAS_WAYLAND_NO_SALEN));
      for V in Lista do
        Writeln(LineaDeVentana(Round(V.X * FX), Round(V.Y * FY), Round(V.Ancho * FX),
          Round(V.Alto * FY), V.Titulo));
    except
      on E: Exception do
        Writeln(MsgFmt(SN_NODE_VENTANAS_FALLO_LISTA_CLASE_FMT, [E.ClassName, E.Message]));
    end;
  end;

  { La captura del escritorio por el portal, con su CAPTURE= y las ventanas; si
    no se pudo, NoPude con el motivo del bus (lo que lee RutaDeCaptura en el
    servidor) y False. La de ANTES y la de DESPUES de un gesto: estaba escrita
    dos veces, y F3 de la 1.30.1 fue que la de despues callaba (revisores de la
    1.30.1). En Windows, una sola: Instantanea. }
  { Lo que el gesto cambio en la pantalla (W23 de la 1.35): la captura de despues
    contra la de antes, leidas por EL lector de pixeles (Lsp.Png), la gemela de la
    comparacion del nodo Windows. La primera se guarda para la segunda; sin la de
    antes o si una no se lee, nada (sin la linea, no se midio). }
  procedure GuardaOCompara;
  var
    Ahora: TArray<Byte>;
    PA, PD: TPixelesPng;
  begin
    try
      Ahora := TFile.ReadAllBytes(Captura);
    except
      Ahora := nil;
    end;
    if AntesPng = nil then
    begin
      AntesPng := Ahora;
      Exit;
    end;
    if PixelesDePng(AntesPng, PA) and PixelesDePng(Ahora, PD) and (PA.Ancho = PD.Ancho) and
       (PA.Alto = PD.Alto) and (PA.BytesPorPixel = PD.BytesPorPixel) then
    begin
      var Cambio := CambioEntrePixeles(@PA.Datos[0], @PD.Datos[0], PA.Ancho, PA.Alto,
        PA.Ancho * PA.BytesPorPixel, PA.BytesPorPixel, PA.Canales);
      Writeln(LineaDeCambio(Cambio.Pixeles, Cambio.X, Cambio.Y, Cambio.Ancho, Cambio.Alto));
    end;
  end;

  function Capturar: Boolean;
  begin
    Result := Bus.CapturarEscritorio(Captura, 20000);
    if Result then
    begin
      Captura := RecogerCaptura(Captura);
      Writeln(NODO_CAPTURA, Captura);
      GuardaOCompara;
      ListarVentanas(Captura);
    end
    else
      NoPude(Bus.Error);
  end;

begin
    Ojos := nil;
    SinOjos := False;
    AntesPng := nil;
    Writeln(MsgText(SN_NODE_CONTROL_ESCRITORIO_LINUX));
    Writeln;

    Writeln(MsgText(SN_NODE_LIBRERIAS_DEL_SISTEMA));
    Sondear('libdbus-1.so.3', ['dbus_bus_get', 'dbus_error_init',
      'dbus_message_new_method_call', 'dbus_connection_send_with_reply_and_block',
      'dbus_message_iter_init', 'dbus_bus_get_unique_name']);
    Sondear('libei.so.1', ['ei_new_sender', 'ei_setup_backend_fd',
      'ei_configure_name', 'ei_dispatch', 'ei_get_fd', 'ei_get_event']);
    { Con que IDENTIDAD corre el nodo: el portal deduce la app-id de una
      aplicacion sin sandbox del nombre de su cgroup (app-...-<id>-....scope)
      y a ese nombre apunta el permiso de captura. Se dice para poder medirlo
      (decision 5, 24-sep-2026). }
    try
      // /proc declara tamano 0: ReadAllText devuelve vacio; se lee por flujo.
      if TFile.Exists('/proc/self/cgroup') then
        with TStreamReader.Create('/proc/self/cgroup') do
        try
          Writeln(MsgFmt(SN_NODE_CGROUP_FMT, [ReadToEnd.Trim.Replace(#10, ' | ')]));
        finally
          Free;
        end;
    except
      // sin /proc no hay dato, y no es motivo para parar
    end;
    Writeln;

    { Sin sesion grafica de ESTE usuario el portal no contesta y el nodo se
      quedaba 20 s esperandole antes de decir nada (medido en Zorin el
      26-sep-2026). Se mira antes y se dice ya, con la linea que el
      servidor lee como motivo (Lsp.RemoteRun.MotivoSinCaptura). }
    Sesion := SesionGrafica;
    if not Sesion.Hay then
    begin
      NoPude(Sesion.Motivo);
      Exit;
    end;
    { Con la sesion BLOQUEADA el portal contesta "code 2" a secas y el
      agente reintentaba creyendo roto el nodo (Hermes, 13-oct-2026). El
      juez es login1 (bus de SISTEMA): el LockedHint de ESA sesion. Se le
      pregunta antes de pedir nada y se dice que pedir; si login1 no
      contesta (sin systemd, sin bus de sistema) se prueba el portal igual,
      como hace Mld.Sesion cuando no puede mirar. }
    if Sesion.Id <> '' then
    begin
      Bus := TConexionBus.Create;
      try
        if Bus.Conectar(True) and Bus.SesionBloqueada(Sesion.Id, Bloqueada) and Bloqueada then
        begin
          NoPude(MsgFmt(SF_NODE_SESION_BLOQUEADA_FMT, [Sesion.Usuario]));
          Exit;
        end;
      finally
        Bus.Free;
      end;
    end;
    Bus := TConexionBus.Create;
    try
      if not Bus.Conectar then
      begin
        NoPude(MsgFmt(SN_NODE_NO_HAY_ESCRITORIO_FMT, [Bus.Error]));
        Exit;
      end;

      Writeln(MsgText(SN_NODE_PANTALLA_ESCALA_CAPTURA));
      Escala := 1.0;
      EscalaDelEscritorio := False;
      { CERO monitores es el escritorio de una sesion remota cuyo cliente se
        ha ido (GNOME Remote Desktop: la pantalla ERA ese cliente): el
        portal contesta "code 2" a secas y no hay donde pulsar. Medido en el
        Zorin el 14-oct-2026 tras desconectar la RDP, con la sesion bloqueada
        o no. Se dice que pedir, en vez de dejar que el portal se niegue. }
      // UNA lectura de los monitores para las dos preguntas (C7 del cierre)
      if Bus.LeerPantallas(Pantallas) then
      begin
        if Length(Pantallas) = 0 then
        begin
          NoPude(MsgFmt(SF_NODE_SIN_MONITOR_FMT, [Sesion.Usuario]));
          Exit;
        end;
        Escala := Pantallas[0].Escala;
        EscalaDelEscritorio := True;
        Writeln(MsgFmt(SN_NODE_ESCRITORIO_DICE_ESCALA_FMT, [NumeroEnTexto(Escala)]));
      end
      else
        Writeln(MsgFmt(SN_NODE_NO_LEER_ESCALA_FMT, [Bus.Error]));
      if not Capturar then
        Exit;
      Writeln;

      Writeln(MsgText(SN_NODE_LAS_MANOS));
      if not Bus.PrepararCanal(RutaSesion, RutaSc, Stream) then
      begin
        Writeln(MsgFmt(SN_NODE_NO_PREPARAR_CANAL_FMT, [Bus.Error]));
        Exit;
      end;
      try
        if not Bus.AbrirCanal(RutaSesion, Descriptor) then
        begin
          Writeln(MsgFmt(SN_NODE_NO_ABRIR_CANAL_FMT, [Bus.Error]));
          Exit;
        end;
        Manos := TManos.Create;
        try
          Manos.Escala := Escala;
          // la rueda se pide al abrir, y solo para su orden (Mld.Eis.TManos.ConRueda)
          Orden := OrdenPedida;
          Manos.ConRueda := Orden = NODO_ORDEN_RUEDA;
          if not Manos.Abrir(Descriptor, 'mcp-linux-desktop', 6000) then
          begin
            Writeln(MsgFmt(SN_NODE_CANAL_NO_LISTO_FMT, [Manos.Error]));
            Exit;
          end;
          { Sin la escala de Mutter (Plasma no tiene su API) se MIDE: la captura
            esta en pixeles y la region de EIS en coordenadas logicas, y la
            conversion que hace el nodo es justo la que hay entre las dos (en
            el Fedora con Plasma al 125%, xdg_output dio 1536 de ancho logico
            para una captura de 1920; 4-nov-2026). }
          if not EscalaDelEscritorio and (Manos.Region.Ancho > 0) and
             TamanoPng(Captura, CapW, CapH) then
          begin
            Manos.Escala := CapW / Manos.Region.Ancho;
            Writeln(MsgFmt(SN_NODE_ESCALA_MEDIDA_FMT,
              [CapW, Manos.Region.Ancho, NumeroEnTexto(Manos.Escala)]));
          end;
          Writeln(MsgFmt(SN_NODE_LISTAS_PANTALLA_LOGICA_FMT,
            [Manos.Region.Ancho, Manos.Region.Alto, NumeroEnTexto(Manos.Escala)]));
          { Las coordenadas son las de la CAPTURA: quien llama mide sobre la
            imagen y ya esta. La escala la aplica el nodo. }
          Hizo := False;
          if Orden = NODO_ORDEN_VENTANAS then
          begin
            { Cuando varias ventanas se tapan, no vale con pulsar: hay que
              pedirle al escritorio que las ensene TODAS, y entonces vuelve a
              ser un clic sobre algo visible. Se ELIGE por el bus: en GNOME la
              tecla Super abre la vista de actividades; en KDE Plasma Super
              abre el LANZADOR (medido el 5-nov-2026) y la vista es la accion
              Overview de KWin, pedida por su nombre. }
            if Bus.OfreceAtajosDeKde then
            begin
              Hizo := Bus.VistaDeVentanasKde;
              if Hizo then
                Writeln(MsgText(SK_NODE_VISTA_KWIN_PEDIDA))
              else
                Writeln(MsgFmt(SR_NODE_NO_ABRIR_VISTA_FMT, [Bus.Error]));
            end
            else
            begin
              Hizo := Manos.Combinacion([EVDEV_SUPER]);
              if Hizo then
                Writeln(MsgText(SK_NODE_SUPER_ENVIADO))
              else
                Writeln(MsgFmt(SR_NODE_NO_ABRIR_VISTA_FMT, [Manos.Error]));
            end;
          end
          else if (Orden = NODO_ORDEN_ESCRIBE) and (Args >= 4) then
          begin
            { Un solo viaje: pulsa para dar el foco y teclea. Es el gesto
              real -"escribe esto ahi"- y paga el arranque UNA vez. }
            ObjX := StrToIntDef(Arg(2), -1);
            ObjY := StrToIntDef(Arg(3), -1);
            Frase := TextoDesde(4);
            Hizo := Manos.Pulsar(ObjX, ObjY);
            if not Hizo then
              Writeln(MsgFmt(SR_NODE_NO_PUDE_PULSAR_CAMPO_FMT, [Manos.Error]))
            else
            begin
              Sleep(PAUSA_ANTES_DE_ESCRIBIR);
              Hizo := Manos.Escribir(Frase);
              if Hizo then
                Writeln(MsgFmt(SK_NODE_ESCRITO_PIXEL_MAPA_FMT,
                  [TextoEnUnaLinea(Frase), ObjX, ObjY, Manos.MapaNota]))
              else
                Writeln(MsgFmt(SR_NODE_PULSE_BIEN_NO_ESCRIBIR_FMT, [Manos.Error]));
            end;
          end
          else if (Orden = NODO_ORDEN_TEXTO) and (Args >= 2) then
          begin
            { Todo lo que venga detras es el texto, espacios incluidos. }
            Frase := TextoDesde(2);
            Hizo := Manos.Escribir(Frase);
            if Hizo then
              Writeln(MsgFmt(SK_NODE_ESCRITO_TECLEADO_MAPA_FMT, [TextoEnUnaLinea(Frase), Manos.MapaNota]))
            else
              Writeln(MsgFmt(SR_NODE_NO_PUDE_ESCRIBIR_FMT, [Manos.Error]));
          end
          else if (Orden = NODO_ORDEN_TECLA) and (Args >= 2) then
          begin
            { Teclas en codigo evdev: Escape 1, Tab 15, Enter 28. VARIAS =
              una combinacion, pulsadas en orden y soltadas al reves: los
              modificadores delante (tecla 29 37 = Ctrl+K). }
            // ...o la tecla por su NOMBRE (enter, escape, f4, a), que dice el mapa de
            // teclado del escritorio (DK de la 1.29.4); una que no tiene no pulsa NADA,
            // tampoco los modificadores de delante, y se dice como en Windows: NODE-010
            // con el motivo del mapa (TeclasPedidas, la lectura de los dos; N1 de la 1.31)
            var Codigos: TArray<Cardinal>;
            var Desconocida := TeclasPedidas(
              function(const ANombre: string; out ACodigo: Cardinal; out AMotivo: string): Boolean
              begin
                Result := Manos.CodigoDeTecla(ANombre, ACodigo);
                AMotivo := IfThen(Result, '', Manos.Error);
              end, False, High(Cardinal), Codigos);
            if Desconocida <> '' then
              Writeln(Desconocida)
            else
              Hizo := Manos.Combinacion(Codigos);
            if Hizo then
            begin
              // que es ese codigo en el teclado del escritorio: un evdev es una POSICION y el
              // 36 es la J, no el Enter de X11 (D22 de la 1.29.3)
              var Distrib: string;
              var Es := Manos.NombreDeTecla(Codigos[High(Codigos)], Distrib);
              if Es <> '' then
                Es := MsgFmt(SF_NODE_TECLA_ES_FMT, [Es,
                  IfThen(Distrib <> '', MsgFmt(SF_NODE_TECLA_DISTRIBUCION_FMT, [Distrib]), '')]);
              Writeln(MsgFmt(SK_NODE_TECLA_ENVIADA_FMT, [Arg(Args),
                IfThen(Args > 2, MsgFmt(SF_NODE_CON_MODIFICADORES_FMT, [Args - 2]), ''), Es]));
            end
            else if Desconocida = '' then
              Writeln(MsgFmt(SR_NODE_NO_ENVIAR_TECLA_FMT, [Manos.Error]));
          end
          else if (Orden = NODO_ORDEN_ARRASTRA) and (Args >= 5) then
          begin
            { pulsa, se mueve en pasos y suelta: la barra de titulo mueve una
              ventana, su borde o su esquina la redimensiona }
            var Espera: Integer;
            var Camino := CaminoDeArrastra(Espera);
            Hizo := Manos.Arrastrar(Camino, Espera);
            if Hizo then
              Writeln(ArrastreHecho(Camino, Espera))
            else
              Writeln(MsgFmt(SR_NODE_NO_PUDE_ARRASTRAR_FMT, [Manos.Error]));
          end
          else if Orden = NODO_ORDEN_ALTAB then
          begin
            { Alt+Tab: la via de teclado para cambiar de ventana. }
            Hizo := Manos.Combinacion([EVDEV_ALT, EVDEV_TAB]);
            if Hizo then
              Writeln(MsgText(SK_NODE_ALT_TAB_ENVIADO))
            else
              Writeln(MsgFmt(SR_NODE_NO_ENVIAR_ALT_TAB_FMT, [Manos.Error]));
          end
          else if (Orden = NODO_ORDEN_PASA) and (Args >= 3) then
          begin
            { el hover: solo mueve el puntero (libei, absoluto), y espera la
              pausa fija del tooltip (D20 de la 1.29.3) }
            ObjX := StrToIntDef(Arg(2), -1);
            ObjY := StrToIntDef(Arg(3), -1);
            Hizo := (ObjX >= 0) and (ObjY >= 0) and PasaComoUnaMano(
              function(X, Y: Integer): Boolean begin Result := Manos.Mover(X, Y); end, ObjX, ObjY);
            if Hizo then
            begin
              Sleep(ESPERA_DEL_TOOLTIP_LINUX);
              Writeln(MsgFmt(SK_NODE_PASA_FMT, [ObjX, ObjY]));
            end
            else
              Writeln(MsgFmt(SR_NODE_NO_PUDE_PASAR_FMT, [Manos.Error]));
          end
          else if (Orden = NODO_ORDEN_RUEDA) and (Args >= 4) then
          begin
            { la rueda: lleva el puntero alli y gira n muescas (D19 de la
              1.29.3: una lista larga no se recorria sin arrastrar su barra) }
            var Clics: Integer;
            ObjX := StrToIntDef(Arg(2), -1);
            ObjY := StrToIntDef(Arg(3), -1);
            var Motivo := MuescasDeLaRueda(Arg(4), Clics);
            Hizo := (Motivo = '') and Manos.Rueda(ObjX, ObjY, Clics);
            if Hizo then
              Writeln(EcoDeLaRueda(Clics, ObjX, ObjY))
            else
              Writeln(MsgFmt(SR_NODE_NO_PUDE_RODAR_FMT, [IfThen(Motivo <> '', Motivo, Manos.Error)]));
          end
          else if (Orden = NODO_ORDEN_DOBLE) and (Args >= 3) then
          begin
            { el doble clic: dos pulsaciones en el mismo punto, dentro de su
              intervalo (C1 de la 1.29.1: un agente no podia abrir una fila) }
            ObjX := StrToIntDef(Arg(2), -1);
            ObjY := StrToIntDef(Arg(3), -1);
            Hizo := (ObjX >= 0) and (ObjY >= 0) and Manos.Pulsar(ObjX, ObjY, 2);
            if Hizo then
              Writeln(MsgFmt(SK_NODE_DOBLE_CLIC_EN_PIXEL_FMT, [ObjX, ObjY]))
            else
              Writeln(MsgFmt(SR_NODE_NO_PUDE_PULSAR_FMT, [Manos.Error]));
          end
          else if (Orden = NODO_ORDEN_SUBE) and (Args >= 2) then
          begin
            { raise: la primera de la lista de los ojos cuyo titulo casa (TituloCasa,
              el juez de window=), por el gestor de ventanas (Mld.X11.Subir) }
            Frase := TextoDesde(2);
            var Hallada := False;
            var Lista: TArray<TVentana>;
            if (Ojos <> nil) and not SinOjos and Ojos.Principales(Lista) then
              for var V in Lista do
                if TituloCasa(V.Titulo, Frase) then
                begin
                  Hallada := True;
                  Hizo := Ojos.Subir(V);
                  if Hizo then
                    Writeln(MsgFmt(SK_NODE_SUBIDA_FMT, [TextoEnUnaLinea(V.Titulo)]))
                  else
                    Writeln(MsgFmt(SR_NODE_NO_SUBIDA_FMT, [TextoEnUnaLinea(V.Titulo), Ojos.Error]));
                  Break;
                end;
            if not Hallada then
              Writeln(MsgFmt(SR_NODE_SIN_VENTANA_FMT, [TextoEnUnaLinea(Frase)]));
          end
          else if Args >= 2 then
          begin
            ObjX := StrToIntDef(Arg(1), -1);
            ObjY := StrToIntDef(Arg(2), -1);
            if (ObjX >= 0) and (ObjY >= 0) then
            begin
              Hizo := Manos.Pulsar(ObjX, ObjY);
              if Hizo then
                Writeln(MsgFmt(SK_NODE_CLIC_EN_PIXEL_FMT, [ObjX, ObjY]))
              else
                Writeln(MsgFmt(SR_NODE_NO_PUDE_PULSAR_FMT, [Manos.Error]));
            end;
          end
          else
          begin
            Writeln(MsgText(SN_NODE_USO_TECLA_EVDEV));
          end;
          if Hizo then
          begin
            Sleep(PAUSA_TRAS_EL_GESTO);
            // la de despues, por la MISMA que la de antes: callada, el servidor
            // entregaba la captura de ANTES del gesto con ok (F3 de la 1.30.1)
            Capturar;
          end;
        finally
          Manos.Free;
        end;
      finally
        Bus.CerrarSesion(RutaSesion);
      end;
    finally
      Bus.Free;
      Ojos.Free;
    end;

    Writeln;
    Writeln(MsgText(SN_NODE_NODO_LISTO));
end;
{$ENDIF}

{ El nodo elige manos segun el sistema con el que se compilo. Anadir macOS
  (o cualquier otro) es escribir su unidad y su Ejecutar<Sistema>, y colgarlo
  de este mismo reparto: el protocolo de ordenes no cambia. }
begin
  try
    if not LlamaElServidor then
    begin
      Writeln(MsgText(SN_NODE_NO_SE_USA_MANO));
      Exit;
    end;
{$IF DEFINED(MSWINDOWS)}
    EjecutarWindows;
{$ELSEIF DEFINED(LINUX)}
    EjecutarLinux;
{$ELSE}
    Writeln(MsgText(SN_NODE_TODAVIA_NO_TIENE_MANOS));
{$ENDIF}
  except
    // con su etiqueta y exit 1: salia sin etiqueta y con exit 0, y el
    // servidor contestaba "sin motivo" (segunda revision, 27-sep-2026)
    on E: Exception do
    begin
      Writeln(MsgFmt(SR_NODE_EXCEPCION_FMT, [E.ClassName, E.Message]));
      ExitCode := 1;
    end;
  end;
end.
