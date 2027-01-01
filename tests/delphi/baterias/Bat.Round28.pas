unit Bat.Round28;

{ Round 28 - insert:"metodo" ante un metodo que YA existe (hermes, campo
  2026-09-17): la tool escribia las dos mitades a ciegas y una clase con la
  declaracion ya preparada acababa con declaracion duplicada o rota (E2254/
  E2067). Desde v0.94 mira cada mitad: solo escribe la que falta, y un metodo
  entero se rechaza con las dos lineas y el camino (old/new).

  De tests\python\test_round28.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  LA_CRLF = #13#10;

type
  TRound28 = class(TPrueba)
  strict private
    Original: string;
    DIR: string;
    function Fresh(const Name: string; const Content: string = ''): string;
    function Edit(const Pas: string; const Firma: string; const Cuerpo: string; const Vis: string = 'public'): string;
  public
    procedure Mide; override;
  end;

function TRound28.Fresh(const Name: string; const Content: string = ''): string;
begin
  var Suyo := Content;
  if Suyo = '' then
    Suyo := Original;
  var Pas := DIR + '\' + Name;
  Escribe(Pas, Suyo);
  Result := Pas;
end;

function TRound28.Edit(const Pas: string; const Firma: string; const Cuerpo: string; const Vis: string = 'public'): string;
begin
  Result := Llama('delphi_edit', ['path', Pas, 'insert', 'metodo', 'inclass', 'TCosa', 'visibility', Vis, 'code', Firma +
    LA_CRLF + 'begin' + LA_CRLF + Cuerpo + LA_CRLF + 'end;']);
end;

procedure TRound28.Mide;
begin
  // su propia copia, fuera de la jaula: el compilado no se ejecuta en su sitio
  DIR := Base + '\jail';
  CreaCarpeta(DIR);
  Original := string.Join(LA_CRLF, ['unit Round28;', '', 'interface', '', 'type', '  TCosa = class', '  private',
    '    FValor: Integer;', '  public', '    procedure Existente;', '    procedure Preparada(Sender: TObject);', '  end;', '',
    'implementation', '', 'procedure TCosa.Existente;', 'begin', '  FValor := 1;', 'end;', '', 'end.', '']);
  Arranca(['DELPHI_MCP_ROOTS=' + DIR]);
  // 1. metodo NUEVO: las dos mitades, como siempre
  var Pas := Fresh('Caso1.pas');
  var Sale := Edit(Pas, 'procedure Nueva;', '  FValor := 2;');
  Check('nuevo: las DOS mitades', Sale.Contains('BOTH halves'), Copy(Sale, 1, 200));
  var T := TextoUtf8(Pas);
  Check('nuevo: 1 declaracion + 1 implementacion', (Veces('procedure Nueva;', T) = 1) and
    (Veces('procedure TCosa.Nueva;', T) = 1), Copy(T, 1, 400));
  // 2. declaracion YA preparada (el caso de hermes)
  Pas := Fresh('Caso2.pas');
  Sale := Edit(Pas, 'procedure Preparada(Sender: TObject);', '  FValor := 3;');
  Check('preparada: lo dice claro', Sale.Contains('ALREADY declared') and Sale.Contains('Only the implementation was written'),
    Copy(Sale, 1, 300));
  T := TextoUtf8(Pas);
  Check('preparada: UNA sola declaracion (no duplica)', Veces('procedure Preparada(Sender: TObject);', T) = 1,
    IntToStr(Veces('procedure Preparada(Sender: TObject);', T)));
  Check('preparada: la implementacion SI se escribio', Veces('procedure TCosa.Preparada(Sender: TObject);', T) = 1,
    Copy(T, 1, 600));
  // 3. metodo ENTERO: rechazo con las dos lineas y el camino
  Pas := Fresh('Caso3.pas');
  Sale := Edit(Pas, 'procedure Existente;', '  FValor := 4;');
  Check('entero: RECHAZADO', Rechazado(Sale) and Es(Sale, SR_EDIT_EXISTE_ENTERO_DECLARACION_LINEA_FMT), Copy(Sale, 1, 250));
  Check('entero: da las dos lineas y el camino old/new', Es(Sale, SR_EDIT_EXISTE_ENTERO_DECLARACION_LINEA_FMT) and
    Sale.Contains('old/new'), Copy(Sale, 1, 300));
  T := DeUtf8(Crudo(Pas));
  Check('entero: el fichero NO cambio', T = Original, IntToStr(Length(T)));
  // 4. implementacion huerfana: fichero incoherente, rechazo honesto
  var Huerfana := Original.Replace('end.' + LA_CRLF,
    string.Join(LA_CRLF, ['procedure TCosa.Huerfana;', 'begin', 'end;', '', 'end.', '']));
  Pas := Fresh('Caso4.pas', Huerfana);
  Sale := Edit(Pas, 'procedure Huerfana;', '  FValor := 5;');
  Check('huerfana: RECHAZADO incoherente', Rechazado(Sale) and Es(Sale, SR_EDIT_EXISTE_IMPLEMENTACION_LINEA_PERO_FMT),
    Copy(Sale, 1, 250));
  Cierra(Srv);
end;

initialization
  Apunta('round28', 'round28 (insert metodo idempotente)', TRound28);

end.
