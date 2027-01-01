unit Bat.RenderHijos118;

{ El renderizador VCL con un componente DUMMY que lanza un hijo y espera (URenderReachDummy, de
  src\Render\Pruebas: el producto no la enlaza) y su vigia interno apagado: la variante la hace y la compila el
  propio servidor (mc.variante_del_renderizador; hasta la 1.29 era un exe a mano y la bateria salia sin checks,
  I10). Mide el limite REAL exterior (RENDER_TIEMPO_MS, del fuente) y que el Job mata al hijo.
  Mutante: omitir AssignProcessToJobObject en la rama sin AppContainer de RunCore.
  El arnes limpia solo sus PID verificados, tambien con el mutante.

  De tests\python\test_render_hijos_118.py. }

interface

implementation

uses
  System.Classes, System.SysUtils, System.JSON, Winapi.Windows, Bat.Maquina, Bat.Ide, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TRenderHijos118 = class(TPrueba)
  strict private
    function Tick(const Path: string): Integer;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TRenderHijos118.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES + [CONVERSOR];
end;

{ Lo que lleva contado; -1 si no se deja leer. }
function TRenderHijos118.Tick(const Path: string): Integer;
begin
  Result := -1;
  if Path = '' then
    Exit;
  for var I := 1 to 20 do
  begin
    try
      var Text := BytesDe(Path).Trim;
      if Text <> '' then
        Exit(StrToInt(Text));
    except
      on EFOpenError do; // lo esta escribiendo
    end;
    Sleep(50);
  end;
end;

procedure TRenderHijos118.Mide;
var
  Sale: string;
  Pids: TArray<Integer>;
begin
  Arranca([], 110);
  Pids := nil;
  try
    var Helper := VarianteDelRenderizador(Srv, Jaula, 'Vcl', [['FormRender.Comun.pas', '  if AMs <= 0 then',
      '  if True then // DUMMY: el vigia interno apagado']], ['URenderReachDummy.pas']);
    CopiaFichero(Helper, ExtractFileDir(Exe) + '\DelphiFormRenderVcl.exe');
    Check('la variante DUMMY la compila el servidor', TFile.Exists(Helper));
    var F := Jaula + '\DUMMY-wait.dfm';
    EscribeDos(F, 'object Dummy: TDummy'#10' ClientWidth = 160'#10' ClientHeight = 100'#10' object Hold: TDummyReach'#10 +
      ' Accion = ''espera'''#10' end'#10'end'#10);
    Sale := '';
    var Start := Segundos;
    var Worker := EnHilo(procedure
      begin
        Sale := Llama('delphi_designer', ['command', 'preview', 'path', F, 'out', Jaula + '\DUMMY.png', 'inline', 'false']);
      end);
    Worker.Start;
    var Counter := '';
    while Worker.Vivo and (Counter = '') and (Segundos - Start < 15) do
    begin
      Counter := string.Join('', Copy(Ficheros(Base, 'DUMMY-counter.txt', True), 0, 1));
      Sleep(100);
    end;
    Check('fixture hijo creado', Counter <> '');
    var First := Tick(Counter);
    Sleep(500);
    var Second := Tick(Counter);
    Check('control hijo escribe durante la espera', (First >= 0) and (Second > First));
    if Counter <> '' then
      for var Name in ['DUMMY-parent.pid', 'DUMMY-child.pid'] do
        if TFile.Exists(ExtractFileDir(Counter) + '\' + Name) then
          Pids := Pids + [StrToInt(Crudo(ExtractFileDir(Counter) + '\' + Name).Trim)];
    // el limite exterior, del fuente (eran 74 y 90 a mano): el plazo del servidor (RENDER_TIEMPO_MS; un segundo menos, lo que
    // pasa entre que la bateria pide y el servidor empieza a contar) y ese plazo mas el margen de su vigia
    // (MARGEN_DEL_VIGIA_MS), que sin el vigia interno ya no habla antes
    var Plazo := EnteroDelFuente('Server/Lsp.FormRender.pas', 'RENDER_TIEMPO_MS') / 1000;
    var Margen := EnteroDelFuente('Server/Lsp.FormRender.pas', 'MARGEN_DEL_VIGIA_MS') / 1000;
    Worker.Espera(Plazo + Margen + 10);
    var Elapsed := Segundos - Start;
    Check(Format('limite exterior real entre %g y %g segundos', [Plazo - 1, Plazo + Margen], TFormatSettings.Invariant), not Worker.Vivo and
      (Plazo - 1 < Elapsed) and (Elapsed < Plazo + Margen), FloatToStr(Elapsed));
    Check('rechazo etiquetado del vigia exterior', Es(Sale, SR_DESIGNER_RENDER_TIEMPO_FMT), Copy(Sale, 1, 400));
    var Last := Tick(Counter);
    Sleep(700);
    var After := Tick(Counter);
    // (o ya no hay carpeta: el servidor borra la del render al acabar, y Windows no deja borrar el directorio actual de un
    // proceso vivo, el del hijo que escribia ahi)
    var CarpetaViva := (Counter <> '') and TDirectory.Exists(ExtractFileDir(Counter));
    Check('contador se detiene (o su carpeta ya se borro)', (Counter <> '') and (((Last >= 0) and (After = Last)) or not CarpetaViva),
      Dice([Last, After, CarpetaViva]));
    Check('fixture identifica padre e hijo', Length(Pids) = 2, Bat.Maquina.Pids(Pids));
    Check('ningun PID DUMMY sigue vivo', (Length(Pids) = 2) and not PidVivo(Pids[0]) and not PidVivo(Pids[1]));
    Check('servidor sigue contestando', not Fallo(Llama('delphi_list', ['root', Jaula])));
  finally
    Cierra(Srv);
  end;
  Recoge;
  Check('BASE borrada con el exe', not Existe(Base));
end;

initialization
  Apunta('render_hijos_118', 'render hijos 118', TRenderHijos118, True); // compila una variante del renderizador

end.
