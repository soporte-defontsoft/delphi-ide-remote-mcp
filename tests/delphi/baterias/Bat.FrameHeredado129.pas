unit Bat.FrameHeredado129;

{ 1.29 (A2+A18): un frame puesto en linea en un form ANCESTRO. En la heredada, el IDE lo escribe inherited
  (inherited Frame11: TFrame1 con inherited Edit1 dentro: TWriter, medido el 7-nov-2026), y el disenador solo
  reconocia un frame por la palabra 'inline': Frame11.Edit1 daba DSGN-078 con su bloque ahi (A2), y sin bloque
  get/set de Frame11 o de Frame11.Edit1 tambien (A18: HeredadoSegunElIde se salia ante un frame). Ahora cuales de
  sus inherited son frames lo dice el lector del IDE (el form entero que escribe lleva inline) y lo pregunta UN
  predicado (TStyleObj.EsFrameIncrustado).

    FormMain: inline Frame11 (su Edit1 sin tocar) y un Button1
    FormB hereda: inherited Frame11 > inherited Edit1 (Text = 'Hola')
    FormC hereda: sin ningun bloque

    H1 FormB get Frame11.Edit1: su bloque. ROJO contra 37e32724
    H2 FormB get Edit1 a secas: no es del form (lo de dentro de un frame va por su ruta), como en FormMain. ROJO
    H3 FormB set Frame11.Edit1 Text: en su bloque. ROJO
    H4 FormC get Frame11: llega del ancestro (DSGN-172). ROJO
    H5 FormC get Frame11.Edit1: llega de su frame (DSGN-172). ROJO
    H6 FormC set Frame11.Edit1 Text: escribe inherited Frame11 > inherited Edit1 con el Text (DSGN-171). ROJO
    H7 ...y el lector del IDE carga lo escrito (lint limpio)
    H8 control: en FormMain get y set de Frame11.Edit1, como antes
    H9 control: FormC get Button1, un heredado normal (DSGN-172), como antes

  De tests\python\test_frame_heredado_129.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  USES_VCL = '  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Variants,'#10'  System.Classes, Vcl.Graphics, ' +
      'Vcl.Controls, Vcl.Forms, Vcl.Dialogs';

type
  TFrameHeredado129 = class(TPrueba)
  strict private
    P: string;
    procedure Guarda(const Nombre: string; const ElTexto: string);
    procedure Unidad(const Nombre: string; const Clase: string; const Ancestro: string; const Campos: string; const Usos: string = '');
    function D(const Args: array of const): string;
    function LasLineas(const F: string): TArray<string>;
    function Dentro(const F: string; const Seguidas: TArray<string>): Boolean;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TFrameHeredado129.Ayudantes: TArray<string>;
begin
  Result := [CONVERSOR] + RENDERIZADORES;
end;

procedure TFrameHeredado129.Guarda(const Nombre: string; const ElTexto: string);
begin
  // como los guarda el IDE: UTF-8 con BOM y CRLF
  EscribeCrudo(P + '\' + Nombre, #$EF#$BB#$BF + AUtf8(Crlf(ElTexto)));
end;

procedure TFrameHeredado129.Unidad(const Nombre: string; const Clase: string; const Ancestro: string; const Campos: string; const Usos: string = '');
begin
  Guarda(Nombre + '.pas', Format('unit %s;'#10#10'interface'#10#10'uses'#10'%s%s;'#10#10'type'#10'  %s = ' +
      'class(%s)'#10'%s  private'#10'  public'#10'  end;'#10#10'var'#10'  %s: %s;'#10#10'implementation'#10#10'{$R ' +
      '*.dfm}'#10#10'end.'#10, [Nombre, USES_VCL, Usos, Clase, Ancestro, Campos, Clase.Substring(1), Clase]));
end;

function TFrameHeredado129.D(const Args: array of const): string;
begin
  Result := Llama('delphi_designer', Args);
end;

function TFrameHeredado129.LasLineas(const F: string): TArray<string>;
begin
  Result := Cada(Lineas(TalCual(F)), function(LLeido: string): string
begin
  Result := LLeido.Trim;
end);
end;

{ Las lineas dadas, en ese orden y seguidas, en el fichero f (sin sangria). }
function TFrameHeredado129.Dentro(const F: string; const Seguidas: TArray<string>): Boolean;
begin
  var L := LasLineas(F);
  for var I := 0 to Length(L) - Length(Seguidas) + 1 - 1 do
  begin
    if Iguales(Tajada(L, I, I + Length(Seguidas)), Seguidas) then
      Exit(True);
  end;
  Result := False;
end;

procedure TFrameHeredado129.Mide;
begin
  P := Jaula + '\PFH';
  CreaCarpeta(P);
  Guarda('UFrame1.pas', Format('unit UFrame1;'#10#10'interface'#10#10'uses'#10'%s,'#10'  Vcl.StdCtrls;'#10#10'type'#10' ' +
      ' TFrame1 = class(TFrame)'#10'    Edit1: TEdit;'#10'  private'#10'  public'#10'  ' +
      'end;'#10#10'implementation'#10#10'{$R *.dfm}'#10#10'end.'#10, [USES_VCL]));
  Guarda('UFrame1.dfm', '''
    object Frame1: TFrame1
      Left = 0
      Top = 0
      Width = 320
      Height = 240
      TabOrder = 0
      object Edit1: TEdit
        Left = 10
        Top = 10
        Width = 121
        Height = 23
        TabOrder = 0
        Text = 'Edit1'
      end
    end

    ''');
  Unidad('UMain', 'TFormMain', 'TForm', '    Frame11: TFrame1;'#10'    Button1: TButton;'#10, ', UFrame1, Vcl.StdCtrls');
  Guarda('UMain.dfm', '''
    object FormMain: TFormMain
      Left = 0
      Top = 0
      Caption = 'FormMain'
      ClientHeight = 420
      ClientWidth = 620
      Color = clBtnFace
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Segoe UI'
      Font.Style = []
      TextHeight = 15
      inline Frame11: TFrame1
        Left = 10
        Top = 10
        TabOrder = 0
      end
      object Button1: TButton
        Left = 10
        Top = 300
        Width = 75
        Height = 25
        Caption = 'Button1'
        TabOrder = 1
      end
    end

    ''');
  Unidad('UFormB', 'TFormB', 'TFormMain', '', ', UMain');
  Guarda('UFormB.dfm', '''
    inherited FormB: TFormB
      Caption = 'FormB'
      inherited Frame11: TFrame1
        inherited Edit1: TEdit
          Text = 'Hola'
        end
      end
    end

    ''');
  Unidad('UFormC', 'TFormC', 'TFormMain', '', ', UMain');
  Guarda('UFormC.dfm', '''
    inherited FormC: TFormC
      Caption = 'FormC'
    end

    ''');
  Guarda('PFH.dpr', '''
    program PFH;

    uses
      Vcl.Forms,
      UFrame1 in 'UFrame1.pas' {Frame1: TFrame},
      UMain in 'UMain.pas' {FormMain},
      UFormB in 'UFormB.pas' {FormB},
      UFormC in 'UFormC.pas' {FormC};

    {$R *.res}

    begin
      Application.Initialize;
      Application.CreateForm(TFormMain, FormMain);
      Application.Run;
    end.

    ''');
  var Main := P + '\UMain.dfm';
  var FB := P + '\UFormB.dfm';
  var FC := P + '\UFormC.dfm';
  Arranca([], 120);
  var R := D(['command', 'get', 'path', FB, 'component', 'Frame11.Edit1']);
  Check('H1 FormB get Frame11.Edit1: su bloque. ROJO contra 37e32724', not Fallo(R) and
    R.Contains('inherited Edit1: TEdit') and R.Contains('Text = ''Hola'''), Copy(R, 1, 400));
  R := D(['command', 'get', 'path', FB, 'component', 'Edit1']);
  Check('H2 FormB get Edit1 a secas: no es del form, va por su ruta. ROJO', Abre(R, SR_DESIGNER_COMPONENTE_NO_ESTA_FMT) and
    R.Contains('Frame11.'), Copy(R, 1, 400));
  R := D(['command', 'set', 'path', FB, 'component', 'Frame11.Edit1', 'prop', 'Text', 'value', 'Adios']);
  Check('H3 FormB set Frame11.Edit1 Text: en su bloque. ROJO', not Fallo(R) and
    Dentro(FB, ['inherited Frame11: TFrame1', 'inherited Edit1: TEdit', 'Text = ''Adios''']),
    Dice([Copy(R, 1, 300), TalCual(FB)]));
  R := D(['command', 'get', 'path', FC, 'component', 'Frame11']);
  Check('H4 FormC get Frame11: llega del ancestro (DSGN-172). ROJO', not Fallo(R) and
    Es(R, SN_DESIGNER_HEREDADO_SIN_BLOQUE_FMT) and R.Contains('TFrame1'), Copy(R, 1, 400));
  R := D(['command', 'get', 'path', FC, 'component', 'Frame11.Edit1']);
  Check('H5 FormC get Frame11.Edit1: llega de su frame (DSGN-172). ROJO', not Fallo(R) and
    Es(R, SN_DESIGNER_HEREDADO_SIN_BLOQUE_FMT) and R.Contains('TEdit'), Copy(R, 1, 400));
  R := D(['command', 'set', 'path', FC, 'component', 'Frame11.Edit1', 'prop', 'Text', 'value', 'Desde C']);
  Check('H6 FormC set Frame11.Edit1 Text: inherited Frame11 > inherited Edit1 (DSGN-171). ROJO', not Fallo(R) and
    Es(R, SN_DESIGNER_BLOQUES_HEREDADOS_FMT) and Dentro(FC,
    ['inherited Frame11: TFrame1', 'inherited Edit1: TEdit', 'Text = ''Desde C''']), Dice([Copy(R, 1, 300), TalCual(FC)]));
  R := D(['command', 'lint', 'path', FC]);
  Check('H7 ...y el lector del IDE carga lo escrito (lint limpio)', Abre(R, SN_DESIGNER_LINT_OK_FMT), Copy(R, 1, 400));
  R := D(['command', 'get', 'path', Main, 'component', 'Frame11.Edit1']);
  var R2 := D(['command', 'set', 'path', Main, 'component', 'Frame11.Edit1', 'prop', 'Text', 'value', 'Desde main']);
  Check('H8 control: en FormMain (inline) get y set de Frame11.Edit1, como antes',
    Es(R, SN_DESIGNER_HEREDADO_SIN_BLOQUE_FMT) and not Fallo(R2) and
    Dentro(Main, ['inline Frame11: TFrame1', 'Left = 10', 'Top = 10', 'TabOrder = 0', 'inherited Edit1: TEdit',
    'Text = ''Desde main''']), Dice([Copy(R, 1, 200), Copy(R2, 1, 200), TalCual(Main)]));
  R := D(['command', 'get', 'path', FC, 'component', 'Button1']);
  Check('H9 control: FormC get Button1, un heredado normal (DSGN-172), como antes', not Fallo(R) and
    Es(R, SN_DESIGNER_HEREDADO_SIN_BLOQUE_FMT) and R.Contains('TButton'), Copy(R, 1, 400));
end;

initialization
  Apunta('frame_heredado_129', 'frame puesto en un ancestro, en la heredada (1.29, A2+A18)', TFrameHeredado129);

end.
