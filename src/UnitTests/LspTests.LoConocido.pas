unit LspTests.LoConocido;

{ LA REGLA del escritor (H1 y D04 de las auditorias diferenciales de la 1.36.0 y la 1.36.2, GPT Astra
  6.3): antes de sustituir, borrar o mover un fichero de la jaula, el disco tiene que ser la version que
  la llamada CONOCE - lo ultimo que escribio en el o, si no lo escribio, lo primero que supo: la foto, o
  la lectura de la casa dentro del cerrojo (Lsp.Puertas.CambioDesdeLoConocido) -. Una relectura
  incidental no la cambia. Las variantes que pidio el auditor, en una llamada simulada
  (Lsp.Puertas.OlvidaOrigenes(True)) y por los lectores y el escritor de verdad, sin pausas en el
  producto. Y E01 (la sonda de la 1.36.2, SondaAnota) como regresion permanente. }

interface

uses
  System.SysUtils,
  DUnitX.TestFramework;

type
  [TestFixture]
  TLoConocidoTests = class
  private
    FDir: string;
    function Ruta(const ANombre: string): string;
  public
    [Setup] procedure Prepara;
    [TearDown] procedure Limpia;
    { K10/H1: la foto, otro guarda, y UNA sola escritura intentada, que relee y escribe lo releido con
      lo suyo: no entra (SYS-047), y lo del otro sigue ahi antes y despues del deshacer. }
    [Test] procedure UnaEscrituraTrasLaFoto;
    { H1: el paso 1 escribe, otro guarda, el paso 2 no lo pisa (SYS-047) y el deshacer lo deja y lo dice. }
    [Test] procedure GuardadoEntreDosPasos;
    { P3: lo que la operacion nunca escribio no es un SYS-018: Deshaz contesta lo de siempre y la nota
      (SYS-048) que nombra la ruta dejada; con algo suyo sin volver, SYS-018 y la nota. }
    [Test] procedure DeshazDiceLoDejado;
    { D04 desde la lectura REAL de la operacion: LeeTexto (la base), otro guarda, y PatchSaveText -con su
      relectura incidental para la codificacion y la copia- no lo pisa. }
    [Test] procedure EdicionPreparadaConLoDeAntes;
    { El control sin nadie: los dos pasos entran y el deshacer devuelve la foto. }
    [Test] procedure SinOtroTodoEntraYVuelve;
    { La pregunta de delete y move (K01, K02), con la foto como referencia: un guardado ajeno, o un
      fichero que alguien crea donde la foto no tenia nada, se ve; sin nadie, nada. }
    [Test] procedure LaPreguntaDeBorrarYMover;
    { E01 (regresion permanente de la sonda de la 1.36.2): otro guarda el destino de un move ANTES de
      apuntar lo traido: no se apunta, y la foto ("no existia") sigue siendo la referencia, asi que el
      escritor no lo pisa en el paso siguiente. }
    [Test] procedure GuardadoAntesDeApuntarLoTraido;
  end;

{ AHaz dentro de una llamada simulada: la memoria y los origenes de la llamada, vacios al empezar y
  al acabar (como Lsp.Host en cada llamada). La usa tambien LspTests.Foto. }
procedure EnUnaLlamada(const AHaz: TProc);

implementation

uses
  System.IOUtils,
  System.TypInfo,
  Lsp.Texts,
  Lsp.Codificacion,
  Lsp.Puertas,
  Lsp.MemoriaDeLaLlamada,
  Lsp.TodoONada;

const
  ANTES = 'antes'#13#10;
  PASO1 = 'paso 1'#13#10;
  PASO2 = 'paso 2'#13#10;
  EXTERNO = 'GUARDADO EXTERNO'#13#10;

function Lee(const P: string): string;
begin
  Result := TEncoding.ASCII.GetString(TFile.ReadAllBytes(P));
end;

{ Lo que hace OTRO proceso (el IDE guardando): a secas, fuera de la llamada. }
procedure Escribe(const P, ATexto: string);
begin
  TFile.WriteAllBytes(P, TEncoding.ASCII.GetBytes(ATexto));
end;

{ Un paso de la operacion: relee por la de la casa dentro del cerrojo y escribe lo leido con lo suyo
  por el escritor de la jaula. '' si escribio; si no, el motivo. }
function Paso(const P, ALoSuyo: string): string;
begin
  Result := '';
  EnterFileEdit;
  try
    try
      var Leido := TEncoding.ASCII.GetString(LeeBytes(P, [ltJaula]));
      EscribeBytes(P, TEncoding.ASCII.GetBytes(Leido + ALoSuyo), ltJaula);
    except
      on E: Exception do
        Result := E.Message;
    end;
  finally
    LeaveFileEdit;
  end;
end;

procedure EnUnaLlamada(const AHaz: TProc);
begin
  OlvidaLaLlamada;
  OlvidaOrigenes(True);
  try
    AHaz();
  finally
    OlvidaOrigenes(False);
    OlvidaLaLlamada;
  end;
end;

procedure TLoConocidoTests.Prepara;
begin
  // junto al ejecutor: dentro de la jaula con la que corre la suite (LspUnitTests.dpr)
  FDir := TPath.Combine(ExtractFilePath(ParamStr(0)), 'lo-conocido');
  Limpia; // lo que dejara una pasada anterior
  ForceDirectories(FDir);
end;

{ La carpeta del test entera: tambien la copia diaria que deja PatchSaveText (__delphi-patch), de
  dentro afuera. }
procedure TLoConocidoTests.Limpia;

  procedure Vacia(const ADir: string);
  begin
    for var Sub in TDirectory.GetDirectories(ADir) do
      Vacia(Sub);
    for var F in TDirectory.GetFiles(ADir) do
      TFile.Delete(F);
    RemoveDir(ADir);
  end;

begin
  if TDirectory.Exists(FDir) then
    Vacia(FDir);
end;

function TLoConocidoTests.Ruta(const ANombre: string): string;
begin
  Result := TPath.Combine(FDir, ANombre);
end;

procedure TLoConocidoTests.UnaEscrituraTrasLaFoto;
var
  P, Motivo, EnDisco, Restaura, Dejados: string;
begin
  P := Ruta('p.txt');
  Escribe(P, ANTES);
  EnUnaLlamada(
    procedure
    var
      Foto: TFotoDeFicheros;
    begin
      Foto.Toma([P]);
      Escribe(P, EXTERNO); // el IDE guarda tras la foto
      Motivo := Paso(P, PASO1);
      EnDisco := Lee(P); // (no Antes: Pascal no distingue mayusculas y tapaba la constante ANTES)
      // un paso posterior falla: se deshace
      Restaura := Foto.Restaura;
      Dejados := Foto.Dejados;
    end);
  Assert.IsTrue(EsMsg(Motivo, SR_CAMBIADO_DURANTE_LA_ESCRITURA_FMT), 'la escritura no entra: ' + Motivo);
  Assert.AreEqual(EXTERNO, EnDisco, 'antes del deshacer: lo del otro, sin el paso encima');
  Assert.AreEqual(EXTERNO, Lee(P), 'despues del deshacer: lo del otro');
  Assert.AreEqual('', Restaura, 'no es un "no volvio": la operacion nunca lo escribio (P3)');
  Assert.IsTrue(Dejados.Contains(P), 'y se nombra como dejado: ' + Dejados);
end;

procedure TLoConocidoTests.GuardadoEntreDosPasos;
var
  P, Motivo1, Motivo2, EnDisco, Restaura: string;
begin
  P := Ruta('p.txt');
  Escribe(P, ANTES);
  EnUnaLlamada(
    procedure
    var
      Foto: TFotoDeFicheros;
    begin
      Foto.Toma([P]);
      Motivo1 := Paso(P, PASO1);
      Escribe(P, Lee(P) + EXTERNO); // el IDE guarda entre los dos pasos
      Motivo2 := Paso(P, PASO2);
      EnDisco := Lee(P);
      Restaura := Foto.Restaura;
    end);
  Assert.AreEqual('', Motivo1, 'el paso 1 entra');
  Assert.IsTrue(EsMsg(Motivo2, SR_CAMBIADO_DURANTE_LA_ESCRITURA_FMT), 'el paso 2 no: ' + Motivo2);
  Assert.AreEqual(ANTES + PASO1 + EXTERNO, EnDisco, 'antes del deshacer: el paso 1 y lo del otro');
  Assert.AreEqual(ANTES + PASO1 + EXTERNO, Lee(P), 'despues del deshacer: lo mismo, sin perder lo del otro');
  Assert.IsTrue(Restaura.Contains(MsgText(SF_FOTO_CAMBIADO_POR_OTRO)), 'y el deshacer lo dice: ' + Restaura);
end;

procedure TLoConocidoTests.DeshazDiceLoDejado;
var
  P, Q, SoloDejado, ConLoSuyo: string;
begin
  P := Ruta('p.txt');
  Q := Ruta('q.txt');
  Escribe(P, ANTES);
  Escribe(Q, ANTES);
  EnUnaLlamada(
    procedure
    var
      Foto: TFotoDeFicheros;
    begin
      Foto.Toma([P]);
      Escribe(P, EXTERNO); // el IDE guarda; la operacion no llega a escribir P
      SoloDejado := Foto.Deshaz('DESHECHO', 'LA CAUSA');
    end);
  Escribe(P, ANTES);
  EnUnaLlamada(
    procedure
    var
      Foto: TFotoDeFicheros;
    begin
      Foto.Toma([P, Q]);
      Paso(Q, PASO1); // la operacion escribe Q...
      Escribe(Q, Lee(Q) + EXTERNO); // ...y otro lo cambia despues: lo suyo no vuelve
      Escribe(P, EXTERNO); // y P, que no escribio
      ConLoSuyo := Foto.Deshaz('DESHECHO', 'LA CAUSA');
    end);
  Assert.IsTrue(SoloDejado.StartsWith('DESHECHO') and HasMsg(SoloDejado, SN_FOTO_DEJADOS_FMT) and
    SoloDejado.Contains(P) and not HasMsg(SoloDejado, SR_FOTO_NO_VOLVIO_FMT), 'solo lo dejado: ' + SoloDejado);
  Assert.IsTrue(EsMsg(ConLoSuyo, SR_FOTO_NO_VOLVIO_FMT) and ConLoSuyo.Contains(Q) and
    HasMsg(ConLoSuyo, SN_FOTO_DEJADOS_FMT) and ConLoSuyo.Contains('LA CAUSA'), 'con lo suyo: ' + ConLoSuyo);
end;

procedure TLoConocidoTests.EdicionPreparadaConLoDeAntes;
var
  P, Motivo: string;
begin
  P := Ruta('p.txt');
  Escribe(P, ANTES);
  EnUnaLlamada(
    procedure
    begin
      EnterFileEdit;
      try
        var Enc: string;
        var Texto := LeeTexto(P, [ltJaula], Enc); // la lectura de la que sale la edicion
        Escribe(P, EXTERNO); // el IDE guarda entre leer y escribir
        try
          PatchSaveText(P, Texto + PASO1, Enc);
        except
          on E: Exception do
            Motivo := E.Message;
        end;
      finally
        LeaveFileEdit;
      end;
    end);
  Assert.IsTrue(EsMsg(Motivo, SR_CAMBIADO_DURANTE_LA_ESCRITURA_FMT), 'PatchSaveText no pisa: ' + Motivo);
  Assert.AreEqual(EXTERNO, Lee(P), 'lo del otro se queda');
end;

procedure TLoConocidoTests.SinOtroTodoEntraYVuelve;
var
  P, Motivo1, Motivo2, EnDisco, Restaura: string;
begin
  P := Ruta('p.txt');
  Escribe(P, ANTES);
  EnUnaLlamada(
    procedure
    var
      Foto: TFotoDeFicheros;
    begin
      Foto.Toma([P]);
      Motivo1 := Paso(P, PASO1);
      Motivo2 := Paso(P, PASO2);
      EnDisco := Lee(P);
      Restaura := Foto.Restaura;
    end);
  Assert.AreEqual('', Motivo1 + Motivo2, 'los dos pasos entran');
  Assert.AreEqual(ANTES + PASO1 + PASO2, EnDisco, 'antes del deshacer: los dos pasos');
  Assert.AreEqual('', Restaura, 'todo vuelve');
  Assert.AreEqual(ANTES, Lee(P), 'la foto');
end;

procedure TLoConocidoTests.LaPreguntaDeBorrarYMover;
var
  P, Q, SinNadie, ConOtro, Creado: string;
begin
  P := Ruta('p.txt');
  Q := Ruta('q.txt');
  Escribe(P, ANTES);
  EnUnaLlamada(
    procedure
    var
      Foto: TFotoDeFicheros;
    begin
      Foto.Toma([P, Q]);
      SinNadie := CambioDesdeLoConocido(P) + CambioDesdeLoConocido(Q);
      Escribe(P, EXTERNO); // el IDE guarda
      Escribe(Q, EXTERNO); // alguien crea donde la foto no tenia nada
      ConOtro := CambioDesdeLoConocido(P);
      Creado := CambioDesdeLoConocido(Q);
    end);
  Assert.AreEqual('', SinNadie, 'sin nadie: nada que decir');
  Assert.IsTrue(EsMsg(ConOtro, SR_CAMBIADO_DURANTE_LA_ESCRITURA_FMT) and ConOtro.Contains(P), 'guardado ajeno: ' + ConOtro);
  Assert.IsTrue(EsMsg(Creado, SR_CAMBIADO_DURANTE_LA_ESCRITURA_FMT) and Creado.Contains(Q), 'creado por otro: ' + Creado);
end;

procedure TLoConocidoTests.GuardadoAntesDeApuntarLoTraido;
var
  A, D, EnDest, Para: string;
  Lo: TLoDeLaLlamada;
begin
  A := Ruta('a.txt');
  D := Ruta('d.txt');
  Escribe(A, ANTES);
  EnUnaLlamada(
    procedure
    var
      Foto: TFotoDeFicheros;
      Movido, Ahora: TArray<Byte>;
    begin
      // el commit: la foto de lo que toca el lote, el destino incluido; el move como el changeset
      Foto.Toma([A, D]);
      var Desde := UltimaEscrituraDeLaLlamada;
      Movido := TFile.ReadAllBytes(A);
      if not RenameFile(A, D) then
        raise Exception.Create('no se pudo renombrar');
      Escribe(D, EXTERNO); // otro guarda d tras el renombre y antes de apuntar lo traido
      ApuntaQuitadoEnLaLlamada(A);
      if BytesIguales(TFile.ReadAllBytes(D), Movido) then
        ApuntaTraidoEnLaLlamada(D, Movido);
      Ahora := TFile.ReadAllBytes(D);
      EnDest := TEncoding.ASCII.GetString(Ahora);
      Lo := LoDejadoPorLaLlamada(D, Desde, True, Ahora);
      Para := CambioDesdeLoConocido(D);
    end);
  Assert.AreEqual(EXTERNO, EnDest, 'd tiene lo del otro');
  Assert.AreEqual(GetEnumName(TypeInfo(TLoDeLaLlamada), Ord(ldNoLoToco)),
    GetEnumName(TypeInfo(TLoDeLaLlamada), Ord(Lo)), 'lo que dice LoDejadoPorLaLlamada de d');
  Assert.IsTrue(EsMsg(Para, SR_CAMBIADO_DURANTE_LA_ESCRITURA_FMT) and Para.Contains(D),
    'el escritor no pisa lo del otro en el paso siguiente (E01): ' + Para);
end;

initialization
  TDUnitX.RegisterTestFixture(TLoConocidoTests);

end.
