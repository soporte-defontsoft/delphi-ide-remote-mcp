unit Bat.JuezPlazo127;

{ El juez de una edicion del disenador, con el plazo de la edicion (R4 del revisor del paisaje de la 1.27).

  Una edicion tiene lo que espera un cliente (ESPERA_DEL_CLIENTE_MS) para juzgarse: pasado, DSGN-185 y nada
  escrito. Pero cada juez se lanzaba con el plazo de un preview (RENDER_TIEMPO_MS; su vigia MARGEN_DEL_VIGIA_MS
  antes): uno colgado contestaba a los 75 s, cuando el cliente ya se habia rendido al minuto, y un segundo juez
  de la misma edicion volvia a tener el plazo entero.

    J1 insert con el renderizador del juez suspendido y sin reanudar (andamio de un juez colgado): DSGN-185,
       el form como estaba, y la respuesta entre lo que espera un cliente (no antes: el juez tuvo su plazo) y
       el plazo de un preview menos un margen (antes, el servidor lo paraba ahi). Las tres constantes, del
       fuente (Lsp.FormRender).
    J2 control: repetir el insert escribe, una sola vez.
    J3 (A3 del revisor del paisaje de la 1.27) delphi_edit de un form con un frame en linea: lo escrito lo
       juzga DESPUES el lector del IDE (AvisosDelLector), y ese juez tenia el plazo de un preview, con la
       edicion ya en disco. Con su renderizador suspendido, la edicion escrita, sin fallo, y la respuesta
       entre lo que espera un cliente y el plazo de un preview menos un margen: lo que le queda a la
       llamada, contado desde que empezo (PlazoDelCliente).
    J4 ...y la respuesta DICE que el lector no confirmo el form (EDIT-131, con su porque): se callaba, y el
       silencio se leia como que el form carga.
    J5 delphi_designer lint del mismo form, con su lector suspendido: el plazo del cliente desde que empezo
       la llamada, como las ediciones (tenia el de un preview), y DSGN-154 en vez de CLEAN.
    J6 ...y DSGN-154 (y EDIT-131) dicen por que se le pregunto al lector: un frame en linea, no '0 line(s) hold a
       property' de un form que no tiene ninguna.

  Rojo contra a92f053: J1 (75,1 s). Mutante: Pet.PlazoMs := 0 en JuezDelIde (Lsp.FormRender) -> J1 rojo.
  Rojo contra c582da0 (produccion del 4-nov): J3 (75,2 s, con la edicion ya escrita al suspender el juez), J4 (la
  respuesta, sin una palabra del lector), J5 (75,2 s) y J6 ('0 line(s) hold a property', medido).

  De tests\python\test_juez_plazo_127.py. }

interface

implementation

uses
  System.SysUtils, Bat.Maquina, Bat.Ide, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TJuezPlazo127 = class(TPrueba)
  strict private
    Colgados: TArray<Integer>;
    function D(const Kw: array of const): string;
    procedure ConLosAyudantesColgados(out ASale1: string; out ASale2: Double; out ASale3: Integer; const Llamada: TFunc<string>);
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TJuezPlazo127.Ayudantes: TArray<string>;
begin
  Result := [CONVERSOR] + RENDERIZADORES;
end;

function TJuezPlazo127.D(const Kw: array of const): string;
begin
  Result := Llama('delphi_designer', Kw, 400);
end;

{ La llamada con TODOS los ayudantes de este servidor suspendidos: los que hay al empezarla - desde el juez vivo (P3 de la 1.32.0) uno libre de una llamada anterior atiende la siguiente sin lanzar nada, y el lint y el lector de lo escrito ya van a el - y el que lance, en cuanto aparece. Asi el que la atienda esta colgado, sea cual sea. (respuesta, segundos, cuantos se suspendieron) }
procedure TJuezPlazo127.ConLosAyudantesColgados(out ASale1: string; out ASale2: Double; out ASale3: Integer; const Llamada: TFunc<string>);
begin
  var Suyos: TArray<Integer> := nil;
  for var De in RENDERIZADORES do
    for var P in HijosDe((Srv as TStdio).Pid, De) do
      if Suspende(P) then
        Suyos := Suyos + [P];
  var Resp: TArray<string> := nil;
  var Hilo := EnHilo(procedure
begin
  Resp := Resp + [Llamada()];
end);
  var T0 := Segundos;
  Hilo.Start;
  while Hilo.Vivo and (Segundos - T0 < 300) do
  begin
    var PLeido := AyudanteNuevo(Srv, 'DelphiFormRenderVcl.exe', Suyos);
    if (PLeido <> 0) and Suspende(PLeido) then
      Suyos := Suyos + [PLeido];
    Sleep(2);
  end;
  Hilo.Espera(300);
  Colgados := Colgados + Suyos;
  ASale1 := (if (Resp <> nil) then Resp[0] else '');
  ASale2 := Segundos - T0;
  ASale3 := Length(Suyos);
end;

procedure TJuezPlazo127.Mide;
begin
  var EsperaS := EnteroDelFuente('Server/Lsp.FormRender.pas', 'ESPERA_DEL_CLIENTE_MS') / 1000;
  var RenderS := EnteroDelFuente('Server/Lsp.FormRender.pas', 'RENDER_TIEMPO_MS') / 1000;
  Arranca([], 400);
  var Rpid := 0;
  var Suspendido := False;
  // los suspendidos de J3 y J5, que se reanudan al final
  Colgados := nil;
  try
    // las tablas listas: con la cache fria el juez no llega a lanzarse y J1 seria otro rojo
    var Tablas_ := Tablas(Srv);
    Check('fixture: las tablas del disenador listas', Todos(Tablas_, TablaLista),
      Copy(Junta(Tablas_), 1, 400));
    var F1 := Jaula + '\colgado';
    CreaCarpeta(F1);
    var R := Llama('delphi_create', ['kind', 'project-vcl', 'dir', F1, 'name', 'Colgado']);
    var Dfm1 := F1 + '\UMain.dfm';
    Check('fixture: el proyecto nace', not Fallo(R) and TFile.Exists(Dfm1), Copy(R, 1, 200));
    // la caja de paquetes hecha: sus ayudantes de vida corta no son el juez
    R := D(['command', 'preview', 'path', Dfm1, 'maxwidth', 100]);
    Check('fixture: el preview dibuja', not Fallo(R) and R.Contains('inlineWidth'), Copy(R, 1, 200));
    var Antes := Crudo(Dfm1);
    var Resp: TArray<string> := nil;
    // el ayudante que atiende ESTA llamada es uno que no estaba al empezarla: desde el juez vivo (P3 de la 1.32.0) uno de una
    // llamada anterior sigue vivo y libre, y suspender ese no suspende nada de esta
    var Vivos := HijosDe((Srv as TStdio).Pid, 'DelphiFormRenderVcl.exe');
    var Hilo := EnHilo(procedure
begin
  Resp := Resp + [D(['command', 'insert', 'path', Dfm1, 'classname', 'TButton'])];
end);
    var T0 := Segundos;
    Hilo.Start;
    var Fin := Segundos + 30;
    while (Segundos < Fin) and (Rpid = 0) do
    begin
      Rpid := AyudanteNuevo(Srv, 'DelphiFormRenderVcl.exe', Vivos);
      Sleep(2);
    end;
    Suspendido := (Rpid <> 0) and Suspende(Rpid);
    Hilo.Espera(300);
    var Dt: Double := Segundos - T0;
    if Resp <> nil then
      R := Resp[0]
    else
      R := '';
    var Escrito := Crudo(Dfm1);
    Check(Format('J1 un juez colgado se para en el plazo de la edicion: DSGN-185 entre %.0f y %.0f s y el form como estaba',
      [EsperaS, RenderS - 2]), Suspendido and Rechazado(R) and Es(R, SR_DESIGNER_JUEZ_TARDO_FMT) and (Escrito = Antes) and
      (EsperaS <= Dt) and (Dt < RenderS - 2), Dice([Format('%.1f s', [Dt]),
      Format('suspendido=%s', [BoolToStr(Suspendido, True)]), Copy(R, 1, 260)]));
    R := D(['command', 'insert', 'path', Dfm1, 'classname', 'TButton']);
    var Cuerpo := TextoUtf8(Dfm1);
    Check('J2 control: repetir escribe, y una sola vez', Cuerpo.Contains('Button1') and not Cuerpo.Contains('Button2') and
      not Fallo(R), Copy(R, 1, 200));
    // J3: un form con un frame en linea (esa carga no la juzga ninguna tabla: va al lector del IDE)
    var F3 := Jaula + '\escrito';
    CreaCarpeta(F3);
    var Filas1: TArray<TArray<string>> := [
      ['UMarco.pas', '''
      unit UMarco;

      interface

      uses
        System.Classes, Vcl.Forms, Vcl.StdCtrls, Vcl.Controls;

      type
        TFrameUMarco = class(TFrame)
          EdMarco: TEdit;
        end;

      implementation

      {$R *.dfm}

      end.

      '''],
      ['UMarco.dfm', '''
      object FrameUMarco: TFrameUMarco
        Left = 0
        Top = 0
        Width = 320
        Height = 240
        TabOrder = 0
        object EdMarco: TEdit
          Left = 10
          Top = 10
          Width = 121
          Height = 23
          TabOrder = 0
        end
      end

      '''],
      ['UConMarco.pas', '''
      unit UConMarco;

      interface

      uses
        System.Classes, Vcl.Forms, Vcl.StdCtrls, Vcl.Controls, UMarco;

      type
        TFConMarco = class(TForm)
          Marco1: TFrameUMarco;
        end;

      implementation

      {$R *.dfm}

      end.

      '''],
      ['UConMarco.dfm', '''
      object FConMarco: TFConMarco
        Caption = 'Antes'
        ClientWidth = 400
        ClientHeight = 300
        inline Marco1: TFrameUMarco
          Left = 24
          Top = 30
          TabOrder = 0
        end
      end

      ''']];
    for var Fila in Filas1 do
    begin
      var Nombre := Fila[0];
      var ElTexto := Fila[1];
      EscribeDos(F3 + '\' + Nombre, ElTexto);
    end;
    var Dfm3 := F3 + '\UConMarco.dfm';
    // el lector que juzga lo escrito va DESPUES de escribir: la edicion en disco y sin fallo prueba que el colgado fue ese
    // (uno colgado antes de escribir no la dejaria escrita)
    var N3: Integer;
    ConLosAyudantesColgados(R, Dt, N3, function: string
begin
  Result := Srv.Call('delphi_edit', ['path', Dfm3, 'old', 'Caption = ''Antes''', 'new', '  Caption = ''Despues'''], 400);
end);
    Check(Format('J3 delphi_edit de un form: el lector del IDE que juzga lo escrito tiene lo que le queda a la llamada, ' +
        'no el plazo de un preview: respuesta entre %.0f y %.0f s, la edicion escrita y sin fallo', [EsperaS, RenderS - 2]),
      (N3 > 0) and not Fallo(R) and (EsperaS <= Dt) and (Dt < RenderS - 2) and Crudo(Dfm3).Contains('Despues'),
      Dice([Format('%.1f s', [Dt]), Format('suspendidos=%d', [N3]), Copy(R, 1, 260)]));
    Check('J4 ...y la respuesta lo DICE: el lector del IDE no confirmo que el form carga (EDIT-131), con su porque',
      Es(R, SN_EDIT_LECTOR_SIN_CONFIRMAR_FMT) and R.Contains('UConMarco.dfm'), Cola(R, 600));
    var Edit3: TArray<string> := [R];
    // J5: el lint del mismo form, con su lector suspendido
    var N5: Integer;
    ConLosAyudantesColgados(R, Dt, N5, function: string
begin
  Result := D(['command', 'lint', 'path', Dfm3]);
end);
    Check(Format('J5 delphi_designer lint: su lector del IDE tiene lo que le queda a la llamada, no el plazo de un ' +
        'preview: respuesta entre %.0f y %.0f s, y DSGN-154 (no CLEAN)', [EsperaS, RenderS - 2]), (N5 > 0) and
      (EsperaS <= Dt) and (Dt < RenderS - 2) and Es(R, SN_DESIGNER_LINT_SIN_LECTOR_FMT) and not Es(R, SN_DESIGNER_LINT_OK_FMT),
      Dice([Format('%.1f s', [Dt]), Format('suspendidos=%d', [N5]), Copy(R, 1, 400)]));
    var PORFrame := SF_DSGN_LECTOR_POR_FRAME;
    Check('J6 ...y dice el motivo real: un frame en linea, sin contar lineas que no hay (ni el lint ni la edicion)',
      R.Contains(PORFrame) and not R.Contains('0 line(s)') and string.Join('', Edit3).Contains(PORFrame),
      Dice([Copy(R, 1, 400), Cola(Edit3[0], 400)]));
  finally
    if Suspendido then
      Reanuda(Rpid);
    for var P in Colgados do
      Reanuda(P);
    Cierra(Srv);
  end;
end;

initialization
  Apunta('juez_plazo_127', 'el juez con el plazo de la edicion 1.27 (R4)', TJuezPlazo127);

end.
