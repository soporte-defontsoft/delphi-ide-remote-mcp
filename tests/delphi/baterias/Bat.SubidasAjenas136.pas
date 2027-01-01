unit Bat.SubidasAjenas136;

{ F06 de la auditoria externa de la 1.35 (GPT Astra 6.3), medido el 20-dic-2026: una subida a trozos se
  reconocia solo por la LONGITUD del fichero. A empieza "aaaa", B empieza otra al mismo nombre con "bbbb" (y la da
  por verificada), A sigue con "cccc" en el offset 4: quedaba "bbbbcccc" y A recibia ok; con sha256, la cuarentena de A
  se llevaba ademas el fichero que B ya habia verificado. Invariante 4 de la auditoria: una transferencia fallida nunca
  retira ni altera el resultado verificado de otra. Ahora el servidor recuerda quien empezo cada subida y el sello de
  lo que dejo su ultimo trozo; una continuacion de otro, o sobre un fichero que cambio, se niega (UPLOAD-016).

  Dos agentes: HTTP, dos sesiones con nombre distinto.

    U1 A aaaa, B bbbb (verificado), A cccc en 4 -> UPLOAD-016 y el fichero sigue siendo el de B (ROJO contra la 1.35.0)
    U2 control: A aaaa, A cccc en 4 -> aaaacccc, como siempre
    U3 el fichero cambia por fuera entre dos trozos de A -> UPLOAD-016 y lo de fuera se queda (ROJO)
    U4 (revisor del paisaje de la 1.36) quien sube SIN nombre ni sesion, por el protocolo moderno y por el clasico:
       su identidad propia nace en cada peticion, y su segundo trozo es SUYO -> aaaacccc (ROJO contra 9d0489da:
       UPLOAD-016 sobre su propia subida; en la 1.35.0 funcionaba)
    U5 (D01 de la auditoria diferencial de la 1.36.0) la excepcion de U4 miraba solo al DUENO: A con nombre seguia la
       subida que una peticion suelta habia rehecho y verificado -> UPLOAD-016 y el fichero sigue siendo el de B, sin
       sha y con el de aaaacccc (que ademas mandaba a la cuarentena el fichero verificado de B); lo mismo con B una
       sesion sin nombre, y con A una sesion sin nombre tras B suelta (ROJO contra la 1.36.0: bbbbcccc con ok).
       Limite que queda: entre dos peticiones sueltas solo deciden el sello y el ultimo trozo (no hay identidad)
    U6 (repaso por la regla 8, 22-dic) A se equivoca de offset en su propia subida: se le dice el que toca; se le decia que el
       fichero habia cambiado en disco, y no era verdad

  De tests\python\test_subidas_ajenas_136.py. }

interface

implementation

uses
  Bat.Ide, System.JSON, System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  TOKEN = 'test-token-subidas-136';

type
  TSubidasAjenas136 = class(TPrueba)
  strict private
    C: TCliente;
    function Trozo(const Ruta, Datos: string; Offset: Integer; const Sha: string): TJSONObject;
    function Sube(AQuien: TCliente; const Ruta, Datos: string; Offset: Integer = 0; const Sha: string = ''): string;
    function Suelta(const Ruta, Datos: string; Offset: Integer = 0; const Sha: string = ''): string;
  public
    procedure Mide; override;
  end;

function TSubidasAjenas136.Trozo(const Ruta, Datos: string; Offset: Integer; const Sha: string): TJSONObject;
begin
  Result := Obj(['path', Ruta, 'chunkbase64', EnBase64(Datos), 'offset', Offset]);
  if Sha <> '' then
    Anade(Result, ['sha256', Sha]);
end;

function TSubidasAjenas136.Sube(AQuien: TCliente; const Ruta, Datos: string; Offset: Integer; const Sha: string): string;
begin
  Result := AQuien.Call('delphi_upload', Trozo(Ruta, Datos, Offset, Sha), 120);
end;

{ Quien ni dice su nombre ni abre sesion, por el protocolo moderno. }
function TSubidasAjenas136.Suelta(const Ruta, Datos: string; Offset: Integer; const Sha: string): string;
begin
  Result := LlamaModerna(C, '', 'delphi_upload', Trozo(Ruta, Datos, Offset, Sha), 120);
end;

procedure TSubidasAjenas136.Mide;
begin
  var Port := PuertoLibre;
  EscribeDos(ExtractFileDir(Exe) + '\settings.ini', Format('[Server]'#10'Port=%d'#10'BindIP=127.0.0.1'#10#10'[Workspace.Op]'#10 +
    'Token=%s'#10'Roots=%s'#10, [Port, TOKEN, Jaula]));
  ArrancaHttp(Port, nil, '', True);
  var A: TCliente := Cliente(Port, TOKEN, 120, 'agente-a');
  var B: TCliente := Cliente(Port, TOKEN, 120, 'agente-b');
  var P := Jaula + '\u1.bin';
  Sube(A, P, 'aaaa');
  var Rb := Sube(B, P, 'bbbb', 0, Sha256De('bbbb'));
  var R := Sube(A, P, 'cccc', 4);
  Check('U1 A sigue sobre la subida que B empezo despues: UPLOAD-016 y el fichero sigue siendo el de B (ROJO contra la 1.35.0: ' +
    'bbbbcccc con ok)', Rb.Contains('"verified":true') and Abre(R, SR_UPLOAD_CONTINUACION_AJENA_FMT) and (BytesDe(P) = 'bbbb'),
    Dice([Copy(Rb, 1, 160), Copy(R, 1, 300), BytesDe(P)]));
  P := Jaula + '\u2.bin';
  Sube(A, P, 'aaaa');
  R := Sube(A, P, 'cccc', 4);
  Check('U2 control: A aaaa y A cccc en 4 -> aaaacccc', not Fallo(R) and (BytesDe(P) = 'aaaacccc'), Dice([Copy(R, 1, 200), BytesDe(P)]));
  P := Jaula + '\u3.bin';
  Sube(A, P, 'aaaa');
  EscribeCrudo(P, 'ZZZZ');
  R := Sube(A, P, 'cccc', 4);
  Check('U3 el fichero cambio por fuera entre dos trozos: UPLOAD-016 y lo de fuera se queda (ROJO contra la 1.35.0)',
    Abre(R, SR_UPLOAD_CONTINUACION_AJENA_FMT) and (BytesDe(P) = 'ZZZZ'), Dice([Copy(R, 1, 300), BytesDe(P)]));
  P := Jaula + '\u6.bin';
  Sube(A, P, 'aaaaaaaa');
  R := Sube(A, P, 'cccc', 6);
  Check('U6 A se equivoca de offset en SU subida: UPLOAD-001 con el que toca, no "ha cambiado en disco" (ROJO contra la 1.36.2)',
    Abre(R, SR_UPLOAD_OFFSET_INSIDE_FMT) and (BytesDe(P) = 'aaaaaaaa'), Dice([Copy(R, 1, 300), BytesDe(P)]));
  C := Cliente(Port, TOKEN, 120);
  for var Camino in ['moderno', 'clasico'] do
  begin
    P := Jaula + '\u4_' + Camino + '.bin';
    if Camino = 'moderno' then
    begin
      Suelta(P, 'aaaa');
      R := Suelta(P, 'cccc', 4);
    end
    else
    begin
      LlamaSinSesion(C, 'delphi_upload', Trozo(P, 'aaaa', 0, ''));
      R := LlamaSinSesion(C, 'delphi_upload', Trozo(P, 'cccc', 4, ''));
    end;
    Check(Format('U4 %s: quien sube sin nombre ni sesion sigue SU subida -> aaaacccc (ROJO contra 9d0489da: UPLOAD-016, su ' +
      'identidad cambia en cada peticion)', [Camino]), not Es(R, SR_UPLOAD_CONTINUACION_AJENA_FMT) and (BytesDe(P) = 'aaaacccc'),
      Dice([Copy(R, 1, 300), BytesDe(P)]));
  end;
  // una sesion ESTABLE sin nombre
  var S: TCliente := OtraSesion(C, '');
  for var N := 0 to 3 do
  begin
    var Que := string('B suelta|B suelta, A con el sha de aaaacccc|B sesion sin nombre|A sesion sin nombre, B suelta').Split(['|'])[N];
    P := Jaula + Format('\u5_%d.bin', [N]);
    var Empieza := A;
    if N = 3 then
      Empieza := S;
    Sube(Empieza, P, 'aaaa');
    if N = 2 then
      Rb := Sube(S, P, 'bbbb', 0, Sha256De('bbbb'))
    else
      Rb := Suelta(P, 'bbbb', 0, Sha256De('bbbb'));
    var Sha := '';
    if N = 1 then
      Sha := Sha256De('aaaacccc');
    R := Sube(Empieza, P, 'cccc', 4, Sha);
    Check(Format('U5 %s: A sigue tras B, que rehizo y verifico -> UPLOAD-016 y el fichero sigue siendo el de B (ROJO contra la ' +
      '1.36.0: bbbbcccc con ok)', [Que]), Rb.Contains('"verified":true') and Abre(R, SR_UPLOAD_CONTINUACION_AJENA_FMT) and
      (BytesDe(P) = 'bbbb'), Dice([Copy(Rb, 1, 160), Copy(R, 1, 300), BytesDe(P)]));
  end;
end;

initialization
  Apunta('subidas_ajenas_136', 'una subida no continua sobre la de otro (F06 de la auditoria externa de la 1.35)',
    TSubidasAjenas136);

end.
