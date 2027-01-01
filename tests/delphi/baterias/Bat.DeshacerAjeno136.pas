unit Bat.DeshacerAjeno136;

{ F09 de la auditoria externa de la 1.35 (GPT Astra 6.3): el deshacer de un changeset devolvia a su foto un
  fichero que el lote NO habia escrito - el de un paso que no llego a empezar, o el del paso que fallo porque otro
  proceso lo tenia - y se llevaba sin copia lo que ese otro proceso (el IDE guardando) habia escrito, contestando
  CHSET-026 "ALL the files are back". Medido en produccion el 20-dic-2026. Ahora el deshacer solo da por suyo lo
  que los escritores de la llamada apuntaron (Lsp.Puertas.LoDejadoPorLaLlamada); lo demas se queda y se dice.

  El "otro proceso" es un hilo de esta bateria (para el servidor, otro proceso): sujeta b.txt compartiendo solo la
  lectura (el preview lo lee; el renombre que lo sustituye rebota) y escribe cuando el commit ya escribio a.txt.

    D1 lote a/b/c; b sujeto; al escribirse a, otro anade una linea a c (cuyo paso nunca empieza): c CONSERVA la
       linea y la respuesta lo dice (ROJO contra la 1.35.0: CHSET-026 y c vuelto a su foto). Desde la 1.37 (P3): el
       lote nunca escribio c, asi que no es un SYS-018 sino CHSET-026 con la nota de lo dejado (SYS-048) nombrando c
    D2 el fichero del PASO QUE FALLA: el que sujeta b lo escribe (cierra, anade, vuelve a sujetar) y lo suelta
       despues; b conserva su linea y la nota de lo dejado lo nombra (ROJO contra la 1.35.0; SYS-018 hasta la 1.37)
    D3 control: b sujeto y nadie escribe nada: lo PROPIO vuelve (a.txt a su foto) con CHSET-026, c intacto
    D4 F10 (decision del 20-dic: PARAR): lote a/x/b; x sujeto 150 ms (el paso 2 espera en sus reintentos) y, al
       escribirse a, otro anade una linea a b: el lote se PARA antes de escribir b (SYS-047), lo suyo se deshace y b
       queda con lo del otro y SIN la edicion del lote (ROJO contra la 1.35.0: COMMIT COMPLETE con las dos mezcladas)
    D5 R1: lote a/x; quien tiene x lo suelta a los 150 ms y le ANADE una linea: el reintento del renombre no la pisa
       (SYS-047; ROJO contra la 1.35.0: COMMIT COMPLETE y la linea de fuera perdida)

  De tests\python\test_deshacer_ajeno_136.py. }

interface

implementation

uses
  System.Classes, Bat.Ide, System.SysUtils, System.JSON, Winapi.Windows, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  { Otro programa: sujeta un fichero mientras dura el commit; en cuanto cambia el que vigila (el commit ya escribio el paso 1), hace lo
    suyo. }
  TOtro = class
  strict private
    FHold, FVigila: string;
    FSujeto: TStream;
    FHilo: IHilo;
    FFin: Boolean;
    procedure Corre_;
  public
    Escribe: string;            // le anade SUYO a este otro
    Poke: Integer;              // a los ms, lo escribe en el que sujeta, y lo vuelve a sujetar; -1, no
    Suelta: Integer;            // a los ms, lo suelta; -1, no
    EscribeAlSoltar: Boolean;   // y entonces lo escribe (R1)
    Disparo: Boolean;           // el commit llego a escribir el que se vigila
    constructor Create(const AHold, AVigila: string);
    destructor Destroy; override;
    procedure Empieza;
    procedure Acaba;
  end;
  TDeshacerAjeno136 = class(TPrueba)
  strict private
    D: string;
    function Prepara(const Carpeta, Nombres: string): string;
    function CommitCon(const Cid: string; Otro: TOtro): string;
    function Fich(const N: string): string;
  public
    procedure Mide; override;
  end;

const
  SUYO = 'GUARDADO EXTERNO'#13#10;

constructor TOtro.Create(const AHold, AVigila: string);
begin
  inherited Create;
  FHold := AHold;
  FVigila := AVigila;
  Poke := -1;
  Suelta := -1;
  // abierto compartiendo SOLO la lectura: se lee, pero no se sustituye ni se borra
  FSujeto := Cogido(AHold, True);
end;

destructor TOtro.Destroy;
begin
  Acaba;
  FSujeto.Free;
  inherited;
end;

procedure TOtro.Corre_;

  procedure EsperaA(ADesde: Double; AMs: Integer);
  begin
    while (Segundos - ADesde) * 1000 < AMs do
      Sleep(1);
  end;

begin
  var Inicial := SelloDe(FVigila);
  var Limite := Segundos + 30;
  while not FFin and (Segundos < Limite) do
  begin
    if SelloDe(FVigila) <> Inicial then
    begin
      var T0 := Segundos;
      Disparo := True;
      if Escribe <> '' then
        Agrega(Escribe, SUYO);
      if Poke >= 0 then
      begin
        EsperaA(T0, Poke);
        FreeAndNil(FSujeto);
        Agrega(FHold, SUYO);
        FSujeto := Cogido(FHold, True);
      end;
      if Suelta >= 0 then
      begin
        EsperaA(T0, Suelta);
        FreeAndNil(FSujeto);
        if EscribeAlSoltar then
          Agrega(FHold, SUYO);
      end;
      Exit;
    end;
    Sleep(0);
  end;
end;

procedure TOtro.Empieza;
begin
  FHilo := EnHilo(procedure
    begin
      Corre_;
    end);
  FHilo.Start;
end;

procedure TOtro.Acaba;
begin
  FFin := True;
  if FHilo <> nil then
    FHilo.Espera(35);
  FreeAndNil(FSujeto);
end;

function TDeshacerAjeno136.Fich(const N: string): string;
begin
  Result := D + '\' + N + '.txt';
end;

{ Unos ficheros de dos lineas en su carpeta, y un lote ya previsto que cambia la segunda de cada uno, por ese orden. Su id. }
function TDeshacerAjeno136.Prepara(const Carpeta, Nombres: string): string;
begin
  D := Jaula + '\' + Carpeta;
  CreaCarpeta(D);
  var Ops := TJSONArray.Create;
  for var N in Nombres do
  begin
    var Suyo := (if N = 'a' then 'alfa' else if N = 'b' then 'beta' else if N = 'c' then 'gamma' else 'equis');
    EscribeCrudo(Fich(N), Suyo + ' uno'#13#10 + Suyo + ' dos'#13#10);
    Ops.AddElement(Obj(['kind', 'edit', 'path', Fich(N), 'old', Suyo + ' dos', 'new', Suyo + ' DOS']));
  end;
  Result := IdDeChangeset(Llama('delphi_changeset', ['command', 'begin']));
  Llama('delphi_changeset', ['command', 'stage', 'id', Result, 'ops', Ops]);
  Llama('delphi_changeset', ['command', 'preview', 'id', Result]);
end;

function TDeshacerAjeno136.CommitCon(const Cid: string; Otro: TOtro): string;
begin
  Otro.Empieza;
  try
    Result := Llama('delphi_changeset', ['command', 'commit', 'id', Cid], 120);
  finally
    Otro.Acaba;
  end;
end;

procedure TDeshacerAjeno136.Mide;
var
  Otro: TOtro;
begin
  Arranca([], 120, '', '', 'deshacer136');
  var Cid := Prepara('d1', 'abc');
  var AntesA := Crudo(Fich('a'));
  Otro := TOtro.Create(Fich('b'), Fich('a'));
  try
    Otro.Escribe := Fich('c');
    var Res := CommitCon(Cid, Otro);
    var C := Crudo(Fich('c'));
    Check('D1 lo que otro escribio en c (cuyo paso nunca empezo) se QUEDA y lo dice la nota de lo dejado: el lote nunca lo escribio, ' +
      'CHSET-026 y no SYS-018 (P3; ROJO contra la 1.35.0: CHSET-026 y c devuelto a su foto)', Otro.Disparo and
      Abre(Res, SR_CHANGESET_ROLLED_BACK_FMT) and DejadoNombra(Res, Fich('c')) and C.EndsWith(SUYO) and (Crudo(Fich('a')) = AntesA),
      Dice([Copy(Res, 1, 500), C, Otro.Disparo]));
  finally
    Otro.Free;
  end;
  Cid := Prepara('d2', 'abc');
  Otro := TOtro.Create(Fich('b'), Fich('a'));
  try
    Otro.Poke := 50;
    Otro.Suelta := 650;
    var Res := CommitCon(Cid, Otro);
    var B := Crudo(Fich('b'));
    Check('D2 el fichero del paso QUE FALLA: lo que escribio quien lo tenia se queda y lo dice la nota de lo dejado (P3; ROJO contra la ' +
      '1.35.0)', Otro.Disparo and Abre(Res, SR_CHANGESET_ROLLED_BACK_FMT) and DejadoNombra(Res, Fich('b')) and B.EndsWith(SUYO),
      Dice([Copy(Res, 1, 500), B, Otro.Disparo]));
  finally
    Otro.Free;
  end;
  Cid := Prepara('d3', 'abc');
  var Antes: TArray<string> := [Crudo(Fich('a')), Crudo(Fich('b')), Crudo(Fich('c'))];
  Otro := TOtro.Create(Fich('b'), Fich('a'));
  try
    var Res := CommitCon(Cid, Otro);
    Check('D3 control: nadie mas escribe -> lo PROPIO vuelve (a.txt a su foto) con CHSET-026 y nada cambia', Otro.Disparo and
      Abre(Res, SR_CHANGESET_ROLLED_BACK_FMT) and Iguales([Crudo(Fich('a')), Crudo(Fich('b')), Crudo(Fich('c'))], Antes),
      Dice([Copy(Res, 1, 400), Otro.Disparo]));
  finally
    Otro.Free;
  end;
  Cid := Prepara('d4', 'axb');
  AntesA := Crudo(Fich('a'));
  Otro := TOtro.Create(Fich('x'), Fich('a'));
  try
    Otro.Escribe := Fich('b');
    Otro.Suelta := 150;
    var Res := CommitCon(Cid, Otro);
    var B := Crudo(Fich('b'));
    Check('D4 F10: otro escribe b mientras el lote espera en x -> el lote se PARA antes de b (SYS-047), lo suyo vuelve y b queda como lo ' +
      'dejo el otro, sin la edicion del lote (ROJO contra la 1.35.0: COMMIT COMPLETE mezclado)', Otro.Disparo and
      Es(Res, SR_CAMBIADO_DURANTE_LA_ESCRITURA_FMT) and (Crudo(Fich('a')) = AntesA) and B.EndsWith(SUYO) and not B.Contains('beta DOS'),
      Dice([Copy(Res, 1, 500), B, Otro.Disparo]));
  finally
    Otro.Free;
  end;
  Cid := Prepara('d5', 'ax');
  AntesA := Crudo(Fich('a'));
  Otro := TOtro.Create(Fich('x'), Fich('a'));
  try
    Otro.Suelta := 150;
    Otro.EscribeAlSoltar := True;
    var Res := CommitCon(Cid, Otro);
    var X := Crudo(Fich('x'));
    Check('D5 R1: quien tenia x lo escribe al soltarlo -> el reintento del renombre NO lo pisa (SYS-047), a vuelve y x conserva su linea ' +
      '(ROJO contra la 1.35.0: COMMIT COMPLETE y la linea perdida)', Otro.Disparo and Es(Res, SR_CAMBIADO_DURANTE_LA_ESCRITURA_FMT) and
      (Crudo(Fich('a')) = AntesA) and X.EndsWith(SUYO) and not X.Contains('equis DOS'), Dice([Copy(Res, 1, 500), X, Otro.Disparo]));
  finally
    Otro.Free;
  end;
end;

initialization
  Apunta('deshacer_ajeno_136', 'el deshacer no se lleva lo que escribio otro proceso (F09 de la auditoria externa de la 1.35)',
    TDeshacerAjeno136);

end.
