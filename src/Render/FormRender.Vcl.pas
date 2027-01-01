unit FormRender.Vcl;

{ DelphiFormRenderVcl: un .dfm -> un PNG de lo que ensena el designer VCL.
  La form se crea en modo diseno sin aparecer en el escritorio, con las
  clases estandar registradas desde este uses (como hace el IDE) y, si el
  dfm trae clases de terceros, con los paquetes de diseno del IDE cargados
  fuera del IDE. Dos captores, elegidos solos (FIDELITY= lo declara):

    window  la ventana EN pantalla pero invisible al ojo y al raton (por
            capas, alfa 1, al fondo, sin activar) y BitBlt de su DC: la
            pintada REAL de cada control, igual al designer. Necesita DWM,
            o sea una sesion interactiva.
    print   la ventana fuera de pantalla y WM_PRINT a cada control en su
            orden Z, recortado a su padre; EDIT/COMBOBOX callan su texto si
            la ventana no es visible (sesion 0) y lo dibuja el impresor.
            Vale desde un servicio; los controles que se pintan a su manera
            salen con aspecto nativo.

  Medidas del 6-oct-2026 en el vault (renderform-sonda-2026-10-06). }

interface

function Main: Integer;

implementation

uses
  FormRender.Comun, FormRender.Textos,
  Lsp.DesignerForma, // INSERT_X, INSERT_Y: donde cae un control nuevo
  Winapi.Windows, Winapi.Messages, Winapi.CommCtrl, Winapi.DwmApi,
  System.Math, System.TypInfo,
  System.SysUtils, System.Classes, System.Diagnostics, System.IOUtils, System.Types,
  Vcl.Forms, Vcl.Controls, Vcl.Graphics, Vcl.Themes, Vcl.Styles,
  Vcl.ExtCtrls, Vcl.ComCtrls, Vcl.StdCtrls, Vcl.Buttons, Vcl.Mask, Vcl.Grids, Vcl.Menus,
  Vcl.ActnList, Vcl.Dialogs, Vcl.ExtDlgs, Vcl.CheckLst, Vcl.ValEdit, Vcl.ToolWin, Vcl.Tabs,
  Vcl.ActnMan, Vcl.ActnCtrls, Vcl.ActnMenus, Vcl.CategoryButtons, Vcl.ButtonGroup,
  // los estilos de las ActionBand que trae Delphi: cada unidad registra el suyo al inicializarse, y nadie mas las
  // nombra. Sin ninguno, un TActionManager reventaba al leerse y el editor del IDE no pedia la unidad del suyo para el
  // uses del form (medido el 1-ene-2027: un programa con uno recien insertado no creaba el form). Con uno solo era peor:
  // el StyleName de otro se cambiaba por ese al guardar, callando (segundo lector de la 1.41)
  Vcl.PlatformDefaultStyleActnCtrls, Vcl.StdStyleActnCtrls, Vcl.XPStyleActnCtrls,
  Vcl.Consts, // SMissingActionBarStyleName, lo que dice la VCL de uno que no esta
  Vcl.WinXCtrls, Vcl.WinXPanels, Vcl.WinXPickers, Vcl.WinXCalendars, Vcl.NumberBox,
  Vcl.TitleBarCtrls, Vcl.ControlList, Vcl.VirtualImageList, Vcl.ImageCollection,
  Vcl.Samples.Spin,
  Vcl.Imaging.pngimage, Vcl.Imaging.jpeg, Vcl.Imaging.GIFImg,
  System.StrUtils;

type
  { Un panel con el nombre de la clase que no existe en ningun paquete }
  TSustituto = class(TPanel)
  end;

  { Una form que NUNCA aparece: el cambio de Showing se traga aqui; la
    ventana y las de sus hijos existen y se ensenan a mano donde conviene }
  TFormOculta = class(TForm)
  private
    FPpiDeLasUnidades: Integer;
  protected
    procedure CMShowingChanged(var Message: TMessage); message CM_SHOWINGCHANGED;
    procedure WMGetMinMaxInfo(var Message: TWMGetMinMaxInfo); message WM_GETMINMAXINFO;
    procedure Loaded; override;
  public
    { El PPI en el que lo leido esta en unidades del fichero: el PixelsPerInch que
      escribe el fichero de un form (el lector lo pone antes de que Loaded lo lleve
      al de la pantalla: en ejecucion uno a 120 queda a 96), o el de esta form
      vacia si lo leido es un frame (que la VCL no escala al leerlo: medido). Lo pone
      quien la crea, y Loaded si se lee en ella (C2 de la 1.29) }
    property PpiDeLasUnidades: Integer read FPpiDeLasUnidades write FPpiDeLasUnidades;
  end;

  TCrackCombo = class(TCustomComboBox);
  TCrackControl = class(TControl);
  TCrackWin = class(TWinControl);

  { Si un padre ESCRIBE a un hijo: lo que da su GetChildren, que es lo que recorre el escritor del IDE }
  TLoEscribe = class
    Buscado: TComponent;
    Esta: Boolean;
    procedure Apunta(AHijo: TComponent);
  end;

  TCargadorVcl = class(TCargador)
  protected
    function ClaseSustituto: TComponentClass; override;
    function CreaSustituto(AOwner: TComponent; const AClase: string): TComponent; override;
    function ClaseFrame: TComponentClass; override;
    function QuienLoAlinea(AComp: TComponent): TComponent; override;
    procedure ParaDeAlinear(AQuien: TComponent; APara: Boolean); override;
    procedure Esconde(AObj: TPersistent); override;
  end;

  { Application.OnException sin cuadro: una excepcion que llegue al bucle de
    mensajes (desde un WM_PRINT, por ejemplo) se apunta y no sale al escritorio }
  TSinCuadro = class
    procedure Excepcion(Sender: TObject; E: Exception);
  end;

  { La lista de estilos de las ActionBand, que dice cuando un form pide uno que no hay (el Ribbon, uno de terceros). La
    VCL se traga ese fallo en diseno (TCustomActionManager.ReadStyleProp), deja el de por defecto y eso es lo que
    escribiria: cuenta como no leido, y quien edita el form conserva su linea }
  TEstilosDeAccion = class(TActionBarStyleList)
  public
    function IndexOf(const S: string): Integer; override;
  end;

procedure TFormOculta.CMShowingChanged(var Message: TMessage);
begin
  // a proposito: ni ShowWindow ni activacion
end;

procedure TFormOculta.WMGetMinMaxInfo(var Message: TWMGetMinMaxInfo);
begin
  // Windows recorta una ventana de primer nivel al escritorio de su sesion, y el del servicio (la sesion
  // 0) es de 1024 x 768: un form de 1600 se cargaba con 1028, y asi se escribian sus alineados y se movian
  // sus anclados (medido en produccion, 23-dic-2026). Un form del disenador es del tamano que dice; los
  // Constraints del suyo, detras: los pone la VCL
  Message.MinMaxInfo^.ptMaxTrackSize := Point(High(SmallInt), High(SmallInt));
  inherited;
end;

procedure TFormOculta.Loaded;
begin
  // antes de que TCustomForm.Loaded (ScaleForCurrentDPI) lo lleve al de la pantalla
  FPpiDeLasUnidades := PixelsPerInch;
  inherited;
end;

var
  // la escala del png respecto al fichero (SCALE=, EnPixeles): la de lo que la VCL no
  // escala, el sitio de un no visual (C2 de la 1.29)
  GPixeles: Integer = 1;
  GUnidades: Integer = 1;

{ Una medida del fichero (el Left/Top de un no visual) en pixeles del png }
function EnPixeles(A: Integer): Integer;
begin
  Result := MulDiv(A, GPixeles, GUnidades);
end;

procedure TSinCuadro.Excepcion(Sender: TObject; E: Exception);
begin
  Aviso(MsgFmt(SN_RENDER_EXCEPCION_BUCLE_FMT, [E.ClassName, E.Message]));
end;

function TEstilosDeAccion.IndexOf(const S: string): Integer;
begin
  Result := inherited IndexOf(S);
  if (Result < 0) and (S <> '') and (GCargadorLeyendo <> nil) then
    GCargadorLeyendo.NoSupoLeer(Exception.ClassName, Format(SMissingActionBarStyleName, [S]));
end;

{ TCargadorVcl }

function TCargadorVcl.ClaseSustituto: TComponentClass;
begin
  Result := TSustituto;
end;

function TCargadorVcl.CreaSustituto(AOwner: TComponent; const AClase: string): TComponent;
begin
  Result := TSustituto.Create(AOwner);
  with TSustituto(Result) do
  begin
    Caption := AClase;
    Color := $00C0C0FF;
    BevelOuter := bvRaised;
    ParentBackground := False;
    ShowCaption := True;
  end;
end;

function TCargadorVcl.ClaseFrame: TComponentClass;
begin
  Result := TFrame;
end;

function TCargadorVcl.QuienLoAlinea(AComp: TComponent): TComponent;
begin
  Result := nil;
  if AComp is TControl then
    Result := TControl(AComp).Parent;
end;

procedure TCargadorVcl.Esconde(AObj: TPersistent);
begin
  if not (AObj is TControl) then
    Exit;
  // en diseno la VCL pinta lo oculto, salvo lo que dice que no (csNoDesignVisible, lo de una pagina que no es la
  // activa). Visible otra vez y a False: con el estilo puesto, y tambien si ya venia oculto del fichero
  var C := TControl(AObj);
  C.Visible := True;
  C.ControlStyle := C.ControlStyle + [csNoDesignVisible];
  C.Visible := False;
end;

procedure TCargadorVcl.ParaDeAlinear(AQuien: TComponent; APara: Boolean);
begin
  if AQuien is TWinControl then
    if APara then
      TWinControl(AQuien).DisableAlign
    else
      TWinControl(AQuien).EnableAlign;
end;

{ Las clases estandar las registra el renderizador desde su uses, como hace
  el IDE con la form que crea; los paquetes quedan para los terceros. }
procedure RegistraEstandar;
begin
  Apunta([TLabel, TEdit, TMemo, TButton, TCheckBox, TRadioButton, TListBox,
    TComboBox, TScrollBar, TGroupBox, TRadioGroup, TPanel, TMainMenu, TPopupMenu, TMenuItem,
    TActionList, TAction, TImageList, TFrame,
    TBitBtn, TSpeedButton, TMaskEdit, TStringGrid, TDrawGrid, TImage,
    TShape, TBevel, TScrollBox, TSplitter, TStaticText, TLabeledEdit, TButtonedEdit,
    TTimer, TPaintBox, TLinkLabel, TCategoryPanelGroup, TCategoryPanel, TGridPanel, TFlowPanel,
    TColorBox, TColorListBox, TControlBar, TTrayIcon, TRadioGroup, TValueListEditor,
    TCheckListBox, TTabSet, TControlList,
    TPageControl, TTabSheet, TTabControl, TToolBar, TToolButton, TStatusBar,
    TTrackBar, TProgressBar, TDateTimePicker, TTreeView, TListView, TRichEdit, TUpDown,
    TMonthCalendar, THotKey, TAnimate, TCoolBar, THeaderControl, TPageScroller, TComboBoxEx,
    TSplitView, TRelativePanel, TToggleSwitch, TActivityIndicator, TSearchBox,
    TCardPanel, TCard, TDatePicker, TTimePicker, TCalendarView, TCalendarPicker, TNumberBox,
    TTitleBarPanel, TVirtualImageList, TImageCollection,
    TActionManager, TActionMainMenuBar, TActionToolBar,
    TCategoryButtons, TButtonGroup, TSpinEdit, TSpinButton,
    TOpenDialog, TSaveDialog, TOpenTextFileDialog, TSaveTextFileDialog, TOpenPictureDialog,
    TSavePictureDialog, TFontDialog, TColorDialog, TPrintDialog, TPrinterSetupDialog,
    TFindDialog, TReplaceDialog, TPageSetupDialog, TTaskDialog, TFileOpenDialog, TFileSaveDialog]);
end;

{ Sesion 0: la ventana nunca "es visible" (IsWindowVisible False con
  WS_VISIBLE puesto) y el EDIT y el COMBOBOX nativos callan su texto en
  WM_PRINTCLIENT. El impresor lo dibuja con la fuente del control en el
  rectangulo donde lo pintaria Windows. Vacio, su texto de ayuda (TextHint),
  en gris, como Windows: callaba tambien y el preview del servicio ensenaba
  en blanco el edit y el combo que el IDE ensena con su pista (C9 de la 1.29,
  medido en el servicio). Un memo no: Windows no pone pista a un edit de
  varias lineas (y TMemo no la publica). }
procedure DibujaTextoCallado(AControl: TWinControl; DC: HDC);
var
  R: TRect;
  Info: TComboBoxInfo;
  Texto: string;
  HF: HFONT;
  Viejo: HGDIOBJ;
  Margen: Integer;
  Flags: UINT;
  Pista: string;
  Color: TColor;
begin
  Pista := '';
  if IsWindowVisible(AControl.Handle) then
    Exit;
  if AControl is TCustomEdit then
  begin
    Texto := TCustomEdit(AControl).Text;
    if not (AControl is TCustomMemo) then
      Pista := TCustomEdit(AControl).TextHint;
    GetClientRect(AControl.Handle, R);
    OffsetRect(R, (AControl.Width - R.Width) div 2, (AControl.Height - R.Height) div 2);
    Margen := LoWord(SendMessage(AControl.Handle, EM_GETMARGINS, 0, 0));
    Inc(R.Left, Margen + 1);
    if AControl is TCustomMemo then
      Flags := DT_LEFT or DT_TOP or DT_WORDBREAK or DT_NOPREFIX or DT_EDITCONTROL
    else
      Flags := DT_LEFT or DT_VCENTER or DT_SINGLELINE or DT_NOPREFIX;
  end
  else if AControl is TCustomComboBox then
  begin
    Texto := TCrackCombo(AControl).Text;
    Pista := TCustomComboBox(AControl).TextHint;
    FillChar(Info, SizeOf(Info), 0);
    Info.cbSize := SizeOf(Info);
    if not GetComboBoxInfo(AControl.Handle, Info) then
      Exit;
    R := Info.rcItem;
    OffsetRect(R, (AControl.Width - AControl.ClientWidth) div 2, (AControl.Height - AControl.ClientHeight) div 2);
    Inc(R.Left, 3);
    Flags := DT_LEFT or DT_VCENTER or DT_SINGLELINE or DT_NOPREFIX;
  end
  else
    Exit;
  Color := clWindowText;
  if Texto = '' then
  begin
    Texto := Pista;
    Color := clGrayText;
  end;
  if Texto = '' then
    Exit;
  HF := HFONT(SendMessage(AControl.Handle, WM_GETFONT, 0, 0));
  Viejo := 0;
  if HF <> 0 then
    Viejo := SelectObject(DC, HF);
  SetBkMode(DC, TRANSPARENT);
  SetTextColor(DC, ColorToRGB(Color));
  DrawText(DC, PChar(Texto), Length(Texto), R, Flags);
  if Viejo <> 0 then
    SelectObject(DC, Viejo);
end;

{ WM_PRINT a cada ventana SIN PRF_CHILDREN, en el orden Z de la VCL, con el
  origen del DC en su posicion respecto al cliente de la form y el recorte a
  su rectangulo (DefWindowProc con PRF_CHILDREN imprime cada hijo entero sin
  recortarlo al padre). Los graficos (TLabel, TSpeedButton) los pinta su
  padre en WM_PRINTCLIENT. }
procedure ImprimeArbol(AForm: TForm; AControl: TWinControl; DC: HDC);
var
  WR: TRect;
  P: TPoint;
  Save: Integer;
begin
  if not AControl.HandleAllocated then
    Exit;
  GetWindowRect(AControl.Handle, WR);
  P := AForm.ScreenToClient(WR.TopLeft);
  Save := SaveDC(DC);
  try
    SetWindowOrgEx(DC, -P.X, -P.Y, nil);
    IntersectClipRect(DC, 0, 0, WR.Width, WR.Height);
    SendMessage(AControl.Handle, WM_PRINT, DC, PRF_CLIENT or PRF_NONCLIENT or PRF_ERASEBKGND);
    DibujaTextoCallado(AControl, DC);
    // los que la VCL MUESTRA (Showing, de UpdateShowing): en diseno tambien los de
    // Visible = False, como el disenador del IDE y como los pinta window. Por Visible
    // print se saltaba un panel oculto que window pintaba (Hermes, dirigido de la 1.29;
    // medido: rojo en window, blanco en print)
    for var I := 0 to AControl.ControlCount - 1 do
      if (AControl.Controls[I] is TWinControl) and TWinControl(AControl.Controls[I]).Showing then
        ImprimeArbol(AForm, TWinControl(AControl.Controls[I]), DC);
  finally
    RestoreDC(DC, Save);
  end;
end;

function HayDwm: Boolean;
var
  B: BOOL;
begin
  Result := Succeeded(DwmIsCompositionEnabled(B)) and B;
end;

{ Visible := True crea las ventanas hijas (UpdateShowing; con Visible=False
  no existen y nada las enumera). Luego la ventana se ensena sin activar:
  por capas EN pantalla (window) o fuera de pantalla como tool window (print). }
procedure Muestra(AForm: TForm; AWindow: Boolean);
var
  Ex: NativeInt;
begin
  AForm.HandleNeeded;
  Ex := GetWindowLong(AForm.Handle, GWL_EXSTYLE) or WS_EX_TOOLWINDOW or WS_EX_NOACTIVATE;
  if AWindow then
    Ex := Ex or WS_EX_LAYERED or WS_EX_TRANSPARENT;
  SetWindowLong(AForm.Handle, GWL_EXSTYLE, Ex);
  if AWindow then
  begin
    SetLayeredWindowAttributes(AForm.Handle, 0, 1, LWA_ALPHA);
    SetWindowPos(AForm.Handle, HWND_BOTTOM, 0, 0, 0, 0, SWP_NOSIZE or SWP_NOACTIVATE);
  end
  else
    SetWindowPos(AForm.Handle, 0, -32000, -32000, 0, 0, SWP_NOSIZE or SWP_NOZORDER or SWP_NOACTIVATE);
  AForm.Visible := True;
  ShowWindow(AForm.Handle, SW_SHOWNOACTIVATE);
  if not IsWindowVisible(AForm.Handle) then
    SetWindowPos(AForm.Handle, 0, 0, 0, 0, 0,
      SWP_NOMOVE or SWP_NOSIZE or SWP_NOZORDER or SWP_NOACTIVATE or SWP_SHOWWINDOW);
end;

procedure Repinta(AForm: TForm);
begin
  RedrawWindow(AForm.Handle, nil, 0, RDW_INVALIDATE or RDW_ERASE or RDW_UPDATENOW or RDW_ALLCHILDREN);
end;

{ La ventana, a mano, como Muestra la ensena; la VCL no: no esconde un hijo
  MDI sin padre (TCustomForm.VisibleChanging lanza 'Cannot hide an MDI Child
  Form' sin mirar csDesigning; ni su BeforeDestruction lo intenta), y el render
  entero fallaba con la imagen ya hecha - DSGN-061 tambien por el servidor (C9
  de la 1.29: los hijos MDI de los Samples). }
procedure Esconde(AForm: TForm);
begin
  ShowWindow(AForm.Handle, SW_HIDE);
end;

{ El bitmap del cliente de la form con uno de los dos captores. Devuelve el
  captor que de verdad se uso (window puede caer a print). }
function Captura(AForm: TForm; const ACaptor: string; out AUsado: string): TBitmap;
var
  DC: HDC;
  Bien: Boolean;
begin
  AUsado := ACaptor;
  Result := TBitmap.Create;
  Result.PixelFormat := pf24bit;
  Result.SetSize(AForm.ClientWidth, AForm.ClientHeight);
  // como GetFormImage: el DC de un TBitmap se recicla si no esta bloqueado
  Result.Canvas.Lock;
  try
    Result.Canvas.Brush.Color := AForm.Color;
    Result.Canvas.FillRect(Rect(0, 0, Result.Width, Result.Height));
    Bien := False;
    if ACaptor = FR_FIDELIDAD_WINDOW then
    begin
      DC := GetDC(AForm.Handle);
      try
        Bien := BitBlt(Result.Canvas.Handle, 0, 0, Result.Width, Result.Height, DC, 0, 0, SRCCOPY);
        if not Bien then
          Aviso(MsgFmt(SN_RENDER_PINTADA_NO_COPIADA_FMT, [SysErrorMessage(GetLastError)]));
      finally
        ReleaseDC(AForm.Handle, DC);
      end;
    end;
    if not Bien then
    begin
      AUsado := FR_FIDELIDAD_PRINT;
      ImprimeArbol(AForm, AForm, Result.Canvas.Handle);
    end;
  finally
    Result.Canvas.Unlock;
  end;
end;

{ La fuente del nombre de un no visual: con la que lo pinta DibujaNoVisuales y
  con la que mide RectDe }
procedure FuenteDeNoVisual(ACanvas: TCanvas);
begin
  ACanvas.Font.Name := 'Segoe UI';
  ACanvas.Font.Size := 7;
  ACanvas.Font.Height := EnPixeles(ACanvas.Font.Height);
end;

{ Lo que ocupa C en pixeles del png, con el nombre MEDIDO por ACanvas (con
  FuenteDeNoVisual): lo que pinta DibujaNoVisuales y lo que da RectDe, de aqui
  (FormRender.Comun.CajaDeNoVisual) }
function CajaDe(C: TComponent; ACanvas: TCanvas): TCajaDeNoVisual;
begin
  var P := PosicionDeNoVisual(C);
  // el nombre, un pixel bajo el icono (TextOut en R.Bottom + 1)
  Result := CajaDeNoVisual(TRectF.Create(EnPixeles(P.X), EnPixeles(P.Y), EnPixeles(P.X + LADO_DE_NO_VISUAL),
    EnPixeles(P.Y + LADO_DE_NO_VISUAL)), ACanvas.TextWidth(C.Name), ACanvas.TextHeight(C.Name), 1);
end;

{ Los no visuales como los ensena el designer: su icono en un recuadro en el
  Left/Top que guarda el dfm y el nombre debajo. Cuenta los dibujados. }
function DibujaNoVisuales(ARaiz: TComponent; ABmp: TBitmap): Integer;
var
  Png: TBytes;
  Imagen: TPngImage;
  M: TMemoryStream;
  R: TRect;
  Caja: TCajaDeNoVisual;
begin
  Result := 0;
  ABmp.Canvas.Lock;
  try
    FuenteDeNoVisual(ABmp.Canvas);
    for var C in NoVisualesDe(ARaiz, TControl) do
    begin
      Caja := CajaDe(C, ABmp.Canvas);
      R := Caja.Icono.Round;
      ABmp.Canvas.Brush.Color := clWindow;
      ABmp.Canvas.Pen.Color := clGray;
      ABmp.Canvas.Rectangle(R);
      if IconoPngDeClase(ClaseDeNoVisual(C), Png) then
      begin
        Imagen := TPngImage.Create;
        M := TMemoryStream.Create;
        try
          M.WriteBuffer(Png[0], Length(Png));
          M.Position := 0;
          Imagen.LoadFromStream(M);
          ABmp.Canvas.StretchDraw(Rect(R.Left + 2, R.Top + 2, R.Right - 2, R.Bottom - 2), Imagen);
        finally
          M.Free;
          Imagen.Free;
        end;
      end
      else
      begin
        // sin icono en ningun paquete: las iniciales de la clase
        ABmp.Canvas.Brush.Style := bsClear;
        var Ini := ClaseDeNoVisual(C).Substring(1, 3);
        ABmp.Canvas.TextOut(R.Left + (R.Width - ABmp.Canvas.TextWidth(Ini)) div 2,
          R.Top + (R.Height - ABmp.Canvas.TextHeight(Ini)) div 2, Ini);
        ABmp.Canvas.Brush.Style := bsSolid;
      end;
      ABmp.Canvas.Brush.Style := bsClear;
      // en su caja, la de RectDe: el pixel en el que empieza, hacia fuera
      var Donde := RectHaciaFuera(Caja.Nombre);
      ABmp.Canvas.TextOut(Donde.Left, Donde.Top, C.Name);
      ABmp.Canvas.Brush.Style := bsSolid;
      Inc(Result);
    end;
  finally
    ABmp.Canvas.Unlock;
  end;
end;

{ El rectangulo de un componente en el PNG (el cliente de la form). El
  nombre como lee la RTL una referencia (FindNestedComponent): Marco1.LblAviso
  es uno de dentro de un frame inline (revision de la 1.17.0: DSGN-066) }
function RectDe(AForm: TForm; ARaiz: TComponent; const ANombre: string; out R: TRect): Boolean;
var
  C: TComponent;
  P: TPoint;
begin
  Result := False;
  C := ComponenteDeRuta(ARaiz, ANombre);
  if C = nil then
    C := ComponenteDeRuta(AForm, ANombre);
  if C = nil then
    Exit;
  if C is TControl then
  begin
    R := TControl(C).BoundsRect;
    if (TControl(C).Parent <> nil) and (TControl(C).Parent <> AForm) then
    begin
      P := TControl(C).Parent.ClientToParent(R.TopLeft, AForm);
      R := Rect(P.X, P.Y, P.X + R.Width, P.Y + R.Height);
    end;
    Result := True;
  end
  else
    // un no visual esta en la imagen solo si se dibujan (nonvisual=true) y es
    // de la raiz, como en el designer: el de un frame metido no se ensena, y
    // su "rect" era un trozo de form cualquiera (segunda revision de la 1.17.0)
    // la caja, la que pinta DibujaNoVisuales: el icono y su nombre, medido con su
    // fuente en un canvas de medir
    if GPeticion.NoVisuales then
      for var N in NoVisualesDe(ARaiz, TControl) do
        if N = C then
        begin
          var Medidor := TBitmap.Create;
          try
            FuenteDeNoVisual(Medidor.Canvas);
            R := RectHaciaFuera(CajaDe(C, Medidor.Canvas).Caja);
          finally
            Medidor.Free;
          end;
          Exit(True);
        end;
end;

{ Si la VCL pinta a C, en el form como esta: en diseno, tambien lo oculto }
function SePinta(C: TControl): Boolean;
begin
  Result := C.Visible or ((csDesigning in C.ComponentState) and not (csNoDesignVisible in C.ControlStyle));
end;

{ Lo que hay encima de todo en el punto P (del cliente de AEn), sin contar lo que deja ver lo de debajo: un control
  grafico que no pinta su caja entera (un TBevel, un TLabel transparente), salvo que sea ABuscado. Los de ventana van
  encima de los graficos, y de cada clase, el ultimo: el orden de Controls }
function ElDeEncima(AEn: TWinControl; const P: TPoint; ABuscado: TControl): TControl;
begin
  Result := nil;
  for var I := AEn.ControlCount - 1 downto 0 do
  begin
    var C := AEn.Controls[I];
    if not SePinta(C) or not PtInRect(C.BoundsRect, P) or
       (not (C is TWinControl) and (C <> ABuscado) and not (csOpaque in C.ControlStyle)) then
      Continue;
    if C is TWinControl then
      Result := ElDeEncima(TWinControl(C), C.ParentToClient(P, AEn), ABuscado);
    if Result = nil then
      Result := C;
    Exit;
  end;
end;

{ NOTSHOWN= y COVEREDBY=, del componente que se pide: el recorte ensena su SITIO, y lo que se ve ahi puede ser de
  otro (informe de campo del 30-dic-2026: un boton debajo de tres paneles). Tapado, si en ninguno de nueve puntos
  suyos es el, o algo suyo, lo de encima: uno a medias se ve }
procedure RespondeSiSeVe(AForm: TForm; ARaiz, AComp: TComponent);
var
  C: TControl;

  { El --state que ensena a X: el de la pagina activa de su padre, si la tiene (la propiedad Active... que publica y es
    de la clase de X: ActivePage de un TPageControl, ActiveCard de un TCardPanel, cuya tarjeta no publica Visible); si
    no, su Visible }
  function ComoSeEnsena(X: TControl): string;
  var
    Props: PPropList;
  begin
    Result := PuestaDeRuta(RutaDeComponente(ARaiz, X) + '.Visible', 'True');
    if X.Parent = nil then
      Exit;
    var N := GetPropList(X.Parent, Props);
    try
      for var I := 0 to N - 1 do
        if (Props^[I].PropType^.Kind = tkClass) and StartsText('Active', GetPropName(Props^[I])) and
           X.InheritsFrom(GetTypeData(Props^[I].PropType^)^.ClassType) then
          Exit(PuestaDeRuta(RutaDeComponente(ARaiz, X.Parent) + '.' + GetPropName(Props^[I]), X.Name));
    finally
      if N > 0 then
        FreeMem(Props);
    end;
  end;

  // si APadre es C o lo contiene
  function LoContiene(APadre: TControl): Boolean;
  begin
    var X := C;
    while (X <> nil) and (X <> APadre) do
      X := X.Parent;
    Result := X <> nil;
  end;

begin
  if not (AComp is TControl) then
    Exit;
  C := TControl(AComp);
  var X := C;
  while (X <> nil) and (X <> AForm) do
  begin
    if not SePinta(X) then
    begin
      Responde(FR_NOT_SHOWN, RutaDeComponente(ARaiz, X) + FR_ESTADO_SEP + ComoSeEnsena(X));
      Exit;
    end;
    X := X.Parent;
  end;
  if (C.Parent = nil) or (C.Width <= 0) or (C.Height <= 0) then
    Exit;
  var Encima: TArray<string> := [];
  for var I := 0 to 2 do
    for var J := 0 to 2 do
    begin
      var P := Point(C.Left + (2 * I + 1) * C.Width div 6, C.Top + (2 * J + 1) * C.Height div 6);
      if C.Parent <> AForm then
        P := C.Parent.ClientToParent(P, AForm);
      var Otro := ElDeEncima(AForm, P, C);
      if (Otro = nil) or LoContiene(Otro) then
        Exit; // el, o el fondo de los suyos: algo suyo se ve, o cae fuera de lo que se ve de su padre
      // el que lo tapa, dentro del que contiene a los dos
      while (Otro.Parent <> nil) and not LoContiene(Otro.Parent) do
        Otro := Otro.Parent;
      if Otro.Parent = C then
        Exit; // algo de dentro de el
      var Quien := RutaDeComponente(ARaiz, Otro);
      if Quien = '' then
        Quien := Otro.ClassName;
      if not MatchText(Quien, Encima) then
        Encima := Encima + [Quien];
    end;
  Responde(FR_COVERED_BY, string.Join(FR_LISTA_SEP, Encima));
end;

{ Donde queda cada control del form ya mostrado, en coordenadas del cliente de la form:
  lo que resuelve la VCL, no lo que dice el texto (V24 de la 1.24). }
procedure RespondeCajas(AForm: TForm; ARaiz: TComponent; ACargador: TCargador);

  procedure De(APadre: TWinControl);
  begin
    for var I := 0 to APadre.ControlCount - 1 do
    begin
      var C := APadre.Controls[I];
      var P := C.BoundsRect.TopLeft;
      if APadre <> AForm then
        P := APadre.ClientToParent(P, AForm);
      var Ruta := RutaDeComponente(ARaiz, C);
      if Ruta <> '' then
      begin
        // y donde esta escrito: el de dentro de un frame, en el fichero del frame
        var EnFichero: string;
        var Fichero := ACargador.EscritoEn(C, EnFichero);
        RespondeCaja(Ruta, ACargador.ClaseEscrita(C, ARaiz),
          (if (APadre = AForm) or (APadre = ARaiz) then '' else RutaDeComponente(ARaiz, APadre)),
          P.X, P.Y, C.Width, C.Height, C.Visible, '', Fichero, EnFichero, '');
      end;
      if C is TWinControl then
        De(TWinControl(C));
    end;
  end;

begin
  if ARaiz is TWinControl then
    De(TWinControl(ARaiz));
end;

procedure GuardaPng(ABmp: TBitmap; const APng: string);
var
  Png: TPngImage;
begin
  Png := TPngImage.Create;
  try
    Png.Assign(ABmp);
    Png.SaveToFile(APng);
  finally
    Png.Free;
  end;
end;

{ Crea la form y lee el fichero (form o frame) en ella. En modo diseno, como
  el designer, salvo con un estilo .vsf: el motor de estilos de la VCL no
  viste a un control con csDesigning (por eso el designer VCL pinta sin
  estilo; medido con Carbon.vsf), asi que con --style la form va sin el. }
function CreaYLee(ACargador: TCargador; ADesigning: Boolean; out ARaiz: TComponent): TForm;
var
  Frame: TFrame;
  Cab: TCabecera;
begin
  // el grupo de clases de la VCL, como lo activa el designer VCL del IDE: cada
  // unidad FMX de un paquete cargado activa el suyo al inicializarse
  // (RegisterFmxClasses, FMX.Types), y GetClass solo busca en el activo - un
  // TCalendar o un TMediaPlayer salian los de FMX (corpus, 18-oct-2026)
  ActivateClassGroup(Vcl.Controls.TControl);
  Cab := Cabecera(GPeticion.Path);
  Result := TFormOculta.CreateNew(nil);
  // el de la form vacia; si se lee un form en ella, su Loaded pone el del fichero
  TFormOculta(Result).PpiDeLasUnidades := Result.PixelsPerInch;
  try
    if ADesigning then
      PonEnDiseno(Result);
    if EsFrame(GPeticion.Path, Cab.Clase, TFrame) then // el que se crea aqui abajo
    begin
      Frame := TFrame.Create(Result);
      if ADesigning then
        PonEnDiseno(Frame);
      ARaiz := Frame;
      ACargador.LeeRaiz(GPeticion.Path, Cab.Nombre, Frame);
      Result.ClientWidth := Frame.Width;
      Result.ClientHeight := Frame.Height;
      Frame.Parent := Result;
      Frame.Left := 0;
      Frame.Top := 0;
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

var
  GPreparado: Boolean = False;
  GSinCuadro: TSinCuadro = nil; // el OnException de la aplicacion: vive con el proceso

{ Lo de ESTE proceso, una vez (SirveOAtiende: con --serve, antes de la primera
  peticion; sin el, en la unica): ajeno al DPI antes de cualquier ventana, la
  guarda de ventanas, ninguna excepcion en un cuadro, sin pistas y las clases
  estandar. Estaba al principio de Main }
procedure PreparaProceso;
begin
  if GPreparado then
    Exit;
  DeclaraAjenoAlDpi;
  ArrancaGuardaDeVentanas; // ningun cuadro, ninguna activacion (Comun; FireDAC, 19-oct-2026)
  if GSinCuadro = nil then
    GSinCuadro := TSinCuadro.Create;
  Application.OnException := GSinCuadro.Excepcion;
  if not (ActionBarStyles is TEstilosDeAccion) then
  begin
    var DeLaVcl := ActionBarStyles;
    var Nuestra := TEstilosDeAccion.Create;
    Nuestra.Assign(DeLaVcl);
    ActionBarStyles := Nuestra;
    DeLaVcl.Free;
  end;
  Application.ShowHint := False;
  RegistraEstandar;
  // ALIGNED= dice por ella si un control es de ventana o grafico (P4 del revisor del diff de la 1.32.0)
  GClaseDeVentana := TWinControl;
  GPreparado := True;
end;

{ --new en un form a otro PPI que 96 (el porque, donde se llama). De varios (--new repetido,
  1.38), cada uno el suyo: con isDpiChange la VCL no escala a los de dentro }
procedure EscalaLosNuevos(AForm: TForm; ARaiz: TComponent);
begin
  var Ppi := TFormOculta(AForm).PpiDeLasUnidades;
  if Ppi = Screen.DefaultPixelsPerInch then
    Exit;
  for var N in GPeticion.Nuevos do
  begin
    var C := ComponenteDeRuta(ARaiz, N);
    if not (C is TControl) or (C is TCustomFrame) then
      Continue;
    var Sitio := TControl(C).BoundsRect.TopLeft;
    TControl(C).SetBounds(0, 0, TControl(C).Width, TControl(C).Height);
    TCrackControl(C).ChangeScale(Ppi, Screen.DefaultPixelsPerInch, True);
    TControl(C).SetBounds(Sitio.X, Sitio.Y, TControl(C).Width, TControl(C).Height);
  end;
end;

procedure TLoEscribe.Apunta(AHijo: TComponent);
begin
  if AHijo = Buscado then
    Esta := True;
end;

{ --new y --dropped en un padre que guarda a sus hijos en una COLECCION (un TGridPanel, un TRelativePanel, un
  TStackPanel): leido del texto, entra con el form cargandose y su padre no lo apunta; su escritor escribe solo los
  de su ControlCollection, y el IDE lo quitaba al guardar el form (al ejecutar salia en 10,10, fuera de su celda;
  revisor de la 1.38, la 1.37 igual). Soltado en el disenador si entra: el padre lo adopta al recibirlo fuera de la
  carga (CM_CONTROLCHANGE). Asi que a cada uno de esos que su padre no escribe se le vuelve a dar su padre, que es
  soltarlo. EL juez de "no lo escribe" es el propio padre, su GetChildren; si tras eso sigue sin escribirlo, no es
  suyo y lo dice quien llama (el escritor no lo saca). Solo los de esta peticion: uno que ya estaba asi en el
  fichero no se toca }
{ ...y el que llega de OTRO padre de esos (set parent= desde un TGridPanel): leido del texto, el viejo lo sigue
  teniendo en su coleccion - su elemento sigue escrito - y lo escribe tambien; el IDE guardaba el control DOS veces
  y lo guardado ya no se leia (rev8 de la 1.38, medido). A cada contenedor que lo escribe sin ser su padre se le
  dice lo que la VCL le dice cuando un control se va de el (TWinControl.RemoveControl): con eso lo quita de la
  suya. EL juez de "lo escribe" es, otra vez, su GetChildren }
procedure SueltaDeQuienYaNoEsSuPadre(ARaiz: TComponent; AControl: TControl);

  procedure Mira(AOtro: TComponent);
  begin
    if not (AOtro is TWinControl) or (AOtro = AControl) or (AOtro = AControl.Parent) then
      Exit;
    var Q := TLoEscribe.Create;
    try
      Q.Buscado := AControl;
      TCrackWin(AOtro).GetChildren(Q.Apunta, ARaiz);
      if Q.Esta then
        TWinControl(AOtro).Perform(CM_CONTROLCHANGE, WPARAM(AControl), LPARAM(False));
    finally
      Q.Free;
    end;
  end;

begin
  Mira(ARaiz);
  for var I := 0 to ARaiz.ComponentCount - 1 do
    Mira(ARaiz.Components[I]);
end;

procedure AdoptaLosNuevos(ARaiz: TComponent);
begin
  for var N in GPeticion.Nuevos + GPeticion.Soltados + [GPeticion.Soltado] do
  begin
    if N = '' then
      Continue;
    var C := ComponenteDeRuta(ARaiz, N);
    if not (C is TControl) or (TControl(C).Parent = nil) then
      Continue;
    SueltaDeQuienYaNoEsSuPadre(ARaiz, TControl(C));
    var Padre := TControl(C).Parent;
    var Q := TLoEscribe.Create;
    try
      Q.Buscado := C;
      TCrackWin(Padre).GetChildren(Q.Apunta, ARaiz);
      if Q.Esta then
        Continue;
    finally
      Q.Free;
    end;
    TControl(C).Parent := nil;
    try
      TControl(C).Parent := Padre;
    except
      // su padre no lo quiere (una rejilla de tamano fijo, llena): se queda sin el - el escritor no lo saca - y se
      // dice como lo que un lector salta sin dueno, que es como quien llama sabe que con el el form no carga
      on E: Exception do
        RespondeIgnorada(EnCabezaYPartes(E.ClassName, '', E.Message));
    end;
  end;
end;

{ Los de un insert de varios (--new repetido) cuya clase nace alineada (un TSplitter, un TToolBar,
  un TStatusBar), sin alinear hasta que les toca: el Align de cada uno, en su orden; [] si no hay
  varios. Leidos todos de una vez se alineaban en la carga, delante de los que reciben el suyo
  por --set, y el splitter de [panel alLeft, splitter, panel alClient] quedaba en el borde del
  form (revisor de la 1.38, medido). Y en su sitio de recien puesto: alNone los deja donde los
  alineo la carga, y entre dos barras el orden sale de ahi (medido: la segunda, debajo de la
  primera y no encima, como suelta).
  Uno que nace alClient (un TTabSheet, una TCard) no compite por un borde y se queda: oculto, no
  volvia a coger su tamano, y la segunda pestana de una tanda se guardaba con DesignSize 0,0
  (medido). Del ultimo al primero, como se deshace }
function DesalineaLosNuevos(ARaiz: TComponent): TArray<TAlign>;
begin
  Result := [];
  if Length(GPeticion.Nuevos) < 2 then
    Exit;
  SetLength(Result, Length(GPeticion.Nuevos));
  for var I := High(Result) downto 0 do
  begin
    var C := ComponenteDeRuta(ARaiz, GPeticion.Nuevos[I]);
    if not (C is TControl) then
      raise ERender.Create(MsgFmt(SR_RENDER_ESTADO_SIN_COMPONENTE_FMT, [GPeticion.Nuevos[I]]));
    Result[I] := TControl(C).Align;
    if Result[I] = alClient then
      Result[I] := alNone;
    if Result[I] <> alNone then
    begin
      TControl(C).Align := alNone;
      TControl(C).SetBounds(INSERT_X, INSERT_Y, TControl(C).Width, TControl(C).Height);
    end;
  end;
end;

{ El lado en que la VCL apila un Align, por su nombre (EjeDetras) }
function EjeDelAlign(AAlign: string): Char;
begin
  var V := GetEnumValue(TypeInfo(TAlign), AAlign);
  if V = Ord(alTop) then
    Result := FR_EJE_Y
  else if V = Ord(alLeft) then
    Result := FR_EJE_X
  else
    Result := FR_EJE_NINGUNO;
end;

{ Uno nuevo sin sitio pedido que va alineado arriba o a la izquierda, detras de los que ya hay en
  ese lado (el porque, en EjeDetras). AAlign: el que tiene o el que se le va a devolver }
procedure PonDetrasDeLosSuyos(ARaiz: TComponent; const ANuevo: string; AAlign: TAlign);
var
  Cual: string;
begin
  var C := ComponenteDeRuta(ARaiz, ANuevo);
  if (ANuevo = '') or not (C is TControl) or (TControl(C).Parent = nil) then
    Exit;
  var Nuevo := TControl(C);
  var Eje := EjeDetras(ANuevo, GetEnumName(TypeInfo(TAlign), Ord((if AAlign <> alNone then AAlign else Nuevo.Align))),
    EjeDelAlign, Cual);
  if Eje = FR_EJE_NINGUNO then
    Exit;
  var Donde := -1;
  for var I := 0 to Nuevo.Parent.ControlCount - 1 do
  begin
    var Otro := Nuevo.Parent.Controls[I];
    if (Otro <> Nuevo) and SameText(GetEnumName(TypeInfo(TAlign), Ord(Otro.Align)), Cual) then
      Donde := Max(Donde, (if Eje = FR_EJE_Y then Otro.Top + Otro.Height else Otro.Left + Otro.Width));
  end;
  if Donde < 0 then
    Exit;
  if Eje = FR_EJE_Y then
    Nuevo.Top := Donde
  else
    Nuevo.Left := Donde;
end;

{ --dropped de un control: el ultimo del tabulador de su padre (el porque, donde se llama). APendientes, los de
  una tanda que aun no han entrado: se quedan detras de el. Contaban como si ya estuvieran, y el TabOrder=1 que
  pedia el agente para el tercero acababa en 0 al irse al final los de delante (revisor de la 1.38; FMX los aparta,
  ApartaLosNuevos) }
procedure SueltaEnElTabulador(ARaiz: TComponent; const ASoltado: string; const APendientes: TArray<string> = nil);
begin
  if ASoltado = '' then
    Exit;
  var C := ComponenteDeRuta(ARaiz, ASoltado);
  if not (C is TWinControl) then
    Exit;
  TWinControl(C).TabOrder := High(TTabOrder);
  for var P in APendientes do
  begin
    var Otro := ComponenteDeRuta(ARaiz, P);
    if (Otro is TWinControl) and (TWinControl(Otro).Parent = TWinControl(C).Parent) then
      TWinControl(Otro).TabOrder := High(TTabOrder);
  end;
end;

{ La unidad del estilo de una ActionBand (GUnidadQueUsa): sin ella en el uses no hay ninguno registrado, y un programa
  con un TActionManager no crea el form (una violacion de acceso al leer StyleName). El IDE la pone al soltarlo, y ningun
  editor de seleccion de sus paquetes la pide (medido el 1-ene-2027). La dice el estilo que lleva puesto }
function UnidadDeSuEstilo(AObj: TComponent): string;
begin
  Result := '';
  var Estilo: TActionBarStyle := nil;
  if AObj is TCustomActionManager then
    Estilo := TActionManager(AObj).Style
  else if AObj is TCustomActionBar then
    Estilo := TCustomActionBar(AObj).Style;
  if Estilo <> nil then
    Result := Estilo.UnitName;
end;

{ UNA peticion: la de la linea de ordenes o, con --serve, la de una linea de la
  entrada. Lo que carga se libera aqui; los paquetes del IDE se quedan }
function Atiende(const AArgs: TArray<string>): Integer;
var
  Captor, Usado: string;
  Cargador: TCargador;
  F: TForm;
  Raiz: TComponent;
  Bmp: TBitmap;
  Reloj: TStopwatch;
  MsCarga, MsPintado, Cargados, Conocidos, N: Integer;
  R: TRect;
  Designing: Boolean;
  // mientras lee el form (lo que falle ahi y sea del lector es el fichero:
  // NOTLOADED=) y si lo leido ya se dijo (RespondeFallo, DSGN-061 de la 1.20)
  Cargando, YaLeido: Boolean;
begin
  Cargando := False;
  YaLeido := False;
  if not ArrancaAyudanteCon(AArgs, Result) then
    Exit;
  Cargador := TCargadorVcl.Create;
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
      // estilo VCL: .vsf por TStyleManager, el mecanismo global de la VCL
      if (GPeticion.Estilo <> '') and not SameText(GPeticion.Estilo, FR_ESTILO_NINGUNO) then
      begin
        if not TFile.Exists(GPeticion.Estilo) then
          raise ERender.Create(MsgFmt(SR_RENDER_NO_EXISTE_FMT, [MsgFmt(SF_RENDER_FICHERO_DE_ESTILO_FMT,
            [GPeticion.Estilo])]));
        TStyleManager.SetStyle(TStyleManager.LoadFromFile(GPeticion.Estilo));
        Designing := False;
        Responde(FR_STYLE, MsgFmt(SF_RENDER_ESTILO_VCL_FMT, [TStyleManager.ActiveStyle.Name, ExtractFileName(GPeticion.Estilo)]));
      end
      else
      begin
        Designing := True;
        Responde(FR_STYLE, MsgText(SF_RENDER_SIN_ESTILO_VCL));
      end;
      Reloj := TStopwatch.StartNew;
      Cargando := True;
      F := TForm(LeeConLosPaquetes(Cargador,
        function: TCargador
        begin
          Result := TCargadorVcl.Create;
        end,
        function(ACargador: TCargador; out ARaiz: TComponent): TComponent
        begin
          Result := CreaYLee(ACargador, Designing, ARaiz);
        end, Raiz, Cargados, Conocidos));
      Cargando := False;
      MsCarga := Reloj.ElapsedMilliseconds;
      RespondeLoCargado(Cargador, Raiz, Raiz is TFrame, Cargados, Conocidos, TControl, YaLeido);
      // el juez de lo que guarda el IDE (3.11): escrito por TWriter, sin pintar
      if GPeticion.Escribe then
      begin
        // el NUEVO (--new: insert) en un form a otro PPI que 96: lo que el texto no trae
        // (su tamano, sus margenes) lo dio su constructor a 96, y el disenador lo escala
        // al soltarlo (TControl.SetParent -> ScaleForPPI). El PPI, el del FICHERO (B de
        // David, 21-oct: medido el 10-nov, el IDE guardo 94x31 y Margins 4 en uno a 120 y
        // el insert 75x25), por la VCL (ChangeScale) y no por una cuenta nuestra. Escalado
        // en 0,0, donde lo deja su constructor al soltarlo, y luego a su sitio: ChangeScale
        // escala los bordes, y en 10,10 el ancho salia 93 y no 94 (106-13; medido). Su sitio
        // se queda donde lo puso el insert. Un frame no: lo suyo viene de su .dfm
        var ConQueNacen := DesalineaLosNuevos(Raiz);
        EscalaLosNuevos(F, Raiz);
        AdoptaLosNuevos(Raiz);
        // el que se borra (--removed), liberado: lo que eso hace en los demas (K15)
        QuitaElBorrado(Raiz);
        // uno no visual soltado, rehecho por su constructor como lo crea el IDE (el
        // Menu de un TMainMenu, la conexion de un TFDQuery), antes de lo puesto
        RehazElSoltadoNoVisual(Cargador, Raiz, TControl);
        // el SOLTADO, el ultimo del tabulador de su padre, lo que hace soltarlo en el
        // disenador (--dropped). Un control lo es ya al leerlo, pero un frame inline
        // salia con 0, repetido, porque se crea antes de tener padre (1-nov-2026).
        // ANTES de lo puesto: el IDE suelta y despues el Inspector pone el valor, y un
        // TabOrder del agente perdia contra el soltado (K11 del cierre de la 1.32.0)
        // un insert de varios (--new repetido): cada uno, soltado y con lo suyo, antes del siguiente
        // - con el Align con el que nace, y el ultimo del tabulador lo publique o no: leidos todos
        // de una vez, un TStatusBar ocupaba el sitio de los que van delante (revisor, 1.38)
        if CadaNuevo(Cargador, Raiz,
          procedure(AIndice: Integer; ASeSuelta: Boolean)
          begin
            PonDetrasDeLosSuyos(Raiz, GPeticion.Nuevos[AIndice], ConQueNacen[AIndice]);
            if ConQueNacen[AIndice] <> alNone then
              TControl(ComponenteDeRuta(Raiz, GPeticion.Nuevos[AIndice])).Align := ConQueNacen[AIndice];
            SueltaEnElTabulador(Raiz, GPeticion.Nuevos[AIndice],
              Copy(GPeticion.Nuevos, AIndice + 1, Length(GPeticion.Nuevos)));
          end, nil) then
        begin
          EscribeComoElIde(Raiz);
          Exit;
        end;
        SueltaEnElTabulador(Raiz, GPeticion.Soltado);
        PonDetrasDeLosSuyos(Raiz, ElUnicoSinSitio, alNone);
        // lo que puso el agente, sobre el form YA cargado, como el Inspector del
        // IDE: su clase hace lo suyo fuera de la lectura (B2 de la 1.28, como FMX).
        // DESPUES del escalado del nuevo: su Width esta en unidades del fichero y gana
        // tal cual, como en el IDE, que lo pone en el control ya soltado
        PonLasPuestas(Cargador, Raiz, GPeticion.Puestas);
        RemataLasPuestas(Cargador, Raiz);
        EscribeComoElIde(Raiz);
        Exit;
      end;
      // captor: la pintada real si hay DWM (sesion interactiva); si no, impresion
      Captor := GPeticion.Fidelidad;
      if Captor = FR_AUTO then
        if (SesionActual <> 0) and HayDwm then
          Captor := FR_FIDELIDAD_WINDOW
        else
          Captor := FR_FIDELIDAD_PRINT;
      Reloj := TStopwatch.StartNew;
      // la escala de pantalla pedida (C2 de la 1.29): lo que hace la VCL con un form que pasa
      // a un monitor de ese DPI (WMDpiChanged -> ScaleForPPIRect), y nada si dice
      // Scaled = False. ANTES de mostrarlo, ya cargado: el orden de una aplicacion que escala
      // sus forms (tras crear el form y antes de Show; David: "el orden importa"). Medido el
      // 7-nov-2026 con una variante que escala despues: aqui da lo mismo (anclados abajo a la
      // derecha, a lo ancho, alBottom: las mismas cajas), porque es UN escalado desde lo
      // cargado; se sigue el de la aplicacion. Lo leido ya esta en el DPI de
      // la pantalla de este proceso (ejecucion) o en el de su fichero (diseno, como el IDE).
      // Un frame va en esta form, que lo escala con ella
      if GPeticion.Escala > 0 then
      begin
        F.ScaleForPPI(MulDiv(Screen.DefaultPixelsPerInch, GPeticion.Escala, 100));
        if not F.Scaled then
          Aviso(MsgFmt(SN_RENDER_SIN_ESCALAR_FMT, [Raiz.Name]));
      end;
      // cuantos pixeles por unidad del fichero: el PPI de la form al pintarla, que la VCL
      // pone en cada escalado (CurrentPPI no: en un proceso ajeno al DPI dice el de la
      // ventana, 96), y aquel en el que lo leido estaba en unidades del fichero
      GPixeles := F.PixelsPerInch;
      GUnidades := TFormOculta(F).PpiDeLasUnidades;
      RespondeEscala(GPixeles, GUnidades);
      Muestra(F, Captor = FR_FIDELIDAD_WINDOW);
      // el estado de vista va DESPUES de mostrar: un ActivePage puesto antes
      // llega al control nativo con la seleccion vieja
      for var S in GPeticion.Estados do
        AplicaEstadoDeVista(Cargador, Raiz, S); // sus mensajes, con la clase que escribe el fichero
      Repinta(F);
      Bmp := Captura(F, Captor, Usado);
      Esconde(F);
      if GPeticion.NoVisuales then
      begin
        N := DibujaNoVisuales(Raiz, Bmp);
        Responde(FR_NONVISUAL, IntToStr(N));
      end;
      if GPeticion.Componente <> '' then
        if RectDe(F, Raiz, GPeticion.Componente, R) then
        begin
          RespondeRect(GPeticion.Componente, R.Left, R.Top, R.Width, R.Height);
          RespondeSiSeVe(F, Raiz, ComponenteDeRuta(Raiz, GPeticion.Componente));
        end
        else
          Aviso(MsgFmt(SN_RENDER_SIN_COMPONENTE_FMT, [GPeticion.Componente, Raiz.Name]));
      // las cajas y, si hay salida, la imagen del MISMO render, como el de FMX (D7 de la
      // 1.29.3; el servidor solo las pide juntas para FMX)
      if GPeticion.Cajas then
        RespondeCajas(F, Raiz, Cargador);
      if GPeticion.Salida <> '' then
        GuardaPng(Bmp, GPeticion.Salida);
      MsPintado := Reloj.ElapsedMilliseconds;
      RespondeElPintado(Usado, Bmp.Width, Bmp.Height, MsCarga, MsPintado);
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
  try
    GUnidadQueUsa := UnidadDeSuEstilo;
    Result := SirveOAtiende(PreparaProceso, Atiende);
  finally
    Application.OnException := nil;
    FreeAndNil(GSinCuadro);
  end;
end;

end.
