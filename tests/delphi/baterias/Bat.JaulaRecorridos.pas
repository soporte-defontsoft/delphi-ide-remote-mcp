unit Bat.JaulaRecorridos;

{ Lectura de arboles: cada tool ve solo lo legible, tambien tras un junction.

  De tests\python\test_jaula_recorridos.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  MARK = 'UJaulaVictima';

type
  TJaulaRecorridos = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure TJaulaRecorridos.Mide;
begin
  var Mine := Base + '\mio';
  var Victim := Base + '\victima';
  CreaCarpeta(Mine);
  CreaCarpeta(Victim);
  // la unidad suelta de dentro (se crea abajo): la victima la LISTA por su ruta absoluta, para que el .dproj de fuera la
  // sirviera de verdad si un recorredor cruzara el enlace; sin eso (solo un DCCReference, sin .dpr) no la servia ni cruzando y
  // la ausencia de abajo no podia fallar (revisor del diff de la cola de la 1.27)
  var Suelta := Mine + '\suelta';
  var Usuelta := Suelta + '\USuelta.pas';
  var Files := Dic([MARK + '.pas', 'unit ' + MARK + '''
    ;
    interface
    uses ULocal;
    implementation
    procedure Otra; begin Saludo; end;
    end.

    ''', 'JaulaVictimaTests.dpr', '''
    program JaulaVictimaTests;
    {$APPTYPE CONSOLE}
    begin end.

    ''', 'JaulaVictima.dfm', '''
    object JaulaVictima: TForm
      OnClick = Saludo
    end

    ''', 'JaulaVictima.dproj', '<Project><ItemGroup><DCCReference Include="USuelta.pas" /></ItemGroup></Project>', 'JaulaVictima.dpr', Format('program JaulaVictima;'#10'uses'#10'  USuelta in ''%s'';'#10'begin end.'#10, [Usuelta])]);
  for var N in Files.Textos do
  begin
    var T := Files.Debe(N);
    Escribe(Victim + '\' + N, Crlf(T.Txt));
  end;
  var Before := DicDe(Files.Textos, function(N: string): string
begin
  Result := Crudo(Victim + '\' + N);
end);
  var Link := Mine + '\enlace';
  Check('fixture junction a victima fuera de todas las raices', Junction(Link, Victim));
  Arranca(['DELPHI_MCP_ROOTS=' + Mine], 180);
  try
    var R := Llama('delphi_create', ['kind', 'project-console', 'dir', Mine, 'name', 'JaulaLocal']);
    Check('fixture proyecto local creado', not Fallo(R), R);
    var Local := Mine + '\ULocal.pas';
    EscribeCrudo(Local, #$EF#$BB#$BF + AUtf8(Crlf('''
      unit ULocal;
      interface
      procedure Saludo;
      implementation
      procedure Saludo; begin end;
      end.

      ''')));
    R := Llama('delphi_config', ['command', 'add-unit', 'project', Mine + '\JaulaLocal.dproj', 'path', Local]);
    Check('fixture unidad local registrada', not Fallo(R), R);
    // (revisor de baterias, 18-oct-2026) cada tool tiene que ver lo LOCAL: solo ausencias, una respuesta vacia pasaba
    // (discover no tenia nada que ver)
    Escribe(Mine + '\LocalTests.dpr', Crlf('''
      program LocalTests;
      {$APPTYPE CONSOLE}
      begin end.

      '''));
    var LOLocal := Dic(['delphi_test', 'LocalTests', 'delphi_symbols', 'Saludo', 'delphi_references', 'ULocal.pas',
      'delphi_rename_symbol', 'ULocal.pas']);
    var LosTool1: TArray<string> := ['delphi_test', 'delphi_symbols', 'delphi_references', 'delphi_rename_symbol'];
    var LosArgs1: TArray<TJson> := [Dic(['command', 'discover', 'path', Mine]), Dic(['path', Mine]),
      Dic(['path', Local, 'line', 2, 'character', 11]),
      Dic(['path', Local, 'line', 2, 'character', 11, 'newname', 'SaludoNuevo', 'mode', 'preview'])];
    for var N1 := 0 to 3 do
    begin
      var Tool := LosTool1[N1];
      var Args := LosArgs1[N1];
      R := Llama(Tool, Con(Args, []));
      Check(Tool + Format(': responde sin nombres ni contenido de fuera, y con lo de dentro (%s)', [LOLocal.Debe(Tool).Txt]),
        not SinRespuesta(R) and not Fallo(R) and R.Contains(LOLocal.Debe(Tool).Txt) and not R.Contains(MARK) and
        not R.Contains('JaulaVictima') and not R.Contains('MARCA_PRIVADA'), R);
    end;
    CreaCarpeta(Suelta);
    EscribeDos(Usuelta, '''
      unit USuelta;
      interface
      implementation
      end.

      ''');
    var Espia := Suelta + '\enlace';
    Check('fixture proyecto enlazado para unidad suelta', Junction(Espia, Victim));
    // (revisor de baterias de la 1.27) el .dproj local de la raiz esta ENCIMA de suelta\ y la servia: la respuesta era la
    // misma con el de fuera tomado o no (symbols no nombra el proyecto), y la ausencia no podia fallar. Apartado, lo que se
    // mide es que el de fuera NO la sirve: LSP-021 (ningun .dproj la sirve)
    var DprojLocal := Mine + '\JaulaLocal.dproj';
    TFile.Move(DprojLocal, DprojLocal + '.aparte');
    try
      try
        R := Llama('delphi_symbols', ['path', Usuelta]);
        Check('unidad suelta no expone el nombre del proyecto de fuera, ni la sirve (LSP-021)', not Fallo(R) and
          not SinRespuesta(R) and not R.Contains('JaulaVictima') and Es(R, SN_LSP_NO_SETTINGS_WARNING), R);
      finally
        QuitaCarpeta(Espia);
      end;
      // el control: un .dproj de DENTRO que la lista SI la sirve, y el aviso se va
      EscribeDos(Suelta + '\SueltaLocal.dproj', '<Project><ItemGroup><DCCReference Include="USuelta.pas" ' +
          '/></ItemGroup></Project>');
      R := Llama('delphi_symbols', ['path', Usuelta]);
      Check('control: con un .dproj de dentro que la lista, sin LSP-021', not Fallo(R) and not SinRespuesta(R) and
        not Es(R, SN_LSP_NO_SETTINGS_WARNING), R);
    finally
      TFile.Move(DprojLocal + '.aparte', DprojLocal);
    end;
    Check('victima intacta tras las tools', Iguales(Nombres(Victim), Ordena(Files.Textos)) and
      Todos(Before.Textos, function(const N: string): Boolean
begin
  Result := (Crudo(Victim + '\' + N) = Before.Debe(N).Txt);
end));
  finally
    Cierra(Srv);
    QuitaCarpeta(Link);
  end;
  Recoge;
  Check('BASE eliminada con su copia del exe', not Existe(Base), Base);
end;

initialization
  Apunta('jaula_recorridos', 'jaula recorridos', TJaulaRecorridos);

end.
