unit Bat.EventosPorLaTabla1202;

{ Que una linea de un form es un EVENTO lo decidia el nombre: 'On' delante
  (Lsp.DesignerBinding, EVENT_LINE_RE). Los eventos de un TDataSet (AfterOpen,
  BeforePost...) y los de un TWebModule (BeforeDispatch) no empiezan por On, y
  el juez estaba en casa: la tabla del marco sabe que propiedad es un metodo
  (Kind 'm'; info los lista aparte). Medido el 18-oct-2026 en produccion, con un
  TFDMemTable y AfterOpen = FDMemTable1AfterOpen: check-binding daba clean sin
  el manejador y con el manejador en public (el form no carga: el streaming solo
  resuelve published), e insert=metodo lo dejaba en public. Ahora lo dice la
  tabla por la clase del objeto (la raiz, por la que la juzga); el nombre solo
  donde la tabla no sabe (un item de una coleccion, una clase que no tiene).

    E1 check-binding sin manejadores: avisa AfterOpen (ROJO en produccion) y el
       control OnTimer; DataSet = FDMemTable1 (una referencia) no es un evento
    E2 el manejador de AfterOpen en public: eventsWithMethodNotPublished (ROJO)
    E3 insert=metodo de ese manejador sin visibility: va a published y lo dice
       (ROJO: a public)
    E4 delete del FDMemTable1 con su manejador vacio (AlAbrir: un nombre que
       no lleva el del componente, que el analizador ya cuenta por el nombre):
       se lo lleva (ROJO: se quedaba huerfano)
    E5 la raiz es un TWebModule: BeforeDispatch sin manejador se avisa (ROJO)

  De tests\python\test_eventos_por_la_tabla_1202.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  DFM = 'object FormE: TFormE'#13#10'  Left = 0'#13#10'  Top = 0'#13#10'  Caption = ''E'''#13#10'  ClientHeight = ' +
      '200'#13#10'  ClientWidth = 300'#13#10'  TextHeight = 15'#13#10'  object FDMemTable1: TFDMemTable'#13#10'    ' +
      'AfterOpen = FDMemTable1AfterOpen'#13#10'    Left = 40'#13#10'    Top = 40'#13#10'  end'#13#10'  object ' +
      'DataSource1: TDataSource'#13#10'    DataSet = FDMemTable1'#13#10'    Left = 80'#13#10'    Top = 40'#13#10'  ' +
      'end'#13#10'  object Timer1: TTimer'#13#10'    OnTimer = Timer1Timer'#13#10'    Left = 120'#13#10'    Top = ' +
      '40'#13#10'  end'#13#10'end'#13#10;
  PAS = 'unit {u};'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  System.SysUtils, System.Classes, Vcl.Controls, ' +
      'Vcl.Forms, Vcl.ExtCtrls, Data.DB,'#13#10'  FireDAC.Comp.Client;'#13#10#13#10'type'#13#10'  TFormE = ' +
      'class(TForm)'#13#10'    FDMemTable1: TFDMemTable;'#13#10'    DataSource1: TDataSource;'#13#10'    Timer1: ' +
      'TTimer;'#13#10'{publicados}  private'#13#10'  public'#13#10'{publicos}  end;'#13#10#13#10'var'#13#10'  FormE: ' +
      'TFormE;'#13#10#13#10'implementation'#13#10#13#10'{$R *.dfm}'#13#10#13#10'{cuerpos}end.'#13#10;
  WEB_DFM = 'object WebModule1: TWebModule1'#13#10'  OldCreateOrder = False'#13#10'  BeforeDispatch = ' +
      'WebModule1BeforeDispatch'#13#10'  Actions = <>'#13#10'  Height = 230'#13#10'  Width = 415'#13#10'end'#13#10;
  WEB_PAS = 'unit UWeb;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  System.SysUtils, System.Classes, ' +
      'Web.HTTPApp;'#13#10#13#10'type'#13#10'  TWebModule1 = class(TWebModule)'#13#10'  private'#13#10'  public'#13#10' ' +
      ' end;'#13#10#13#10'var'#13#10'  WebModule1: TComponentClass = ' +
      'TWebModule1;'#13#10#13#10'implementation'#13#10#13#10'{$R *.dfm}'#13#10#13#10'end.'#13#10;
  CUERPO = 'procedure TFormE.{m}({a});'#13#10'begin'#13#10'end;'#13#10#13#10;
  DECL_ABRE = '    procedure FDMemTable1AfterOpen(DataSet: TDataSet);'#13#10;
  DECL_TIMER = '    procedure Timer1Timer(Sender: TObject);'#13#10;

type
  TEventosPorLaTabla1202 = class(TPrueba)
  strict private
    function Form(const Nombre: string; const Publicados: string = ''; const Publicos: string = ''; const CuerposLeido: string = ''; const AbreUna: string = 'FDMemTable1AfterOpen'): string;
    function LaLista(const D: TJson; const Clave: string): string;
  public
    procedure Mide; override;
  end;

function TEventosPorLaTabla1202.Form(const Nombre: string; const Publicados: string = ''; const Publicos: string = ''; const CuerposLeido: string = ''; const AbreUna: string = 'FDMemTable1AfterOpen'): string;
begin
  var P := Jaula + '\' + Nombre + '.dfm';
  EscribeCrudo(P, AUtf8(DFM.Replace('AfterOpen = FDMemTable1AfterOpen', 'AfterOpen = ' + AbreUna)));
  EscribeCrudo(Jaula + '\' + Nombre + '.pas', AUtf8(PAS.Replace('{u}', Nombre).Replace('{publicados}',
    Publicados).Replace('{publicos}', Publicos).Replace('{cuerpos}', CuerposLeido)));
  Result := P;
end;

function TEventosPorLaTabla1202.LaLista(const D: TJson; const Clave: string): string;
begin
  Result := string.Join(' | ', D[Clave].Textos);
end;

procedure TEventosPorLaTabla1202.Mide;
var
  R: string;
begin
  var Cuerpos := CUERPO.Replace('{m}', 'FDMemTable1AfterOpen').Replace('{a}', 'DataSet: TDataSet') +
    CUERPO.Replace('{m}', 'Timer1Timer').Replace('{a}', 'Sender: TObject');
  Arranca([], 240);
  // el juez es la tabla: tiene que estar
  for var Fw in ['vcl', 'fmx'] do
  begin
    R := EsperaTabla(Srv, Fw);
    Check(Format('E0 la tabla %s esta lista', [Fw]), TablaLista(R), Copy(R, 1, 200));
  end;
  var P := Form('UE1');
  var D := TJson.De(Llama('delphi_designer', ['command', 'check-binding', 'path', P]));
  var Sin := LaLista(D, 'eventsWithoutMethod');
  Check('E1 check-binding sin manejadores: AfterOpen se avisa, y OnTimer (el control); DataSet no es un evento',
    D['clean'].No and Sin.Contains('FDMemTable1AfterOpen') and Sin.Contains('Timer1Timer') and not Sin.Contains('DataSet'),
    D.Txt);
  P := Form('UE2', DECL_TIMER, DECL_ABRE, Cuerpos);
  D := TJson.De(Llama('delphi_designer', ['command', 'check-binding', 'path', P]));
  Check('E2 el manejador de AfterOpen en public: eventsWithMethodNotPublished', D['clean'].No and
    LaLista(D, 'eventsWithMethodNotPublished').Contains('FDMemTable1AfterOpen'), D.Txt);
  P := Form('UE3', DECL_TIMER, '', CUERPO.Replace('{m}', 'Timer1Timer').Replace('{a}', 'Sender: TObject'));
  var PasLeido := P.Substring(0, Length(P) - 4) + '.pas';
  R := Llama('delphi_edit', ['path', PasLeido, 'insert', 'metodo', 'inclass', 'TFormE', 'code',
    'procedure FDMemTable1AfterOpen(DataSet: TDataSet);'#13#10'begin'#13#10'end;']);
  var Src := DeUtf8(Crudo(PasLeido));
  Check('E3 insert=metodo del manejador de AfterOpen sin visibility: a published, y lo dice',
    Es(R, SN_PATCH_INSERT_PUBLISHED_BY_EVENT_FMT) and (0 <= Src.IndexOf('procedure FDMemTable1AfterOpen')) and
    (Src.IndexOf('procedure FDMemTable1AfterOpen') < Src.IndexOf('  private')), Copy(R, 1, 500));
  // el manejador NO lleva el nombre del componente: el analizador ya cuenta como suyos los que lo llevan, y el check pasaba en
  // produccion por eso
  P := Form('UE4', DECL_ABRE.Replace('FDMemTable1AfterOpen', 'AlAbrir') + DECL_TIMER, '',
    Cuerpos.Replace('FDMemTable1AfterOpen', 'AlAbrir'), 'AlAbrir');
  PasLeido := P.Substring(0, Length(P) - 4) + '.pas';
  R := Llama('delphi_designer', ['command', 'delete', 'path', P, 'component', 'FDMemTable1'], 240);
  Src := DeUtf8(Crudo(PasLeido));
  Check('E4 delete del FDMemTable1: se lleva su manejador vacio de AfterOpen, AlAbrir (y deja el del Timer1)',
    not Fallo(R) and LaLista(TJson.De(R), 'handlersRemoved').Contains('AlAbrir') and not Src.Contains('AlAbrir') and
    Src.Contains('Timer1Timer'), Copy(R, 1, 600));
  var Pw := Jaula + '\UWeb.dfm';
  EscribeCrudo(Pw, AUtf8(WEB_DFM));
  EscribeCrudo(Jaula + '\UWeb.pas', AUtf8(WEB_PAS));
  D := TJson.De(Llama('delphi_designer', ['command', 'check-binding', 'path', Pw]));
  Check('E5 la raiz es un TWebModule: BeforeDispatch sin manejador se avisa', D['clean'].No and
    LaLista(D, 'eventsWithoutMethod').Contains('WebModule1BeforeDispatch'), D.Txt);
end;

initialization
  Apunta('eventos_por_la_tabla_1202', 'un evento por la tabla, no por el nombre 1202', TEventosPorLaTabla1202);

end.
