unit Bat.Capacidades126;

{ Lo de la 1.26.

    D1 un Deploy que falla en una carpeta cuyo nombre lleva E0017 y el del vigia de un
       remote-run: deployLockedNote leia la consola entera y mandaba matar un trabajo que
       no existe. El E0017 de verdad lo clasifica msbuild y llega a errors[], con el nombre
       del vigia en LA MISMA linea (medido el 1-nov-2026 contra un PAServer con un programa
       vivo; el camino bueno se mide en vivo, una bateria no tiene PAServer).
    C1 preview de un form cuyo frame lleva otro que cierra el ciclo: RENDER-026 dice en que
       fichero esta el inline que se salto, que no es el pedido (Qwen, dirigido de la 1.25.1:
       no se sabia que bloque faltaba).
    F1 el renderizador que sigue cargando los paquetes del IDE al vencer --packagestimeout
       contesta RENDER-027 con cuantos llevaba, no RENDER-007 "algo del form espera". La
       carga lenta, con un paquete en una direccion de TEST-NET: Windows tarda ~21 s en
       decir que no existe (medido el 2-nov-2026), y el vigia corta a los 2.
    F2 un ayudante que el SERVIDOR para mientras decia PHASE=packages: DSGN-187, no DSGN-062;
       y uno que ya dijo PHASE=form, DSGN-062. Con ayudantes de mentira, como
       test_protocolo_render_125: lo que se mide es lo que el servidor lee.
    P1-P7 lo que encontro el revisor del paisaje de la 1.26 (ver cada uno abajo).
    H1-H2 lo que encontro Hermes en el dirigido de la 1.26: la nota DSGN-114 del preview prometia
       "line says where each one is" para un inline que se salto (RENDER-026) y para una propiedad
       escrita en el fichero de un frame, que no traen linea.

  De tests\python\test_capacidades_126.py. }

interface

implementation

uses
  System.SysUtils, Bat.Maquina, Bat.Ide, System.IOUtils, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba,
    Lsp.Texts, FormRender.Textos;

{$TEXTBLOCK LF}

const
  USOS_VCL = 'Vcl.Forms, Vcl.Controls, Vcl.StdCtrls';
  MARCO_V = '''
    object MarcoV: TMarcoV
      Left = 0
      Top = 0
      Width = 200
      Height = 60
      TabOrder = 0
      object Edit1: TEdit
        Left = 8
        Top = 8
        Width = 121
        Height = 23
        TabOrder = 0
        NoExiste = 1
      end
    end

    ''';
  USOS_FMX = 'System.SysUtils, System.Types, System.UITypes, System.Classes, FMX.Types, FMX.Controls, FMX.Forms, ' +
      'FMX.Edit, FMX.Controls.Presentation';
  FORM_F = '''
    object FormF: TFormF
      Left = 0
      Top = 0
      Caption = 'F'
      ClientHeight = 300
      ClientWidth = 400
      FormFactor.Width = 320
      FormFactor.Height = 480
      FormFactor.Devices = [Desktop]
      DesignerMasterStyle = 0
      inline MarcoF1: TMarcoF
        Size.Width = 200.000000000000000000
        Size.Height = 60.000000000000000000
        Size.PlatformDefault = False
        inherited Edit1: TEdit
          Text = 'del marco'
        end
      end
      object Edit1: TEdit
        TabOrder = 1
        Position.X = 8.000000000000000000
        Position.Y = 100.000000000000000000
      end
    end

    ''';

type
  TCapacidades126 = class(TPrueba)
  strict private
    AppdRF: string;
    Fase: string;
    Protocolo: string;
    Prueba: string;
    RF: string;
    S: TCliente;
    procedure Guarda(const Ruta: string; const ElTexto: string);
    function DeMentira(const Nombre: string; const Cuerpo: string): string;
    function Dijo(const LasLineas: TArray<string>): string;
    function SeQueda(const Nombre: string; const Fases: TArray<string>): string;
    function ServidorCon(const Ayudante: string; const Nombre: string; const Raiz: string; const Cual: string = 'DelphiFormRenderVcl.exe'): TCliente;
    function PreviewCon(const Ayudante: string; const Nombre: string): string;
    function Captura(const Nombre: string): string;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TCapacidades126.Ayudantes: TArray<string>;
begin
  Result := [CONVERSOR] + RENDERIZADORES;
end;

procedure TCapacidades126.Guarda(const Ruta: string; const ElTexto: string);
begin
  EscribeCrudo(Ruta, ElTexto.Replace(#10, #13#10));
end;

{ Un ayudante de mentira: un programa de consola con ese cuerpo (entre begin y end.), compilado aqui (EL de mcp_cliente desde la 1.30: test_informes_fable_130 tambien lo usa). }
function TCapacidades126.DeMentira(const Nombre: string; const Cuerpo: string): string;
begin
  Result := Bat.Ide.DeMentira(S, Jaula + '\stubs', Nombre, Cuerpo);
end;

function TCapacidades126.Dijo(const LasLineas: TArray<string>): string;
begin
  Result := string.Join('', Cada(LasLineas, function(X: string): string
    begin
      Result := Format('  Writeln(''%s'');'#10, [X]);
    end)) + '  Flush(Output);'#10;
end;

{ Su protocolo, esas fases, y se queda esperando a que lo paren. }
function TCapacidades126.SeQueda(const Nombre: string; const Fases: TArray<string>): string;
begin
  Result := DeMentira(Nombre, Dijo(['PROTOCOL=' + Protocolo] + Cada(Fases, function(X: string): string
    begin
      Result := Fase + X;
    end)) + '  Sleep(600000);'#10);
end;

{ Un servidor nuevo con ese ayudante en el sitio de uno de los renderizadores. }
function TCapacidades126.ServidorCon(const Ayudante: string; const Nombre: string; const Raiz: string; const Cual: string = 'DelphiFormRenderVcl.exe'): TCliente;
begin
  var D := Base + '\' + 'srv-' + Nombre;
  var Exe_ := CopiaExe(D, RENDERIZADORES);
  CopiaFichero(Ayudante, D + '\' + Cual);
  Result := Arranca(['DELPHI_MCP_ROOTS=' + Raiz], 240, '', Exe_, '126-' + Nombre);
end;

function TCapacidades126.PreviewCon(const Ayudante: string; const Nombre: string): string;
begin
  var Suyo: TCliente := ServidorCon(Ayudante, Nombre, Prueba);
  Result := Suyo.Call('delphi_designer', ['command', 'preview', 'path', Prueba + '\UP.dfm', 'maxwidth', 100], 200);
end;

function TCapacidades126.Captura(const Nombre: string): string;
begin
  var Suyo: TCliente := Arranca(['APPDATA=' + AppdRF, 'DELPHI_MCP_ADB_DEVICES=FALSO1'], 120, '', '', '126-' + Nombre);
  Result := Suyo.Call('delphi_adb', ['command', 'screenshot', 'device', 'FALSO1', 'out', RF + '\' + Nombre + '.png'], 90);
  Cierra(Suyo);
end;

procedure TCapacidades126.Mide;
var
  Clase: string;
  Nombre: string;
  Otro: TCliente;
  OtraClase: string;
begin
  // el protocolo, de su fuente: el numero, la clave de la fase y el codigo del vigia
  var ElInc := FuenteEntero('Render/FormRenderProtocolo.inc');
  Protocolo := TRegEx.Match(ElInc, 'FR_PROTOCOLO_VERSION = (\d+);').Groups[1].Value;
  Fase := TRegEx.Match(ElInc, 'FR_PHASE = ''([A-Z]+=)''').Groups[1].Value;
  var FasePaquetes := TRegEx.Match(ElInc, 'FR_FASE_PAQUETES = ''(\w+)''').Groups[1].Value;
  var FaseForm := TRegEx.Match(ElInc, 'FR_FASE_FORM = ''(\w+)''').Groups[1].Value;
  var RCTiempo := StrToInt(TRegEx.Match(ElInc, 'FR_RC_TIMEOUT = (\d+);').Groups[1].Value);
  var Error := TRegEx.Match(ElInc, 'FR_ERROR = ''([A-Z]+=)''').Groups[1].Value;
  // un perfil falso con su host permitido; el proyecto no compila (mc.no_compila, W26 de la 1.35): msbuild falla en el
  // compilador, antes de su paso de despliegue, que lanza el paclient REAL del IDE (prueba localhost:64211)
  var Appd := AppdataPerfil(Base, 'mcp-e2e-noprof', '127.0.0.1', 'Linux64');
  var Host := '127.0.0.1';
  var D1 := Jaula + '\E0017-20261101-173717596-a1d40549.wait.exe';
  var Dproj := D1 + '\Bloqueo.dproj';
  S := Arranca(['APPDATA=' + Appd, 'DELPHI_MCP_REMOTE_HOSTS=' + Host, 'DELPHI_MCP_ALLOW_REMOTE_RUN=1',
    'DELPHI_MCP_REMOTE_RUN_PROJECTS=' + Dproj], 400, '', '', 'capacidades-126');
  // D: lo que dice la consola no es lo que clasifica msbuild D1 la carpeta lleva E0017 y el nombre del vigia, y msbuild la
  // nombra en su consola, que la respuesta no ensena (outputTail son las lineas del compilador): la roja se midio contra
  // 1.25.1 (6ff6918), y lo que este check mide es lo que el servidor ya NO dice. El camino bueno (E0017 clasificado, con el
  // vigia en su linea) se mide en vivo
  S.Call('delphi_create', ['kind', 'project-console', 'dir', D1, 'name', 'Bloqueo']);
  S.Call('delphi_config', ['command', 'add-platform', 'platform', 'Linux64', 'project', Dproj]);
  // las lineas del compilador nombran la carpeta igual: lo que se mide sigue en pie
  NoCompila(Dproj);
  var T := S.Call('delphi_build', ['project', Dproj, 'platform', 'Linux64', 'config', 'Debug', 'target', 'Deploy', 'profile',
    'mcp-e2e-noprof', 'verbosity', 'normal'], 400);
  var Desp := TJson.De(T);
  // y falla en msbuild (sus errores), no antes: un Deploy negado por una puerta no nombraria la carpeta y el check de abajo
  // pasaria sin medir nada (revisor de tests del cierre)
  Check('D1 fixture: el Deploy falla, y en msbuild', Desp['success'].No and Desp['errors'].Algo, Copy(T, 1, 600));
  Check('D1 un Deploy que falla en una carpeta que se llama como el vigia no manda matar a nadie',
    not Desp.Trae('deployLockedNote'), Desp['deployLockedNote'].Txt);
  // C: que bloque se salto
  var C1 := Jaula + '\ciclo';
  CreaCarpeta(C1);
  var Filas1: TArray<TArray<string>> := [
    ['UUno', 'TFrUno', 'TFrDos'],
    ['UDos', 'TFrDos', 'TFrUno']];
  for var Fila in Filas1 do
  begin
    var Uni := Fila[0];
    Clase := Fila[1];
    OtraClase := Fila[2];
    var Usa := IfThen((Uni = 'UUno'), 'UDos', 'UUno');
    Guarda(C1 + '\' + Uni + '.pas', Format('unit %s;'#10#10'interface'#10#10'uses'#10'  Vcl.Forms, %s;'#10#10'type'#10' ' +
        ' %s = class(TFrame)'#10'    Dentro: %s;'#10'  end;'#10#10'implementation'#10#10'{$R *.dfm}'#10#10'end.'#10,
      [Uni, Usa, Clase, OtraClase]));
    Guarda(C1 + '\' + Uni + '.dfm', Format('object %s: %s'#10'  Left = 0'#10'  Top = 0'#10'  Width = 100'#10'  Height = ' +
        '80'#10'  TabOrder = 0'#10'  inline Dentro: %s'#10'    Left = 0'#10'    Top = 0'#10'  end'#10'end'#10,
      [Clase.Substring(1), Clase, OtraClase]));
  end;
  var R := S.Call('delphi_designer', ['command', 'preview', 'path', C1 + '\UUno.dfm', 'maxwidth', 100], 400);
  Check('C1 RENDER-026 dice en que fichero esta el inline que se salto: UDos.dfm, no el pedido',
    Es(R, SR_RENDER_FRAME_CICLICO_FMT) and R.Contains('Its inline in UDos.dfm'), Copy(R, 1, 500));
  // H1 (Hermes, dirigido de la 1.26) ese inline no es una propiedad con su linea: RENDER-026 ya dice su fichero y que hacer, y
  // la nota DSGN-114 ("line says where each one is") prometia una linea que la entrada no trae Sin la entrada la nota faltaria
  // por nada: el check pide las dos cosas (C10 del cierre de la 1.26)
  var Nota := TJson.De(R)['ignoredNote'].Txt;
  var Ciclo := LosQue(TJson.De(R)['ignored'].Lista, function(const XLeido: TJson): Boolean
    begin
  Result := Es(XLeido['text'].Txt, SR_RENDER_FRAME_CICLICO_FMT);
end);
  Check('H1 un frame que se contiene a si mismo: su entrada en ignored, con el fichero del inline (UDos.dfm), y sin la ' +
      'nota DSGN-114, que promete una linea que no trae', (Length(Ciclo) = 1) and
    Ciclo[0]['file'].Txt.EndsWith('UDos.dfm') and not Es(Nota, SN_DESIGNER_PREVIEW_IGNORADAS),
    Dice([Length(Ciclo), Copy(Nota, 1, 300)]));
  // el lint de H2 pide la tabla del disenador: con la maquina cargada aun se estaba generando (DSGN-051, 23-dic-2026)
  for var Marco in ['vcl', 'fmx'] do
  begin
    var Tabla := EsperaTabla(S, Marco);
    Check(Format('fixture: la tabla %s del disenador, lista', [Marco]), TablaLista(Tabla), Copy(Tabla, 1, 200));
  end;
  // H2 una propiedad mala en el fichero de un frame en linea: el lector la salta leyendo el form; la entrada dice el fichero
  // del frame y su linea alli (el ayudante dice que fichero leia: protocolo 4), y lint lo mismo
  var H2 := Jaula + '\marcov';
  CreaCarpeta(H2);
  Guarda(H2 + '\UMarcoV.pas', Format('unit UMarcoV;'#10#10'interface'#10#10'uses'#10'  %s;'#10#10'type'#10'  TMarcoV = ' +
      'class(TFrame)'#10'    Edit1: TEdit;'#10'  end;'#10#10'implementation'#10#10'{$R *.dfm}'#10#10'end.'#10, [USOS_VCL]));
  Guarda(H2 + '\UMarcoV.dfm', MARCO_V);
  Guarda(H2 + '\UFV.pas', Format('unit UFV;'#10#10'interface'#10#10'uses'#10'  %s, UMarcoV;'#10#10'type'#10'  TFormV = ' +
      'class(TForm)'#10'    MarcoV1: TMarcoV;'#10'  end;'#10#10'var'#10'  FormV: ' +
      'TFormV;'#10#10'implementation'#10#10'{$R *.dfm}'#10#10'end.'#10, [USOS_VCL]));
  Guarda(H2 + '\UFV.dfm', '''
    object FormV: TFormV
      Left = 0
      Top = 0
      Caption = 'V'
      ClientHeight = 200
      ClientWidth = 300
      inline MarcoV1: TMarcoV
        Left = 10
        Top = 10
        TabOrder = 0
      end
    end

    ''');
  var LineaNoexiste := IndexStr('    NoExiste = 1', MARCO_V.Split([#10])) + 1;
  R := S.Call('delphi_designer', ['command', 'preview', 'path', H2 + '\UFV.dfm', 'maxwidth', 100], 400);
  var J := TJson.De(R);
  var Mala := LosQue(J['ignored'].Lista, function(const XLeido: TJson): Boolean
    begin
  Result := (XLeido['property'].Txt = 'NoExiste');
end);
  Check(Format('H2 la propiedad mala del frame, en el preview del form: su fichero (el del frame) y su linea alli (%d)',
    [LineaNoexiste]), (Length(Mala) = 1) and Mala[0]['file'].Txt.EndsWith('UMarcoV.dfm') and
    (Mala[0]['line'].Num = LineaNoexiste) and Es(J['ignoredNote'].Txt,
    SN_DESIGNER_PREVIEW_IGNORADAS), Dice([Length(Mala), Copy(R, 1, 400)]));
  R := S.Call('delphi_designer', ['command', 'preview', 'path', H2 + '\UMarcoV.dfm', 'maxwidth', 100], 400);
  Mala := LosQue(TJson.De(R)['ignored'].Lista, function(const XLeido: TJson): Boolean
    begin
  Result := (XLeido['property'].Txt = 'NoExiste');
end);
  Check('H2 ...y en el preview del propio frame, su linea sin fichero (es el suyo)', (Length(Mala) = 1) and
    (Mala[0]['line'].Num = LineaNoexiste) and not Mala[0].Trae('file'), Dice([Length(Mala), Copy(R, 1, 300)]));
  R := S.Call('delphi_designer', ['command', 'lint', 'path', H2 + '\UFV.dfm'], 400);
  Check('H2 lint del form: lo que salto el lector, en el fichero del frame y su linea',
    R.Contains('UMarcoV.dfm' + TrozoDeFormato(SF_DSGN_LINEA_AVISO_EN_FMT, 1, [IntToStr(LineaNoexiste)])), Copy(R, 1, 600));
  // H4 layout: un control de dentro de un frame en linea que el form no sobrescribe esta escrito en el fichero del frame: su
  // caja dice ese fichero y su linea alli (salia line=0 y nada mas; Hermes, dirigido de la 1.26)
  R := S.Call('delphi_designer', ['command', 'layout', 'path', H2 + '\UFV.dfm'], 400);
  var Cajas := PorClave(TJson.De(R)['boxes'].Lista, 'name');
  var B := Cajas['MarcoV1.Edit1'];
  Check(Format('H4 layout VCL: MarcoV1.Edit1 en UMarcoV.dfm, linea %d; el frame en el form, sin fichero',
    [IndexStr('  object Edit1: TEdit', MARCO_V.Split([#10])) + 1]), B['file'].Txt.EndsWith('UMarcoV.dfm') and
    (B['line'].Num = IndexStr('  object Edit1: TEdit', MARCO_V.Split([#10])) + 1) and
    Cajas.Trae('MarcoV1') and not Cajas['MarcoV1'].Trae('file'), Dice([B.Txt, Copy(R, 1, 400)]));
  // H5 un frame que no se puede leer (una cadena sin cerrar): lo que dice el preview del form nombra el fichero del frame
  var H5 := Jaula + '\roto';
  CreaCarpeta(H5);
  Guarda(H5 + '\UMarcoR.pas', Format('unit UMarcoR;'#10#10'interface'#10#10'uses'#10'  %s;'#10#10'type'#10'  TMarcoR = ' +
      'class(TFrame)'#10'    Edit1: TEdit;'#10'  end;'#10#10'implementation'#10#10'{$R *.dfm}'#10#10'end.'#10, [USOS_VCL]));
  Guarda(H5 + '\UMarcoR.dfm', '''
    object MarcoR: TMarcoR
      Left = 0
      Top = 0
      Width = 200
      Height = 60
      TabOrder = 0
      object Edit1: TEdit
        Left = 8
        Top = 8
        Text = 'sin cerrar
      end
    end

    ''');
  Guarda(H5 + '\UFR.pas', Format('unit UFR;'#10#10'interface'#10#10'uses'#10'  %s, UMarcoR;'#10#10'type'#10'  TFormR = ' +
      'class(TForm)'#10'    MarcoR1: TMarcoR;'#10'  end;'#10#10'var'#10'  FormR: ' +
      'TFormR;'#10#10'implementation'#10#10'{$R *.dfm}'#10#10'end.'#10, [USOS_VCL]));
  Guarda(H5 + '\UFR.dfm', '''
    object FormR: TFormR
      Left = 0
      Top = 0
      Caption = 'R'
      ClientHeight = 200
      ClientWidth = 300
      inline MarcoR1: TMarcoR
        Left = 10
        Top = 10
        TabOrder = 0
      end
    end

    ''');
  R := S.Call('delphi_designer', ['command', 'preview', 'path', H5 + '\UFR.dfm', 'maxwidth', 100], 400);
  // ...en SU entrada de ignored: el nombre suelto en cualquier sitio de la respuesta no lo probaba (C10 del cierre)
  var Roto := LosQue(TJson.De(R)['ignored'].Lista, function(const XLeido: TJson): Boolean
    begin
  Result := XLeido['file'].Txt.EndsWith('UMarcoR.dfm');
end);
  Check('H5 un frame que no se lee: su entrada en ignored nombra el fichero del frame (UMarcoR.dfm)', not Fallo(R) and
    (Length(Roto) = 1), Copy(R, 1, 600));
  // F: la fase de los paquetes
  var F1 := Jaula + '\fases';
  CreaCarpeta(F1);
  var DFM := F1 + '\UF.dfm';
  Guarda(DFM, '''
    object UF: TUF
      Left = 0
      Top = 0
      ClientHeight = 60
      ClientWidth = 80
    end

    ''');
  var Lista_ := F1 + '\paquetes.lst';
  EscribeCrudo(Lista_, #$EF#$BB#$BF + AUtf8(Crlf(Format('\\%s\nada\Nada370.bpl'#10, [HostTestnetNuevo]))));
  var T0 := Segundos;
  var U := Ejecuta([ExtractFileDir(Exe) + '\DelphiFormRenderVcl.exe', '--path', DFM, '--out', F1 + '\o.png', '--packages',
    'all', '--knownfile', Lista_, '--root', 'form', '--fidelity', 'print', '--style', 'none', '--timeout', '20000',
    '--packagestimeout', '2000'], F1);
  var Dt := Segundos - T0;
  var Salida := DeUtf8(U.Texto);
  Check(Format('F1 cargando los paquetes al vencer --packagestimeout: RENDER-027 con cuantos llevaba, a los 2 s y no a ' +
      'los 20 del plazo entero, con su codigo de tiempo (%.1f s)', [Dt]), (U.Codigo = RCTiempo) and
    Es(Salida, SR_RENDER_PAQUETES_CARGANDO_FMT) and Salida.Contains('(0 of 1)') and
    MatchStr(Fase + FasePaquetes, Lineas(Salida)) and (Dt < 15), Dice([U.Codigo, Cola(Salida, 500)]));
  // ...y dice en que paquete estaba: uno que se CUELGA al cargar daba "repite" en cada llamada sin que nada lo nombrase (C2
  // del revisor del paisaje del cierre de la 1.26). Aqui lo que no acaba es su Exists
  Check('F1 ...y nombra el paquete en el que estaba (Nada370.bpl)', Primero(Lineas(Salida), function(const L: string): Boolean
    begin
  Result := L.StartsWith(Error);
end).Contains('Nada370.bpl'), Cola(Salida, 500));
  Prueba := Jaula + '\prueba';
  CreaCarpeta(Prueba);
  Guarda(Prueba + '\UP.pas', '''
    unit UP;

    interface

    uses
      Vcl.Forms;

    type
      TUP = class(TForm)
      end;

    implementation

    {$R *.dfm}

    end.

    ''');
  Guarda(Prueba + '\UP.dfm', '''
    object UP: TUP
      Left = 0
      Top = 0
      ClientHeight = 60
      ClientWidth = 80
    end

    ''');
  var Paquetes := SeQueda('Paquetes', [FasePaquetes]);
  var ElForm := SeQueda('Form', [FasePaquetes, FaseForm]);
  var RPaquetes := '';
  var RForm := '';
  var Hilos := EnHilos(2, procedure(I: Integer)
    begin
      if I = 0 then
        RPaquetes := PreviewCon(Paquetes, 'Paquetes')
      else
        RForm := PreviewCon(ElForm, 'Form');
    end);
  for var H in Hilos do
    H.Start;
  for var H in Hilos do
    H.Espera(400);
  R := RPaquetes;
  Check('F2 el servidor para a un ayudante que lo ultimo que dijo es que cargaba los paquetes: DSGN-187, no "algo del ' +
      'form espera"', Es(R, SR_DESIGNER_RENDER_PAQUETES_TIEMPO_FMT) and not Es(R, SR_DESIGNER_RENDER_TIEMPO_FMT),
    Copy(R, 1, 400));
  R := RForm;
  Check('F2 ...y uno que ya habia pasado al form: DSGN-062, lo de siempre (cuenta la ULTIMA fase)',
    Es(R, SR_DESIGNER_RENDER_TIEMPO_FMT) and not Es(R, SR_DESIGNER_RENDER_PAQUETES_TIEMPO_FMT), Copy(R, 1, 400));
  // P: lo que encontro el revisor del paisaje de la 1.26 P1 un texto cortado por la cabeza no parte un emoji (las filas de una
  // tanda lo cortaban a 70 a mano)
  var MD := Jaula + '\cortes.md';
  var Linea := StringOfChar('a', 69) + #$D83D#$DE00 + 'zz';
  Escribe(MD, Linea + #10);
  R := S.Call('delphi_textedit', ['path', MD, 'edits', Lista([Obj(['old', Linea, 'new', 'hecho'])])]);
  Check('P1 la fila de una tanda corta el ancla sin partir el emoji del caracter 70: ni medio caracter ni U+FFFD',
    not Fallo(R) and not R.Contains(#$FFFD) and not MedioCaracter(R) and (TextoUtf8(MD) = 'hecho'#10), Dice([Copy(R, 1, 400)]));
  // P2 las ops de un changeset codificadas dos veces se desenvuelven, como los edits de una tanda
  var A := Jaula + '\ops.txt';
  Escribe(A, 'uno'#13#10'dos'#13#10);
  var ID := IdDeChangeset(S.Call('delphi_changeset', ['command', 'begin']));
  T := S.Call('delphi_changeset', ['command', 'stage', 'id', ID, 'ops',
    EnJson(Lista([Obj(['kind', 'edit', 'path', A, 'old', 'uno', 'new', 'UNO'])]))]);
  Check('P2 ops codificadas dos veces (una cadena JSON dentro de la cadena): se apilan, no SR_CHANGESET_OPS_LISTA',
    not Fallo(T) and not Es(T, SR_CHANGESET_OPS_LISTA_FMT), Copy(T, 1, 300));
  // ...y lo apilado es lo pedido: apilar sin error no lo decia (C10 del cierre de la 1.26)
  var P := S.Call('delphi_changeset', ['command', 'preview', 'id', ID]);
  var C := S.Call('delphi_changeset', ['command', 'commit', 'id', ID]);
  Check('P2 ...y la op apilada es la que se pidio: su preview limpio y el commit dejan UNO en su sitio', not Fallo(P) and
    not Fallo(C) and (Crudo(A) = 'UNO'#13#10'dos'#13#10), Copy(P, 1, 200) + ' | ' + Copy(C, 1, 300));
  // P3 layout FMX: la linea del Edit1 del form, no la del inherited Edit1 del frame que va antes
  var M := Jaula + '\marco';
  CreaCarpeta(M);
  Guarda(M + '\UMarcoF.pas', Format('unit UMarcoF;'#10#10'interface'#10#10'uses'#10'  %s;'#10#10'type'#10'  TMarcoF = ' +
      'class(TFrame)'#10'    Edit1: TEdit;'#10'  end;'#10#10'implementation'#10#10'{$R *.fmx}'#10#10'end.'#10, [USOS_FMX]));
  Guarda(M + '\UMarcoF.fmx', '''
    object MarcoF: TMarcoF
      Size.Width = 200.000000000000000000
      Size.Height = 60.000000000000000000
      Size.PlatformDefault = False
      object Edit1: TEdit
        TabOrder = 0
        Position.X = 8.000000000000000000
        Position.Y = 8.000000000000000000
      end
    end

    ''');
  Guarda(M + '\UF2.pas', Format('unit UF2;'#10#10'interface'#10#10'uses'#10'  %s, UMarcoF;'#10#10'type'#10'  TFormF = ' +
      'class(TForm)'#10'    MarcoF1: TMarcoF;'#10'    Edit1: TEdit;'#10'  end;'#10#10'var'#10'  FormF: ' +
      'TFormF;'#10#10'implementation'#10#10'{$R *.fmx}'#10#10'end.'#10, [USOS_FMX]));
  Guarda(M + '\UF2.fmx', FORM_F);
  var LineaDELForm := IndexStr('  object Edit1: TEdit', FORM_F.Split([#10])) + 1;
  var LineaDELMarco := IndexStr('    inherited Edit1: TEdit', FORM_F.Split([#10])) + 1;
  R := S.Call('delphi_designer', ['command', 'layout', 'path', M + '\UF2.fmx'], 240);
  Cajas := PorClave(TJson.De(R)['boxes'].Lista, 'name', 'line');
  Check(Format('P3 layout FMX: el Edit1 del form en SU linea (%d), no en la del inherited del frame (%d); el del frame, ' +
      'en la suya', [LineaDELForm, LineaDELMarco]), (Cajas['Edit1'].Num = LineaDELForm) and
    (Cajas['MarcoF1.Edit1'].Num = LineaDELMarco), Dice([Cajas.Txt, Copy(R, 1, 300)]));
  // H4 ...y en FMX, lo que vio Hermes: el Edit1 del frame que el form no sobrescribe, en el fichero del frame
  Guarda(M + '\UF3.pas', Format('unit UF3;'#10#10'interface'#10#10'uses'#10'  %s, UMarcoF;'#10#10'type'#10'  TFormG = ' +
      'class(TForm)'#10'    MarcoF1: TMarcoF;'#10'  end;'#10#10'var'#10'  FormG: ' +
      'TFormG;'#10#10'implementation'#10#10'{$R *.fmx}'#10#10'end.'#10, [USOS_FMX]));
  Guarda(M + '\UF3.fmx', '''
    object FormG: TFormG
      Left = 0
      Top = 0
      Caption = 'G'
      ClientHeight = 300
      ClientWidth = 400
      FormFactor.Width = 320
      FormFactor.Height = 480
      FormFactor.Devices = [Desktop]
      DesignerMasterStyle = 0
      inline MarcoF1: TMarcoF
        Size.Width = 200.000000000000000000
        Size.Height = 60.000000000000000000
        Size.PlatformDefault = False
      end
    end

    ''');
  R := S.Call('delphi_designer', ['command', 'layout', 'path', M + '\UF3.fmx'], 240);
  B := PorClave(TJson.De(R)['boxes'].Lista, 'name')['MarcoF1.Edit1'];
  Check('H4 layout FMX: MarcoF1.Edit1, que el form no sobrescribe, en UMarcoF.fmx linea 5 (salia line=0)',
    B['file'].Txt.EndsWith('UMarcoF.fmx') and (B['line'].Num = 5), Dice([B.Txt, Copy(R, 1, 400)]));
  // P4 un set que el juez no pudo preguntar porque el ayudante se paro por tiempo (RENDER-027) no se niega como si el valor
  // rompiera el form (DSGN-158): se escribe y readerNote lo dice. El de mentira se para con la propuesta (lleva claRed) y
  // carga el form de antes
  var J4 := Jaula + '\juez';
  CreaCarpeta(J4);
  Guarda(J4 + '\UC.pas', Format('unit UC;'#10#10'interface'#10#10'uses'#10'  %s;'#10#10'type'#10'  TFormC = ' +
      'class(TForm)'#10'    Edit1: TEdit;'#10'  end;'#10#10'var'#10'  FormC: TFormC;'#10#10'implementation'#10#10'{$R ' +
      '*.fmx}'#10#10'end.'#10, [USOS_FMX]));
  Guarda(J4 + '\UC.fmx', '''
    object FormC: TFormC
      Left = 0
      Top = 0
      Caption = 'C'
      ClientHeight = 480
      ClientWidth = 640
      FormFactor.Width = 320
      FormFactor.Height = 480
      FormFactor.Devices = [Desktop]
      DesignerMasterStyle = 0
      object Edit1: TEdit
        Position.X = 10.000000000000000000
        Position.Y = 10.000000000000000000
        TabOrder = 0
      end
    end

    ''');
  var Juez := DeMentira('SeParaConLaPropuesta', Format('  Writeln(''PROTOCOL=%s'');'#10'  var Ruta := '''';'#10'  for ' +
      'var I := 1 to ParamCount - 1 do'#10'    if ParamStr(I) = ''--path'' then'#10'      Ruta := ParamStr(I + 1);'#10' ' +
      ' var Texto := TFile.ReadAllText(Ruta);'#10'  if Texto.Contains(''claRed'') then'#10'  begin'#10'    ' +
      'Writeln(''%s%s'');'#10'    Writeln(''ERROR=ZZTIEMPOZZ'');'#10'    Flush(Output);'#10'    Halt(%d);'#10'  ' +
      'end;'#10'  for var L in Texto.Split([#13#10, #10]) do'#10'    Writeln(''WRITTEN='' + L);'#10'  Flush(Output);'#10,
    [Protocolo, Fase, FasePaquetes, RCTiempo]));
  Otro := ServidorCon(Juez, 'juez', J4, 'DelphiFormRenderFmx.exe');
  R := Otro.Call('delphi_designer', ['command', 'set', 'path', J4 + '\UC.fmx', 'component', 'Edit1', 'prop', 'FontColor',
    'value', 'claRed'], 240);
  Cierra(Otro);
  Nota := TJson.De(R)['readerNote'].Txt;
  Check('P4 el juez que se paro por tiempo no juzgo: el valor se escribe sin juzgar (DSGN-159), no DSGN-158',
    not Fallo(R) and not Es(R, SR_DESIGNER_SET_ROMPE_CARGA_FMT) and Abre(Nota, SN_DESIGNER_SET_SIN_JUZGAR_FMT) and
    Crudo(J4 + '\UC.fmx').Contains('FontColor = claRed'), Copy(R, 1, 400));
  // P5 una conversion que su vigia para (RENDER-007) no culpa al form: es el tiempo del conversor (V102)
  var C5 := Jaula + '\conversor';
  CreaCarpeta(C5);
  Guarda(C5 + '\UP.dfm', '''
    object UP: TUP
      Left = 0
      Top = 0
      ClientHeight = 60
      ClientWidth = 80
    end

    ''');
  var Conv := DeMentira('ConversorParado', Dijo(['PROTOCOL=' + Protocolo, 'ERROR=ZZTIEMPOZZ']) +
    Format('  Halt(%d);'#10, [RCTiempo]));
  Otro := ServidorCon(Conv, 'conversor', C5);
  R := Otro.Call('delphi_designer', ['command', 'to-binary', 'path', C5 + '\UP.dfm'], 240);
  Cierra(Otro);
  var TiempoDELConversor := TrozoDeFormato(SF_DSGN_CONVERSOR_TIEMPO_FMT, 0).Trim;
  Check('P5 el conversor parado por su vigia: el tiempo del conversor, no "algo del form espera"',
    Es(R, SR_DSGN_CONVERSOR_FALLO_FMT) and R.Contains(TiempoDELConversor) and not R.Contains('ZZTIEMPOZZ'), Copy(R, 1, 400));
  // P6 el ancla de vault_append en CRLF casa (vault_patch ya la pasaba a LF; append no)
  var Vault := Base + '\vault';
  CreaCarpeta(Vault);
  EscribeCrudo(Vault + '\nota.md', '# Nota'#13#10#13#10'uno'#13#10'dos'#13#10'tres'#13#10);
  Otro := Arranca(['DELPHI_MCP_VAULT_PATH=' + Vault, 'DELPHI_MCP_VAULT_READONLY=0'], 120, '', '', '126-vault');
  R := Otro.Call('vault_append', ['path', 'nota.md', 'content', '- tras dos', 'anchor', 'uno'#13#10'dos']);
  Cierra(Otro);
  Check('P6 vault_append con un ancla de dos lineas en CRLF: se anade tras ella',
    Abre(R, SK_VAULT_ANADIDO_COPIA_PREVIA_FMT) and Crudo(Vault + '\nota.md').Contains('dos'#13#10'- tras dos'),
    Copy(R, 1, 300));
  // P7 una carpeta de proyecto con una coma: las salidas que suple el build van entre comillas (msbuild partia por ',' lo que
  // iba sin ellas)
  var P7 := Jaula + '\Con,Coma';
  S.Call('delphi_create', ['kind', 'project-console', 'dir', P7, 'name', 'Coma']);
  // sin su carpeta de .dcu, como un proyecto antiguo: esa es la que suple el build
  T := S.Call('delphi_config', ['command', 'remove-property', 'project', P7 + '\Coma.dproj', 'name', 'DCC_DcuOutput']);
  Check('P7 fixture: el proyecto se queda sin DCC_DcuOutput', not Fallo(T), Copy(T, 1, 300));
  J := TJson.De(S.Call('delphi_build', ['project', P7 + '\Coma.dproj', 'platform', 'Win64', 'config', 'Debug'], 300));
  Check('P7 un proyecto en una carpeta con coma, con la carpeta de .dcu suplida por el build, compila', J['success'].Si and
    J.Trae('outputSupplied'), Copy(J.Txt, 1, 500));
  // H: lo que encontro Hermes en el dirigido de la 1.26 (H1-H2, arriba, con el ciclo) H3 la version que escribe set-version se
  // lee en view (no se veia sin abrir el .dproj), y si los numeros y la clave FileVersion no dicen lo mismo, view lo dice
  var V3 := Jaula + '\Ver';
  S.Call('delphi_create', ['kind', 'project-vcl', 'dir', V3, 'name', 'Ver']);
  var DV := V3 + '\Ver.dproj';
  T := S.Call('delphi_config', ['command', 'set-version', 'project', DV, 'version', '2.1.0', 'include', True]);
  Check('H3 fixture: set-version 2.1.0 con include', Es(T, SN_CONFIG_VERSION_OK_FMT), Copy(T, 1, 300));
  J := TJson.De(S.Call('delphi_config', ['command', 'view', 'project', DV]));
  Check('H3 view dice la version que escribio set-version y que los binarios la llevan', (J['version'].Txt = '2.1.0.0') and
    J['versionIncluded'].Si and not J.Trae('versionMismatch'), Copy(J.Txt, 1, 400));
  // en el grupo de la plataforma que se compila por defecto: sin platform= iba a Base, y Base_Win64 lo pisa (medido con get-
  // property: el build por defecto lee 2). Pasaba porque view leia el primer valor del fichero (C16 del cierre)
  T := S.Call('delphi_config', ['command', 'set-property', 'project', DV, 'name', 'VerInfo_MajorVer', 'value', '3', 'platform',
    J['defaultPlatform'].Copia]);
  Check('H3 fixture: los numeros a mano, descuadrados de la clave, donde los lee el build por defecto',
    J['defaultPlatform'].Algo and not Fallo(T), Copy(T, 1, 300));
  J := TJson.De(S.Call('delphi_config', ['command', 'view', 'project', DV]));
  Check('H3 ...y con los numeros descuadrados, la version del binario (la clave) y lo que dicen los numeros',
    (J['version'].Txt = '2.1.0.0') and J['versionMismatch'].Trae('3.1.0.0'), Copy(J.Txt, 1, 400));
  // H3b la version es la del build por defecto, como la evalua msbuild: era el primer valor del fichero, y 102 de 2739 .dproj
  // reales ensenaban otra que la del binario (C16 del cierre de la 1.26). Debug, la config por defecto, lleva la suya en su
  // grupo, detras de la de Base_Win64 (la plataforma por defecto); la de los otros builds se dice aparte
  T := S.Call('delphi_config', ['command', 'set-property', 'project', DV, 'name', 'VerInfo_Keys', 'config', 'Debug', 'value',
    'FileVersion=7.0.0.0;ProductVersion=7.0.0.0']);
  Check('H3b fixture: Debug con su FileVersion', not Fallo(T), Copy(T, 1, 300));
  J := TJson.De(S.Call('delphi_config', ['command', 'view', 'project', DV]));
  Check('H3b view dice la version del build por defecto (Debug), y la de los otros builds aparte',
    (J['defaultConfig'].Txt = 'Debug') and (J['version'].Txt = '7.0.0.0') and J['versionElsewhere'].Trae('2.1.0.0'),
    Copy(J.Txt, 1, 500));
  // H3c el "was" de set-version cuando los numeros solo los lleva el grupo de OTRO build: el build por defecto no lee ninguno,
  // y decia "was  in the numbers and 1.0.0.0 in the keys" (revisor de correccion del cierre); sin numeros, lo que tenia es lo
  // que dice la clave
  var V3c := Jaula + '\Ver3c';
  S.Call('delphi_create', ['kind', 'project-vcl', 'dir', V3c, 'name', 'Ver3c']);
  var DV3c := V3c + '\Ver3c.dproj';
  T := S.Call('delphi_config', ['command', 'set-property', 'project', DV3c, 'name', 'VerInfo_MajorVer', 'value', '2', 'config',
    'Release']);
  Check('H3c fixture: los numeros solo en Release', not Fallo(T), Copy(T, 1, 300));
  T := S.Call('delphi_config', ['command', 'set-version', 'project', DV3c, 'version', '3.0']);
  Check('H3c set-version dice lo que tenia el build por defecto, la clave, sin un hueco en los numeros',
    Es(T, SN_CONFIG_VERSION_OK_FMT) and T.Contains('was 1.0.0.0') and not T.Contains('was  '), Copy(T, 1, 300));
  // R: lo que el revisor del paisaje de la 1.26 dejo para David, y entra (David, 2-nov: "no dejemos mierdas") RD un create de
  // un changeset que no es Pascal nace como el de textedit: en CRLF y sin un salto final que nadie escribio (medido:
  // "uno\ndos" salia "uno\r\ndos\r\n"); un .pas, como delphi_create
  var RD := Jaula + '\rd';
  CreaCarpeta(RD);
  ID := IdDeChangeset(S.Call('delphi_changeset', ['command', 'begin']));
  S.Call('delphi_changeset', ['command', 'stage', 'id', ID, 'ops', Lista([Obj(['kind', 'create', 'path', RD + '\c.txt', 'content', 'uno'#10'dos']), Obj(['kind', 'create', 'path', RD + '\UC.pas', 'content', '''
    unit UC;

    interface

    implementation

    end.
    '''])])]);
  S.Call('delphi_changeset', ['command', 'preview', 'id', ID]);
  T := S.Call('delphi_changeset', ['command', 'commit', 'id', ID]);
  Check('RD fixture: el changeset crea los dos', not Fallo(T), Copy(T, 1, 300));
  var Txt: string;
  if Existe(RD + '\c.txt') then
    Txt := Crudo(RD + '\c.txt')
  else
    Txt := '';
  Check('RD un .txt creado por un changeset: en CRLF y sin salto final, como textedit create', Txt = 'uno'#13#10'dos', Txt);
  var Pas: string;
  if Existe(RD + '\UC.pas') then
    Pas := Crudo(RD + '\UC.pas')
  else
    Pas := '';
  Check('RD ...y un .pas, como delphi_create: en CRLF y con su salto final', Pas.EndsWith('end.'#13#10), Cola(Pas, 20));
  // RG insert en FMX de un control que se sale de su padre: la respuesta lo dice, como en VCL (se saltaba FMX con la razon de
  // antes de que layout lo midiera, y leia el texto del aviso por su prefijo)
  var RG := Jaula + '\rg';
  CreaCarpeta(RG);
  Guarda(RG + '\UG.pas', Format('unit UG;'#10#10'interface'#10#10'uses'#10'  %s;'#10#10'type'#10'  TFormG2 = ' +
      'class(TForm)'#10'  end;'#10#10'var'#10'  FormG2: TFormG2;'#10#10'implementation'#10#10'{$R *.fmx}'#10#10'end.'#10,
    [USOS_FMX]));
  Guarda(RG + '\UG.fmx', '''
    object FormG2: TFormG2
      Left = 0
      Top = 0
      Caption = 'G'
      ClientHeight = 300
      ClientWidth = 400
      FormFactor.Width = 320
      FormFactor.Height = 480
      FormFactor.Devices = [Desktop]
      DesignerMasterStyle = 0
    end

    ''');
  R := S.Call('delphi_designer', ['command', 'insert', 'path', RG + '\UG.fmx', 'classname', 'TEdit', 'props',
    'Position.X=380'], 400);
  var Fuera := TJson.De(R)['outsideParent'];
  Check('RG insert FMX de un TEdit que se sale del form (380 + 100 > 400): outsideParent lo dice, y es el suyo',
    (Length(Fuera.Lista) = 1) and Fuera.Lista[0].Txt.StartsWith('Edit1'), Copy(R, 1, 500));
  // RF dos capturas de adb a la vez del mismo dispositivo: cada una con SU fichero alli (era uno fijo,
  // /sdcard/delphi_mcp_screen.png, sin cerrojo: una se llevaba la de la otra y la otra no encontraba la suya). Con un adb de
  // mentira, sin dispositivo: el "dispositivo" es una carpeta junto a el, y cada screencap deja un PNG con una huella suya
  // detras y espera, para que las dos se crucen
  RF := Jaula + '\rf';
  CreaCarpeta(RF);
  // RF3 (B de la 1.29.3): el logcat, tres lineas, y el get-state que lo precede
  var ADB := DeMentira('AdbFalso', '''
      var Dev := TPath.Combine(ExtractFilePath(ParamStr(0)), 'Dev');
      ForceDirectories(Dev);
      var A: TArray<string> := [];
      for var I := 1 to ParamCount do
        A := A + [ParamStr(I)];
      if (Length(A) >= 2) and (A[0] = '-s') then
        A := Copy(A, 2, MaxInt);
      if (Length(A) >= 1) and (A[0] = 'get-state') then
        Writeln('device')

    ''' + RamaDeLaCaptura('1x1', '''
        if TFile.Exists(TPath.Combine(ExtractFilePath(ParamStr(0)), 'falla')) then
        begin
          Write('screencap: capture failed'#10'Physical size: 1x1'#10'Physical density: 160'#10);
          Halt(0);
        end;
        if TFile.Exists(TPath.Combine(ExtractFilePath(ParamStr(0)), 'corta')) then
          SetLength(B, 50)
        else if TFile.Exists(TPath.Combine(ExtractFilePath(ParamStr(0)), 'punta')) then
          SetLength(B, 5)
        else
          B := B + TEncoding.ASCII.GetBytes(TGUID.NewGuid.ToString);
        Sleep(3000);

    ''') + '''
      else if (Length(A) >= 1) and (A[0] = 'logcat') then
      begin
        Writeln('11-21 12:00:00.000 I/Falso( 1): LINEA-UNO');
        Writeln('11-21 12:00:00.001 I/Falso( 1): LINEA-DOS');
        Writeln('11-21 12:00:00.002 I/Falso( 1): LINEA-TRES C:\Windows\notepad.exe');
      end;

    ''');
  // se compila en la jaula; el que nombra el SDK va FUERA: uno en una carpeta que la sesion escribe no se lanza (ADB-035,
  // revisor del paisaje de la 1.27), y RF0 lo mide con el de dentro
  var ADBDentro := ADB;
  ADB := OtraCarpeta('capacidades_126' + '-fuera') + '\' + ExtractFileName(ADBDentro);
  CopiaFichero(ADBDentro, ADB);
  EscribeCrudo(ExtractFileDir(ADB) + '\base.png', UnPng(1, 1));
  // EL de mcp_cliente desde la 1.30
  AppdRF := AppdataPerfil(Base + '\rf-ad', 'mcp-e2e-rf', '127.0.0.1');
  ApuntaAdb(AppdRF, ADB);
  // RF0 (revisor del paisaje de la 1.27) el adb que nombra el SDK, en una carpeta de la jaula: ni se lanza (el adb de mentira
  // crea su Dev al arrancar) ni se dice "sin SDK" (ROJA: corria como el servidor)
  var AppdRF0 := AppdataPerfil(Base + '\rf0-ad', 'mcp-e2e-rf0', '127.0.0.1');
  ApuntaAdb(AppdRF0, ADBDentro);
  Otro := Arranca(['APPDATA=' + AppdRF0, 'DELPHI_MCP_ADB_DEVICES=FALSO1'], 120, '', '', 'rf0');
  R := Otro.Call('delphi_adb', ['command', 'devices'], 60);
  Cierra(Otro);
  Check('RF0 el adb que nombra el SDK en una carpeta de la jaula no se lanza: ADB-035',
    Es(R, SR_ADB_DONDE_ESCRIBE_FMT) and not TDirectory.Exists(ExtractFileDir(ADBDentro) + '\Dev'), Copy(R, 1, 300));
  // RF0b (B6 del revisor del paisaje de la 1.27) el MISMO juez para el motor: su DelphiLSP.exe sale de la bin del IDE, como
  // paclient, y no pasaba por ProgramaFueraDelAgente. Con la carpeta del IDE como raiz de ESCRITURA de un servidor de prueba
  // (nada se escribe alli: el motor ni arranca), LSP-053 (ROJA contra c582da0: arrancaba y contestaba)
  var Umotor := Jaula + '\UMotorB6.pas';
  Escribe(Umotor, 'unit UMotorB6;'#13#10#13#10'interface'#13#10#13#10'procedure ' +
      'Uno;'#13#10#13#10'implementation'#13#10#13#10'procedure Uno;'#13#10'begin'#13#10'end;'#13#10#13#10'end.'#13#10);
  Otro := Arranca(['DELPHI_MCP_ROOTS=' + Jaula + ';' + RaizInstalada], 120, '', '', 'rf0b');
  R := Otro.Call('delphi_symbols', ['path', Umotor], 120);
  Cierra(Otro);
  Check('RF0b el DelphiLSP.exe de una instalacion donde la sesion escribe no se lanza: LSP-053',
    Es(R, SR_LSP_EXE_DONDE_ESCRIBE_FMT) and not R.Contains('Uno'), Copy(R, 1, 300));
  var RA_ := '';
  var RB_ := '';
  Hilos := EnHilos(2, procedure(I: Integer)
    begin
      if I = 0 then
        RA_ := Captura('a')
      else
        RB_ := Captura('b');
    end);
  for var H in Hilos do
  begin
    H.Start;
    Sleep(500);
  end;
  for var H in Hilos do
    H.Espera(200);
  var Pa := BytesDe(RF + '\a.png');
  var Pb := BytesDe(RF + '\b.png');
  Check('RF dos capturas a la vez del mismo dispositivo: las dos salen, y cada una es la suya', (Pa <> '') and (Pb <> '') and
    (Pa <> Pb) and (RA_ <> '') and not Fallo(RA_) and (RB_ <> '') and not Fallo(RB_),
    Dice([Length(Pa), Length(Pb), Copy(RA_, 1, 300), Copy(RB_, 1, 300)]));
  // RF2 una captura que falla EN el dispositivo: por exec-out adb sale con 0, y lo que dijo screencap es el porque (sin las
  // lineas de lo que mide la pantalla). Ya no hay fichero alli que se pueda quedar (1.40). RF2b una que se corta por el camino
  // trae su cabecera y su tamano, y no es una imagen: se dice, y no se escribe nada RF2c y una cortada en su firma no es texto
  // ni imagen: una negativa tambien, no una excepcion (segundo lector)
  var Filas2: TArray<TArray<string>> := [
    ['c', 'falla', 'capture failed'],
    ['d', 'corta', TrozoDeFormato(SF_ADB_CAPTURA_A_MEDIAS_FMT, 0, [IntToStr(50)])],
    ['e', 'punta', 'PNG']];
  for var Fila in Filas2 do
  begin
    Nombre := Fila[0];
    var Marca := Fila[1];
    var Dice_ := Fila[2];
    var Marca_2 := ExtractFileDir(ADB) + '\' + Marca;
    EscribeCrudo(Marca_2, '');
    R := Captura(Nombre);
    Borra(Marca_2);
    Check(Format('RF2%s una captura que %s: se niega con su porque, y no deja fichero',
      [IfThen(Marca = 'corta', 'b', IfThen(Marca = 'punta', 'c')), Marca]), Abre(R, SR_ADB_FALLO_FMT) and R.Contains(Dice_) and
      not R.Contains('Physical') and not Existe(RF + '\' + Nombre + '.png'), Copy(R, 1, 400));
  end;
  // RF3 (B de la 1.29.3) logcat con out=: EL volcado de un texto (Lsp.Puertas.ColocaVolcado, el de delphi_build out= tambien)
  // - el fichero en UTF-8 con BOM con lo del dispositivo, sus lineas como las cuenta delphi_read, su tamano y ADB-009. Ninguna
  // bateria recorria el camino bueno, solo sus negativas (test_deploy_adb)
  var Logf := RF + '\logcat.txt';
  Otro := Arranca(['APPDATA=' + AppdRF, 'DELPHI_MCP_ADB_DEVICES=FALSO1'], 120, '', '', 'rf3');
  R := Otro.Call('delphi_adb', ['command', 'logcat', 'device', 'FALSO1', 'out', Logf], 90);
  Cierra(Otro);
  var Volcado := BytesDe(Logf);
  var D := TJson.De(R);
  Check('RF3 logcat out=: el fichero en UTF-8 con BOM con lo del dispositivo, lines=3, size y ADB-009', Volcado.StartsWith(#$EF#$BB#$BF) and
    Volcado.Contains('LINEA-UNO') and Volcado.Contains('LINEA-TRES') and (D['lines'].Num = 3) and (D['size'].Num = Length(Volcado)) and
    Es(D['note'].Txt, SN_ADB_LOGFILE), Dice([Copy(R, 1, 400), Copy(Volcado, 1, 200)]));
  // RF3b el volcado dice lo que diria la respuesta en linea (EL filtro de salida, Lsp.Puertas.ColocaVolcado): la ruta que nombra el dispositivo, con
  // su unidad virtual y ninguna letra real (medido en vivo el 21-nov-2026 con el log de un build: D: donde la respuesta decia srvd:)
  var Tb := TextoUtf8(Logf);
  Check('RF3b logcat out=: como la respuesta, ninguna letra real en el fichero (ROJO sin el arreglo)',
    (FugaDeLetra(Tb) = nil) and Tb.Contains('Windows\notepad.exe'), Dice([Junta(FugaDeLetra(Tb)), Cola(Tb, 120)]));
  // RA un search path con prefijo de dispositivo que no es una unidad ni un UNC (\\?\GLOBALROOT\Device\...): la puerta del
  // build le quitaba el prefijo y juzgaba lo que quedaba, una ruta RELATIVA que caia dentro del proyecto, mientras dcc abre el
  // dispositivo. Un volumen que no existe: nada se lee aunque pasara
  var PRA := Jaula + '\ra';
  S.Call('delphi_create', ['kind', 'project-console', 'dir', PRA, 'name', 'Ra']);
  T := S.Call('delphi_config', ['command', 'set-property', 'project', PRA + '\Ra.dproj', 'name', 'DCC_UnitSearchPath', 'value',
    '\\?\GLOBALROOT\Device\HarddiskVolume999\nada']);
  Check('RA fixture: el search path se escribe (lo juzga el build)', not Fallo(T), Copy(T, 1, 300));
  R := S.Call('delphi_build', ['project', PRA + '\Ra.dproj', 'platform', 'Win64', 'config', 'Debug'], 300);
  Check('RA el build niega un search path de dispositivo que no es una unidad ni un UNC (BUILD-050), como fuera de toda raiz',
    Rechazado(R) and Es(R, SR_BUILD_LECTURA_FUERA_FMT), Copy(R, 1, 400));
  // R23 el filtro de delphi_test va al runner de DUnitX, un programa Delphi que lee su linea con ParamStr: con las comillas
  // del CRT de C (EnComillas) un filtro con una comilla cerraba el argumento y lo de detras eran OTRAS opciones de DUnitX (el
  // texto del agente elegia opciones). Se niega antes de nada, como RUN-025
  Otro := Arranca(['DELPHI_MCP_ALLOW_TESTS=1'], 120, '', '', '126-test');
  R := Otro.Call('delphi_test', ['command', 'run', 'project', Jaula + '\noexiste\T.dproj', 'filter',
    'NoExiste" --exitbehavior:Pause "'], 90);
  // A4 de la 1.27: el filtro pregunta EL juez de los valores nuestros (ValorDeLaCasaLlega), que tampoco deja caracteres de
  // control; solo miraba la comilla (ROJA contra la 1.26.1)
  var R2 := Otro.Call('delphi_test', ['command', 'run', 'project', Jaula + '\noexiste\T.dproj', 'filter', 'Uno'#9'Dos'], 90);
  Cierra(Otro);
  Check('R23 un filtro de delphi_test con una comilla se niega (TEST-037): no puede colar opciones al runner',
    Rechazado(R) and Es(R, SR_TEST_FILTRO_COMILLA_FMT), Copy(R, 1, 300));
  Check('A4 un filtro con un caracter de control (un tabulador) se niega tambien (TEST-037)', Rechazado(R2) and
    Es(R2, SR_TEST_FILTRO_COMILLA_FMT), Copy(R2, 1, 300));
  // y dice CUAL (Qwen, dirigido de la 1.27: "no nombra el caracter"); roja contra c582da0
  Check('A4b TEST-037 nombra el caracter que no llega: U+0022 la comilla, U+0009 el tabulador', R.Contains('U+0022') and
    R2.Contains('U+0009'), Dice([Copy(R, 1, 200), Copy(R2, 1, 200)]));
  // R14 dos repositorios en carpetas que NTFS separa (ss y la eszett): delphi_projects lista los dos. GUARDA: el IndexOf de un
  // TStringList SIN ordenar descarta por la longitud antes de comparar, y estos dos no se juntaban (medido el 2-nov-2026:
  // AnsiCompareText los da por iguales, IndexOf no los junta); los junta una lista ORDENADA (R15)
  var R14 := Jaula + '\r14';
  for Nombre in ['Strasse', 'Stra' + #223 + 'e'] do
  begin
    S.Call('delphi_create', ['kind', 'project-console', 'dir', R14 + '\' + Nombre, 'name', 'P']);
    S.Call('delphi_git', ['command', 'init', 'repo', R14 + '\' + Nombre]);
  end;
  J := TJson.De(S.Call('delphi_projects', ['root', R14]));
  var Repos := J['repos'];
  Check('R14 dos repositorios en Strasse y en la carpeta con eszett: delphi_projects lista los dos', Length(Repos.Lista) = 2,
    Copy(Repos.Txt, 1, 400));
  // R15 una lista ORDENADA de rutas (TStringList con Sorted y su dupIgnore por defecto) compara con el locale
  // (AnsiCompareText, lingueistica) y juntaba dos carpetas que NTFS separa: la segunda desaparecia. Medido el 2-nov-2026 en un
  // proceso Delphi: de Strasse, la eszett, ab y a-guion-blando-b quedaban 2, tambien con CaseSensitive (la lista "exacta" de
  // V105); AnsiCompareFileName, el juez de NTFS, las separa
  var R15 := Jaula + '\r15';
  var Eszett := 'Stra' + #223 + 'e';
  for Nombre in ['Strasse', Eszett] do
    CreaCarpeta(R15 + '\' + Nombre);
  S.Call('delphi_create', ['kind', 'project-console', 'dir', R15 + '\P', 'name', 'P']);
  R := S.Call('delphi_config', ['command', 'add-searchpath', 'project', R15 + '\P\P.dproj', 'paths',
    Lista(['..\Strasse', '..\' + Eszett])]);
  J := TJson.De(S.Call('delphi_projects', ['root', R15 + '\P']));
  var Contra := Dentro(Dentro(J['projects'].Lista, 'files'), 'compilesAgainst');
  Check('R15 compilesAgainst nombra las dos carpetas del search path, Strasse y la de la eszett', Length(Contra) = 2,
    Copy(R, 1, 200) + ' | ' + Copy(J.Txt, 1, 500));
  // ...y los perfiles del IDE (Lsp.Discovery: dos perfiles Strasse y con la eszett, delphi_paserver profiles los dos)
  var Appd15 := AppdataPerfil(Base + '\r15-ad', 'Strasse', '127.0.0.1', 'Linux64');
  var Host15 := '127.0.0.1';
  AppdataPerfil(Base + '\r15-ad', Eszett, '127.0.0.1', 'Linux64');
  Otro := Arranca(['APPDATA=' + Appd15, 'DELPHI_MCP_REMOTE_HOSTS=' + Host15], 60, '', '', '126-perfiles');
  T := TJson.De(Otro.Call('delphi_paserver', ['command', 'profiles'])).Txt;
  Cierra(Otro);
  Check('R15 delphi_paserver profiles lista el perfil Strasse y el de la eszett', T.Contains('Strasse') and T.Contains(Eszett),
    Copy(T, 1, 600));
  // R13 la cuenta del servidor (delphi_workspace) la dice Windows por el SID del proceso, no el entorno: con
  // USERDOMAIN=DOMINIOFALSO salia DOMINIOFALSO\<cuenta>
  Otro := Arranca(['USERDOMAIN=DOMINIOFALSO'], 60, '', '', '126-cuenta');
  var Cuenta := TJson.De(Otro.Call('delphi_workspace', []))['server']['account'].Txt;
  Cierra(Otro);
  Check('R13 la cuenta del servidor no sale del entorno (USERDOMAIN=DOMINIOFALSO), y trae su dominio', (Cuenta <> '') and
    not Cuenta.Contains('DOMINIOFALSO') and Cuenta.Contains('\'), Cuenta);
  // R7 el vigia del ayudante y su fase de paquetes salen del plazo de la llamada: layout espera 30 s y le mandaba --timeout
  // 60000 y --packagestimeout 50000, asi que su vigia no hablaba nunca y lo paraba el servidor sin el por que. Un ayudante de
  // mentira contesta ERROR= con su linea de ordenes; preview (75 s) sigue en 60000 y 50000
  var Orden := DeMentira('DiceSuOrden', Dijo(['PROTOCOL=' + Protocolo]) + '''
      Writeln('ERROR=ORDEN ' + string(CmdLine));
      Flush(Output);
      Halt(1);

    ''');
  Otro := ServidorCon(Orden, 'orden', Prueba);
  var Lay := Otro.Call('delphi_designer', ['command', 'layout', 'path', Prueba + '\UP.dfm'], 120);
  var Pre := Otro.Call('delphi_designer', ['command', 'preview', 'path', Prueba + '\UP.dfm', 'maxwidth', 100], 120);
  Cierra(Otro);
  // (C14 del cierre: layout espera 45 s y el ayudante tiene 30; con 30 le quedaban 15, y cargar los 110 paquetes de diseno de
  // la maquina de produccion eran 12,6 de sus 13,2 s, medido el 2-nov-2026)
  Check('R7 layout (45 s) da al ayudante --timeout 30000 y --packagestimeout 30000', Lay.Contains('--timeout 30000') and
    Lay.Contains('--packagestimeout 30000'), Junta(Todas(Lay, '-\w*timeout \d+')) + ' ' + Copy(Lay, 1, 300));
  Check('R7 ...y preview (75 s), --timeout 60000 y --packagestimeout 50000, como antes', Pre.Contains('--timeout 60000') and
    Pre.Contains('--packagestimeout 50000'), Junta(Todas(Pre, '-\w*timeout \d+')) + ' ' + Copy(Pre, 1, 300));
  // R8 lo que un contenedor hace con sus hijos se pregunta por SU herencia (la tabla del marco), no por una lista de nombres
  // que mezclaba los dos marcos: el TTabControl de la VCL, de una sola area, se tomaba por uno de paginas como el de FMX (dos
  // botones solapados en el no se decian), y un TListBox FMX, que desciende de TScrollBox, no se tomaba por uno de scroll (sus
  // items de mas salian como que se salen y no se ven)
  var R8 := Jaula + '\r8';
  S.Call('delphi_create', ['kind', 'project-vcl', 'dir', R8 + '\V', 'name', 'V8']);
  var Dfm8 := R8 + '\V\UMain.dfm';
  S.Call('delphi_designer', ['command', 'insert', 'path', Dfm8, 'classname', 'TTabControl', 'props', 'Width=300;Height=200']);
  for var Pos in ['Left=20;Top=40', 'Left=30;Top=45'] do
    S.Call('delphi_designer', ['command', 'insert', 'path', Dfm8, 'classname', 'TButton', 'parent', 'TabControl1', 'props',
      Pos]);
  J := TJson.De(S.Call('delphi_designer', ['command', 'layout', 'path', Dfm8], 120));
  Check('R8 layout VCL: dos botones solapados dentro de un TTabControl se dicen (no es uno de paginas)',
    Alguno(J['overlapping'].Textos, function(const O: string): Boolean
begin
  Result := O.Contains('Button1') and O.Contains('Button2');
end), Copy(J['overlapping'].Txt, 1, 400));
  S.Call('delphi_create', ['kind', 'project-fmx', 'dir', R8 + '\F', 'name', 'F8']);
  var Fmx8 := R8 + '\F\UMain.fmx';
  S.Call('delphi_designer', ['command', 'insert', 'path', Fmx8, 'classname', 'TListBox', 'props', 'Width=120;Height=40']);
  for var X := 0 to 2 do
    S.Call('delphi_designer', ['command', 'insert', 'path', Fmx8, 'classname', 'TListBoxItem', 'parent', 'ListBox1']);
  J := TJson.De(S.Call('delphi_designer', ['command', 'layout', 'path', Fmx8], 120));
  Check('R8 layout FMX: los items de un TListBox que no caben se alcanzan con su scroll, no "se salen"', J['boxes'].Algo and not J['outsideParent'].Algo, Copy(J['outsideParent'].Txt, 1, 400));
  // ...y el Align que una clase de la VCL no escribe es el que redeclara con default en su fuente (TCoolBar y TControlBar no
  // lo redeclaran; TCategoryPanelGroup, TActionToolBar... si)
  var FuenteVCL := RaizInstalada + '\source\vcl';
  var Redeclaradas: TArray<string> := nil;
  for var F in Nombres(FuenteVCL) do
  begin
    if F.ToLower.EndsWith('.pas') then
    begin
      Clase := '';
      for var LineaLeido in Lineas(Texto(FuenteVCL + '\' + F)) do
      begin
        var MLeido := TRegEx.Match(LineaLeido, '\A' + '\s+(T\w+)\s*=\s*class\b');
        if MLeido.Success then
          Clase := MLeido.Groups[1].Value;
        MLeido := TRegEx.Match(LineaLeido, '\A' + '\s+property Align\s+default\s+(al\w+)', [roIgnoreCase]);
        if MLeido.Success and (Clase <> '') then
          Redeclaradas := Redeclaradas + [Clase + ':' + MLeido.Groups[1].Value];
      end;
    end;
  end;
  var DIS := FuenteEntero('Server/Mcp.Tools.Designer.pas').Replace(#13#10, #10);
  var Cuerpo := DIS.Substring(DIS.IndexOf('function DefaultAlign('));
  Cuerpo := Copy(Cuerpo, 1, Cuerpo.IndexOf(#10'end;'));
  var Declaradas: TArray<string> := nil;
  for var M1 in TRegEx.Matches(Cuerpo, '\[([^\]]*)\]\)\s*then\s*Exit\(''(al\w+)''\)') do
    for var M2 in TRegEx.Matches(M1.Groups[1].Value, '''[\w.]+:(T\w+)''') do
      Declaradas := Declaradas + [M2.Groups[1].Value + ':' + M1.Groups[2].Value];
  Check('R8 DefaultAlign trae cada clase de la VCL que redeclara Align con default, con ese Align, y no las que no',
    (Redeclaradas <> nil) and (Menos(Redeclaradas, Declaradas) = nil) and (LosQue(Declaradas, function(const X: string): Boolean
    begin
      Result := X.StartsWith('TCoolBar:') or X.StartsWith('TControlBar:');
    end) = nil), Format('faltan %s; declaradas %s',
    [Junta(Menos(Redeclaradas, Declaradas)), Junta(Ordena(Declaradas))]));
  // R6 el conversor de estilos corre en su contenedor, sobre una copia en su etapa (corria fuera, sobre el fichero del agente
  // y en su carpeta), y su protocolo lleva numero. Uno de mentira intenta escribir en la carpeta del estilo y dice otro
  // protocolo: no escribe nada, y lo que contesto no se usa (STYLE-066)
  var R6 := Jaula + '\r6';
  CreaCarpeta(R6);
  Guarda(R6 + '\Mio.style', 'object TStyleBook'#10'end'#10);
  var Fuera6 := R6 + '\escrito-por-el-conversor.txt';
  var Conv6 := DeMentira('ConversorFuera', Format('  try'#10'    TFile.WriteAllText(''%s'', ''x'');'#10'  except'#10'  ' +
      'end;'#10, [Fuera6]) + Dijo(['PROTOCOL=999', 'OK']));
  Otro := ServidorCon(Conv6, 'conversor-fuera', R6, 'DelphiStyleConvert.exe');
  R := Otro.Call('delphi_styles', ['command', 'build', 'path', R6], 240);
  Cierra(Otro);
  Check('R6 el conversor de estilos no escribe en la carpeta del agente: corre en su contenedor, sobre una copia',
    not Existe(Fuera6), Copy(R, 1, 300));
  Check('R6 ...y uno que dice otro protocolo no se lee (STYLE-066)', Es(R, SR_STYLES_CONVERSOR_OTRA_VERSION_FMT),
    Copy(R, 1, 400));
  // R9 la papelera del servidor es UNA, __delphi-patch: la carpeta de copias de una tool que no es del servidor se escondia en
  // delphi_list y delphi_search como si fuera papelera, sin serlo para nadie mas (se escribia y se borraba como cualquier
  // carpeta; roja medida contra p126u con su nombre). Una carpeta de copias de otro nombre es una carpeta como las demas; que
  // ningun nombre asi vuelva escrito a mano lo vigila test_paisaje. GUARDA: el nombre medido es interno y no va a un repo
  // publico, y contra el fallo de entonces este otro tambien sale verde (solo se escondia aquel): lo que cubre la roja es la
  // regla de test_paisaje (C10 del cierre de la 1.26)
  var R9 := Jaula + '\r9\__copias-patch';
  CreaCarpeta(R9);
  Guarda(R9 + '\Copia9.pas', '''
    unit Copia9;
    interface
    implementation
    end.

    ''');
  var L9 := S.Call('delphi_list', ['root', ExtractFileDir(R9)]);
  var B9 := S.Call('delphi_search', ['root', ExtractFileDir(R9), 'query', 'unit Copia9']);
  Check('R9 GUARDA: una carpeta de copias de otro nombre se lista y se busca como cualquier otra (no es la papelera del ' +
      'servidor)', L9.Contains('Copia9.pas') and B9.Contains('Copia9.pas') and not (L9 + B9).Contains('hiddenTrash'),
    Copy(L9, 1, 300) + ' | ' + Copy(B9, 1, 300));
  // R25 una extension se juzga como la compara NTFS, no con el locale (MatchText): 'nota.pa' + U+02E2 (una s modificadora) no
  // es un .pas para el disco ni para dcc, y delphi_textedit la negaba como fuente de Delphi; 'x.dpr' + U+1D3C + 'j', como
  // proyecto del IDE. Medido el 2-nov-2026: 123 caracteres asi en las extensiones del servidor, todos de mas (NTFS no iguala
  // ningun caracter que no sea ASCII a uno que lo sea)
  var R25 := Jaula + '\r25';
  CreaCarpeta(R25);
  for Nombre in ['nota.pa' + #738, 'x.dpr' + #7484 + 'j'] do
  begin
    R := S.Call('delphi_textedit', ['path', R25 + '\' + Nombre, 'create', True, 'content', 'hola'#10]);
    Check(Format('R25 %s no es de Delphi para el disco: delphi_textedit lo crea', [IfThen(Nombre.StartsWith('nota'), '''nota.pa\u02e2''', '''x.dpr\u1d3cj''')]),
      TFile.Exists(R25 + '\' + Nombre), Copy(R, 1, 300));
  end;
  // CI4 un fichero de proyecto no lo escribe ninguna tool de texto (EDIT-128 lo dice de las tres): el changeset solo lo negaba
  // al editar, y un create de un .dproj se apilaba, el preview decia limpio y se escribia; delphi_textedit create lo niega (C4
  // del revisor del paisaje del cierre de la 1.26; medido contra p127g)
  var CI4 := Jaula + '\ci4';
  CreaCarpeta(CI4);
  var Cid := TRegEx.Match(S.Call('delphi_changeset', ['command', 'begin']), 'CHANGESET (\S+) opened').Groups[1].Value;
  R := S.Call('delphi_changeset', ['command', 'stage', 'id', Cid, 'kind', 'create', 'path', CI4 + '\Nuevo.dproj', 'content',
    '<Project/>'#10]);
  S.Call('delphi_changeset', ['command', 'rollback', 'id', Cid]);
  Check('CI4 el changeset no crea un .dproj: EDIT-128 al apilarlo, como delphi_textedit', Rechazado(R) and
    Es(R, SR_EDIT_FICHERO_DE_PROYECTO_FMT) and (Nombres(CI4) = nil), Copy(R, 1, 300));
  // CI9 layout FMX: los avisos de un control de un frame en linea que el form no sobrescribe dicen su linea en el fichero del
  // frame, como su caja (decian "line 0"), y tras un insert el renderizador tiene el plazo de layout, 45 s, no el de un
  // preview, 75: la respuesta del insert ya existe sin el, y un cliente que se cansa antes lo repite (C9 del revisor del
  // paisaje del cierre de la 1.26; medido contra p127l: --boxes --timeout 60000)
  Guarda(M + '\UMarcoG.pas', Format('unit UMarcoG;'#10#10'interface'#10#10'uses'#10'  %s;'#10#10'type'#10'  TMarcoG = ' +
      'class(TFrame)'#10'    Edit1: TEdit;'#10'    Edit2: TEdit;'#10'  end;'#10#10'implementation'#10#10'{$R ' +
      '*.fmx}'#10#10'end.'#10, [USOS_FMX]));
  Guarda(M + '\UMarcoG.fmx', '''
    object MarcoG: TMarcoG
      Size.Width = 200.000000000000000000
      Size.Height = 60.000000000000000000
      Size.PlatformDefault = False
      object Edit1: TEdit
        TabOrder = 0
        Position.X = 8.000000000000000000
        Position.Y = 8.000000000000000000
      end
      object Edit2: TEdit
        TabOrder = 1
        Position.X = 8.000000000000000000
        Position.Y = 8.000000000000000000
      end
    end

    ''');
  Guarda(M + '\UF5.pas', Format('unit UF5;'#10#10'interface'#10#10'uses'#10'  %s, UMarcoG;'#10#10'type'#10'  TFormK = ' +
      'class(TForm)'#10'    MarcoG1: TMarcoG;'#10'  end;'#10#10'var'#10'  FormK: ' +
      'TFormK;'#10#10'implementation'#10#10'{$R *.fmx}'#10#10'end.'#10, [USOS_FMX]));
  Guarda(M + '\UF5.fmx', '''
    object FormK: TFormK
      Left = 0
      Top = 0
      Caption = 'K'
      ClientHeight = 300
      ClientWidth = 400
      FormFactor.Width = 320
      FormFactor.Height = 480
      FormFactor.Devices = [Desktop]
      DesignerMasterStyle = 0
      inline MarcoG1: TMarcoG
        Size.Width = 50.000000000000000000
        Size.Height = 60.000000000000000000
        Size.PlatformDefault = False
      end
    end

    ''');
  J := TJson.De(S.Call('delphi_designer', ['command', 'layout', 'path', M + '\UF5.fmx'], 240));
  var Donde: TArray<TArray<string>> := nil; // el control, y donde esta escrito
  for var Caja in J['boxes'].Lista do
    if (Caja['file'].Txt <> '') and (Caja['line'].Num > 0) then
      Donde := Donde + [[Caja['name'].Txt, '(' + Format(SF_DSGN_EN_LINEA_DE_FMT, [Caja['line'].Num, Caja['file'].Txt]) + ')']];
  Fuera := J['outsideParent'];
  var LoDicen := 0;
  for var Uno in Donde do
    for var X in Fuera.Textos do
      if X.StartsWith(Uno[0] + ':') and X.Contains(Uno[1]) then
      begin
        Inc(LoDicen);
        Break;
      end;
  Check('CI9 layout FMX: los dos controles del frame que se salen dicen su linea en UMarcoG.fmx, como su caja',
    (Length(Donde) = 2) and (Length(Fuera.Lista) = 2) and
    (LoDicen = 2), Dice([Length(Donde), Fuera.Txt]));
  var Sol := J['overlapping'];
  Check('CI9 ...y al solaparse, cada uno en su linea de ese fichero', (Length(Donde) = 2) and (Length(Sol.Lista) = 1) and
    Sol.Lista[0].Txt.Contains(Donde[0][1]) and Sol.Lista[0].Txt.Contains(Donde[1][1]), Dice([Length(Donde), Sol.Txt]));
  // ...y el plazo: un renderizador de mentira que con --boxes se queda esperando y, si no, devuelve lo que le dan (el escritor
  // del IDE)
  var CI9 := Jaula + '\ci9';
  CreaCarpeta(CI9);
  Guarda(CI9 + '\UL.pas', Format('unit UL;'#10#10'interface'#10#10'uses'#10'  %s;'#10#10'type'#10'  TFormL = ' +
      'class(TForm)'#10'    Edit1: TEdit;'#10'  end;'#10#10'var'#10'  FormL: TFormL;'#10#10'implementation'#10#10'{$R ' +
      '*.fmx}'#10#10'end.'#10, [USOS_FMX]));
  Guarda(CI9 + '\UL.fmx', '''
    object FormL: TFormL
      Left = 0
      Top = 0
      Caption = 'L'
      ClientHeight = 480
      ClientWidth = 640
      FormFactor.Width = 320
      FormFactor.Height = 480
      FormFactor.Devices = [Desktop]
      DesignerMasterStyle = 0
      object Edit1: TEdit
        Position.X = 10.000000000000000000
        Position.Y = 10.000000000000000000
        TabOrder = 0
      end
    end

    ''');
  var Cajas_2 := DeMentira('SeQuedaConLasCajas',
    Format('  Writeln(''PROTOCOL=%s'');'#10'  Flush(Output);'#10'  var Ruta := '''';'#10'  for var I := 1 to ParamCount ' +
        'do'#10'    if ParamStr(I) = ''--boxes'' then'#10'      Sleep(600000)'#10'    else if (ParamStr(I) = ' +
        '''--path'') and (I < ParamCount) then'#10'      Ruta := ParamStr(I + 1);'#10'  for var L in ' +
        'TFile.ReadAllText(Ruta).Split([#13#10, #10]) do'#10'    Writeln(''WRITTEN='' + L);'#10'  Flush(Output);'#10,
    [Protocolo]));
  Otro := ServidorCon(Cajas_2, 'cajas', CI9, 'DelphiFormRenderFmx.exe');
  T0 := Segundos;
  R := Otro.Call('delphi_designer', ['command', 'insert', 'path', CI9 + '\UL.fmx', 'classname', 'TButton'], 240);
  var Tarda := Segundos - T0;
  Cierra(Otro);
  // entre 40 y 65: espero al renderizador (si no corre, el insert acaba en segundos y pasaria igual; medido 47 s); el plazo de
  // un insert FMX es el de layout de un form VCL, LAYOUT_PLAZO_MS
  Check('CI9 un insert FMX cuyo layout no contesta acaba a los 45 s de LAYOUT_PLAZO_MS, no a los 75 de un preview',
    (TJson.De(R)['inserted'].Txt = 'Button1') and (40 <= Tarda) and (Tarda < 65),
    Format('%.0f s: %s', [Tarda, Copy(R, 1, 300)]));
  Cierra(S);
end;

initialization
  Apunta('capacidades_126', 'capacidades 1.26', TCapacidades126);

end.
