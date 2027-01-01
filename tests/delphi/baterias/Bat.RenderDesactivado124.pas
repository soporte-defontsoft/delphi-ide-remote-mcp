unit Bat.RenderDesactivado124;

{ V124 de la 1.24: un paquete DESACTIVADO en el IDE (Install Packages sin marcar,
  clave Disabled Packages) se cargaba igual en el preview, el lint y el juez de
  escritura: el renderizador leia Known Packages sin mirar la otra lista. Medido
  contra la 1.23.1 con el TChatBubble de MakerAi.UI.bpl, desactivado aqui y en
  ningun otro paquete: se dibujaba. Ahora lo dice el servidor, que ya tenia ese
  lector, y desde V65 el ayudante no mira el registro: carga la lista que le da.

  El registro del IDE no se toca: lo desactivado aqui es de la maquina, asi que
    D1-D2 el renderizador DE VERDAD con --knownfile, y un paquete estandar del IDE
          (dclsmp370.bpl, TGauge) en vez del de esta maquina
    D3    ...y sin --bdsroot no busca el IDE en el registro: RENDER-008
    D4-D6 el sufijo de los paquetes de un estilo de plataforma, el que mide el servidor (--bplsuffix):
          sin el RENDER-032, con el medido se aplica, con otro abre ESE (F1-2 de la 1.29)
    E1    el servidor entero: PACKAGES= cuenta lo que dice el registro, leido aqui
          solo para comparar (ROJO en produccion si la maquina tiene desactivados)

  De tests\python\test_render_desactivado_124.py. }

interface

implementation

uses
  System.SysUtils, System.JSON, Bat.Ide, System.StrUtils, Bat.Arnes, Bat.Prueba, FormRender.Textos;

{$TEXTBLOCK LF}

type
  TRenderDesactivado124 = class(TPrueba)
  strict private
    BDS: string;
    FMX: string;
    Form: string;
    Render: string;
    function Guarda(const Nombre: string; const ElTexto: string): string;
    procedure Ayudante(out ASale1: Integer; out ASale2: TJson; const Extra: TArray<string>);
    function Conocidos(const Paquetes: TJson): Integer;
    procedure ConLista(out ACodigo: Integer; out ASale: TJson; const Rutas: TArray<string>);
    procedure Estilo(out ASale1: Integer; out ASale2: string; const Extra: TArray<string>);
    function LaLista(const Subclave: string): TArray<string>;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TRenderDesactivado124.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TRenderDesactivado124.Guarda(const Nombre: string; const ElTexto: string): string;
begin
  var Ruta := Jaula + '\' + Nombre;
  EscribeCrudo(Ruta, ElTexto.Replace(#10, #13#10));
  Result := Ruta;
end;

{ Lanzado como lo lanza el servidor; las lineas CLAVE=valor de su salida. }
procedure TRenderDesactivado124.Ayudante(out ASale1: Integer; out ASale2: TJson; const Extra: TArray<string>);
begin
  var P := Ejecuta([Render, '--path', Form, '--out', Base + '\o.png', '--timeout', '120000', '--bds', BDS, '--bdsroot',
    RaizInstalada] + Extra, Jaula, nil, 240);
  ASale1 := P.Codigo;
  ASale2 := Dic([]);
  for var L in Lineas(DeUtf8(P.Texto)) do
    if L.Contains('=') and not ASale2.Trae(L.Substring(0, L.IndexOf('='))) then
      ASale2 := Mas(ASale2, [L.Substring(0, L.IndexOf('=')), L.Substring(L.IndexOf('=') + 1)]);
end;

{ El total de PACKAGES=<cargados>/<conocidos> (None si no vino). }
function TRenderDesactivado124.Conocidos(const Paquetes: TJson): Integer;
begin
  var Trozos := Paquetes.Txt.Split(['/']);
  if (Length(Trozos) = 2) and SonDigitos(Trozos[1]) then
    Result := StrToInt(Trozos[1])
  else
    Result := -1;
end;

procedure TRenderDesactivado124.ConLista(out ACodigo: Integer; out ASale: TJson; const Rutas: TArray<string>);
begin
  EscribeCrudo(Jaula + '\paquetes.lst', #$00EF#$00BB#$00BF + AUtf8(string.Join(#13#10, Rutas)));
  Ayudante(ACodigo, ASale, ['--knownfile', Jaula + '\paquetes.lst']);
end;

{ El ayudante FMX con --style android, como lo lanza el servidor: su salida. }
procedure TRenderDesactivado124.Estilo(out ASale1: Integer; out ASale2: string; const Extra: TArray<string>);
begin
  var Pp := Ejecuta([ExtractFileDir(Exe) + '\DelphiFormRenderFmx.exe', '--path', FMX, '--out', Base + '\e.png', '--timeout',
    '120000', '--bds', BDS, '--style', 'android'] + Extra, Jaula);
  ASale1 := Pp.Codigo;
  ASale2 := DeUtf8(Pp.Texto);
end;

{ Los .bpl de una clave del IDE, sin tocarla; KEY_READ. }
function TRenderDesactivado124.LaLista(const Subclave: string): TArray<string>;
begin
  Result := Cada(ValoresDelIde(Subclave), function(N: string): string
    begin
      Result := ExtractFileName(N.Replace('/', '\')).ToLower;
    end);
end;

procedure TRenderDesactivado124.Mide;
var
  J: TJson;
begin
  Render := ExtractFileDir(Exe) + '\DelphiFormRenderVcl.exe';
  // la version de la instalacion activa (delphi_installs), no '37.0' a mano
  BDS := VersionDelIde;
  Guarda('UGauge.pas', '''
    unit UGauge;

    interface

    uses
      Vcl.Forms, Vcl.Samples.Gauges;

    type
      TFormGauge = class(TForm)
        Gauge1: TGauge;
      end;

    var
      FormGauge: TFormGauge;

    implementation

    {$R *.dfm}

    end.

    ''');
  Form := Guarda('UGauge.dfm', '''
    object FormGauge: TFormGauge
      Left = 0
      Top = 0
      Caption = 'G'
      ClientHeight = 200
      ClientWidth = 300
      object Gauge1: TGauge
        Left = 8
        Top = 8
        Width = 100
        Height = 100
        Progress = 40
      end
    end

    ''');
  var BIN := RaizInstalada + '\bin';
  // los dos paquetes estandar de ESTA instalacion: su nombre lleva el sufijo de sus paquetes (mc.sufijo_del_ide, del
  // compilador de su bin), no el 370 a mano
  var Estandar := Cada(['dclstd%s.bpl', 'dclsmp%s.bpl'], function(N: string): string
begin
  Result := BIN + '\' + Format(N, [SufijoDelIde]);
end);
  var C0: Integer;
  var S0: TJson;
  ConLista(C0, S0, Estandar);
  Check(Format('D1 control: con %s en la lista, el TGauge se dibuja (no sale sustituido)', [ExtractFileName(Estandar[1])]),
    (C0 = 0) and not S0['SUBSTITUTED'].Trae('TGauge') and (Conocidos(S0['PACKAGES']) = 2), Dice([C0, S0.Txt]));
  var C1: Integer;
  var S1: TJson;
  ConLista(C1, S1, Copy(Estandar, 0, 1));
  Check('D2 sin el en la lista, TGauge sale sustituido y hay un conocido menos', (C1 = 0) and
    S1['SUBSTITUTED'].Trae('TGauge') and (Conocidos(S1['PACKAGES']) = 1), Dice([C1, S1.Txt]));
  // el estilo de una plataforma es lo unico que le pide la carpeta del IDE: un recurso de sus bpl
  FMX := Guarda('UEstilo.fmx', '''
    object FormE: TFormE
      Left = 0
      Top = 0
      Caption = 'E'
      ClientHeight = 100
      ClientWidth = 100
    end

    ''');
  var Sufijo := SufijoDelIde;
  var C3: Integer;
  var Salida: string;
  Estilo(C3, Salida, ['--bplsuffix', Sufijo]);
  Check('D3 sin --bdsroot no busca el IDE en el registro: RENDER-008', Es(Salida, SR_RENDER_SIN_IDE_FMT), Copy(Salida, 1, 300));
  // F1-2 (1.29): el sufijo de sus paquetes lo MIDE el servidor (el dcc32<sufijo>.dll de su bin) y viaja en --bplsuffix; el
  // ayudante lo deducia del numero de --bds, y solo coincide desde Delphi 13 (el 12 es 23.0 y 290)
  var C4: Integer;
  var S4: string;
  Estilo(C4, S4, ['--bdsroot', RaizInstalada]);
  Check('D4 un estilo de plataforma sin --bplsuffix: RENDER-032 (no lo saca de --bds)', (C4 <> 0) and
    Es(S4, SR_RENDER_SIN_SUFIJO_FMT), Copy(S4, 1, 300));
  var C5: Integer;
  var S5: string;
  Estilo(C5, S5, ['--bdsroot', RaizInstalada, '--bplsuffix', Sufijo]);
  Check(Format('D5 control: con el sufijo medido (%s) se abre fmxdesigner%s.bpl y se aplica', [Sufijo, Sufijo]), (C5 = 0) and
    S5.Contains(Format('fmxdesigner%s.bpl', [Sufijo])), Copy(S5, 1, 400));
  var C6: Integer;
  var S6: string;
  Estilo(C6, S6, ['--bdsroot', RaizInstalada, '--bplsuffix', '999']);
  Check('D6 el paquete sale del sufijo dado, no del --bds: fmxdesigner999.bpl no abre (RENDER del BPL)', (C6 <> 0) and
    Es(S6, SR_RENDER_ESTILO_NO_ABRE_FMT) and S6.Contains('fmxdesigner999.bpl'), Copy(S6, 1, 300));
  var Quedan := LosQue(LaLista('Known Packages'), function(const N: string): Boolean
begin
  Result := not MatchStr(N, Menos(LaLista('Disabled Packages'), nil));
end);
  // (revisor de baterias de la 1.27) sin ningun conocido desactivado en el IDE de esta maquina, "menos Disabled Packages" no
  // se mide (las dos cuentas son la misma, y quitar `if not EsBplDesactivado` seguiria verde): se dice
  if Length(Quedan) = Length(LaLista('Known Packages')) then
    Writeln('NOTA: E1 no distingue aqui: ningun paquete de Known Packages esta en Disabled Packages en esta maquina');
  Arranca([], 300);
  var R := Llama('delphi_designer', ['command', 'preview', 'path', Form, 'out', Jaula + '\o.png'], 240);
  try
    J := TJson.Cargado(R);
  except
    J := TJson.De('{}');
  end;
  Check('E1 por el servidor, PACKAGES= cuenta Known Packages menos Disabled Packages',
    Conocidos(J['packages']) = Length(Quedan), Dice([J['packages'].Txt, Length(Quedan), Copy(R, 1, 300)]));
end;

initialization
  Apunta('render_desactivado_124', 'un paquete desactivado en el IDE no se carga (V124)', TRenderDesactivado124);

end.
