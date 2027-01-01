unit Bat.RenderEnlaces118;

{ Un enlace de FICHERO entre los hermanos de un form no lo lee el ayudante (EsEnlace en AncestroDeClase e
  IndexaCarpeta del renderizador): lo de detras no es de la jaula. Era MANUAL - dos symlinks DUMMY que preparaba
  David, porque esta cuenta no podia crear enlaces -; con Developer Mode os.symlink los crea (medido el 5-nov-2026)
  y la bateria fabrica su fixture (C21 del cierre de la 1.28). Sin permiso para crear un symlink, NOTA.
    normal: DUMMY-root.pas (un TFrame) y DUMMY_child.dfm son ficheros: la raiz es un frame y F.DUMMYLabel esta
    link:   los dos son enlaces a DUMMY-outside, fuera de las raices: la raiz sale form y F.DUMMYLabel no
            (DSGN-066: no hay ese componente dibujado; el frame sale sustituido)
  El frame en linea se encuentra por su UNIDAD: el fichero se llama como ella (DUMMY_child), o sale
  sustituido aun sin enlace (medido al fabricar la fixture).
  Mutante: retirar EsEnlace en AncestroDeClase e IndexaCarpeta del ayudante.

  De tests\python\test_render_enlaces_118.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TRenderEnlaces118 = class(TPrueba)
  strict private
    procedure Guarda(const Ruta: string; const ElTexto: string);
    function Preview(const Path: string; const N: string; const Kw: array of const): TJson;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TRenderEnlaces118.Ayudantes: TArray<string>;
begin
  Result := [CONVERSOR] + RENDERIZADORES;
end;

procedure TRenderEnlaces118.Guarda(const Ruta: string; const ElTexto: string);
begin
  Escribe(Ruta, Crlf(ElTexto));
end;

function TRenderEnlaces118.Preview(const Path: string; const N: string; const Kw: array of const): TJson;
begin
  var Sale := Llama('delphi_designer', Une(['command', 'preview', 'path', Jaula + '\' + Path, 'out', Jaula + '\' + N + '.png',
    'inline', 'false'], Kw));
  try
    Exit(TJson.Cargado(Sale));
  except
    Exit(TJson.De(EnJson(Obj(['error', Sale]))));
  end;
end;

procedure TRenderEnlaces118.Mide;
var
  Link: string;
  N: string;
  Saved: string;
begin
  var OUT_ := Base + '\DUMMY-outside';
  CreaCarpeta(OUT_);
  // lo de FUERA de las raices: el .pas del frame raiz y el .dfm del frame en linea
  Guarda(OUT_ + '\DUMMY-root.pas', '''
    unit DUMMY_root;
    interface
    uses Vcl.Forms;
    type
      TDUMMYRoot = class(TFrame)
      end;
    implementation
    {$R *.dfm}
    end.

    ''');
  Guarda(OUT_ + '\DUMMY_child.dfm', '''
    object DUMMYChild: TDUMMYChild
      Left = 0
      Top = 0
      Width = 200
      Height = 100
      TabOrder = 0
      object DUMMYLabel: TLabel
        Left = 8
        Top = 8
        Width = 60
        Height = 15
        Caption = 'DUMMY'
      end
    end

    ''');
  // lo de DENTRO: la raiz, el form con el frame en linea y la unidad del frame
  Guarda(Jaula + '\DUMMY-root.dfm', '''
    object DUMMYRoot: TDUMMYRoot
      Left = 0
      Top = 0
      Width = 320
      Height = 240
      TabOrder = 0
    end

    ''');
  Guarda(Jaula + '\DUMMY_child.pas', '''
    unit DUMMY_child;
    interface
    uses Vcl.Forms, Vcl.StdCtrls, Vcl.Controls, System.Classes;
    type
      TDUMMYChild = class(TFrame)
        DUMMYLabel: TLabel;
      end;
    implementation
    {$R *.dfm}
    end.

    ''');
  Guarda(Jaula + '\DUMMY_inline.dfm', '''
    object DUMMYInline: TDUMMYInline
      Left = 0
      Top = 0
      Caption = 'Inline'
      ClientHeight = 200
      ClientWidth = 300
      inline F: TDUMMYChild
        Left = 10
        Top = 10
        Width = 200
        Height = 100
        TabOrder = 0
      end
    end

    ''');
  Guarda(Jaula + '\DUMMY_inline.pas', '''
    unit DUMMY_inline;
    interface
    uses Vcl.Forms, DUMMY_child;
    type
      TDUMMYInline = class(TForm)
        F: TDUMMYChild;
      end;
    implementation
    {$R *.dfm}
    end.

    ''');
  var Names: TArray<string> := ['DUMMY-root.pas', 'DUMMY_child.dfm'];
  try
    for N in Names do
      Exige(Symlink(Jaula + '\' + N, OUT_ + '\' + N), 'el enlace simbolico');
  except
    on E: Exception do
      NoMide(Format('esta cuenta no puede crear un symlink de fichero (%s)', [E.Message]));
  end;
  Arranca([], 110);
  try
    for var Mode in ['normal', 'link'] do
    begin
      for N in Names do
      begin
        Link := Jaula + '\' + N;
        Saved := Link + '.saved';
        if Mode = 'normal' then
        begin
          TFile.Move(Link, Saved);
          CopiaFichero(OUT_ + '\' + N, Link);
        end
        else
        begin
          Borra(Link);
          TFile.Move(Saved, Link);
        end;
      end;
      var R := Preview('DUMMY-root.dfm', 'root-' + Mode, []);
      var D := Preview('DUMMY_inline.dfm', 'child-' + Mode, ['component', 'F.DUMMYLabel']);
      Check(Mode + ' PAS aporta frame solo sin enlace', R['root']['kind'].Txt = IfThen((Mode = 'normal'), 'frame', 'form'),
        R.Txt);
      // (revisor de baterias, 18-oct-2026) un preview que FALLA tampoco trae componentRect: en modo link pasaba con cualquier
      // error
      if Mode = 'normal' then
        Check('normal DFM aporta componente sin enlace (el preview sale con su rectangulo)', not D.Trae('error') and
          D['componentRect'].Algo, D.Txt)
      else
        Check('link DFM con enlace no aporta el componente: DSGN-066, sin rectangulo',
          Es(D['error'].Txt, SR_DESIGNER_PREVIEW_SIN_COMPONENTE_FMT) and not (D['componentRect'].Algo), D.Txt);
    end;
    Check('servidor vivo', not Fallo(Llama('delphi_list', ['root', Jaula])));
  finally
    Cierra(Srv);
    for N in Names do
    begin
      Link := Jaula + '\' + N;
      Saved := Link + '.saved';
      if EstaElNombre(Saved) then
      begin
        if EstaElNombre(Link) then
          Borra(Link);
        TFile.Move(Saved, Link);
      end;
    end;
    Recoge;
  end;
  Check('copia del exe borrada', not Existe(Base));
end;

initialization
  Apunta('render_enlaces_118', 'render enlaces 118', TRenderEnlaces118);

end.
