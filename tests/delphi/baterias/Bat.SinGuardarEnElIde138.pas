unit Bat.SinGuardarEnElIde138;

{ 1.38: quien escribe un fichero que el IDE tiene con cambios SIN GUARDAR lo sabe (SYS-050, R10).

  La senal es del IDE. Medido con David en el 13.1 el 23-dic-2026: con un cambio sin guardar en UMain.pas, unos diez
  minutos despues de abrir el IDE dejo junto a la unit __recovery\UMain.pas (con el cambio), __recovery\UMain.dfm y
  __recovery\__recovery.ini; al guardar todo, en el mismo segundo, los tres se fueron y la carpeta vacia se quedo. Aqui se
  planta eso mismo. Sin copia no se dice nada: el cambio puede tener menos minutos. Y una copia HUERFANA, la de un IDE que
  se cayo, tampoco (David, ese dia): cuenta si hay un IDE en marcha que ya lo estaba cuando se hizo. El de aqui es un ping.exe
  copiado como bds.exe, sin ventana, que se acaba solo; si el de verdad esta abierto en la maquina, nada cambia.

    I1 una edicion de una unit asi se HACE y lleva la nota con su nombre (ROJO: la 1.37 no decia nada)
    I2 ...y la de su form, que el IDE guarda con ella: en un JSON va en su campo unsavedInIde y sigue siendo JSON (ROJO)
    I3 otra unit de la carpeta, que el IDE no tiene a medias: sin nota
    I4 un changeset de las dos: nombra solo la que lo esta (ROJO)
    I5 una edicion que se niega: sin nota (no dejo nada en el disco)
    I6 una lectura: sin nota
    I7 tras guardar (la carpeta, vacia): sin nota
    I8 un __recovery que es un enlace a una carpeta de fuera de la jaula: sin nota, no se mira
    I10 la copia de antes de que arrancara ningun IDE en marcha, huerfana: sin nota, aunque sea mas nueva que el fichero
    I11 un rename que escribe la unit a medias, falla en otra y lo deshace todo: sin nota, que nada quedo en el disco (ROJO en
       la r3: "What this call wrote is on disk"; la respuesta es un JSON con su "error", y solo se miraba la prosa)
    I12 delphi_upload encima de una unit asi: tambien lo dice (ROJO en la r3)
    I9 un borrado: sin nota (lo borrado esta en la papelera), y la copia del IDE sigue donde estaba

  De tests\python\test_sin_guardar_en_el_ide_138.py. }

interface

implementation

uses
  System.SysUtils, System.Classes, Bat.Maquina, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  NOTA = SN_SIN_GUARDAR_EN_EL_IDE_FMT;
  LA_UNIT = 'unit %s;'#13#10#13#10'interface'#13#10#13#10'const'#13#10'  UNO = ' +
      '1;'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10;
  FORM = 'unit UMain;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  System.Classes, Vcl.Controls, ' +
      'Vcl.Forms;'#13#10#13#10'type'#13#10'  TFormMain = class(TForm)'#13#10'  end;'#13#10#13#10'var'#13#10'  FormMain: ' +
      'TFormMain;'#13#10#13#10'const'#13#10'  UNO = 1;'#13#10#13#10'implementation'#13#10#13#10'{$R ' +
      '*.dfm}'#13#10#13#10'end.'#13#10;
  DFM = 'object FormMain: TFormMain'#13#10'  Left = 0'#13#10'  Top = 0'#13#10'  Caption = ''FormMain'''#13#10'  ' +
      'ClientHeight = 420'#13#10'  ClientWidth = 620'#13#10'end'#13#10;

type
  TSinGuardarEnElIde138 = class(TPrueba)
  strict private
    J: string;
    function En(const P: TArray<string>): string;
    procedure Planta(const Nombre: string; const ElTexto: string);
    procedure AMedias;
    procedure Guardado;
    function Cambia(const Nombre: string; De: Integer; A: Integer): string;
    function Nombra(const R: string): string;
  strict private
    ElIde: TPrograma;
  public
    destructor Destroy; override;
    procedure Mide; override;
  end;

function TSinGuardarEnElIde138.En(const P: TArray<string>): string;
begin
  Result := J + '\' + string.Join('\', P);
end;

procedure TSinGuardarEnElIde138.Planta(const Nombre: string; const ElTexto: string);
begin
  EscribeCrudo(En([Nombre]), ElTexto);
end;

{ Lo que deja el IDE con UMain sin guardar: la copia de la unit, la de su form y el indice. }
procedure TSinGuardarEnElIde138.AMedias;
begin
  CreaCarpeta(En(['__recovery']));
  EscribeCrudo(En(['__recovery', 'UMain.pas']), FORM.Replace(#13#10'end.', #13#10'// a medias'#13#10#13#10'end.'));
  EscribeCrudo(En(['__recovery', 'UMain.dfm']), DFM);
  EscribeCrudo(En(['__recovery', '__recovery.ini']),
    Format('[UMain.pas]'#13#10'SaveTime=23/12/2026 18:31:37'#13#10'FileCount=2'#13#10'File0=%s'#13#10'File1=%s'#13#10,
    [En(['UMain.pas']), En(['UMain.dfm'])]));
end;

{ Lo que queda al guardar: la carpeta, vacia. }
procedure TSinGuardarEnElIde138.Guardado;
begin
  for var N in Nombres(En(['__recovery'])) do
    Borra(En(['__recovery', N]));
end;

function TSinGuardarEnElIde138.Cambia(const Nombre: string; De: Integer; A: Integer): string;
begin
  Result := Llama('delphi_edit', ['path', En([Nombre]), 'old', Format('  UNO = %s;', [IntToStr(De)]), 'new',
    Format('  UNO = %s;', [IntToStr(A)])]);
end;

{ Lo que nombra la nota, de su frase; '' si no hay nota. }
function TSinGuardarEnElIde138.Nombra(const R: string): string;
begin
  Result := '';
  var P := EnDos(R, '[SYS-050]');
  if Length(P) = 2 then
    Result := EnDos(P[1], ': a person')[0];
end;

destructor TSinGuardarEnElIde138.Destroy;
begin
  ElIde.Free; // el nuestro, por su handle
  inherited;
end;

procedure TSinGuardarEnElIde138.Mide;
begin
  J := Base + '\jail';
  var Fuera := Base + '\fuera';
  for var D in [J, Fuera] do
    CreaCarpeta(D);
  Arranca(['DELPHI_MCP_ROOTS=' + J]);
  var IDE := Base + '\bds.exe';
  CopiaFichero(GetEnvironmentVariable('SystemRoot') + '\System32\PING.EXE', IDE);
  ElIde := TPrograma.Create(Format('"%s" -n 240 127.0.0.1', [IDE]));
  Sleep(1500);
  Check('fixture: el IDE de mentira esta en marcha', ElIde.Vivo);
  Planta('UMain.pas', FORM);
  Planta('UMain.dfm', DFM);
  Planta('UOtra.pas', Format(LA_UNIT, ['UOtra']));
  AMedias;
  var R := Cambia('UMain.pas', 1, 2);
  Check('I1 la edicion se hace', not Fallo(R) and TalCual(En(['UMain.pas'])).Contains('UNO = 2;'), Copy(R, 1, 300));
  Check('I1 ...y dice que el IDE la tiene sin guardar (ROJO: nada)', Es(R, NOTA) and Nombra(R).Contains('UMain.pas'),
    Cola(R, 500));
  Check('I1 ...y de cuando es su copia', Nombra(R).Contains(FormatDateTime('"(its copy of "yyyy-mm-dd" "', Now)), Nombra(R));
  Check('I1 ...con su ruta como la ve el agente', (Nombra(R) <> '') and (FugaDeLetra(Nombra(R)) = nil), Nombra(R));
  R := Llama('delphi_designer', ['command', 'set', 'path', En(['UMain.dfm']), 'component', 'FormMain', 'prop', 'Caption',
    'value', 'Otro'], 120);
  var JLeido := TJson.De(R);
  Check('I2 el form, que el IDE guarda con ella: se escribe', not Fallo(R) and TalCual(En(['UMain.dfm'])).Contains('''Otro'''),
    Copy(R, 1, 300));
  Check('I2 ...y la nota va en su campo de un JSON que sigue siendolo (ROJO)', Es(JLeido['unsavedInIde'].Txt, NOTA) and
    Nombra(JLeido['unsavedInIde'].Txt).Contains('UMain.dfm'), Cola(R, 500));
  R := Cambia('UOtra.pas', 1, 2);
  Check('I3 otra unit de la carpeta: sin nota', not Fallo(R) and TalCual(En(['UOtra.pas'])).Contains('UNO = 2;') and
    NoEs(R, NOTA), Cola(R, 400));
  var Ident := IdDeChangeset(Llama('delphi_changeset', ['command', 'begin']));
  Llama('delphi_changeset', ['command', 'stage', 'id', Ident, 'ops',
    ListaJson(Cada(['UMain.pas', 'UOtra.pas'], function(N: string): string
begin
  Result := EnJson(Obj(['kind', 'edit', 'path', En([N]), 'old', '  UNO = 2;', 'new', '  UNO = 3;']));
end))]);
  Llama('delphi_changeset', ['command', 'preview', 'id', Ident]);
  R := Llama('delphi_changeset', ['command', 'commit', 'id', Ident]);
  Check('I4 un changeset de las dos: hecho', not Fallo(R) and
    Todos(['UMain.pas', 'UOtra.pas'], function(const N: string): Boolean
begin
  Result := TalCual(En([N])).Contains('UNO = 3;');
end), Copy(R, 1, 300));
  Check('I4 ...y nombra solo la que esta a medias (ROJO)', Nombra(R).Contains('UMain.pas') and
    not Nombra(R).Contains('UOtra.pas'), Cola(R, 500));
  R := Cambia('UMain.pas', 77, 78);
  Check('I5 una edicion que se niega: sin nota', Abre(R, SR_ANCLA_NO_ESTA_FMT) and NoEs(R, NOTA), Cola(R, 300));
  R := Llama('delphi_read', ['path', En(['UMain.pas'])]);
  Check('I6 una lectura: sin nota', R.Contains('UNO = 3;') and NoEs(R, NOTA), Cola(R, 300));
  Guardado;
  R := Cambia('UMain.pas', 3, 4);
  Check('I7 tras guardar en el IDE (la carpeta, vacia): sin nota', not Fallo(R) and TDirectory.Exists(En(['__recovery'])) and
    NoEs(R, NOTA), Cola(R, 300));
  QuitaCarpeta(En(['__recovery']));
  EscribeCrudo(Fuera + '\UMain.pas', '// de fuera'#13#10);
  Junction(En(['__recovery']), Fuera);
  Check('fixture: el enlace llega a la de fuera', TFile.Exists(En(['__recovery', 'UMain.pas'])));
  R := Cambia('UMain.pas', 4, 5);
  Check('I8 un __recovery que es un enlace a fuera de la jaula: sin nota, no se mira', not Fallo(R) and
    TalCual(En(['UMain.pas'])).Contains('UNO = 5;') and NoEs(R, NOTA), Cola(R, 300));
  QuitaCarpeta(En(['__recovery']));
  Check('I8 ...y lo de fuera sigue igual', Crudo(Fuera + '\UMain.pas') = '// de fuera'#13#10);
  // la huerfana: mas nueva que su fichero (como la de verdad), y de antes que todo IDE en marcha
  AMedias;
  TFile.SetLastWriteTimeUtc(En(['UMain.pas']), EncodeDate(2020, 1, 1) + 600 / 1440);
  TFile.SetLastWriteTimeUtc(En(['__recovery', 'UMain.pas']), EncodeDate(2020, 1, 1) + 610 / 1440);
  R := Cambia('UMain.pas', 5, 6);
  Check('I10 una copia huerfana, de antes de que arrancara el IDE: la edicion se hace, sin nota', not Fallo(R) and
    TalCual(En(['UMain.pas'])).Contains('UNO = 6;') and NoEs(R, NOTA), Cola(R, 400));
  AMedias;
  R := Cambia('UMain.pas', 6, 7);
  Check('I10 ...y la del IDE en marcha vuelve a decirse, aunque el fichero que escribio el agente sea mas nuevo (ROJO)',
    Nombra(R).Contains('UMain.pas'), Cola(R, 400));
  // I11, I12
  Llama('delphi_create', ['kind', 'project-console', 'name', 'Ap', 'dir', En(['Ap'])], 180);
  EscribeCrudo(En(['Ap', 'UUno.pas']), 'unit UUno;'#13#10'interface'#13#10'const'#13#10'  TRES = ' +
      '3;'#13#10'implementation'#13#10'end.'#13#10);
  EscribeCrudo(En(['Ap', 'UZeta.pas']), 'unit UZeta;'#13#10'interface'#13#10'uses UUno;'#13#10'const'#13#10'  SEIS = ' +
      'TRES * 2;'#13#10'implementation'#13#10'end.'#13#10);
  EscribeCrudo(En(['Ap', 'Ap.dpr']), 'program Ap;'#13#10'{$APPTYPE CONSOLE}'#13#10'uses'#13#10'  UUno in ' +
      '''UUno.pas'','#13#10'  UZeta in ''UZeta.pas'';'#13#10'begin'#13#10'  Writeln(SEIS);'#13#10'end.'#13#10);
  CreaCarpeta(En(['Ap', '__recovery']));
  EscribeCrudo(En(['Ap', '__recovery', 'UUno.pas']), 'unit UUno; // a medias'#13#10);
  var Cambio := Dic(['path', En(['Ap', 'UUno.pas']), 'line', 3, 'character', 2, 'newname', 'CUATRO', 'mode', 'apply']);
  var Preso := TFileStream.Create(En(['Ap', 'UZeta.pas']), fmOpenRead or fmShareDenyWrite);
  try
    R := Llama('delphi_rename_symbol', Con(Cambio, []), 300);
  finally
    Preso.Free;
  end;
  JLeido := TJson.De(R);
  Check('I11 fixture: el rename falla al escribir la otra y lo devuelve todo', JLeido['applied'].No and
    Es(R, SR_RENAME_APPLY_FAILED_FMT) and TalCual(En(['Ap', 'UUno.pas'])).Contains('TRES = 3') and
    TalCual(En(['Ap', 'UZeta.pas'])).Contains('TRES * 2'), Copy(R, 1, 900));
  Check('I11 ...y no dice que lo suyo este en el disco (ROJO en la r3)', not JLeido.Trae('unsavedInIde') and NoEs(R, NOTA),
    Cola(R, 500));
  R := Llama('delphi_rename_symbol', Con(Cambio, []), 300);
  Check('I11 ...y cuando si se aplica, lo dice, y solo de la que esta a medias',
    TalCual(En(['Ap', 'UUno.pas'])).Contains('CUATRO = 3') and Nombra(R).Contains('UUno.pas') and
    not Nombra(R).Contains('UZeta.pas'), Cola(R, 500));
  R := Llama('delphi_upload', ['path', En(['Ap', 'UUno.pas']), 'chunkbase64',
    DeUtf8(EnBase64('unit UUno;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10))], 60);
  Check('I12 una subida encima: hecha, y lo dice (ROJO en la r3)', not Fallo(R) and
    not TalCual(En(['Ap', 'UUno.pas'])).Contains('CUATRO') and Nombra(R).Contains('UUno.pas'), Cola(R, 600));
  AMedias;
  R := Llama('delphi_delete', ['path', En(['UMain.pas'])]);
  Check('I9 un borrado: hecho, a la papelera, y sin nota', not Fallo(R) and not Existe(En(['UMain.pas'])) and NoEs(R, NOTA),
    Cola(R, 500));
  Check('I9 ...y la copia del IDE no se toca', TFile.Exists(En(['__recovery', 'UMain.pas'])));
end;

initialization
  Apunta('sin_guardar_en_el_ide_138', 'un fichero que el IDE tiene sin guardar (1.38)', TSinGuardarEnElIde138);

end.
