unit Bat.RenderLejano124;

{ V120b de la 1.24: un ancestro o un frame en OTRA carpeta del proyecto salia a medias
  (RENDER-010 y DSGN-143 en el juez, sustituido el frame): el ayudante solo ve los forms de
  la carpeta del suyo. Ahora, si dice que le falto una clase y el proyecto la tiene, el
  servidor le lleva ese form, juzgado como un hermano.

    L1 un form heredado de un ancestro de otra carpeta se dibuja entero
    L2 un frame inline de otra carpeta tambien
    L3 el juez del orden lo juzga y escribe (era DSGN-143)
    L4 el literal de un ancestro lejano se juzga como el de un hermano
    L5 lo que el form trae de otra carpeta no se escribe nunca en ella
    L6 ...con READ= en la ruta real: si volviera con la de la carpeta del form, el set de L3
       no encontraria lo leido y se negaria (CambioEnLoLeido)
    L7 sin proyecto que lo liste, sigue a medias y lo dice
    L8 con otro proyecto al lado, solo manda el que lista la unidad: su copia de otro no se trae
    L9 un ancestro fuera de lo que la sesion lee no entra, y no sale nada suyo
    L10 una copia sola junto al form, con el original en otra carpeta: se dibuja el original
    L11 el frame que nombra el ancestro lo decide el uses del ancestro, no el del form pedido
    L12 un frame lejano que se contiene a si mismo ya no tumba al ayudante (1.25.1): RENDER-026 y el resto dibujado
    L13 lo que se trae hace fallar al ayudante: el form a medias que ya salio, y lo dice (DSGN-181). De
        andamio, la segunda vuelta del ayudante suspendida hasta su plazo: el ciclo de L12 ya no la tumba
    L14 (1.27) una cadena de CUATRO ancestros, cada uno en su carpeta: el form entero. Era una vuelta del
        ayudante por eslabon con tope de tres, y salia a medias (los ejemplos de FireDAC y de Skia4Delphi)

  ROJO contra un build sin el arreglo: L1, L2, L3 y L4; L14 contra la 1.26 (tope de tres vueltas).

  De tests\python\test_render_lejano_124.py. }

interface

implementation

uses
  System.SysUtils, Bat.Maquina, Bat.Arnes, Bat.Prueba, Lsp.Texts, FormRender.Textos;

{$TEXTBLOCK LF}

const
  SIN_ANCESTRO = SN_RENDER_ANCESTRO_SIN_FICHERO_FMT;
  USOS = 'System.Classes, Vcl.Forms, Vcl.StdCtrls, Vcl.Controls';
  BOTON = '''
      object %s: TButton
        Left = %d
        Top = 8
        Width = 75
        Height = 25
        Caption = '%s'
        TabOrder = %d
      end

    ''';
  MARCO = '''
    object %s: TMarcoN
      Left = 0
      Top = 0
      Width = 200
      Height = 60
      object LabelF: TLabel
        Left = %d
        Top = 8
        Width = 50
        Height = 15
        Caption = 'M'
      end
    end

    ''';

type
  TRenderLejano124 = class(TPrueba)
  strict private
    function Guarda(const Raiz: string; const Rel: string; const ElTexto: string): string;
    function Unidad(const Nombre: string; const Clase: string; const Padre: string; const UsosLeido: string; const Campos: string = ''): string;
    function Dpr(const Nombre: string; const Entradas: TArray<string>): string;
    function J(const R: string): TJson;
    function Orden(const Ruta: string): TArray<string>;
    function Preview(const Path: string; const Nombre: string): string;
    procedure SuspendeLaSegundaVuelta(var Salida: TArray<string>; const Vivos: TArray<Integer>);
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TRenderLejano124.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TRenderLejano124.Guarda(const Raiz: string; const Rel: string; const ElTexto: string): string;
begin
  var Ruta := Raiz + '\' + Rel;
  CreaCarpeta(ExtractFileDir(Ruta));
  EscribeCrudo(Ruta, ElTexto.Replace(#10, #13#10));
  Result := Ruta;
end;

function TRenderLejano124.Unidad(const Nombre: string; const Clase: string; const Padre: string; const UsosLeido: string; const Campos: string = ''): string;
begin
  Result := Format('unit %s;'#10#10'interface'#10#10'uses'#10'  %s;'#10#10'type'#10'  %s = class(%s)'#10'%s  ' +
      'end;'#10#10'implementation'#10#10'{$R *.dfm}'#10#10'end.'#10, [Nombre, UsosLeido, Clase, Padre, Campos]);
end;

function TRenderLejano124.Dpr(const Nombre: string; const Entradas: TArray<string>): string;
begin
  var UsosLeido := string.Join(','#10'  ', Entradas);
  Result := Format('program %s;'#10#10'uses'#10'  Vcl.Forms,'#10'  %s;'#10#10'begin'#10'end.'#10, [Nombre, UsosLeido]);
end;

function TRenderLejano124.J(const R: string): TJson;
begin
  try
    Exit(TJson.Cargado(R));
  except
    Exit(TJson.De('{}'));
  end;
end;

function TRenderLejano124.Orden(const Ruta: string): TArray<string>;
begin
  Result := Cada(LosQue(Lineas(Crudo(Ruta)), function(const L: string): Boolean
begin
  Result := L.StartsWith('  object ') or L.StartsWith('  inline ');
end), function(L: string): string
begin
  Result := Palabras(L)[1].TrimRight([':']);
end);
end;

function TRenderLejano124.Preview(const Path: string; const Nombre: string): string;
begin
  Result := Llama('delphi_designer', ['command', 'preview', 'path', Path, 'out', Jaula + '\' + Nombre], 240);
end;

procedure TRenderLejano124.SuspendeLaSegundaVuelta(var Salida: TArray<string>; const Vivos: TArray<Integer>);
begin
  // las vueltas de ESTE preview son ayudantes que no estaban al empezar: desde el juez vivo (P3 de la 1.32.0) uno de una
  // edicion anterior sigue vivo, libre, y la primera vuelta era el
  var Primera := 0;
  var Fin := Segundos + 30;
  while Segundos < Fin do
  begin
    var P := AyudanteNuevo(Srv, 'DelphiFormRenderVcl.exe', Vivos + (if Primera = 0 then nil else [Primera]));
    if (P <> 0) and (Primera = 0) then
      Primera := P
    else if P <> 0 then
    begin
      Salida := Salida + [BoolToStr(Suspende(P), True)];
      Exit;
    end;
    Sleep(2);
  end;
end;

procedure TRenderLejano124.Mide;
begin
  var Fuera := Base + '\fuera';
  CreaCarpeta(Fuera);
  // el proyecto: forms\ hereda de base\ y lleva un frame de frames\
  var APP := Jaula + '\app';
  Guarda(APP, 'App.dpr', Dpr('App', ['UHija in ''forms\UHija.pas'' {FormHija}', 'UBase in ''base\UBase.pas'' {FormBase}',
    'UFr in ''frames\UFr.pas'' {Frame1: TFrame}', 'UMalo in ''base\UMalo.pas'' {FormMalo}',
    'UHijaMala in ''forms\UHijaMala.pas'' {FormHijaMala}']));
  Guarda(APP, 'base\UBase.pas', Unidad('UBase', 'TFormBase', 'TForm', USOS, '    ButtonBase: TButton;'#10));
  Guarda(APP, 'base\UBase.dfm', '''
    object FormBase: TFormBase
      Left = 0
      Top = 0
      Caption = 'Base'
      ClientHeight = 200
      ClientWidth = 400

    ''' + Format(BOTON, ['ButtonBase', 8, 'Base', 0]) + 'end'#10);
  Guarda(APP, 'frames\UFr.pas', Unidad('UFr', 'TFrame1', 'TFrame', USOS, '    LabelF: TLabel;'#10));
  Guarda(APP, 'frames\UFr.dfm', '''
    object Frame1: TFrame1
      Left = 0
      Top = 0
      Width = 200
      Height = 60
      object LabelF: TLabel
        Left = 8
        Top = 8
        Width = 50
        Height = 15
        Caption = 'Marco'
      end
    end

    ''');
  Guarda(APP, 'forms\UHija.pas', Unidad('UHija', 'TFormHija', 'TFormBase', USOS + ', UBase, UFr', '''
        ButtonA: TButton;
        ButtonB: TButton;
        Frame11: TFrame1;

    '''));
  var Hija := Guarda(APP, 'forms\UHija.dfm', 'inherited FormHija: TFormHija'#10'  Caption = ''Hija'''#10 + Format(BOTON, ['ButtonA', 90, 'A', 1]) + Format(BOTON, ['ButtonB', 170, 'B', 2]) + '''
      inline Frame11: TFrame1
        Left = 8
        Top = 60
        TabOrder = 3
      end
    end

    ''');
  // un ancestro lejano con un literal bajo Windows, y su hija
  var SIS := GetEnvironmentVariable('WINDIR') + '\win.ini';
  Guarda(APP, 'base\UMalo.pas', Unidad('UMalo', 'TFormMalo', 'TForm', USOS));
  Guarda(APP, 'base\UMalo.dfm', Format('object FormMalo: TFormMalo'#10'  Left = 0'#10'  Top = 0'#10'  Caption = ' +
      '''%s'''#10'  ClientHeight = 200'#10'  ClientWidth = 400'#10'end'#10, [SIS]));
  Guarda(APP, 'forms\UHijaMala.pas', Unidad('UHijaMala', 'TFormHijaMala', 'TFormMalo', USOS + ', UMalo'));
  var Hijamala := Guarda(APP, 'forms\UHijaMala.dfm', '''
    inherited FormHijaMala: TFormHijaMala
      Caption = 'HM'
    end

    ''');
  // L10: en forms\ una copia de lo de base\, que se queda sola
  var Copia := Jaula + '\copia';
  Guarda(Copia, 'App2.dpr', Dpr('App2', ['UHijaC in ''forms\UHijaC.pas'' {FormHijaC}',
    'UBaseC in ''base\UBaseC.pas'' {FormBaseC}']));
  Guarda(Copia, 'base\UBaseC.pas', Unidad('UBaseC', 'TFormBaseC', 'TForm', USOS, '    ButtonBase: TButton;'#10));
  Guarda(Copia, 'base\UBaseC.dfm', '''
    object FormBaseC: TFormBaseC
      Left = 0
      Top = 0
      Caption = 'B'
      ClientHeight = 200
      ClientWidth = 400

    ''' + Format(BOTON, ['ButtonBase', 111, 'Original', 0]) + 'end'#10);
  Guarda(Copia, 'forms\UBaseC - copia.pas', Unidad('UBaseC', 'TFormBaseC', 'TForm', USOS, '    ButtonBase: TButton;'#10));
  Guarda(Copia, 'forms\UBaseC - copia.dfm', '''
    object FormBaseC: TFormBaseC
      Left = 0
      Top = 0
      Caption = 'C'
      ClientHeight = 200
      ClientWidth = 400

    ''' + Format(BOTON, ['ButtonBase', 222, 'Copia', 0]) + 'end'#10);
  Guarda(Copia, 'forms\UHijaC.pas', Unidad('UHijaC', 'TFormHijaC', 'TFormBaseC', USOS + ', UBaseC'));
  var Hijac := Guarda(Copia, 'forms\UHijaC.dfm', '''
    inherited FormHijaC: TFormHijaC
      Caption = 'HC'
    end

    ''');
  // L11: el frame lo nombra el ancestro; en la carpeta, el suyo y una copia
  var Cadena := Jaula + '\cadena';
  Guarda(Cadena, 'UMarcoN.pas', Unidad('UMarcoN', 'TMarcoN', 'TFrame', USOS, '    LabelF: TLabel;'#10));
  Guarda(Cadena, 'UMarcoN.dfm', Format(MARCO, ['MarcoN', 33]));
  Guarda(Cadena, 'UMarcoN - copia.pas', Unidad('UMarcoN', 'TMarcoN', 'TFrame', USOS, '    LabelF: TLabel;'#10));
  Guarda(Cadena, 'UMarcoN - copia.dfm', Format(MARCO, ['MarcoN', 44]));
  Guarda(Cadena, 'UBaseN.pas', Unidad('UBaseN', 'TFormBaseN', 'TForm', USOS + ', UMarcoN', '    MarcoN1: TMarcoN;'#10));
  Guarda(Cadena, 'UBaseN.dfm', '''
    object FormBaseN: TFormBaseN
      Left = 0
      Top = 0
      Caption = 'B'
      ClientHeight = 200
      ClientWidth = 400
      inline MarcoN1: TMarcoN
        Left = 0
        Top = 0
        TabOrder = 0
      end
    end

    ''');
  Guarda(Cadena, 'UHijaN.pas', Unidad('UHijaN', 'TFormHijaN', 'TFormBaseN', USOS + ', UBaseN'));
  var Hijan := Guarda(Cadena, 'UHijaN.dfm', '''
    inherited FormHijaN: TFormHijaN
      Caption = 'HN'
    end

    ''');
  // L12: el form dibuja a medias y el frame lejano, que se contiene a si mismo, tumba al ayudante
  var Roto := Jaula + '\roto';
  Guarda(Roto, 'Ro.dpr', Dpr('Ro', ['UHijaR in ''forms\UHijaR.pas'' {FormHijaR}',
    'UMalF in ''frames\UMalF.pas'' {MalF: TFrame}']));
  Guarda(Roto, 'frames\UMalF.pas', Unidad('UMalF', 'TMalF', 'TFrame', USOS));
  Guarda(Roto, 'frames\UMalF.dfm', '''
    object MalF: TMalF
      Left = 0
      Top = 0
      Width = 200
      Height = 60
      inline Yo: TMalF
        Left = 0
        Top = 0
        TabOrder = 0
      end
    end

    ''');
  Guarda(Roto, 'forms\UHijaR.pas', Unidad('UHijaR', 'TFormHijaR', 'TForm', USOS + ', UMalF', '    MalF1: TMalF;'#10));
  var Hijar := Guarda(Roto, 'forms\UHijaR.dfm', '''
    object FormHijaR: TFormHijaR
      Left = 0
      Top = 0
      Caption = 'R'
      ClientHeight = 200
      ClientWidth = 400
      inline MalF1: TMalF
        Left = 0
        Top = 0
        TabOrder = 0
      end
    end

    ''');
  // L13: el mismo reparto con un frame sano, y la segunda vuelta del ayudante que no acaba
  var Susp := Jaula + '\susp';
  Guarda(Susp, 'Su.dpr', Dpr('Su', ['UHijaS in ''forms\UHijaS.pas'' {FormHijaS}',
    'UBienF in ''frames\UBienF.pas'' {BienF: TFrame}']));
  Guarda(Susp, 'frames\UBienF.pas', Unidad('UBienF', 'TBienF', 'TFrame', USOS));
  Guarda(Susp, 'frames\UBienF.dfm', '''
    object BienF: TBienF
      Left = 0
      Top = 0
      Width = 200
      Height = 60
    end

    ''');
  Guarda(Susp, 'forms\UHijaS.pas', Unidad('UHijaS', 'TFormHijaS', 'TForm', USOS + ', UBienF', '    BienF1: TBienF;'#10));
  var HijaSusp := Guarda(Susp, 'forms\UHijaS.dfm', '''
    object FormHijaS: TFormHijaS
      Left = 0
      Top = 0
      Caption = 'S'
      ClientHeight = 200
      ClientWidth = 400
      inline BienF1: TBienF
        Left = 0
        Top = 0
        TabOrder = 0
      end
    end

    ''');
  // L14: cuatro ancestros, cada uno en su carpeta, y la hija en la suya
  var Cuatro := Jaula + '\cuatro';
  Guarda(Cuatro, 'C4.dpr', Dpr('C4', ['UHija4 in ''hija\UHija4.pas'' {FormHija4}'] +
    CadaNumero(1, 4, function(K: Integer): string
begin
  Result := Format('UA%d in ''a%d\UA%d.pas'' {FormA%d}', [K, K, K, K]);
end)));
  Guarda(Cuatro, 'a1\UA1.pas', Unidad('UA1', 'TFormA1', 'TForm', USOS, '    Button1: TButton;'#10));
  Guarda(Cuatro, 'a1\UA1.dfm', '''
    object FormA1: TFormA1
      Left = 0
      Top = 0
      Caption = 'A1'
      ClientHeight = 200
      ClientWidth = 500

    ''' + Format(BOTON, ['Button1', 8, '1', 0]) + 'end'#10);
  for var K := 2 to 4 do
  begin
    Guarda(Cuatro, Format('a%d\UA%d.pas', [K, K]),
      Unidad(Format('UA%d', [K]), Format('TFormA%d', [K]), Format('TFormA%d', [K - 1]), USOS + Format(', UA%d', [K - 1]),
      Format('    Button%d: TButton;'#10, [K])));
    Guarda(Cuatro, Format('a%d\UA%d.dfm', [K, K]),
      Format('inherited FormA%d: TFormA%d'#10'  Caption = ''A%d'''#10, [K, K, K]) +
      Format(BOTON, [Format('Button%d', [K]), 8 + 80 * (K - 1), IntToStr(K), K - 1]) + 'end'#10);
  end;
  Guarda(Cuatro, 'hija\UHija4.pas', Unidad('UHija4', 'TFormHija4', 'TFormA4', USOS + ', UA4', '    ButtonH: TButton;'#10));
  var Hija4 := Guarda(Cuatro, 'hija\UHija4.dfm', 'inherited FormHija4: TFormHija4'#10'  Caption = ''H4'''#10 +
    Format(BOTON, ['ButtonH', 330, 'H', 4]) + 'end'#10);
  // sin proyecto
  var Sola := Jaula + '\sola';
  Guarda(Sola, 'base\UBaseS.pas', Unidad('UBaseS', 'TFormBaseS', 'TForm', USOS, '    ButtonBase: TButton;'#10));
  Guarda(Sola, 'base\UBaseS.dfm', '''
    object FormBaseS: TFormBaseS
      Left = 0
      Top = 0
      Caption = 'B'
      ClientHeight = 200
      ClientWidth = 400

    ''' + Format(BOTON, ['ButtonBase', 8, 'Base', 0]) + 'end'#10);
  Guarda(Sola, 'forms\UHijaS.pas', Unidad('UHijaS', 'TFormHijaS', 'TFormBaseS', USOS + ', UBaseS'));
  var Hijas := Guarda(Sola, 'forms\UHijaS.dfm', '''
    inherited FormHijaS: TFormHijaS
      Caption = 'HS'
    end

    ''');
  // el ancestro de un proyecto vive fuera de las raices
  var PF := Jaula + '\pfuera';
  Guarda(Fuera, 'UBaseF.pas', Unidad('UBaseF', 'TFormBaseF', 'TForm', USOS, '    ButtonBase: TButton;'#10));
  Guarda(Fuera, 'UBaseF.dfm', '''
    object FormBaseF: TFormBaseF
      Left = 0
      Top = 0
      Caption = 'B'
      ClientHeight = 200
      ClientWidth = 400

    ''' + Format(BOTON, ['ButtonBase', 8, 'Base', 0]) + 'end'#10);
  Guarda(PF, 'Pf.dpr', Dpr('Pf', ['UHijaF in ''forms\UHijaF.pas'' {FormHijaF}',
    Format('UBaseF in ''%s'' {FormBaseF}', [Fuera + '\UBaseF.pas'])]));
  Guarda(PF, 'forms\UHijaF.pas', Unidad('UHijaF', 'TFormHijaF', 'TFormBaseF', USOS + ', UBaseF'));
  var Hijaf := Guarda(PF, 'forms\UHijaF.dfm', '''
    inherited FormHijaF: TFormHijaF
      Caption = 'HF'
    end

    ''');
  // otro proyecto al lado, con SU TFormBase: no lista UHija y no decide
  var Otro := Jaula + '\otro';
  Guarda(Otro, 'Otro.dpr', Dpr('Otro', ['UBase in ''base\UBase.pas'' {FormBase}']));
  Guarda(Otro, 'base\UBase.pas', Unidad('UBase', 'TFormBase', 'TForm', USOS, '    ButtonBase: TButton;'#10));
  Guarda(Otro, 'base\UBase.dfm', '''
    object FormBase: TFormBase
      Left = 0
      Top = 0
      Caption = 'Otro'
      ClientHeight = 200
      ClientWidth = 400

    ''' + Format(BOTON, ['ButtonBase', 300, 'Otro', 0]) + 'end'#10);
  var BaseBytes := Crudo(APP + '\base\UBase.dfm');
  var FRBytes := Crudo(APP + '\frames\UFr.dfm');
  Arranca([], 300);
  var R := Preview(Hija, 'h.png');
  var JLeido := J(R);
  // ButtonBase (del ancestro), ButtonA, ButtonB y Frame11
  Check('L1 heredado de otra carpeta: el form entero, sin sustituidos ni a medias', (JLeido['components'].Num = 4) and
    not (JLeido['substituted'].Algo) and not Es(R, SIN_ANCESTRO), Copy(R, 1, 700));
  R := Llama('delphi_designer', ['command', 'preview', 'path', Hija, 'component', 'Frame11.LabelF', 'out', Jaula + '\fr.png'],
    240);
  Check('L2 el frame de otra carpeta se lee: su LabelF tiene sitio en el form',
    (Length((J(R)['componentRect'].Txt).Split([','])) = 4) and not (J(R)['substituted'].Algo), Copy(R, 1, 900));
  R := Llama('delphi_designer', ['command', 'preview', 'path', Hija, 'component', 'ButtonBase', 'out', Jaula + '\bb.png'], 240);
  Check('L8 con otro proyecto al lado y su TFormBase, manda el que lista la unidad',
    Iguales(Copy((J(R)['componentRect'].Txt).Split([',']), 0, 1), ['8']), Copy(R, 1, 500));
  R := Llama('delphi_designer', ['command', 'set', 'path', Hija, 'component', 'ButtonB', 'before', 'ButtonA'], 240);
  Check('L3 el juez del orden lo juzga y escribe (era DSGN-143); lo leido vuelve con su ruta real', not Fallo(R) and
    Iguales(Orden(Hija), ['ButtonB', 'ButtonA', 'Frame11']), Dice([Junta(Orden(Hija)), Copy(R, 1, 500)]));
  Check('L5 nada se escribe en la carpeta del ancestro ni en la del frame', (Crudo(APP + '\base\UBase.dfm') = BaseBytes) and
    (Crudo(APP + '\frames\UFr.dfm') = FRBytes) and Iguales(Nombres(APP + '\frames'), ['UFr.dfm', 'UFr.pas']),
    Junta(Nombres(APP + '\frames')));
  R := Preview(Hijamala, 'm.png');
  Check('L4 el literal de un ancestro lejano se juzga como el de un hermano (DSGN-115)',
    Abre(R, SR_DESIGNER_LITERAL_FUERA_FMT), Copy(R, 1, 400));
  R := Preview(Hija4, 'h4.png');
  Check('L14 cuatro ancestros en cuatro carpetas: el form entero (los cinco botones), sin sustituidos ni a medias',
    (J(R)['components'].Num = 5) and not (J(R)['substituted'].Algo) and not Es(R, SIN_ANCESTRO), Copy(R, 1, 700));
  R := Preview(Hijas, 's.png');
  Check('L7 sin proyecto que lo liste, a medias y lo dice (RENDER-010)', Es(R, SIN_ANCESTRO) and (J(R)['components'].Num = 0),
    Copy(R, 1, 500));
  R := Preview(Hijaf, 'f.png');
  Check('L9 un ancestro fuera de lo que la sesion lee no entra: a medias (RENDER-010), sin nombrar su boton',
    Es(R, SIN_ANCESTRO) and (J(R)['components'].Num = 0) and not R.Contains('ButtonBase'), Copy(R, 1, 500));
  R := Llama('delphi_designer', ['command', 'preview', 'path', Hijac, 'component', 'ButtonBase', 'out', Jaula + '\c.png'], 240);
  Check('L10 una copia sola en la carpeta y el original en otra: se dibuja el original',
    Iguales(Copy((J(R)['componentRect'].Txt).Split([',']), 0, 1), ['111']), Copy(R, 1, 600));
  R := Llama('delphi_designer', ['command', 'preview', 'path', Hijan, 'component', 'MarcoN1.LabelF', 'out', Jaula + '\n.png'],
    240);
  Check('L11 el frame del ancestro lo decide el uses del ancestro: el suyo, sin avisar de la copia',
    Iguales(Copy((J(R)['componentRect'].Txt).Split([',']), 0, 1), ['33']) and not Es(R, SN_RENDER_CLASE_EN_VARIOS_FMT),
    Copy(R, 1, 700));
  R := Preview(Hijar, 'r.png');
  Check('L12 un frame lejano que se contiene a si mismo: RENDER-026 con su cadena, y el resto dibujado', not Fallo(R) and
    Es(R, SR_RENDER_FRAME_CICLICO_FMT) and R.Contains('UMalF.dfm'), Copy(R, 1, 700));
  var Suspendida: TArray<string> := nil;
  var Vivos := HijosDe((Srv as TStdio).Pid, 'DelphiFormRenderVcl.exe');
  var Hilo := EnHilo(procedure
begin
  SuspendeLaSegundaVuelta(Suspendida, Vivos);
end);
  Hilo.Start;
  R := Preview(HijaSusp, 'susp.png');
  Hilo.Espera;
  Check('L13 lo que se trae hace fallar al ayudante: a medias como salio, y lo dice (DSGN-181)', (Suspendida <> nil) and
    (Suspendida[0] <> '') and not Fallo(R) and Es(R, SN_DESIGNER_LEJANO_NO_ENTRO_FMT) and R.Contains('UBienF.dfm'),
    Dice([Junta(Suspendida), Copy(R, 1, 700)]));
  // V77: insert de un frame del proyecto
  var UNForm := APP + '\forms\UOtra.dfm';
  Guarda(APP, 'forms\UOtra.pas', Unidad('UOtra', 'TFormOtra', 'TForm', USOS));
  Guarda(APP, 'forms\UOtra.dfm', '''
    object FormOtra: TFormOtra
      Left = 0
      Top = 0
      Caption = 'Otra'
      ClientHeight = 200
      ClientWidth = 400
    end

    ''');
  var PAPP := APP + '\App.dpr';
  var T := DeAnsi(Crudo(PAPP)).Replace('{FormHijaMala};', '{FormHijaMala},'#13#10'  UOtra in ''forms\UOtra.pas'' {FormOtra};');
  Escribe(PAPP, T);
  R := Llama('delphi_designer', ['command', 'insert', 'path', UNForm, 'classname', 'TFrame1'], 240);
  var Dfm := Texto(UNForm);
  var Pas := Texto(APP + '\forms\UOtra.pas');
  Check('I1 V77 insert de un frame del proyecto: inline con el nombre del IDE, su campo y su unidad en el uses',
    Dfm.Contains('inline Frame11: TFrame1') and Pas.Contains('Frame11: TFrame1;') and (Pas.Split(['type'])[0]).Contains('UFr'),
    Dice([Copy(R, 1, 500), Dfm]));
  // el juez del orden ve la unidad como queda (su uses nombra UFr) y carga el frame: sin la nota de "ultimo sin juez"
  // (dirigido de Hermes de la 1.24, punto 2: DSGN-145 con DSGN-140 en cada frame)
  Check('I1b ...y el juez del orden cargo el frame: sin DSGN-145', not Es(R, SN_DESIGNER_ULTIMO_SIN_JUEZ_FMT) and
    not Es(R, SR_DESIGNER_ORDEN_SIN_CLASE_FMT), Copy(R, 1, 700));
  R := Llama('delphi_designer', ['command', 'preview', 'path', UNForm, 'component', 'Frame11.LabelF', 'out', Jaula + '\i.png'],
    240);
  Check('I2 ...y carga: su LabelF tiene sitio, nada sustituido', (Length((J(R)['componentRect'].Txt).Split([','])) = 4) and
    not (J(R)['substituted'].Algo), Copy(R, 1, 500));
  var Antes := Crudo(UNForm);
  R := Llama('delphi_designer', ['command', 'insert', 'path', UNForm, 'classname', 'TFormBase'], 240);
  Check('I3 una clase del proyecto que no es un frame no entra (DSGN-015), nada escrito', Abre(R, SR_DESIGNER_CLASS_FMT) and
    (Crudo(UNForm) = Antes), Copy(R, 1, 300));
  R := Llama('delphi_designer', ['command', 'insert', 'path', APP + '\frames\UFr.dfm', 'classname', 'TFrame1'], 240);
  Check('I4 un frame no se mete en si mismo', Abre(R, SR_DESIGNER_INSERT_FRAME_CICLICO_FMT), Copy(R, 1, 300));
end;

initialization
  Apunta('render_lejano_124', 'ancestros y frames en otra carpeta (V120b)', TRenderLejano124);

end.
