unit Bat.TablaDeAntes1311;

{ 1.31.1 (revisor del paisaje, el limite de P12): una negativa de la tabla de ANTES pide la de ahora sin la pausa.

  Con una tabla anterior que sirve, el servidor no regenera mas de una vez cada diez minutos (PAUSA_REGENERAR_MS de
  Lsp.DesignerMetaGen): guardar un .pas de la biblioteca cambia la huella cada vez. P12 de la 1.31 salto la pausa cuando
  entra o sale una unidad; una clase NUEVA en un .pas que ya estaba seguia esperando hasta diez minutos con DSGN-015.
  Ahora la negativa misma (Lsp.DesignerMeta.ConLaTablaDeAntes) pide la tabla de ahora: es la medida de que la de antes
  no sirve (PideLaTablaDeAhora).

    T1 fixture: el servidor genera las suyas (cache propia: el LOCALAPPDATA de la bateria) y queda dentro de la pausa
    T2a sin la de ahora y con una de antes plantada (solo TButton): una respuesta POSITIVA de la de antes (info TButton)
        no pide nada: la de ahora se empezo a generar despues de la NEGATIVA de T2, 20 s mas tarde. Cuando empezo lo dice
        ella (su hora menos los ms de su cabecera): esperar a que no estuviera pasaba, con la maquina cargada, contra un
        servidor sin la pausa (medido el 23-dic-2026: PAUSA_REGENERAR_MS = 0 y verde)
    T2 dentro de la pausa: info TEdit, DSGN-015 con DSGN-205
    T3 esa negativa pidio la de ahora: info TEdit contesta en un rato (ROJO contra la r3: la pausa, diez minutos)
    T4 control: con la de ahora, sin la nota DSGN-205
    T5 (revisores de la 1.31.1) lo mismo por el LINT de un form (la nota DSGN-205 de sus avisos): con la de antes otra
       vez y la pausa en curso, el lint de un form con un TEdit pide la de ahora (ROJO contra la build sin la casa
       NotaDeHallazgoConLaTablaDeAntes: el lint pegaba la nota y no pedia nada)

  De tests\python\test_tabla_de_antes_1311.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.IOUtils, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TTablaDeAntes1311 = class(TPrueba)
  strict private
    Cache: string;
    Build: string;
    Gen: Integer;
    Huella: string;
    LasDos: string;
    Version: string;
    function ConText(const R: string): Boolean;
    procedure DeAntes;
  public
    procedure Mide; override;
  end;

function TTablaDeAntes1311.ConText(const R: string): Boolean;
begin
  Result := Alguno(TJson.De(R)['properties'].Lista, function(const P: TJson): Boolean
begin
  Result := (P['name'].Txt = 'Text');
end);
end;

{ Sin las de ahora (vcl y fmx), y una de antes (otra huella, misma build y generacion) que solo sabe de TButton. }
procedure TTablaDeAntes1311.DeAntes;
begin
  for var N in Nombres(Cache) do
  begin
    if TRegEx.IsMatch(N, PatronDeTablas(Version)) then
      Borra(Cache + '\' + N);
  end;
  var Otra := DupeString(IfThen((Copy(Huella, 1, 1) <> 'e'), 'e', 'f'), 12);
  Escribe(Cache + '\' + NombreDeTabla(Version, Build, 'vcl', Otra, Gen), Crlf('''
    # de antes
    C Vcl.StdCtrls:TButton
    P Vcl.StdCtrls:TButton Caption o TCaption

    '''));
end;

procedure TTablaDeAntes1311.Mide;
begin
  var Appdata := Base + '\appdata';
  CreaCarpeta(Appdata);
  Cache := Appdata + '\DelphiLspMcp\designer';
  var Info := Dic(['command', 'info', 'classname', 'TEdit', 'framework', 'vcl', 'filter', 'Text']);
  Arranca(['DELPHI_MCP_ROOTS=' + Base, 'LOCALAPPDATA=' + Appdata, 'DELPHI_MCP_LIBRARY_ZONE=0'], 300);
  var R := EsperaInfoQue(Srv, Info, ConText);
  Version := IfThen(TJson.De(Llama('delphi_workspace', []))['activeDelphi'].Algo,
    TJson.De(Llama('delphi_workspace', []))['activeDelphi'].Txt, '');
  // EL lector del nombre de una tabla
  var Patron := PatronDeTablas(Version, 'vcl');
  var Ms := LosQue(Nombres(Cache), function(const N: string): Boolean
begin
  Result := TRegEx.IsMatch(N, Patron);
end);
  Check(Format('T1 fixture: la tabla VCL de la %s generada en su cache, e info TEdit contesta', [Version]),
    (Length(Ms) = 1) and ConText(R), Dice([Copy(R, 1, 300), Junta(Nombres(Cache))]));
  Build := TRegEx.Match(Ms[0], Patron).Groups[1].Value;
  Huella := TRegEx.Match(Ms[0], Patron).Groups[3].Value;
  Gen := StrToInt(TRegEx.Match(Ms[0], Patron).Groups[4].Value);
  var Ahora := NombreDeTabla(Version, Build, 'vcl', Huella, Gen);
  LasDos := PatronDeTablas(Version);
  // la de ahora se genero hace un momento: la pausa esta en curso
  DeAntes;
  var Rb := Llama('delphi_designer', ['command', 'info', 'classname', 'TButton', 'framework', 'vcl', 'filter', 'Caption']);
  Sleep(20000);
  var Negada := Now;
  R := Llama('delphi_designer', Con(Info, []));
  Check('T2 dentro de la pausa, con la de antes: DSGN-015 con la nota DSGN-205', Abre(R, SR_DESIGNER_CLASS_FMT) and
    Es(R, SN_DSGN_TABLA_ANTERIOR_FMT), Copy(R, 1, 400));
  var T0 := Segundos;
  while (Segundos - T0 < 240) and not ConText(R) do
  begin
    Sleep(5000);
    R := Llama('delphi_designer', Con(Info, []));
  end;
  Check(Format('T3 esa negativa pidio la de ahora: info TEdit contesta en %d s (ROJO contra la r3: la pausa, 10 min)',
    [Round(Segundos - T0)]), ConText(R), Copy(R, 1, 300));
  var AhoraLeido := Cache + '\' + Ahora;
  var Cab: string;
  if TFile.Exists(AhoraLeido) then
    Cab := TalCual(AhoraLeido).Split([#10])[0]
  else
    Cab := '';
  // cuantos segundos antes de la negativa empezo a generarse: cuando acabo, menos lo que dice que tardo
  var Tardo := TRegEx.Match(Cab, ' source folders in (\d+) ms ');
  var AntesDeLaNegativa := 0.0;
  if Tardo.Success then
    AntesDeLaNegativa := (Negada - TFile.GetLastWriteTime(AhoraLeido)) * 86400 + StrToInt(Tardo.Groups[1].Value) / 1000;
  Check('T2a la respuesta positiva de la de antes (info TButton), 20 s antes, no la habia pedido: empezo tras la negativa',
    not Fallo(Rb) and Rb.Contains('Caption') and Tardo.Success and (AntesDeLaNegativa < 5),
    Dice([AntesDeLaNegativa, Copy(Cab, 1, 200), Copy(Rb, 1, 300)]));
  Check('T4 control: con la de ahora, sin la nota DSGN-205', ConText(R) and not Es(R, SN_DSGN_TABLA_ANTERIOR_FMT),
    Copy(R, 1, 300));
  // T5: el lint de un form, otra vez con la de antes y la pausa en curso (la de ahora se acaba de generar)
  var DFM := Base + '\Lint5.dfm';
  Escribe(DFM, Crlf('''
    object Form5: TForm5
      object Edit1: TEdit
        Text = 'x'
      end
    end

    '''));
  DeAntes;
  R := Llama('delphi_designer', ['command', 'lint', 'path', DFM]);
  T0 := Segundos;
  while (Segundos - T0 < 240) and not Existe(Cache + '\' + Ahora) do
    Sleep(5000);
  Check(Format('T5 el lint de un form con un TEdit, con la de antes: su nota DSGN-205, y pidio la de ahora (esta en %d s)',
    [Round(Segundos - T0)]), Es(R, SN_DSGN_TABLA_ANTERIOR_FMT) and Existe(Cache + '\' + Ahora),
    Dice([Copy(R, 1, 400), Junta(Nombres(Cache))]));
end;

initialization
  Apunta('tabla_de_antes_1311', 'la tabla de antes que no sirve pide la de ahora 1.31.1', TTablaDeAntes1311);

end.
