unit Bat.JuezVivo132;

{ 1.32.0: el juez vivo de las ediciones (P3 del cierre) y el AV de una referencia a un sustituto.

  P3: un juicio de edicion (set, insert, delete...) lanzaba un ayudante por juicio; en un form FMX de 180 KB
  tardaba 2,9 s y el form, 0,7. Ahora el ayudante corre con --serve: prepara el proceso UNA vez y atiende una
  peticion por linea de su entrada (un array JSON con los argumentos de siempre), cada respuesta acabada en
  END=<codigo>; el servidor guarda hasta cuatro vivos y reusa el libre de su caja y su clase (virgen o con
  paquetes).

  El AV (medido el 7-dic-2026 en dos fichas FMX de campo): un componente de una clase sin registrar se lee como un
  sustituto (un rectangulo, un panel), y la RTL le asigna a la propiedad que lo nombra sin mirar su clase
  (System.Classes, TPropFixup.ResolveReference: SetOrdProp). El DataSet de un TDataSource con el sustituto
  ejecutaba basura: el form no se dibujaba ni se editaba, y cada juez vivo de esos forms se reciclaba. Ahora una
  referencia a un sustituto se queda en nil, como en el IDE (que no crea el componente: Ignore), y se dice como no
  aplicada (UNAPPLIED=), que el servidor conserva del fichero.

    P0 el ayudante con --serve: una peticion, una linea que no es una peticion (END=2) y EOF (sale con 0)
       (ROJO contra la 1.31: no conoce --serve)
    A1 FMX: preview de un form cuyo TDataSource nombra a un componente de una clase sin registrar: se dibuja
       (ROJO contra la 1.31: AV del ayudante, DSGN-061)
    A2 FMX (guarda, regla 7: la 1.31 ya lo hacia) set en esa fuente de datos: se escribe y su DataSet se queda
    A3 VCL: lo mismo (preview; ROJO contra la 1.31 tambien: AV), A4 VCL: lo mismo (set, guarda)
    J1 dos set seguidos en el mismo form: UN ayudante vivo, el mismo (ROJO contra la 1.31: ninguno vive)
    J2 el juez vivo muere estando libre (lo matamos, por su pid medido): el siguiente set se escribe con uno nuevo
    J3 el registro: los juicios del form van al juez vivo, con la peticion contada, y todos con codigo 0
    L1 (P1 de la 1.32.0) un insert en un form con su frame en OTRA carpeta del proyecto cuesta UN render mas que el
       mismo insert en un form sin frame (solo el primer juicio de la llamada lo busca); costaba el doble: cada juicio
       corria un ayudante sin el frame y otro con el (medido el 7-dic-2026: 24 vueltas en un insert de 4 items). Y con
       el frame AL LADO, lo mismo desde la 1.35 (D4: los forms de su carpeta van a demanda, como los de otra)

  No se mide aqui (y se dice): RECYCLE= (una excepcion del procesador; el AV que lo daba es el que arregla A1), el
  plazo de un juez vivo, el vigia de los ociosos (5 min) y dos juicios a la vez.

  De tests\python\test_juez_vivo_132.py. }

interface

implementation

uses
  System.SysUtils, Bat.Maquina, System.JSON, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba;

{$TEXTBLOCK LF}

const
  CLASE_QUE_NO_EXISTE = 'TDatasetQueNoExiste';

type
  TJuezVivo132 = class(TPrueba)
  strict private
    procedure Guarda(const Ruta: string; const ElTexto: string; Bom: Boolean = False);
    function Proyecto(const Raiz: string; const Forms: string; const Frames: string): string;
    function RendersDe(const Nombre: string): Integer;
    function Bloque(const Fichero: string; const Nombre: string): TArray<string>;
    function Respuesta(ACharla: TCharla): TArray<string>;
    function Jueces: TArray<Integer>;
    function D(const Kw: array of const): string;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TJuezVivo132.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

procedure TJuezVivo132.Guarda(const Ruta: string; const ElTexto: string; Bom: Boolean = False);
begin
  EscribeCrudo(Ruta, (if Bom then #$00EF#$00BB#$00BF else '') + AUtf8(Crlf(ElTexto)));
end;

function TJuezVivo132.Proyecto(const Raiz: string; const Forms: string; const Frames: string): string;
begin
  CreaCarpeta(Raiz + '\' + Forms);
  CreaCarpeta(Raiz + '\' + Frames);
  var Uf: string;
  if Forms <> '' then
    Uf := Forms + '\UHija.pas'
  else
    Uf := 'UHija.pas';
  var Um: string;
  if Frames <> '' then
    Um := Frames + '\UMarcoL.pas'
  else
    Um := 'UMarcoL.pas';
  Guarda(Raiz + '\App.dpr', Format('program App;'#10#10'uses'#10'  Vcl.Forms,'#10'  UHija in ''%s'' {FormHija},'#10'  ' +
      'UMarcoL in ''%s'' {MarcoL: TFrame};'#10#10'{$R *.res}'#10#10'begin'#10'  Application.Initialize;'#10'  ' +
      'Application.CreateForm(TFormHija, FormHija);'#10'  Application.Run;'#10'end.'#10, [Uf, Um]));
  Guarda(Raiz + '\' + Frames + '\UMarcoL.pas', '''
    unit UMarcoL;

    interface

    uses
      System.Classes, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls;

    type
      TMarcoL = class(TFrame)
        BotonM: TButton;
      end;

    implementation

    {$R *.dfm}

    end.

    ''');
  Guarda(Raiz + '\' + Frames + '\UMarcoL.dfm', '''
    object MarcoL: TMarcoL
      Left = 0
      Top = 0
      Width = 200
      Height = 60
      TabOrder = 0
      object BotonM: TButton
        Left = 8
        Top = 8
        Width = 75
        Height = 25
        Caption = 'M'
        TabOrder = 0
      end
    end

    ''');
  Guarda(Raiz + '\' + Forms + '\UHija.pas', '''
    unit UHija;

    interface

    uses
      System.Classes, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, UMarcoL;

    type
      TFormHija = class(TForm)
        MarcoL1: TMarcoL;
        Boton: TButton;
      end;

    var
      FormHija: TFormHija;

    implementation

    {$R *.dfm}

    end.

    ''');
  var Dfm := Raiz + '\' + Forms + '\UHija.dfm';
  Guarda(Dfm, '''
    object FormHija: TFormHija
      Left = 0
      Top = 0
      Caption = 'Hija'
      ClientHeight = 200
      ClientWidth = 400
      TextHeight = 15
      inline MarcoL1: TMarcoL
        Left = 0
        Top = 0
        Width = 200
        Height = 60
        TabOrder = 0
      end
      object Boton: TButton
        Left = 10
        Top = 100
        Width = 75
        Height = 25
        Caption = 'Uno'
        TabOrder = 1
      end
    end

    ''');
  Result := Dfm;
end;

{ Las lineas de render del registro del servidor de esta bateria que nombran ese form, cuando el registro ya no crece (mc.pasadas_del_ayudante): con un sleep fijo, una linea tardia caia en la cuenta de al lado. }
function TJuezVivo132.RendersDe(const Nombre: string): Integer;
begin
  PasadasDelAyudante(Base + '\srv');
  var N := 0;
  for var Ruta in Debajo(Base + '\srv\logs') do
  begin
    if ExtractFileName(Ruta).ToLower.EndsWith('.log') then
      Inc(N, Length(LosQue(Lineas(TalCual(Ruta)), function(const L: string): Boolean
begin
  Result := L.Contains('Renderer ') and L.Contains(Format(' on %s:', [Nombre]));
end)));
  end;
  Result := N;
end;

function TJuezVivo132.Bloque(const Fichero: string; const Nombre: string): TArray<string>;
begin
  var LasLineas := Lineas(TalCual(Fichero));
  for var I := 0 to High(LasLineas) do
  begin
    var L := LasLineas[I];
    if L.Trim.StartsWith('object ' + Nombre + ':') then
    begin
      var Sangria_ := Length(L) - Length(L.TrimLeft);
      var Res: TArray<string> := [L.Trim];
      for var M in Copy(LasLineas, I + 1, MaxInt) do
      begin
        Res := Res + [M.Trim];
        if (M.Trim = 'end') and (Length(M) - Length(M.TrimLeft) = Sangria_) then
          Break;
      end;
      Exit(Res);
    end;
  end;
  Result := nil;
end;

function TJuezVivo132.Respuesta(ACharla: TCharla): TArray<string>;
var
  L: string;
begin
  Result := nil;
  while ACharla.Linea(L) do
  begin
    Result := Result + [L];
    if L.StartsWith('END=') then
      Break;
  end;
end;

{ Los ayudantes FMX vivos de este servidor. }
function TJuezVivo132.Jueces: TArray<Integer>;
begin
  Result := HijosDe((Srv as TStdio).Pid, 'DelphiFormRenderFmx.exe');
end;

function TJuezVivo132.D(const Kw: array of const): string;
begin
  Result := Llama('delphi_designer', Kw, 300);
end;

procedure TJuezVivo132.Mide;
var
  Etiqueta_: string;
  Form: string;
  R: string;
begin
  var FMX := Jaula + '\fmx';
  var VCL := Jaula + '\vcl';
  var SRV_ := Jaula + '\serve';
  for var C in [FMX, VCL, SRV_] do
    CreaCarpeta(C);
  // un form con un boton, un componente de una clase que ningun paquete registra y una fuente de datos que lo nombra
  Guarda(FMX + '\UAvF.fmx', Format('object FormAvF: TFormAvF'#10'  Left = 0'#10'  Top = 0'#10'  Caption = ''AvF'''#10'  ' +
      'ClientHeight = 200'#10'  ClientWidth = 300'#10'  FormFactor.Width = 320'#10'  FormFactor.Height = 480'#10'  ' +
      'FormFactor.Devices = [Desktop]'#10'  DesignerMasterStyle = 0'#10'  object Boton: TButton'#10'    Position.X = ' +
      '10.000000000000000000'#10'    Position.Y = 10.000000000000000000'#10'    TabOrder = 0'#10'    Text = ' +
      '''Uno'''#10'    TextSettings.Trimming = None'#10'  end'#10'  object Datos: %s'#10'    Left = 40'#10'    Top = ' +
      '80'#10'  end'#10'  object Fuente: TDataSource'#10'    DataSet = Datos'#10'    Left = 120'#10'    Top = 80'#10'  ' +
      'end'#10'end'#10, [CLASE_QUE_NO_EXISTE]));
  Guarda(FMX + '\UAvF.pas', '''
    unit UAvF;

    interface

    uses
      System.Classes, FMX.Types, FMX.Controls, FMX.Forms, FMX.StdCtrls,
      FMX.Controls.Presentation, Data.DB;

    type
      TFormAvF = class(TForm)
        Boton: TButton;
        Fuente: TDataSource;
      end;

    var
      FormAvF: TFormAvF;

    implementation

    {$R *.fmx}

    end.

    ''', True);
  Guarda(VCL + '\UAvV.dfm', Format('object FormAvV: TFormAvV'#10'  Left = 0'#10'  Top = 0'#10'  Caption = ''AvV'''#10'  ' +
      'ClientHeight = 200'#10'  ClientWidth = 300'#10'  TextHeight = 15'#10'  object Boton: TButton'#10'    Left = ' +
      '10'#10'    Top = 10'#10'    Width = 75'#10'    Height = 25'#10'    Caption = ''Uno'''#10'    TabOrder = 0'#10'  ' +
      'end'#10'  object Datos: %s'#10'    Left = 40'#10'    Top = 80'#10'  end'#10'  object Fuente: TDataSource'#10'    ' +
      'DataSet = Datos'#10'    Left = 120'#10'    Top = 80'#10'  end'#10'end'#10, [CLASE_QUE_NO_EXISTE]));
  Guarda(VCL + '\UAvV.pas', '''
    unit UAvV;

    interface

    uses
      System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Data.DB;

    type
      TFormAvV = class(TForm)
        Boton: TButton;
        Fuente: TDataSource;
      end;

    var
      FormAvV: TFormAvV;

    implementation

    {$R *.dfm}

    end.

    ''', True);
  // el del protocolo: un form VCL sin nada que no sea estandar
  var Sdfm := SRV_ + '\UServe.dfm';
  Guarda(Sdfm, '''
    object FormServe: TFormServe
      Left = 0
      Top = 0
      Caption = 'Serve'
      ClientHeight = 200
      ClientWidth = 300
      TextHeight = 15
      object Button1: TButton
        Left = 10
        Top = 10
        Width = 75
        Height = 25
        Caption = 'Uno'
        TabOrder = 0
      end
    end

    ''');
  Guarda(SRV_ + '\UServe.pas', '''
    unit UServe;

    interface

    uses
      Vcl.Forms, Vcl.StdCtrls;

    type
      TFormServe = class(TForm)
        Button1: TButton;
      end;

    implementation

    {$R *.dfm}

    end.

    ''');
  var Favf := FMX + '\UAvF.fmx';
  var Favv := VCL + '\UAvV.dfm';
  // L1: el mismo proyecto dos veces, con el frame en otra carpeta (lej) y al lado del form (cerca)
  var HijaLEJ := Proyecto(Jaula + '\lej', 'forms', 'frames');
  var HijaCerca := Proyecto(Jaula + '\cerca', '', '');
  // ...y la base: el mismo form sin frame, solo en su carpeta (lo que cuestan los juicios del insert sin buscar nada)
  CreaCarpeta(Jaula + '\solo');
  Guarda(Jaula + '\solo\UHija.pas', '''
    unit UHija;

    interface

    uses
      System.Classes, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls;

    type
      TFormHija = class(TForm)
        Boton: TButton;
      end;

    var
      FormHija: TFormHija;

    implementation

    {$R *.dfm}

    end.

    ''');
  var HijaSola := Jaula + '\solo\UHija.dfm';
  Guarda(HijaSola, '''
    object FormHija: TFormHija
      Left = 0
      Top = 0
      Caption = 'Hija'
      ClientHeight = 200
      ClientWidth = 400
      TextHeight = 15
      object Boton: TButton
        Left = 10
        Top = 100
        Width = 75
        Height = 25
        Caption = 'Uno'
        TabOrder = 0
      end
    end

    ''');
  // P0: el protocolo del ayudante, a mano Fuera del contenedor y sin el servidor: solo el protocolo (el servidor lo usa dentro
  // de su contenedor)
  var Ayudante := ExtractFileDir(Exe) + '\DelphiFormRenderVcl.exe';
  var P := TCharla.Create('"' + Ayudante + '" --serve');
  var R1: TArray<string> := nil;
  var R2: TArray<string> := nil;
  var Rc := -1;
  try
    try
      // un ayudante que no conoce --serve sale al leer sus argumentos: escribirle es un tubo roto, un rojo de P0 y no una
      // bateria caida
      P.Di(EnJson(Lista(['--path', SDFM, '--writeback', 'on', '--timeout', '60000'])) + #10);
      R1 := Respuesta(P);
      P.Di('esto no es una peticion'#10);
      R2 := Respuesta(P);
      P.Calla;
      Rc := P.Espera(60);
    except
      on E: EOSError do
        R2 := R2 + ['<<' + E.Message + '>>'];
    end;
  finally
    P.Free;
  end;
  Check('P0 el ayudante con --serve: una peticion acaba en END=0 con el form escrito, una linea que no es una peticion ' +
      'en END=2, y sin entrada sale con 0 (ROJO contra la 1.31: no conoce --serve)',
    Iguales(Copy(R1, Length(R1) - 1, 1), ['END=0']) and Alguno(R1, function(const L: string): Boolean
begin
  Result := L.StartsWith('WRITTEN=') and L.Contains('Button1');
end) and Iguales(Copy(R2, Length(R2) - 1, 1), ['END=2']) and (Rc = 0),
  Dice([Junta(Copy(R1, Length(R1) - 5, 5)), Length(R2), Junta(R2), Rc]));
  Arranca([], 300);
  for var Fw in ['vcl', 'fmx'] do
  begin
    var RLeido := EsperaTabla(Srv, Fw);
    Check(Format('fixture: tabla del disenador %s lista', [Fw]), TablaLista(RLeido), Copy(RLeido, 1, 200));
  end;
  // A: la referencia a un sustituto
  var Filas1: TArray<TArray<string>> := [
    ['FMX', Favf, '.png'],
    ['VCL', Favv, '.png']];
  for var Fila in Filas1 do
  begin
    Etiqueta_ := Fila[0];
    Form := Fila[1];
    var Ext := Fila[2];
    R := D(['command', 'preview', 'path', Form, 'out', Form.Substring(0, Length(Form) - 4) + Ext]);
    var J := TJson.De(R);
    Check(Format('fixture %s: el unico sustituido es %s (la fuente de datos es la de verdad: sin ella no hay AV que medir)',
      [Etiqueta_, CLASE_QUE_NO_EXISTE]), Iguales(J['substituted'].Textos, [CLASE_QUE_NO_EXISTE]), Copy(R, 1, 400));
    var Png := Form.Substring(0, Length(Form) - 4) + Ext;
    Check(Format('%s %s preview de un form cuyo TDataSource nombra a un componente de una clase sin registrar: se ' +
        'dibuja, el png en out= (ROJO contra la 1.31: AV del ayudante, DSGN-061)',
      [IfThen((Etiqueta_ = 'FMX'), 'A1', 'A3'), Etiqueta_]), not Fallo(R) and TFile.Exists(Png) and (Length(Crudo(Png)) > 0),
      Copy(R, 1, 400));
    R := D(['command', 'set', 'path', Form, 'component', 'Fuente', 'prop', 'Enabled', 'value', 'False']);
    var Blo := Bloque(Form, 'Fuente');
    Check(Format('%s %s (guarda) set en esa fuente de datos: se escribe y su DataSet = Datos se queda (el ayudante no ' +
        'la aplica y el servidor la conserva)', [IfThen((Etiqueta_ = 'FMX'), 'A2', 'A4'), Etiqueta_]), not Fallo(R) and
      MatchStr('Enabled = False', Blo) and MatchStr('DataSet = Datos', Blo), Dice([Copy(R, 1, 400), Junta(Blo)]));
  end;
  // J: el juez vivo
  var Vivos := Jueces;
  R := D(['command', 'set', 'path', Favf, 'component', 'Fuente', 'prop', 'Enabled', 'value', 'True']);
  var Vivos2 := Jueces;
  Check('J1 dos set seguidos en el mismo form FMX: un solo ayudante vivo, el mismo (ROJO contra la 1.31: ninguno sigue ' +
      'vivo tras su juicio)', not Fallo(R) and (Length(Vivos) = 1) and (Pids(Vivos2) = Pids(Vivos)),
    Dice([Pids(Vivos), Pids(Vivos2), Copy(R, 1, 300)]));
  // J2: muere estando libre. Su pid, medido (hijo de NUESTRO servidor); el hilo principal antes, para sus atomos
  if Length(Vivos2) = 1 then
  begin
    MataAlHijo(Vivos2[0]);
    R := D(['command', 'set', 'path', Favf, 'component', 'Fuente', 'prop', 'Enabled', 'value', 'False']);
    var Nuevo := Jueces;
    Check('J2 el juez vivo muere estando libre: el siguiente set se escribe, con otro juez vivo', not Fallo(R) and
      MatchStr('Enabled = False', Bloque(Favf, 'Fuente')) and (Length(Nuevo) = 1) and (Pids(Nuevo) <> Pids(Vivos2)),
      Dice([Pids(Vivos2), Pids(Nuevo), Copy(R, 1, 300)]));
  end
  else
    Check('J2 el juez vivo muere estando libre (sin un juez vivo que matar: J1 rojo)', False, Pids(Vivos2));
  // L1: lo que el form trajo de lejos cada uno su preview antes (la caja de paquetes hecha, y lo que el lector busca de cada
  // uno visto)
  for var F in [HijaSola, HijaCerca, HijaLEJ] do
    D(['command', 'preview', 'path', F, 'out', F.Substring(0, Length(F) - 4) + '.png']);
  var Cuantos: TArray<Integer> := nil;
  var SeNegaron := '';
  // un insert: varios juicios en la misma llamada (el del orden, el de propiedades...)
  var Filas2: TArray<TArray<string>> := [
    ['solo', HijaSola],
    ['cerca', HijaCerca],
    ['lej', HijaLEJ]];
  for var Fila in Filas2 do
  begin
    Etiqueta_ := Fila[0];
    Form := Fila[1];
    var Antes := RendersDe('UHija.dfm');
    R := D(['command', 'insert', 'path', Form, 'classname', 'TButton', 'component', 'Nuevo']);
    Cuantos := Cuantos + [RendersDe('UHija.dfm') - Antes];
    if Fallo(R) then
      SeNegaron := SeNegaron + Etiqueta_ + ': ' + Copy(R, 1, 200) + ' | ';
  end;
  Check('L1 un insert en un form con su frame en otra carpeta, o al lado (D4 de la 1.35), cuesta UN render mas que en ' +
      'uno sin frame (solo el primer juicio de la llamada lo busca; ROJO contra la candidata del 7-dic: el doble)',
    (SeNegaron = '') and (Cuantos[0] > 1) and (Cuantos[2] = Cuantos[0] + 1) and (Cuantos[1] = Cuantos[0] + 1),
    'solo, cerca, lej: ' + Pids(Cuantos) + ' | ' + SeNegaron);
  // J3: el registro del servidor, ya cerrado
  Cierra(Srv);
  var Log: string := '';
  for var Ruta2 in Debajo(Base + '\srv\logs') do
  begin
    if ExtractFileName(Ruta2).ToLower.EndsWith('.log') then
      Log := Log + TalCual(Ruta2);
  end;
  var Vivas := LosQue(Lineas(Log), function(const L: string): Boolean
begin
  Result := L.Contains('(live) on UAvF.fmx');
end);
  Check('J3 el registro: los juicios del form FMX van al juez vivo con la peticion contada (alguno con request 2 o mas) ' +
      'y todos con codigo 0 (antes del arreglo del sustituto, codigo 1 y un juez nuevo por juicio)', (Vivas <> nil) and
    Alguno(Vivas, function(const L: string): Boolean
begin
  Result := not L.Contains(', request 1.');
end) and Todos(Vivas, function(const L: string): Boolean
begin
  Result := L.Contains(', code 0,');
end), Junta(Copy(Vivas, Length(Vivas) - 6, 6)));
end;

initialization
  Apunta('juez_vivo_132', '1.32.0: el juez vivo de las ediciones y una referencia a un sustituto', TJuezVivo132);

end.
