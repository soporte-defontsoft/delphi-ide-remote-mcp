unit FormRender.Fmx;

{ DelphiFormRenderFmx: un .fmx (form o frame) -> un PNG de lo que ensena el
  designer FMX. La form se crea en modo diseno y pinta su arbol sobre un
  bitmap (TCustomForm.PaintTo): sin ventana, sin DWM, tambien desde un
  servicio (en sesion 0 FMX cae solo de Direct2D a GDI+). El estilo se aplica
  como lo aplica una aplicacion: un TStyleBook EN la form (nunca el global de
  TStyleManager, que pierde los glyphs; medido), y en modo diseno con el
  gancho de plataforma del designer, que acepta cualquier plataforma.

    --style ''            lo que traiga el .fmx (= el designer)
    --style none          sin StyleBook: el estilo por defecto de Windows
    --style f.style       ese fichero en un TStyleBook de la form
    --style android|ios|ios-dark|osx|linux|gnome|win7|win8|win10|win11|mobile
                          el "Style" del desplegable del designer: los RCDATA
                          de fmx370.bpl / fmxdesigner370.bpl, abiertos como datos

  Nada sale al escritorio del servidor: los servicios de dialogo de FMX se
  retiran al arrancar (FMX.Forms.SetStyleBook lanzaba un ShowMessage y se
  quedaba esperando el Aceptar; medido 6-oct-2026). }

interface

function Main: Integer;

implementation

uses
  FormRender.Comun, FormRender.Textos,
  Winapi.Windows, System.SysUtils, System.Classes, System.Types, System.UITypes,
  System.Diagnostics, System.IOUtils, System.Math, System.TypInfo,
  FMX.Types, FMX.Forms, FMX.Controls, FMX.Graphics, FMX.Styles, FMX.Objects,
  FMX.StdCtrls, FMX.Layouts, FMX.Edit, FMX.Memo, FMX.ListBox, FMX.ComboEdit,
  FMX.TabControl, FMX.ListView, FMX.Grid, FMX.ImgList, FMX.Ani, FMX.Effects,
  FMX.Menus, FMX.ScrollBox, FMX.SpinBox, FMX.NumberBox, FMX.TreeView, FMX.Colors,
  FMX.MultiView, FMX.ActnList, FMX.DateTimeCtrls, FMX.Controls.Presentation,
  FMX.ExtCtrls, FMX.Calendar, FMX.EditBox, FMX.SearchBox, FMX.Platform, FMX.Filter.Effects,
  FMX.MediaLibrary.Actions, FMX.StdActns, FMX.WebBrowser, FMX.Media, FMX.Gestures,
  FMX.Controls.Model, FMX.Presentation.Style, FMX.Dialogs, FMX.DialogService,
  // la presentacion con estilo de la rejilla: FMX.Grid no la usa (el IDE la anade al uses del form al guardar), y
  // sin ella una rejilla salia con el texto "A descendant of TStyledPresentationProxy has not been registered for
  // class TStringGrid" - solo en un form que no hace cargar ningun paquete, que si alguno la arrastra se inicializa
  // (medido el 25-dic-2026: packages 0/0 la pintaba asi y 110/150 bien; test completo de Sonnet sobre la r13)
  FMX.Grid.Style,
  FMX.Platform.Win;

type
  { Un rectangulo con el nombre de la clase que no existe en ningun paquete }
  TSustituto = class(TRectangle)
  end;

  // Realign, GetTabStopController y SmallSizeControl son protegidos: los del juez son los de FMX
  TFormCrack = class(TCustomForm);
  TControlCrack = class(TControl);

  TCargadorFmx = class(TCargador)
  protected
    function ClaseSustituto: TComponentClass; override;
    function CreaSustituto(AOwner: TComponent; const AClase: string): TComponent; override;
    function ClaseFrame: TComponentClass; override;
    function QuienLoAlinea(AComp: TComponent): TComponent; override;
    procedure ParaDeAlinear(AQuien: TComponent; APara: Boolean); override;
    procedure Esconde(AObj: TPersistent); override;
  end;

{ TCargadorFmx }

function TCargadorFmx.ClaseSustituto: TComponentClass;
begin
  Result := TSustituto;
end;

function TCargadorFmx.CreaSustituto(AOwner: TComponent; const AClase: string): TComponent;
var
  T: TText;
begin
  Result := TSustituto.Create(AOwner);
  with TSustituto(Result) do
  begin
    Fill.Color := $FFFFC0C0;
    Stroke.Color := TAlphaColors.Red;
    T := TText.Create(Result);
    T.Parent := TSustituto(Result);
    T.Align := TAlignLayout.Client;
    T.Text := AClase;
    T.HitTest := False;
  end;
end;

function TCargadorFmx.ClaseFrame: TComponentClass;
begin
  Result := TFrame;
end;

function TCargadorFmx.QuienLoAlinea(AComp: TComponent): TComponent;
begin
  Result := nil;
  if AComp is TControl then
    Result := TControl(AComp).Parent;
end;

procedure TCargadorFmx.Esconde(AObj: TPersistent);
begin
  // nada: FMX no pinta en diseno uno con Visible = False (TControl.ShowInDesigner)
end;

procedure TCargadorFmx.ParaDeAlinear(AQuien: TComponent; APara: Boolean);
begin
  // sin BeginUpdate: avisa a todos los de dentro, y aqui solo se trata de no recolocarlos
  if AQuien is TControl then
  begin
    TControlCrack(AQuien).FDisableAlign := APara;
    TControlCrack(AQuien).Realign;
  end
  else if AQuien is TCustomForm then
  begin
    TFormCrack(AQuien).FDisableAlign := APara;
    TFormCrack(AQuien).Realign;
  end;
end;

{ Las clases estandar de FMX, desde el uses }
procedure RegistraEstandar;
begin
  Apunta([TLabel, TButton, TSpeedButton, TCheckBox, TRadioButton, TGroupBox,
    TPanel, TEdit, TMemo, TListBox, TListBoxItem, TListBoxGroupHeader, TListBoxHeader,
    TComboBox, TComboEdit, TTrackBar, TSwitch,
    TProgressBar, TAniIndicator, TArcDial, TExpander, TScrollBar, TSmallScrollBar, TSizeGrip,
    TStatusBar, TToolBar, TLayout, TScaledLayout, TGridLayout, TGridPanelLayout, TFlowLayout,
    TScrollBox, TVertScrollBox, THorzScrollBox, TFramedScrollBox, TFramedVertScrollBox, TSplitter,
    TTabControl, TTabItem, TListView, TGrid, TStringGrid, TTreeView, TTreeViewItem,
    TImageList, TGlyph, TPopupMenu, TMainMenu, TMenuItem, TMenuBar, TActionList, TAction,
    TMultiView, TStyleBook, TCalendar, TDateEdit, TTimeEdit, TSpinBox, TNumberBox, TSearchBox,
    TColorBox, TColorPanel, TColorPicker, TComboColorBox, TColorListBox, TColorComboBox,
    TPopupBox, TClearingEdit, TPathLabel, TTrackBar, TCornerButton, TPopup, TFrame,
    TRectangle, TRoundRect, TEllipse, TCircle, TArc, TPie, TLine, TPath,
    TText, TImage, TCalloutRectangle, TCalloutPanel, TPaintBox, TSelection, TSelectionPoint,
    TImageControl, TDropTarget, TPlotGrid, TImageViewer,
    TFloatAnimation, TColorAnimation, TGradientAnimation, TRectAnimation,
    TBitmapAnimation, TBitmapListAnimation, TPathAnimation, TFloatKeyAnimation, TColorKeyAnimation,
    TShadowEffect, TBlurEffect, TGlowEffect, TInnerGlowEffect, TBevelEffect, TReflectionEffect,
    TTimer, TGestureManager, TWebBrowser, TMediaPlayer, TMediaPlayerControl,
    TOpenDialog, TSaveDialog,
    TStringColumn, TIntegerColumn, TFloatColumn, TCurrencyColumn, TDateColumn, TTimeColumn,
    TDateTimeColumn, TCheckColumn, TProgressColumn, TPopupColumn, TImageColumn, TGlyphColumn,
    TTimeColumn, TColumn]);
end;

{ En ejecucion FMX rechaza un estilo cuyo PlatformTarget no lleve [MSWINDOWS]
  y cae al defecto; el designer instala un gancho que lo acepta
  (CheckPlatformTargetAtDesignTime en FMX.Controls). Igual aqui. }
function AceptaCualquierPlataforma(const PlatformTarget: string): Boolean;
begin
  Result := True;
end;

const
  { El "Style" del desplegable del designer -> recurso RCDATA y su BPL. UNA
    tabla: de ella salen tambien los nombres que se aceptan
    (NombresDePlataforma, que era una tercera lista a mano: C2-8 de la 1.28) }
  ESTILOS_DE_PLATAFORMA: array[0..10, 0..2] of string = (
    ('win7', 'fmx', 'WIN7STYLE'), ('win8', 'fmx', 'WIN8STYLE'),
    ('win10', 'fmx', 'WIN10STYLE'), ('win11', 'fmx', 'WIN11STYLE'),
    ('mobile', 'fmx', 'MOBILEPREVIEWSTYLE'),
    ('android', 'fmxdesigner', 'ANDROIDSTYLE'), ('ios', 'fmxdesigner', 'IOSSTYLE'),
    ('ios-dark', 'fmxdesigner', 'IOS15DARKSTYLE'), ('osx', 'fmxdesigner', 'OSXSTYLE'),
    ('linux', 'fmxdesigner', 'UBUNTUSTYLE'), ('gnome', 'fmxdesigner', 'GNOMESTYLE'));
  // (el estilo por defecto de Windows, sin StyleBook, el que no esta en la
  // tabla: FR_ESTILO_WINDOWS del protocolo; DH4 de la 1.29)

function RecursoDePlataforma(const ANombre: string; out ABpl, ARecurso: string): Boolean;
begin
  for var I := Low(ESTILOS_DE_PLATAFORMA) to High(ESTILOS_DE_PLATAFORMA) do
    if SameText(ESTILOS_DE_PLATAFORMA[I, 0], ANombre) then
    begin
      // el sufijo de SUS paquetes, el que mide el servidor: del numero de --bds
      // solo salia bien desde Delphi 13 (F1-2 de la 1.29)
      if GPeticion.SufijoBpl = '' then
        raise ERender.Create(MsgFmt(SR_RENDER_SIN_SUFIJO_FMT, [ANombre]));
      ABpl := ESTILOS_DE_PLATAFORMA[I, 1] + GPeticion.SufijoBpl + '.bpl';
      ARecurso := ESTILOS_DE_PLATAFORMA[I, 2];
      Exit(True);
    end;
  Result := False;
end;

function NombresDePlataforma: string;
begin
  Result := FR_ESTILO_WINDOWS;
  for var I := Low(ESTILOS_DE_PLATAFORMA) to High(ESTILOS_DE_PLATAFORMA) do
    Result := Result + '|' + ESTILOS_DE_PLATAFORMA[I, 0];
end;

{ Cuantos items del StyleBook llevan un estilo: uno vacio (Styles = < item
  end>) cuenta en Styles.Count y no pinta nada. Lo dice el propio item
  (TStyleCollectionItem.IsEmpty). }
function EstilosConContenido(ASB: TStyleBook): Integer;
begin
  Result := 0;
  for var I := 0 to ASB.Styles.Count - 1 do
    if not ASB.Styles[I].IsEmpty then
      Inc(Result);
end;

{ Lo que lleva la form ella misma (lo que vera la app), para la coletilla
  de un style= de la peticion }
function LoQueLlevaLaForm(AForm: TForm): string;
begin
  if AForm.StyleBook = nil then
    Exit(MsgText(SF_RENDER_LLEVA_NADA));
  var N := EstilosConContenido(AForm.StyleBook);
  if N = 0 then
    Exit(MsgFmt(SF_RENDER_LLEVA_VACIO_FMT, [AForm.StyleBook.Name]));
  Result := MsgFmt(SF_RENDER_LLEVA_ESTILOS_FMT, [AForm.StyleBook.Name, N]);
end;

{ Aplica --style a la form: '' = lo suyo; none = sin StyleBook; fichero;
  plataforma del designer. Devuelve la descripcion para STYLE=; con un
  --style, termina diciendo lo que lleva la form (solo esta imagen lo usa). }
function AplicaEstilo(AForm: TForm): string;
var
  SB: TStyleBook;
  Bpl, Recurso, Lleva: string;
  Modulo: HMODULE;
  Res: TResourceStream;
begin
  if GPeticion.Estilo = '' then
  begin
    if AForm.StyleBook = nil then
      Exit(MsgText(SF_RENDER_ESTILO_SIN_STYLEBOOK));
    if EstilosConContenido(AForm.StyleBook) = 0 then
      Exit(MsgFmt(SF_RENDER_ESTILO_PROPIO_VACIO_FMT, [AForm.StyleBook.Name, AForm.StyleBook.Styles.Count]));
    Exit(MsgFmt(SF_RENDER_ESTILO_PROPIO_FMT, [AForm.StyleBook.Name, AForm.StyleBook.Styles.Count]));
  end;
  Lleva := LoQueLlevaLaForm(AForm);
  if SameText(GPeticion.Estilo, FR_ESTILO_NINGUNO) or SameText(GPeticion.Estilo, FR_ESTILO_WINDOWS) then
  begin
    AForm.StyleBook := nil;
    Exit(MsgFmt(SF_RENDER_ESTILO_SOLO_ESTA_IMAGEN_FMT, [MsgText(SF_RENDER_ESTILO_WINDOWS), Lleva]));
  end;
  if TFile.Exists(GPeticion.Estilo) then
  begin
    SB := TStyleBook.Create(AForm);
    SB.LoadFromFile(GPeticion.Estilo);
    AForm.StyleBook := SB;
    Exit(MsgFmt(SF_RENDER_ESTILO_SOLO_ESTA_IMAGEN_FMT, [MsgFmt(SF_RENDER_ESTILO_DE_FICHERO_FMT,
      [ExtractFileName(GPeticion.Estilo)]), Lleva]));
  end;
  if not RecursoDePlataforma(GPeticion.Estilo, Bpl, Recurso) then
    raise ERender.Create(MsgFmt(SR_RENDER_ESTILO_DESCONOCIDO_FMT, [GPeticion.Estilo, NombresDePlataforma]));
  // la copia de la caja, junto al ayudante: con el IDE fuera de lo que el contenedor
  // lee, en su sitio no se abre
  if TFile.Exists(ExtractFilePath(ParamStr(0)) + Bpl) then
    Bpl := ExtractFilePath(ParamStr(0)) + Bpl
  else
    Bpl := RaizDelIde(GPeticion.Bds) + 'bin\' + Bpl;
  // el BPL se abre como DATOS: nada suyo se ejecuta
  Modulo := LoadLibraryEx(PChar(Bpl), 0, LOAD_LIBRARY_AS_DATAFILE);
  if Modulo = 0 then
    raise ERender.Create(MsgFmt(SR_RENDER_ESTILO_NO_ABRE_FMT, [Bpl]));
  Res := TResourceStream.Create(Modulo, Recurso, RT_RCDATA);
  try
    SB := TStyleBook.Create(AForm);
    SB.LoadFromStream(Res);
    AForm.StyleBook := SB;
  finally
    Res.Free;
  end;
  Result := MsgFmt(SF_RENDER_ESTILO_SOLO_ESTA_IMAGEN_FMT, [MsgFmt(SF_RENDER_ESTILO_DE_PLATAFORMA_FMT,
    [LowerCase(GPeticion.Estilo), Recurso, ExtractFileName(Bpl)]), Lleva]);
end;

{ La fuente del nombre de un no visual: con la que lo pinta DibujaNoVisuales y
  con la que mide RectDe }
procedure FuenteDeNoVisual(ACanvas: TCanvas);
begin
  ACanvas.Font.Family := 'Segoe UI';
  ACanvas.Font.Size := 9;
end;

{ Lo que ocupa C en unidades del form, con el nombre MEDIDO por ACanvas (con
  FuenteDeNoVisual): lo que pinta DibujaNoVisuales y lo que da RectDe, de aqui
  (FormRender.Comun.CajaDeNoVisual). Sustituye a ALTO_DEL_ROTULO = 14 y a un
  rotulo de 108 de ancho, con una caja de 28 (R1 de la revision del preview) }
function CajaDe(C: TComponent; ACanvas: TCanvas): TCajaDeNoVisual;
begin
  var P := PosicionDeNoVisual(C);
  // el nombre, pegado bajo el icono
  Result := CajaDeNoVisual(TRectF.Create(P.X, P.Y, P.X + LADO_DE_NO_VISUAL, P.Y + LADO_DE_NO_VISUAL),
    ACanvas.TextWidth(C.Name), ACanvas.TextHeight(C.Name), 0);
end;

{ Los no visuales como los ensena el designer: icono en su Left/Top y el nombre debajo }
function DibujaNoVisuales(ARaiz: TComponent; ABmp: TBitmap): Integer;
const
  LADO = LADO_DE_NO_VISUAL;
var
  Png: TBytes;
  Icono: TBitmap;
  M: TMemoryStream;
  P: TPoint;
  R: TRectF;
  Caja: TCajaDeNoVisual;
begin
  Result := 0;
  if not ABmp.Canvas.BeginScene then
    Exit;
  try
    FuenteDeNoVisual(ABmp.Canvas);
    ABmp.Canvas.Stroke.Kind := TBrushKind.Solid;
    ABmp.Canvas.Stroke.Color := TAlphaColors.Gray;
    for var C in NoVisualesDe(ARaiz, TControl) do
    begin
      P := PosicionDeNoVisual(C);
      Caja := CajaDe(C, ABmp.Canvas);
      R := Caja.Icono;
      ABmp.Canvas.Fill.Color := TAlphaColors.White;
      ABmp.Canvas.FillRect(R, 0, 0, [], 1);
      ABmp.Canvas.DrawRect(R, 0, 0, [], 1);
      if IconoPngDeClase(ClaseDeNoVisual(C), Png) then
      begin
        Icono := TBitmap.Create;
        M := TMemoryStream.Create;
        try
          M.WriteBuffer(Png[0], Length(Png));
          M.Position := 0;
          Icono.LoadFromStream(M);
          ABmp.Canvas.DrawBitmap(Icono, TRectF.Create(0, 0, Icono.Width, Icono.Height),
            TRectF.Create(P.X + 2, P.Y + 2, P.X + LADO - 2, P.Y + LADO - 2), 1);
        finally
          M.Free;
          Icono.Free;
        end;
      end
      else
      begin
        ABmp.Canvas.Fill.Color := TAlphaColors.Black;
        ABmp.Canvas.FillText(R, ClaseDeNoVisual(C).Substring(1, 3), False, 1, [], TTextAlign.Center, TTextAlign.Center);
      end;
      ABmp.Canvas.Fill.Color := TAlphaColors.Black;
      ABmp.Canvas.FillText(Caja.Nombre, C.Name, False, 1, [], TTextAlign.Center, TTextAlign.Leading);
      Inc(Result);
    end;
  finally
    ABmp.Canvas.EndScene;
  end;
end;

{ Si FMX pinta AControl en el form: lo que pinta es un control dentro de otro, hasta el form. La opcion de un
  TMainMenu es un TControl, pero cuelga de lo que no lo es; y las de dentro de un TMenuItem no se colocan hasta que se
  abre. Salian en layout como cajas de 50x50 en la esquina, encima de la barra, y preview component= recortaba ese
  trozo del form (completo de la 1.41 con Mistral 5 Nano). UNA pregunta, la de RespondeCajas y la de RectDe }
function LoPintaElForm(AControl: TControl): Boolean;
begin
  var C := AControl;
  while C.ParentControl <> nil do
  begin
    C := C.ParentControl;
    if C is TMenuItem then
      Exit(False);
  end;
  Result := C.Parent is TCommonCustomForm;
end;

{ El nombre como lee la RTL una referencia (FindNestedComponent): uno de
  dentro de un frame inline va como Marco1.LblAviso (revision de la 1.17.0) }
function RectDe(AForm: TForm; ARaiz: TComponent; const ANombre: string; AEscala: Single; out R: TRect): Boolean;
var
  C: TComponent;
  RF: TRectF;
begin
  Result := False;
  C := ComponenteDeRuta(ARaiz, ANombre);
  if C = nil then
    C := ComponenteDeRuta(AForm, ANombre);
  if C = nil then
    Exit;
  if (C is TControl) and not LoPintaElForm(TControl(C)) then
    Exit;
  if C is TControl then
  begin
    // en pixeles del png, que va a AEscala (las unidades del form por ella)
    RF := TControl(C).AbsoluteRect;
    R := Rect(Round(RF.Left * AEscala), Round(RF.Top * AEscala), Round(RF.Right * AEscala),
      Round(RF.Bottom * AEscala));
    Result := True;
  end
  else
    // un no visual esta en la imagen solo si se dibujan (nonvisual=true) y es
    // de la raiz, como en el designer: el de un frame metido no se ensena, y
    // su "rect" era un trozo de form cualquiera (segunda revision de la 1.17.0)
    // la caja, la que pinta DibujaNoVisuales: el icono y su nombre, medido con su
    // fuente en un canvas de medir; en pixeles del png, a AEscala
    if GPeticion.NoVisuales then
      for var N in NoVisualesDe(ARaiz, TControl) do
        if N = C then
        begin
          var Medidor := TBitmap.Create(1, 1);
          try
            FuenteDeNoVisual(Medidor.Canvas);
            R := RectHaciaFuera(CajaDe(C, Medidor.Canvas).Caja, AEscala);
          finally
            Medidor.Free;
          end;
          Exit(True);
        end;
end;

{ LO QUE FMX PINTA de la caja de AControl, en las del form (B11 de la 1.28): la
  regla de su pintado (FMX.Controls, TControl.PaintInternal y su PaintAndClipChild):
  cada antecesor que recorta a sus hijos - ClipChildren, o SmallSizeControl - corta
  lo que pintan por SU ClipRect (virtual: lo dice su clase), y el form por su area
  (AbsoluteClipRect). Gramatica nuestra que copia la de FMX, que no la da hecha: su
  UpdateRect es lo que REPINTA, y un TShape lo agranda por su trazo despues de
  cortarlo (TShape.DoGetUpdateRect: medido, 1 px de mas). UNA, aqui (test_paisaje).
  Quien recorta y por donde lo dicen los controles vivos, no una lista de clases. }
function LoQuePinta(AControl: TControl): TRectF;
begin
  Result := AControl.AbsoluteClipRect;
  var P := AControl.ParentControl;
  while P <> nil do
  begin
    if P.ClipChildren or TControlCrack(P).SmallSizeControl then
    begin
      var R := P.ClipRect;
      Result := TRectF.Intersect(Result,
        TRectF.Create(P.LocalToAbsolute(R.TopLeft), P.LocalToAbsolute(R.BottomRight)));
    end;
    P := P.ParentControl;
  end;
end;

{ Donde queda cada control del form ya pintado, en coordenadas del form: lo que
  resuelve FMX, que un texto no dice (V74 de la 1.24). Lo que no se guarda es de la
  presentacion de un control, no del form, pero se baja por ello: un TTabItem, un
  TScrollBox o un TExpander guardan a sus hijos en un contenido que no se guarda.
  De esos hijos se dice tambien ese contenido, su contenedor de verdad: el padre con
  nombre puede ser otra cosa, como la pestana de un TTabItem. Lo que no
  se pinta en el form no tiene caja (LoPintaElForm). }
procedure RespondeCajas(AForm: TForm; ARaiz: TComponent; ACargador: TCargador);

  procedure De(APadre: TFmxObject; const ARutaPadre: string; AContenido: TControl);
  begin
    for var I := 0 to APadre.ChildrenCount - 1 do
    begin
      var Hijo := APadre.Children[I];
      if (Hijo is TControl) and Hijo.Stored then
      begin
        var C := TControl(Hijo);
        var RF := C.AbsoluteRect;
        var Ruta := RutaDeComponente(ARaiz, C);
        if (Ruta <> '') and LoPintaElForm(C) then
        begin
          var Dentro := '';
          if AContenido <> nil then
            Dentro := MedidasEnTexto(Round(AContenido.AbsoluteRect.Left), Round(AContenido.AbsoluteRect.Top),
              Round(AContenido.AbsoluteRect.Width), Round(AContenido.AbsoluteRect.Height));
          // y donde esta escrito: el de dentro de un frame, en el fichero del frame
          var EnFichero: string;
          var Fichero := ACargador.EscritoEn(C, EnFichero);
          // y lo que FMX pinta de ella (LoQuePinta, B11 de la 1.28; dirigido de Hermes de la
          // 1.27: un aviso decia "no se ve" y el preview lo dibujaba entero)
          var Pintada := LoQuePinta(C);
          RespondeCaja(Ruta, ACargador.ClaseEscrita(C, ARaiz), ARutaPadre,
            Round(RF.Left), Round(RF.Top), Round(RF.Width), Round(RF.Height), C.Visible, Dentro, Fichero, EnFichero,
            MedidasEnTexto(Round(Pintada.Left), Round(Pintada.Top), Round(Pintada.Width), Round(Pintada.Height)));
          De(C, Ruta, nil);
        end
        else
          De(C, ARutaPadre, AContenido);
      end
      else if Hijo is TControl then
        De(Hijo, ARutaPadre, TControl(Hijo))
      else
        De(Hijo, ARutaPadre, AContenido);
    end;
  end;

begin
  if ARaiz is TFmxObject then
    De(TFmxObject(ARaiz), '', nil);
end;

{ Crea la form de diseno y lee el fichero (form o frame) en ella }
function CreaYLee(ACargador: TCargador; out ARaiz: TComponent): TForm;
var
  Frame: TFrame;
  Cab: TCabecera;
begin
  // el grupo de clases de FMX, como lo activa el designer FMX del IDE: un
  // paquete VCL cargado activa el suyo (Vcl.Controls, Vcl.ActnList...) y
  // GetClass solo busca en el activo (corpus, 18-oct-2026)
  ActivateClassGroup(TFmxObject);
  Cab := Cabecera(GPeticion.Path);
  Result := TForm.CreateNew(nil);
  try
    PonEnDiseno(Result);
    if EsFrame(GPeticion.Path, Cab.Clase, TFrame) then // el que se crea aqui abajo
    begin
      Frame := TFrame.Create(Result);
      PonEnDiseno(Frame);
      ARaiz := Frame;
      ACargador.LeeRaiz(GPeticion.Path, Cab.Nombre, Frame);
      Result.ClientWidth := Round(Frame.Width);
      Result.ClientHeight := Round(Frame.Height);
      Frame.Parent := Result;
      Frame.Position.Point := PointF(0, 0);
    end
    else
    begin
      ARaiz := Result;
      ACargador.LeeRaiz(GPeticion.Path, Cab.Nombre, Result);
    end;
  except
    // la que no se pudo leer no se queda: con --packages auto se lee otra
    Result.Free;
    raise;
  end;
end;

{ El form leido como lo tiene el disenador, antes de que lo escriba su
  TWriter:
  - ALINEADO: la VCL alinea al cargar; FMX no alinea lo que cuelga del form
    hasta que algo lo realinea (la preview, al pintar), y un TPanel
    Align=Bottom se escribia en 10,10 sin su tamano y al cargar se estiraba
    (V68). TCustomForm.Realign da lo que pinta la preview y lo que escribe el
    IDE (Mobile Tasks, FormMain.fmx:94-99; medido el 27-oct-2026). Lo de
    dentro de un control ya lo alinea el suyo al cargar.
  - el SOLTADO (--dropped: insert, set parent=) EN EL TABULADOR de su padre:
    FMX solo mete un hijo en esa lista fuera de la lectura
    (TControl.DoAddObject, not csReading), y el servidor lo pregunta sin su
    linea TabOrder (SinSuTabOrder) para que el IDE le de la suya: sin lista no
    habia TabOrder que escribir y valia el respaldo, que no ve los hermanos de
    un ancestro - 0 junto al 0 heredado (V72). Lo que hace soltarlo en el
    disenador: TabList.Add, el ultimo. Solo el soltado: uno que ya estaba sin
    TabOrder (un form escrito a mano) lo sigue guardando sin el, como el IDE.
    Desde la 1.31 el soltado ENTRA en su padre como lo mete el disenador -
    fuera de la lectura, por el AddObject de su padre logico (GetParentComponent:
    el TTabControl de un TTabItem, no su contenedor de dentro) - y FMX hace lo
    suyo, no una lista nuestra: el tabulador, y un TTabItem soltado en un
    TTabControl pasa a ser su pestana activa (TTabControl.AddOrInsertObject en
    csDesigning). Leido del fichero quedaba en TabIndex -1 y el preview no
    ensenaba ninguna (informe de campo del 3-dic-2026). El TabList.Add de antes
    se queda detras, por si un padre no lo mete. Va en SueltaComoElDisenador,
    ANTES de lo puesto (--set): el IDE suelta y despues el Inspector pone el
    valor; detras, un TabOrder del agente perdia contra el soltado (K11 del
    cierre de la 1.32.0). Lo de aqui, el alineado y la raiz, despues de todo. }
procedure SueltaComoElDisenador(ARaiz: TComponent; const ASoltado: string);
var
  Controlador: ITabStopController;
begin
  if ASoltado = '' then
    Exit;
  var C := ComponenteDeRuta(ARaiz, ASoltado);
  if not (C is TControl) then
    Exit;
  var Padre := C.GetParentComponent;
  if Padre is TFmxObject then
  begin
    TControl(C).Parent := nil;
    TFmxObject(Padre).AddObject(TControl(C));
  end;
  Controlador := TControlCrack(C).GetTabStopController;
  if (Controlador <> nil) and (Controlador.TabList.GetTabOrder(TControl(C)) < 0) then
    Controlador.TabList.Add(TControl(C));
end;

type
  { Uno de un insert de varios, fuera de su padre hasta que le toca (ApartaLosNuevos) }
  TApartado = record
    Control: TControl;
    Padre: TFmxObject;     // su padre logico (GetParentComponent), donde lo mete AddObject
    EnElTabulador: Boolean; // la carga lo dejo en el tabulador de su padre
  end;

{ Los de un insert de varios (--new repetido), fuera de su padre: cada uno entra cuando le toca,
  con los de despues sin estar aun, que es lo que pasa en el IDE. Leidos todos de una vez, el
  primero se soltaba con los otros ya dentro: el tabulador contaba a los de despues, y un
  TTabControl daba por seleccionada la primera pestana y no la ultima (medido, 1.38). Del ultimo
  al primero: uno de dentro de otro nuevo sale antes que el }
function ApartaLosNuevos(ARaiz: TComponent): TArray<TApartado>;
begin
  Result := [];
  if Length(GPeticion.Nuevos) < 2 then
    Exit;
  SetLength(Result, Length(GPeticion.Nuevos));
  for var I := 0 to High(Result) do
  begin
    var C := ComponenteDeRuta(ARaiz, GPeticion.Nuevos[I]);
    if not (C is TControl) or not (C.GetParentComponent is TFmxObject) then
      raise ERender.Create(MsgFmt(SR_RENDER_ESTADO_SIN_COMPONENTE_FMT, [GPeticion.Nuevos[I]]));
    Result[I].Control := TControl(C);
    Result[I].Padre := TFmxObject(C.GetParentComponent);
    var Tabulador := TControlCrack(C).GetTabStopController;
    Result[I].EnElTabulador := (Tabulador <> nil) and (Tabulador.TabList.GetTabOrder(TControl(C)) >= 0);
  end;
  for var I := High(Result) downto 0 do
    Result[I].Control.Parent := nil;
end;

{ ...y dentro el que toca. Uno que no se suelta (sin TabOrder que publicar: un TRectangle, un
  TLayout), en el tabulador solo si la carga lo dejaba alli, como el de un insert suelto }
procedure MeteElApartado(const A: TApartado; ASeSuelta: Boolean);
begin
  A.Padre.AddObject(A.Control);
  var Tabulador := TControlCrack(A.Control).GetTabStopController;
  if Tabulador = nil then
    Exit;
  if not ASeSuelta and not A.EnElTabulador then
    Tabulador.TabList.Remove(A.Control)
  else if ASeSuelta and (Tabulador.TabList.GetTabOrder(A.Control) < 0) then
    Tabulador.TabList.Add(A.Control);
end;

{ El UNICO nuevo de un insert suelto que no va soltado (sin tabulador que publicar: un TText, un TRectangle): entra en
  su padre igualmente como lo mete el disenador, por su AddObject y fuera de la lectura. Un TGridPanelLayout le da su
  celda al recibirlo, y leido del fichero se quedaba sin ella; en una tanda ya entraban todos asi (MeteElApartado), y
  el mismo insert daba un form distinto suelto que en tanda (revisor de la 1.38; la 1.37, igual). Su tabulador, como
  lo dejo la carga }
procedure MeteElNuevoSinSoltar(ARaiz: TComponent);
var
  A: TApartado;
begin
  if (Length(GPeticion.Nuevos) <> 1) or SameText(GPeticion.Nuevos[0], GPeticion.Soltado) then
    Exit;
  var C := ComponenteDeRuta(ARaiz, GPeticion.Nuevos[0]);
  if not (C is TControl) or not (C.GetParentComponent is TFmxObject) then
    Exit;
  A.Control := TControl(C);
  A.Padre := TFmxObject(C.GetParentComponent);
  var Tabulador := TControlCrack(C).GetTabStopController;
  A.EnElTabulador := (Tabulador <> nil) and (Tabulador.TabList.GetTabOrder(TControl(C)) >= 0);
  A.Control.Parent := nil;
  MeteElApartado(A, False);
end;

{ Los que FMX ordena juntos con AAlign, desde arriba o desde la izquierda (FMX.Types, AlignObjects):
  Top con TopLeft, TopCenter y TopRight; los Most*, cada uno solo. [] si no es de esos }
function LosQueVanConEl(AAlign: TAlignLayout): TAlignLayouts;
begin
  if AAlign in [TAlignLayout.MostTop, TAlignLayout.MostLeft] then
    Result := [AAlign]
  else if AAlign in VerticalTopStackAlignments then
    Result := VerticalTopStackAlignments - [TAlignLayout.MostTop]
  else if AAlign in HorizontalLeftStackAlignments then
    Result := HorizontalLeftStackAlignments - [TAlignLayout.MostLeft]
  else
    Result := [];
end;

{ El lado en que FMX apila un Align, por su nombre (EjeDetras) }
function EjeDelAlign(AAlign: string): Char;
begin
  var V := GetEnumValue(TypeInfo(TAlignLayout), AAlign);
  if (V >= 0) and (TAlignLayout(V) in VerticalTopStackAlignments) then
    Result := FR_EJE_Y
  else if (V >= 0) and (TAlignLayout(V) in HorizontalLeftStackAlignments) then
    Result := FR_EJE_X
  else
    Result := FR_EJE_NINGUNO;
end;

{ Uno nuevo sin sitio pedido que va alineado arriba o a la izquierda, detras de los que ya hay en
  ese lado (el porque, en EjeDetras) }
procedure PonDetrasDeLosSuyos(ARaiz: TComponent; const ANuevo: string);
var
  Cual: string;
begin
  var C := ComponenteDeRuta(ARaiz, ANuevo);
  if (ANuevo = '') or not (C is TControl) or (TControl(C).Parent = nil) then
    Exit;
  var Nuevo := TControl(C);
  var Eje := EjeDetras(ANuevo, GetEnumName(TypeInfo(TAlignLayout), Ord(Nuevo.Align)), EjeDelAlign, Cual);
  if Eje = FR_EJE_NINGUNO then
    Exit;
  var Juntos := LosQueVanConEl(TAlignLayout(GetEnumValue(TypeInfo(TAlignLayout), Cual)));
  var Donde: Single := -1;
  for var I := 0 to Nuevo.Parent.ChildrenCount - 1 do
    if (Nuevo.Parent.Children[I] <> Nuevo) and (Nuevo.Parent.Children[I] is TControl) then
    begin
      var Otro := TControl(Nuevo.Parent.Children[I]);
      if Otro.Align in Juntos then
        Donde := Max(Donde, (if Eje = FR_EJE_Y then Otro.Position.Y + Otro.Height else Otro.Position.X + Otro.Width));
    end;
  if Donde < 0 then
    Exit;
  if Eje = FR_EJE_Y then
    Nuevo.Position.Y := Donde
  else
    Nuevo.Position.X := Donde;
end;

procedure ComoLoTieneElDisenador(AForm: TForm; ARaiz: TComponent);
begin
  // la raiz donde la tiene el disenador: en diseno, el Top de una form es el de su
  // DesignInfo (el del fichero) solo si tiene Parent (TCommonCustomForm.GetTop), y esta
  // no lo tiene: escribia el Top de la ventana que coloco Windows (DefaultPosOnly), otro
  // en cada proceso - 52 y 78 con 0 en el fichero, medido el 7-dic-2026 - y comparar dos
  // juicios lo tomaba por un cambio. Su Left sale siempre de su DesignInfo
  if ARaiz = AForm then
    AForm.SetBoundsF(AForm.BoundsF.Left, SmallInt(Cardinal(AForm.DesignInfo) shr 16), AForm.BoundsF.Width,
      AForm.BoundsF.Height);
  TFormCrack(AForm).Realign;
end;

var
  GPreparado: Boolean = False;

{ Lo de ESTE proceso, una vez (SirveOAtiende: con --serve, antes de la primera
  peticion; sin el, en la unica): ajeno al DPI antes de cualquier ventana, la
  ventana de aplicacion oculta, la guarda de ventanas, sin dialogos, cualquier
  plataforma de estilo y las clases estandar. Estaba al principio de Main }
procedure PreparaProceso;
begin
  if GPreparado then
    Exit;
  DeclaraAjenoAlDpi;
  // nada en la barra de tareas: la ventana de aplicacion de FMX es la
  // nuestra, oculta (VentanaDeAplicacionOculta), antes de cargar paquetes
  RegisterApplicationHWNDProc(VentanaDeAplicacionOculta); // la copia estatica de FMX; la de los paquetes, Comun
  ArrancaGuardaDeVentanas; // ningun cuadro, ninguna activacion (Comun)
  // nada al escritorio: sin servicio de dialogos, TDialogService no tiene a quien llamar
  TPlatformServices.Current.RemovePlatformService(IFMXDialogService);
  TPlatformServices.Current.RemovePlatformService(IFMXDialogServiceSync);
  TStyleStreaming.SetSupportedPlatformHook(AceptaCualquierPlataforma);
  RegistraEstandar;
  GPreparado := True;
end;

{ UNA peticion: la de la linea de ordenes o, con --serve, la de una linea de la
  entrada. Lo que carga se libera aqui; los paquetes del IDE se quedan }
function Atiende(const AArgs: TArray<string>): Integer;
var
  Cargador: TCargador;
  F: TForm;
  Raiz: TComponent;
  Bmp: TBitmap;
  Reloj: TStopwatch;
  MsCarga, MsPintado, Cargados, Conocidos: Integer;
  R: TRect;
  Escala: Single;
  // mientras lee el form (lo que falle ahi y sea del lector es el fichero:
  // NOTLOADED=) y si lo leido ya se dijo (RespondeFallo, DSGN-061 de la 1.20)
  Cargando, YaLeido: Boolean;
begin
  Cargando := False;
  YaLeido := False;
  if not ArrancaAyudanteCon(AArgs, Result) then
    Exit;
  Cargador := TCargadorFmx.Create;
  F := nil;
  Bmp := nil;
  try
    try
      PreparaProceso;
      Responde(FR_DPI, IntToStr(DeclaraAjenoAlDpi));
      Responde(FR_SESSION, IntToStr(SesionActual));
      Cargados := 0;
      Conocidos := 0;
      if GPeticion.Paquetes = FR_PAQUETES_TODOS then
        CargaPaquetesDelIde(Cargados, Conocidos);
      Reloj := TStopwatch.StartNew;
      Cargando := True;
      F := TForm(LeeConLosPaquetes(Cargador,
        function: TCargador
        begin
          Result := TCargadorFmx.Create;
        end,
        function(ACargador: TCargador; out ARaiz: TComponent): TComponent
        begin
          Result := CreaYLee(ACargador, ARaiz);
        end, Raiz, Cargados, Conocidos));
      Cargando := False;
      MsCarga := Reloj.ElapsedMilliseconds;
      RespondeLoCargado(Cargador, Raiz, Raiz is TFrame, Cargados, Conocidos, TControl, YaLeido);
      // el juez de lo que guarda el IDE (3.11): escrito por TWriter, sin pintar,
      // con el form como lo tiene el disenador (V68, V72)
      if GPeticion.Escribe then
      begin
        // lo que puso el agente, sobre el form YA cargado, como el Inspector del
        // IDE: su clase hace lo suyo (FMX saca de StyledSettings lo cambiado,
        // TTextSettingsInfo.DoTextChanged fuera de csReading; B2 de la 1.28). Antes, uno
        // no visual soltado, rehecho por su constructor como lo crea el IDE; antes aun,
        // el que se borra (--removed), liberado: lo que eso hace en los demas (K15)
        QuitaElBorrado(Raiz);
        RehazElSoltadoNoVisual(Cargador, Raiz, TControl);
        // un insert de varios: cada uno como si se soltara solo, con el form realineado antes
        // del siguiente (en FMX lo que cuelga del form no se alinea hasta que algo lo realinea)
        var Apartados := ApartaLosNuevos(Raiz);
        if not CadaNuevo(Cargador, Raiz,
          procedure(AIndice: Integer; ASeSuelta: Boolean)
          begin
            MeteElApartado(Apartados[AIndice], ASeSuelta);
            PonDetrasDeLosSuyos(Raiz, GPeticion.Nuevos[AIndice]);
          end,
          procedure
          begin
            TFormCrack(F).Realign;
          end) then
        begin
          MeteElNuevoSinSoltar(Raiz);
          SueltaComoElDisenador(Raiz, GPeticion.Soltado);
          PonDetrasDeLosSuyos(Raiz, ElUnicoSinSitio);
          PonLasPuestas(Cargador, Raiz, GPeticion.Puestas);
          RemataLasPuestas(Cargador, Raiz);
        end;
        ComoLoTieneElDisenador(F, Raiz);
        EscribeComoElIde(Raiz);
        Exit;
      end;
      // la escala de pantalla pedida (C2 de la 1.29), la de FMX: la de la ventana FORZADA,
      // que la escena da a todo lo que pinta (los objetos del estilo eligen por ella su
      // bitmap de varias resoluciones), antes del estilo y de pintar nada, y el bitmap a esa
      // escala. Medido en la sonda MideEscala129: igual en un proceso ajeno al DPI y en uno
      // que lo sigue (0,00 %); solo el canvas a escala estira los bitmaps de 1x, y
      // TScaledLayout deja costuras en los de 9 piezas
      Escala := 1;
      if GPeticion.Escala > 0 then
      begin
        Escala := GPeticion.Escala / 100;
        F.HandleNeeded;
        WindowHandleToPlatform(F.Handle).SetForcedScaleForForm(Escala);
      end;
      RespondeEscala(Round(Escala * 100), 100);
      Responde(FR_STYLE, AplicaEstilo(F));
      for var S in GPeticion.Estados do
        AplicaEstadoDeVista(Cargador, Raiz, S); // sus mensajes, con la clase que escribe el fichero
      Reloj := TStopwatch.StartNew;
      Bmp := TBitmap.Create(Round(F.ClientWidth * Escala), Round(F.ClientHeight * Escala));
      Bmp.BitmapScale := Escala;
      if Bmp.Canvas.BeginScene then
      try
        Bmp.Canvas.Clear(TAlphaColors.White);
        F.PaintTo(Bmp.Canvas);
      finally
        Bmp.Canvas.EndScene;
      end
      else
        raise ERender.Create(MsgFmt(SR_RENDER_SIN_ESCENA_FMT, [Bmp.Canvas.ClassName]));
      if GPeticion.NoVisuales then
        Responde(FR_NONVISUAL, IntToStr(DibujaNoVisuales(Raiz, Bmp)));
      if GPeticion.Componente <> '' then
        if RectDe(F, Raiz, GPeticion.Componente, Escala, R) then
          RespondeRect(GPeticion.Componente, R.Left, R.Top, R.Width, R.Height)
        else
          Aviso(MsgFmt(SN_RENDER_SIN_COMPONENTE_FMT, [GPeticion.Componente, Raiz.Name]));
      // las cajas y, si hay salida, la imagen del MISMO render: preview component= pide
      // las dos para decir si el recorte es de verdad el componente (D7 de la 1.29.3)
      if GPeticion.Cajas then
        RespondeCajas(F, Raiz, Cargador);
      if GPeticion.Salida <> '' then
        Bmp.SaveToFile(GPeticion.Salida);
      MsPintado := Reloj.ElapsedMilliseconds;
      RespondeElPintado(FR_FIDELIDAD_CANVAS + ' (' + Bmp.Canvas.ClassName + ')', Bmp.Width, Bmp.Height, MsCarga, MsPintado);
    except
      on E: Exception do
        Result := RespondeFallo(E, Cargador, Cargando, YaLeido);
    end;
  finally
    Bmp.Free;
    F.Free;
    Cargador.Free;
    ParaVigia;
  end;
end;

function Main: Integer;
begin
  Result := SirveOAtiende(PreparaProceso, Atiende);
end;

end.
