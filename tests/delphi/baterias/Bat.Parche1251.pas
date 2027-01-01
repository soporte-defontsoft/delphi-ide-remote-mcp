unit Bat.Parche1251;

{ Lo que fallaba en la 1.25.0 publicada, medido el 1-nov-2026 antes de planear la 1.26.

    T1 insert cuyo juez tarda mas de lo que espera un cliente (el renderizador suspendido
       mas de 50 s, de andamio: un form que espera al cargarse): en la 1.25.0 el cliente se
       rendia al minuto, el servidor seguia y ESCRIBIA, y el reintento duplicaba el control
       (medido en la VM: FileListBox2). Ahora no escribe tarde: DSGN-185, y el form no cambia.
    T1b repetir escribe, y una sola vez.
    T2 control: insert normal, escribe y no da DSGN-185.
    C1 preview de un frame inline que se contiene a si mismo: el renderizador caia a
       los 3,3 s con $C0000005 y DSGN-061 culpaba a un paquete. Ahora RENDER-026, con
       la cadena.
    C2 lint de ese frame: decia CLEAN de un form que no se carga.
    C3 control: un frame inline dos veces en un form, sin ciclo, se dibuja.
    C4 preview y lint no culpan del ciclo al codigo de un componente (Luna y Qwen, dirigido).
    I1 insert de un frame en si mismo: DSGN-186, no "no esta en la tabla" con la receta a mano,
       que llevaba a escribir el ciclo.
    I2 insert que cierra un ciclo por otro frame (UUno ya tiene a UDos, UDos en UUno): lo
       escribia con ok:true y la unidad de los dos con el uses circular. Ahora DSGN-186
       y nada escrito.
    I3 control: el primer insert de esos, sin ciclo, se escribe.
    I4 un control en un form que YA tiene el ciclo se inserta: el no lo cierra (mi primer
       arreglo le contestaba DSGN-186, cazado en vivo).
    I5 el ciclo se puede quitar a mano con delphi_edit, y lint queda limpio.
    N1 insert que escribe sin poder preguntar el orden: su DSGN-145 decia "Nothing was written"
       de lo que acababa de escribir (Qwen). N2 set index= en ese caso si niega, y lo dice.
    O1 VCL: el frame insertado con tres controles recibe TabOrder 3 (recibia 0,
       repetido), y el boton siguiente el 4.
    O2 control: un boton insertado sigue recibiendo el ultimo.
    E1 delphi_delete del propio enlace en un __delphi-temp: FILE-053 ya no manda
       solo a borrar el fichero real, que es lo vivo; nada se borra.

  Rojo contra la 1.25.0: T1, C1, C2, O1, E1. Rojo sin este ultimo arreglo: C4, I1, I2.

  De tests\python\test_parche_1251.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, Bat.Maquina, Bat.Arnes, Bat.Prueba, Lsp.Texts, FormRender.Textos;

{$TEXTBLOCK LF}

const
  CLASE_FRAME = 'TFrameUMarco';
  FRASE_NADA = 'Nothing was written';

type
  TParche1251 = class(TPrueba)
  strict private
    function D(const Kw: array of const): string;
    function Dir(const Nombre: string): string;
    procedure Guarda(const Ruta: string; const ElTexto: string);
    procedure Unidad(const Ruta: string; const Nombre: string; const Clase: string; const LaBase: string; const Campos: TArray<string>; const Usos: string);
    function BytesDe(const Rutas: TArray<string>): TArray<string>;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TParche1251.Ayudantes: TArray<string>;
begin
  Result := [CONVERSOR] + RENDERIZADORES;
end;

function TParche1251.D(const Kw: array of const): string;
begin
  Result := Llama('delphi_designer', Kw, 400);
end;

function TParche1251.Dir(const Nombre: string): string;
begin
  var P := Jaula + '\' + Nombre;
  CreaCarpeta(P);
  Result := P;
end;

procedure TParche1251.Guarda(const Ruta: string; const ElTexto: string);
begin
  EscribeCrudo(Ruta, ElTexto.Replace(#10, #13#10));
end;

procedure TParche1251.Unidad(const Ruta: string; const Nombre: string; const Clase: string; const LaBase: string; const Campos: TArray<string>; const Usos: string);
begin
  Guarda(Ruta, Format('unit %s;'#10#10'interface'#10#10'uses'#10'  %s;'#10#10'type'#10'  %s = class(%s)'#10'%s  ' +
      'end;'#10#10'implementation'#10#10'{$R *.dfm}'#10#10'end.'#10,
    [Nombre, Usos, Clase, LaBase, string.Join('', Cada(Campos, function(C: string): string
begin
  Result := Format('    %s'#10, [C]);
end))]));
end;

function TParche1251.BytesDe(const Rutas: TArray<string>): TArray<string>;
begin
  Result := Cada(Rutas, function(P: string): string
begin
  Result := Crudo(P);
end);
end;

procedure TParche1251.Mide;
begin
  Arranca([], 400);
  // T: el juez que tarda
  var F1 := Dir('lento');
  Llama('delphi_create', ['kind', 'project-vcl', 'dir', F1, 'name', 'Lento']);
  var Dfm1 := F1 + '\UMain.dfm';
  // la caja de paquetes hecha: sus ayudantes de vida corta no son el juez
  var R := D(['command', 'preview', 'path', Dfm1, 'maxwidth', 100]);
  var Antes := Crudo(Dfm1);
  var Resp: TArray<string> := nil;
  var Hilo := EnHilo(procedure
begin
  Resp := Resp + [D(['command', 'insert', 'path', Dfm1, 'classname', 'TButton'])];
end);
  var T0 := Segundos;
  Hilo.Start;
  var Rpid := 0;
  var Fin := Segundos + 30;
  while (Segundos < Fin) and (Rpid = 0) do
  begin
    Rpid := AyudanteNuevo(Srv);
    Sleep(2);
  end;
  var Suspendido := (Rpid <> 0) and Suspende(Rpid);
  try
    Sleep(52000);
  finally
    if Suspendido then
      Reanuda(Rpid);
  end;
  Hilo.Espera(300);
  if Resp <> nil then
    R := Resp[0]
  else
    R := '';
  var Dt := Segundos - T0;
  var Escrito := Crudo(Dfm1);
  Check('T1 un juez que tarda: nada escrito tarde (DSGN-185) y el form como estaba', Suspendido and Rechazado(R) and
    Es(R, SR_DESIGNER_JUEZ_TARDO_FMT) and (Escrito = Antes),
    Dice([Format('%.0f s', [Dt]), Format('suspendido=%s', [BoolToStr(Suspendido, True)]), Copy(R, 1, 260)]));
  if Escrito = Antes then
    R := D(['command', 'insert', 'path', Dfm1, 'classname', 'TButton']);
  var Cuerpo := TextoUtf8(Dfm1);
  Check('T1b repetir escribe, y una sola vez', Cuerpo.Contains('Button1') and not Cuerpo.Contains('Button2') and not Fallo(R),
    Copy(R, 1, 200));
  var F2 := Dir('normal');
  Llama('delphi_create', ['kind', 'project-vcl', 'dir', F2, 'name', 'Normal']);
  var Dfm2 := F2 + '\UMain.dfm';
  R := D(['command', 'insert', 'path', Dfm2, 'classname', 'TButton']);
  Check('T2 control: un insert normal escribe', TextoUtf8(Dfm2).Contains('Button1') and not Fallo(R), Copy(R, 1, 200));
  // O: el TabOrder de lo que se suelta
  R := D(['command', 'insert', 'path', Dfm2, 'classname', 'TButton']);
  R := D(['command', 'insert', 'path', Dfm2, 'classname', 'TButton']);
  Llama('delphi_create', ['kind', 'frame-vcl', 'name', 'UMarco', 'project', F2 + '\Normal.dproj']);
  R := D(['command', 'insert', 'path', Dfm2, 'classname', CLASE_FRAME]);
  Check('O1 el frame insertado tras tres controles recibe el TabOrder 3', R.Contains('TabOrder = 3'), Copy(R, 1, 300));
  R := D(['command', 'insert', 'path', Dfm2, 'classname', 'TButton']);
  Check('O2 control: el boton siguiente recibe el 4', R.Contains('TabOrder = 4'), Copy(R, 1, 300));
  // C: el frame que se contiene a si mismo
  var F3 := Dir('ciclo');
  Unidad(F3 + '\UAuto.pas', 'UAuto', 'TAuto', 'TFrame', ['Dentro: TAuto;'], 'Vcl.Forms');
  var Auto := F3 + '\UAuto.dfm';
  Guarda(Auto, '''
    object Auto: TAuto
      Left = 0
      Top = 0
      Width = 100
      Height = 80
      TabOrder = 0
      inline Dentro: TAuto
        Left = 0
        Top = 0
      end
    end

    ''');
  R := D(['command', 'preview', 'path', Auto, 'maxwidth', 100]);
  Check('C1 preview de un frame que se contiene a si mismo: RENDER-026 con la cadena, sin culpar a un paquete',
    Es(R, SR_RENDER_FRAME_CICLICO_FMT) and R.Contains('UAuto.dfm') and not Es(R, SR_DESIGNER_RENDER_FALLO_FMT),
    Copy(R, 1, 300));
  R := D(['command', 'lint', 'path', Auto]);
  Check('C2 lint no dice CLEAN de ese frame', Es(R, SR_RENDER_FRAME_CICLICO_FMT) and not Es(R, SN_DESIGNER_LINT_OK_FMT),
    Copy(R, 1, 300));
  var F4 := Dir('dos');
  Unidad(F4 + '\UHoja.pas', 'UHoja', 'THoja', 'TFrame', nil, 'Vcl.Forms');
  Guarda(F4 + '\UHoja.dfm', '''
    object Hoja: THoja
      Left = 0
      Top = 0
      Width = 40
      Height = 30
      TabOrder = 0
    end

    ''');
  Unidad(F4 + '\UDos.pas', 'UDos', 'TDos', 'TForm', ['H1: THoja;', 'H2: THoja;'], 'Vcl.Forms, UHoja');
  var DOS := F4 + '\UDos.dfm';
  Guarda(DOS, '''
    object Dos: TDos
      Left = 0
      Top = 0
      Caption = 'Dos'
      ClientHeight = 90
      ClientWidth = 120
      inline H1: THoja
        Left = 0
        Top = 0
        TabOrder = 0
      end
      inline H2: THoja
        Left = 50
        Top = 0
        TabOrder = 1
      end
    end

    ''');
  R := D(['command', 'preview', 'path', DOS, 'maxwidth', 100]);
  Check('C3 control: el mismo frame dos veces, sin ciclo, se dibuja', R.Contains('inlineWidth') and
    not Es(R, SR_RENDER_FRAME_CICLICO_FMT), Copy(R, 1, 220));
  R := D(['command', 'preview', 'path', Auto, 'maxwidth', 100]);
  var R2 := D(['command', 'lint', 'path', Auto]);
  // del catalogo, no en ingles a mano
  Check('C4 preview y lint no culpan del ciclo al codigo de un componente', Es(R, SR_RENDER_FRAME_CICLICO_FMT) and
    Es(R2, SR_RENDER_FRAME_CICLICO_FMT) and not Es(R, SN_DESIGNER_PREVIEW_IGNORADAS_NO_CONFIRMADAS_FMT) and
    not R2.Contains(TrozoDeFormato(SF_DSGN_LECTOR_DEL_CODIGO_FMT, 1)), Dice([Copy(R, 1, 300), Copy(R2, 1, 300)]));
  // I: insert no cierra un ciclo
  var F6 := Dir('insert_ciclo');
  Llama('delphi_create', ['kind', 'project-vcl', 'dir', F6, 'name', 'Cic']);
  var Dproj6 := F6 + '\Cic.dproj';
  Llama('delphi_create', ['kind', 'frame-vcl', 'name', 'UUno', 'project', Dproj6]);
  Llama('delphi_create', ['kind', 'frame-vcl', 'name', 'UDos', 'project', Dproj6]);
  var UNO := F6 + '\UUno.dfm';
  DOS := F6 + '\UDos.dfm';
  var DeAntes := BytesDe([UNO, F6 + '\UUno.pas']);
  R := D(['command', 'insert', 'path', UNO, 'classname', 'TFrameUUno']);
  Check('I1 un frame en si mismo: DSGN-186, sin la receta a mano, y nada escrito', Rechazado(R) and
    Es(R, SR_DESIGNER_INSERT_FRAME_CICLICO_FMT) and not Es(R, SR_DESIGNER_CLASS_FMT) and
    Iguales(BytesDe([UNO, F6 + '\UUno.pas']), DeAntes), Copy(R, 1, 300));
  R := D(['command', 'insert', 'path', UNO, 'classname', 'TFrameUDos']);
  Check('I3 control: UDos en UUno, sin ciclo, se escribe', TextoUtf8(UNO).Contains('FrameUDos1') and not Fallo(R),
    Copy(R, 1, 220));
  DeAntes := BytesDe([DOS, F6 + '\UDos.pas']);
  R := D(['command', 'insert', 'path', DOS, 'classname', 'TFrameUUno']);
  Check('I2 UUno en UDos cerraria el ciclo: DSGN-186 con la cadena y nada escrito', Rechazado(R) and
    Es(R, SR_DESIGNER_INSERT_FRAME_CICLICO_FMT) and R.Contains('UDos.dfm > UUno.dfm > UDos.dfm') and
    Iguales(BytesDe([DOS, F6 + '\UDos.pas']), DeAntes), Copy(R, 1, 420));
  R := D(['command', 'insert', 'path', Auto, 'classname', 'TButton']);
  Check('I4 un control en un form que ya tiene el ciclo se inserta, sin DSGN-186',
    not Es(R, SR_DESIGNER_INSERT_FRAME_CICLICO_FMT) and not Fallo(R) and TextoUtf8(Auto).Contains('Button1'), Copy(R, 1, 300));
  // su DSGN-145, y sin la frase de "nada escrito" del catalogo: 'Nothing was written' not in r, a mano, pasaba tambien sin la
  // nota (revisor de baterias de la 1.27)
  var NadaEscrito := Copy(SF_DESIGNER_ORDEN_NADA_ESCRITO.Trim, 1, 40);
  // ...ni ninguna otra del catalogo que lo diga: el trozo de UNA dejaba pasar las demas (revisor del diff de la cola de la
  // 1.27); que la frase siga en el catalogo es parte del check
  var CONFrase := LosQue(Catalogo.Textos, function(const N: string): Boolean
begin
  Result := Catalogo[N].Txt.Contains(FRASE_NADA);
end);
  Check('N1 ese insert escribe, y su nota (DSGN-145) no dice que no escribio', Es(R, SN_DESIGNER_ULTIMO_SIN_JUEZ_FMT) and
    not R.Contains(NadaEscrito) and (Length(CONFrase) > 1) and not R.Contains(FRASE_NADA),
    Dice([Copy(R, 1, 900), Length(CONFrase)]));
  Antes := Crudo(Auto);
  R := D(['command', 'set', 'path', Auto, 'component', 'Button1', 'index', 1]);
  Check('N2 set index= sin poder preguntar el orden niega y lo dice', Rechazado(R) and R.Contains(NadaEscrito) and
    (Crudo(Auto) = Antes), Copy(R, 1, 400));
  R := Llama('delphi_edit', ['path', Auto, 'old', '  inline Dentro: TAuto'#13#10'    Left = 0'#13#10'    Top = 0'#13#10'  end',
    'new', '']);
  R2 := D(['command', 'lint', 'path', Auto]);
  Check('I5 el ciclo se quita con delphi_edit y lint ya no lo ve', not Fallo(R) and
    not TextoUtf8(Auto).Contains('inline Dentro') and not Es(R2, SR_RENDER_FRAME_CICLICO_FMT),
    Dice([Copy(R, 1, 220), Copy(R2, 1, 220)]));
  // E: el propio enlace dentro de un __delphi-temp
  var F5 := Dir('enlace');
  var Temp := F5 + '\' + TEMPORALES;
  CreaCarpeta(Temp);
  var Vivo := F5 + '\vivo';
  CreaCarpeta(Vivo);
  EscribeDos(Vivo + '\dato.txt', 'dato');
  var ENL := Temp + '\enlace';
  Ejecuta(['cmd', '/c', 'mklink', '/J', ENL, Vivo]);
  R := Llama('delphi_delete', ['path', ENL]);
  Check('E1 FILE-053 sobre el propio enlace dice que el enlace es del operador; lo vivo sigue',
    Es(R, SR_FILE_DELETE_TEMP_ENLACE_FMT) and R.Contains('operator') and Existe(Vivo + '\dato.txt'), Copy(R, 1, 420));
  Cierra(Srv);
end;

initialization
  Apunta('parche_1251', 'parche 1.25.1', TParche1251);

end.
