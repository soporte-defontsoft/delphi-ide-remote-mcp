unit Bat.RenderLeido1182;

{ B5 rev6 de la 1.18.2 ("DSGN-144 solo compara el .dfm: un .pas o ancestro que
  cambie mientras juzga"): el juez del orden corre SIN el cerrojo y carga el form
  con sus ancestros y frames de la carpeta; antes de escribir lo juzgado, el
  servidor solo volvia a mirar el form y su unidad. Un ancestro que otro escritor
  cambiara mientras tanto dejaba escribir un orden juzgado con el ancestro viejo.
  Ahora el renderizador dice que leyo (READ=<sha256>|<ruta>, FormRenderProtocolo.inc)
  y el servidor lo vuelve a mirar con el cerrojo (CambioEnLoLeido).

  La carrera no se puede provocar desde fuera de forma fiable (el ayudante lee el
  ancestro y acaba en milisegundos): la comparacion la miden las unitarias
  (LspTests.FormRender: el lector de READ=, CambioEnLoLeido con el fichero igual,
  cambiado y borrado). Aqui, el renderizador DE VERDAD, lanzado como lo lanza el
  juez (--writeback on, con la propuesta entre sus hermanos: lo copia todo a la
  carpeta de la llamada), y el servidor entero de control:

    L1 READ= del ancestro (UBase.dfm) con el sha256 de sus bytes (ROJO en
       produccion: no habia READ=)
    L2 ...y del frame del ancestro (UMarco.dfm) y del .pas que decide la cadena
       (UHija.pas), con sus sha256
    L3 la propuesta (lo PEDIDO) no se anota: el form de verdad lo compara el
       servidor por sus bytes
    L4 control: el juez contesto (WRITTEN=) sin form a medias (sin PARTIAL=)
    E1 control por el servidor: ordenar en esa form heredada se escribe (lo leido
       sigue igual: ningun DSGN-144 de mas)

  De tests\python\test_render_leido_1182.py. }

interface

implementation

uses
  System.SysUtils, System.JSON, Bat.Ide, Bat.Arnes, Bat.Prueba;

{$TEXTBLOCK LF}

type
  TRenderLeido1182 = class(TPrueba)
  strict private
    Leidos: TJSONObject;
    function Guarda(const Nombre: string; const ElTexto: string): string;
    function Sha(const Ruta: string): string;
    function Leido(const Ruta: string): string;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TRenderLeido1182.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TRenderLeido1182.Guarda(const Nombre: string; const ElTexto: string): string;
begin
  var Ruta := Jaula + '\' + Nombre;
  EscribeCrudo(Ruta, ElTexto.Replace(#10, #13#10));
  Result := Ruta;
end;

function TRenderLeido1182.Sha(const Ruta: string): string;
begin
  Result := HuellaDe(Ruta).ToLower;
end;

function TRenderLeido1182.Leido(const Ruta: string): string;
begin
  Result := TJson.De(Leidos.ToJSON)[Ruta.ToLower].Txt;
end;

procedure TRenderLeido1182.Mide;
var
  J: TJson;
begin
  // el juez es el renderizador
  var Render := ExtractFileDir(Exe) + '\DelphiFormRenderVcl.exe';
  Guarda('UMarco.pas', '''
    unit UMarco;

    interface

    uses
      Vcl.Forms, Vcl.StdCtrls;

    type
      TMarco = class(TFrame)
        Button1: TButton;
      end;

    implementation

    {$R *.dfm}

    end.

    ''');
  var Marco := Guarda('UMarco.dfm', '''
    object Marco: TMarco
      Left = 0
      Top = 0
      Width = 200
      Height = 60
      TabOrder = 0
      object Button1: TButton
        Left = 4
        Top = 4
        Width = 75
        Height = 25
        Caption = 'B'
        TabOrder = 0
      end
    end

    ''');
  Guarda('UBase.pas', '''
    unit UBase;

    interface

    uses
      Vcl.Forms, Vcl.StdCtrls, UMarco;

    type
      TFormBase = class(TForm)
        Label1: TLabel;
        Marco1: TMarco;
      end;

    implementation

    {$R *.dfm}

    end.

    ''');
  var Ancestro := Guarda('UBase.dfm', '''
    object FormBase: TFormBase
      Left = 0
      Top = 0
      Caption = 'Base'
      ClientHeight = 200
      ClientWidth = 300
      object Label1: TLabel
        Left = 8
        Top = 8
        Width = 24
        Height = 15
        Caption = 'Base'
      end
      inline Marco1: TMarco
        Left = 8
        Top = 40
        Width = 200
        Height = 60
        TabOrder = 0
      end
    end

    ''');
  var HijaPAS := Guarda('UHija.pas', '''
    unit UHija;

    interface

    uses
      Vcl.Forms, Vcl.StdCtrls, UBase;

    type
      TFormHija = class(TFormBase)
        Button2: TButton;
        Button3: TButton;
      end;

    var
      FormHija: TFormHija;

    implementation

    {$R *.dfm}

    end.

    ''');
  var Hija := Guarda('UHija.dfm', '''
    inherited FormHija: TFormHija
      Caption = 'Hija'
      object Button2: TButton
        Left = 8
        Top = 120
        Width = 75
        Height = 25
        Caption = 'Dos'
        TabOrder = 1
      end
      object Button3: TButton
        Left = 100
        Top = 120
        Width = 75
        Height = 25
        Caption = 'Tres'
        TabOrder = 2
      end
    end

    ''');
  // el renderizador, como lo lanza ComoLoEscribeElIde (Lsp.FormRender.ComponeOrdenDeRender)
  var P := Ejecuta([Render, '--path', Hija, '--writeback', 'on', '--timeout', '60000', '--bds', VersionDelIde, '--bdsroot',
    RaizInstalada], Jaula);
  var Salida := DeUtf8(P.Texto).Replace(#13, '').Split([#10]);
  Leidos := TJSONObject.Create;
  for var Linea in Salida do
  begin
    if Linea.StartsWith('READ=') then
    begin
      var Raya := Linea.IndexOf('|');
      var Huella := Copy(Linea, 6, Raya - 5);
      var Ruta := Linea.Substring(Raya + 1);
      Anade(Leidos, [Ruta.ToLower, Huella.ToLower]);
    end;
  end;
  Check('L1 READ= del ancestro UBase.dfm con el sha256 de sus bytes', Leido(Ancestro) = Sha(Ancestro),
    Dice([Leidos.ToJSON, P.Codigo]));
  Check('L2 ...y del frame del ancestro (UMarco.dfm) y del .pas que decide la cadena (UHija.pas)',
    (Leido(Marco) = Sha(Marco)) and (Leido(HijaPAS) = Sha(HijaPAS)), Leidos.ToJSON);
  Check('L3 la propuesta (lo pedido) no se anota', Leido(Hija) = '', Leidos.ToJSON);
  Check('L4 control: el juez contesto (WRITTEN=) sin form a medias (sin PARTIAL=)', (P.Codigo = 0) and
    Alguno(Salida, function(const XLeido: string): Boolean
begin
  Result := XLeido.StartsWith('WRITTEN=');
end) and not Alguno(Salida, function(const XLeido: string): Boolean
begin
  Result := XLeido.StartsWith('PARTIAL=');
end), Dice([P.Codigo, Junta(Copy(Salida, 0, 20))]));
  // U1: sin argumentos, la linea de uso con el nombre del programa en cada forma (salia "%s --path ..." y "(No argument for
  // format ...)": el texto tiene dos %s y TextoDeUso pasaba uno; medido el 20-oct-2026). Rojo contra la 1.21.0. Cinco formas:
  // pintar, el juez que escribe, el conversor (V71), la pregunta de la caja y las cajas de layout (V65, V74)
  var U := Ejecuta([Render], Jaula);
  var Uso := DeUtf8(U.Texto);
  Check('U1 sin argumentos: la linea de uso nombra el programa en cada forma, sin %s ni "No argument"', (U.Codigo = 2) and
    (Veces('DelphiFormRenderVcl.exe --', Uso) = 5) and not Uso.Contains('%s') and not Uso.Contains('No argument'),
    Dice([U.Codigo, Copy(Uso, 1, 300)]));
  Arranca([], 300);
  var R := Llama('delphi_designer', ['command', 'set', 'path', Hija, 'component', 'Button3', 'before', 'Button2'], 240);
  try
    J := TJson.Cargado(R);
  except
    J := TJson.De('{}');
  end;
  var ElTexto := Texto(Hija);
  Check('E1 control por el servidor: Button3 delante de Button2 en la heredada se escribe (sin DSGN-144)',
    (J['ordered'].Txt = 'Button3') and (ElTexto.IndexOf('object Button3') < ElTexto.IndexOf('object Button2')),
    Copy(R, 1, 400));
end;

initialization
  Apunta('render_leido_1182', 'lo que leyo el juez del orden 1182 (B5)', TRenderLeido1182);

end.
