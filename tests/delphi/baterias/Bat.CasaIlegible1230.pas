unit Bat.CasaIlegible1230;

{ V9 (1.23): una carpeta que un test deja NACIDA CERRADA -la DACL vacia
  protegida va en el propio CreateDirectory (lpSecurityAttributes), que no
  necesita WRITE_DAC- se quedaba imborrable en la casa del servidor: ni el barrido
  de delphi_test ni la purga del arranque la quitaban, porque el recorredor da
  GUARD-040 al no poder listarla. Ahora el barrido de la CASA (ReclamaArbol, en
  TestRunner y en la purga de ServerTempDir) la reclama como dueno -DACL vacia NO
  protegida, hereda de la casa- y la borra. Solo en la casa del servidor, nunca
  cruzando un enlace, y NO en BorraArbol general (la jaula del agente sigue
  negando GUARD-040). ROJO contra r1222ce (la carpeta se planta). argv[1] = exe.

  De tests\python\test_casa_ilegible_1230.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  PROG = '''
    program CerradaTest;
    {$APPTYPE CONSOLE}
    uses Winapi.Windows, System.SysUtils;
    var
      SD: TSecurityDescriptor;
      Acl: array[0 .. 63] of Byte;
      SA: TSecurityAttributes;
    begin
      InitializeSecurityDescriptor(@SD, SECURITY_DESCRIPTOR_REVISION);
      InitializeAcl(PACL(@Acl)^, SizeOf(Acl), 2); // ACL_REVISION, 0 ACEs = niega a todos
      SetSecurityDescriptorDacl(@SD, True, PACL(@Acl), False);
      SetSecurityDescriptorControl(@SD, SE_DACL_PROTECTED, SE_DACL_PROTECTED);
      SA.nLength := SizeOf(SA);
      SA.lpSecurityDescriptor := @SD;
      SA.bInheritHandle := False;
      if CreateDirectory('cerrada', @SA) then
        Writeln('CERRADA ok')
      else
        Writeln('CERRADA error ', GetLastError);
      Writeln('PASS cerrada');
    end.
    ''';

type
  TCasaIlegible1230 = class(TPrueba)
  strict private
    Etapa: string;
    TempSRV: string;
    function LasCopias: TArray<string>;
  public
    procedure Mide; override;
  end;

function TCasaIlegible1230.LasCopias: TArray<string>;
begin
  // cualquier etapa de un run que se quede en la casa (su prefijo, del fuente: estaba a mano y con otro nombre la lista salia
  // vacia) y la carpeta que planta el test, este donde este (revisor de baterias de la 1.27; la primera version solo miraba
  // 'cerrada': revisor del diff de la cola)
  if not TDirectory.Exists(TempSRV) then
    Exit(nil);
  var Etapas := Cada(LosQue(Nombres(TempSRV), function(const D: string): Boolean
begin
  Result := D.ToLower.StartsWith(Etapa) and TDirectory.Exists(TempSRV + '\' + D);
end), function(D: string): string
begin
  Result := TempSRV + '\' + D;
end);
  Result := Etapas + LosQue(Debajo(TempSRV, True), function(const D: string): Boolean
    begin
      Result := SameText(ExtractFileName(D), 'cerrada');
    end);
end;

procedure TCasaIlegible1230.Mide;
begin
  var SRV_ := Base + '\srv';
  TempSRV := SRV_ + '\' + TEMPORALES;
  // un test que crea 'cerrada' con una DACL vacia protegida en la propia creacion
  Etapa := CadenaDelFuente('Server/Lsp.TestRunner.pas', 'TEST_ETAPA_PREFIJO');
  try
    var S: TCliente := Arranca(['DELPHI_MCP_ALLOW_TESTS=1'], 600);
    var P := Jaula + '\CerradaTest';
    var R := S.Call('delphi_create', ['kind', 'project-console', 'name', 'CerradaTest', 'dir', P]);
    Check('fixture de test creada', Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 200));
    EscribeCrudo(P + '\CerradaTest.dpr', #$EF#$BB#$BF + AUtf8(Crlf(PROG)));
    R := S.Call('delphi_test', ['command', 'run', 'project', P + '\CerradaTest.dproj'], 600);
    // ...y la creo: 'PASS cerrada' sale tambien si CreateDirectory falla, y entonces "no se queda" pasaba sin haber plantado
    // nada (revisor de baterias de la 1.27)
    Check('el test corre y crea la carpeta nacida cerrada (CERRADA ok)', (TJson.De(R)['result'].Txt = 'pass') and
      TJson.De(R)['outputTail'].Trae('CERRADA ok'), Copy(IfThen(TJson.De(R)['outputTail'].Algo, TJson.De(R)['outputTail'].Txt,
      R), 1, 300));
    // el barrido de delphi_test (ReclamaArbol + BorraArbol) la quito: casa limpia
    Check('la carpeta nacida cerrada NO se queda en la casa tras el run (rojo contra r1222ce)', LasCopias = nil,
      Format('copias: %s', [Junta(LasCopias)]));
    // ...y la purga del arranque tampoco la dejaria (segundo barrido de la casa)
    Cierra(Srv);
    var S2: TCliente := Arranca(['DELPHI_MCP_ALLOW_TESTS=1'], 600);
    S2.Call('delphi_workspace', []);
    Check('tras reiniciar (la purga de ServerTempDir) la casa sigue limpia', LasCopias = nil,
      Format('copias: %s', [Junta(LasCopias)]));
  finally
    for var C in LasCopias do
      Ejecuta(['icacls', C, '/reset']);
  end;
end;

initialization
  Apunta('casa_ilegible_1230', 'la casa del servidor recupera y borra una carpeta nacida cerrada (V9)', TCasaIlegible1230);

end.
