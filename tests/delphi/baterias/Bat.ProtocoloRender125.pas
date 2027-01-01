unit Bat.ProtocoloRender125;

{ V25: un renderizador de otra version se dice, no se malinterpreta.

  Los ayudantes viajan con el servidor, pero nada lo comprobaba: uno viejo con un servidor nuevo contestaba a un
  argumento que no conocia con un error cualquiera, o leia IGNORED= con otras partes y lo saltado pasaba a "no
  confirmado" en silencio (revisor de la 1.20.2; el 30-oct-2026 uno olvidado en la carpeta del compilado solo se delato
  por un aviso del log). Lo primero que escribe el ayudante es su protocolo, y el servidor lo compara.
  Con ayudantes de mentira, compilados aqui: el servidor no sabe de quien es lo que lanza.

  De tests\python\test_protocolo_render_125.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  OTRA = SR_DESIGNER_RENDER_OTRA_VERSION_FMT;
  PAS = 'unit UF;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  Vcl.Forms, Vcl.StdCtrls, System.Classes, ' +
      'Vcl.Controls;'#13#10#13#10'type'#13#10'  TUF = class(TForm)'#13#10'    Label1: TLabel;'#13#10'  ' +
      'end;'#13#10#13#10'implementation'#13#10#13#10'{$R *.dfm}'#13#10#13#10'end.'#13#10;
  DFM = 'object UF: TUF'#13#10'  Left = 0'#13#10'  Top = 0'#13#10'  Caption = ''F'''#13#10'  ClientHeight = 100'#13#10' ' +
      ' ClientWidth = 200'#13#10'  object Label1: TLabel'#13#10'    Left = 8'#13#10'    Top = 8'#13#10'    Width = ' +
      '50'#13#10'    Height = 13'#13#10'    Caption = ''Uno'''#13#10'  end'#13#10'end'#13#10;

type
  TProtocoloRender125 = class(TPrueba)
  strict private
    Form: string;
    PNG: string;
    Raiz: string;
    Srv_: TCliente;
    function Ayudante(const Nombre: string; const LasLineas: TArray<string>; Salida: Integer): string;
    procedure ConAyudante(out ASale1: string; out ASale2: string; const ExeAyudante: string; const Nombre: string);
  public
    procedure Mide; override;
  end;

{ Un exe que escribe lineas y sale con ese codigo, como lo haria un ayudante. }
function TProtocoloRender125.Ayudante(const Nombre: string; const LasLineas: TArray<string>; Salida: Integer): string;
begin
  var D := Raiz + '\stubs\' + Nombre;
  Srv_.Call('delphi_create', ['kind', 'project-console', 'name', Nombre, 'dir', D]);
  var Dpr := D + '\' + Nombre + '.dpr';
  var Cuerpo := string.Join('', Cada(LasLineas, function(XLeido: string): string
begin
  Result := Format('  Writeln(''%s'');'#13#10, [XLeido]);
end));
  Escribe(Dpr, Format('program %s;'#13#10#13#10'{$APPTYPE CONSOLE}'#13#10#13#10'begin'#13#10'%s  Halt(%d);'#13#10'end.'#13#10,
    [Nombre, Cuerpo, Salida]), Ansi);
  var J := TJson.De(Srv_.Call('delphi_build', ['project', D + '\' + Nombre + '.dproj', 'platform', 'Win64', 'config',
    'Release'], 120));
  Check(Format('el ayudante de mentira %s compila', [Nombre]), J['success'].Si, Copy(J.Txt, 1, 300));
  Result := D + '\Win64\Release\' + Nombre + '.exe';
end;

{ Un servidor nuevo con ese ayudante en el sitio del de VCL. Devuelve lo que dicen preview y set. }
procedure TProtocoloRender125.ConAyudante(out ASale1: string; out ASale2: string; const ExeAyudante: string; const Nombre: string);
begin
  var D := Base + '\' + 'srv-' + Nombre;
  var Exe_ := CopiaExe(D, RENDERIZADORES);
  TFile.Copy(ExeAyudante, D + '\DelphiFormRenderVcl.exe', True);
  var S: TCliente := Arranca(['DELPHI_MCP_ROOTS=' + Raiz], 240, '', Exe_);
  ASale1 := S.Call('delphi_designer', ['command', 'preview', 'path', Form, 'out', PNG, 'inline', False]);
  ASale2 := S.Call('delphi_designer', ['command', 'set', 'path', Form, 'component', 'Label1', 'prop', 'Caption', 'value',
    Nombre]);
  Exit;
end;

procedure TProtocoloRender125.Mide;
var
  Pv: string;
begin
  Raiz := Base + '\raiz';
  CreaCarpeta(Raiz);
  Escribe(Raiz + '\UF.pas', PAS, Ansi);
  Form := Raiz + '\UF.dfm';
  Escribe(Form, DFM, Ansi);
  PNG := Raiz + '\x.png';
  Srv_ := Arranca(['DELPHI_MCP_ROOTS=' + Raiz], 240);
  var LosNombre1: TArray<string> := ['Viejo', 'OtroNum', 'ArgNuevo'];
  var LosLasLineas1: TArray<TArray<string>> := [['ROOT=UF:TUF:form', 'SIZE=10x10'],
    ['PROTOCOL=999', 'ROOT=UF:TUF:form', 'SIZE=10x10'], ['ERROR=Unknown argument: --boxes']];
  var LosSalida1: TArray<Integer> := [0, 0, 2];
  var LosQue1: TArray<string> := ['sin protocolo y como si hubiera ido bien', 'con otro numero',
    'el caso del 30-oct: un argumento que no conoce'];
  for var N1 := 0 to 2 do
  begin
    var Nombre := LosNombre1[N1];
    var LasLineas := LosLasLineas1[N1];
    var Salida := LosSalida1[N1];
    var Que := LosQue1[N1];
    var St: string;
    ConAyudante(Pv, St, Ayudante(Nombre, LasLineas, Salida), Nombre);
    Check(Format('%s (%s): preview dice que es de otra version', [Nombre, Que]), Es(Pv, OTRA), Copy(Pv, 1, 300));
    Check(Format('%s: el mensaje no ensena donde esta la casa', [Nombre]), not Pv.Contains('srv-') and
      not Pv.Contains('delphi-mcp-tests'), Copy(Pv, 1, 300));
    Check(Format('%s: set sigue escribiendo, y sin caerse', [Nombre]), not Fallo(St), Copy(St, 1, 300));
  end;
  // lo que no es otra version sigue diciendo lo suyo
  var Nada1: string;
  ConAyudante(Pv, Nada1, Ayudante('Muere', nil, 7), 'Muere');
  // un error que el servidor CONTESTA: mc.fallo a secas pasaba con el servidor caido (G5 del revisor de baterias)
  Check('un ayudante que muere sin decir nada no es "otra version"', not Es(Pv, OTRA) and Fallo(Pv) and not SinRespuesta(Pv),
    Copy(Pv, 1, 300));
  ConAyudante(Pv, Nada1, Ayudante('Runtime', ['Runtime error 217 at 00000000'], 217), 'Runtime');
  Check('uno que revienta con su codigo tampoco', not Es(Pv, OTRA) and Fallo(Pv) and not SinRespuesta(Pv), Copy(Pv, 1, 300));
  // el de verdad
  var D := Base + '\srv-real';
  var S: TCliente := Arranca(['DELPHI_MCP_ROOTS=' + Raiz], 240, '', CopiaExe(D, RENDERIZADORES));
  var T := S.Call('delphi_designer', ['command', 'preview', 'path', Form, 'out', PNG, 'inline', False]);
  Check('el ayudante del build habla el protocolo del servidor: se dibuja', not Fallo(T) and Existe(PNG), Copy(T, 1, 300));
  T := S.Call('delphi_designer', ['command', 'to-binary', 'path', Form]);
  Check('...y el conversor del mismo ayudante, tambien', not Fallo(T), Copy(T, 1, 300));
end;

initialization
  Apunta('protocolo_render_125', 'renderer protocol 1.25 battery', TProtocoloRender125);

end.
