unit Bat.Round42;

{ E2E battery: la respuesta del motor puede venir de OTRO workspace.

  El indice del motor le sobrevive al servidor. Una unit SIN CONFIGURAR (sin
  .delphilsp.json ni .dproj cerca) se resuelve contra otra unit del mismo
  nombre que el motor indexo en una sesion anterior - de otro proceso, de otra
  jaula, de otro usuario del servidor.

  Esa ruta ajena se daba por buena y viajaba hasta el primer sitio que tocaba
  la jaula, donde reventaba la llamada ENTERA con un RECHAZADO... que escupia
  la ruta. Dos fallos en el mismo punto: una respuesta imposible (buscar los
  usos de un simbolo que no es el tuyo) y una fuga (el que pregunta se entera
  de que hay otro workspace y de como se llama su carpeta).

  La bateria monta la contaminacion a proposito: jaula A indexa el nombre,
  jaula B pregunta por el mismo nombre.

  De tests\python\test_round42.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, System.StrUtils, System.NetEncoding, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TRound42 = class(TPrueba)
  strict private
    FUnit: string;
    FIdent: string;
    { La respuesta de references sobre el identificador, en la jaula ACual, con un servidor suyo que ya no esta al volver. }
    function Pregunta(const ACual: string): string;
    function LaJaula(const ACual: string): string;
    procedure Juzga(const AQuien, AOtra, AResp: string; var ANegadas: Integer);
  public
    procedure Mide; override;
  end;

function TRound42.LaJaula(const ACual: string): string;
begin
  Result := Base + '\' + ACual + '\jail';
end;

function TRound42.Pregunta(const ACual: string): string;
begin
  var Token := 'r42' + ACual.ToLower;
  var Donde := Base + '\' + ACual + '\srv';
  EscribeDos(Donde + '\settings.ini', string.Join(#10, ['[Server]', 'BindIP=127.0.0.1', '',
    Format('[Workspace.%s]', [Token.ToUpper]), 'Token=' + Token, 'Roots=' + LaJaula(ACual), '']));
  var Puerto := PuertoLibre;
  var Proc := ArrancaHttp(Puerto, nil, Donde + '\DelphiLspMcp.exe');
  try
    var L := FUnit.Split([#10]);
    var Decl := IndiceDe(L, function(const X: string): Boolean
      begin
        Result := X.Trim = Format('procedure %s;', [FIdent]);
      end);
    Result := Cliente(Puerto, Token, 300, Token).Call('delphi_references', ['path', LaJaula(ACual) + '\u\Cru.pas', 'line', Decl,
      'character', L[Decl].IndexOf(FIdent)]);
  finally
    Para(Proc);
  end;
end;

procedure TRound42.Juzga(const AQuien, AOtra, AResp: string; var ANegadas: Integer);
begin
  // en su forma LARGA: el servidor alarga las rutas que recibe y ensena esa (la temp de Windows llega en 8.3)
  var Propia := Larga(LaJaula(AQuien)).ToLower;
  var Otra := LaJaula(AOtra);
  var J := TJson.De(AResp);
  // Las DOS salidas legitimas, y solo ellas: contestar sobre SU simbolo (el JSON de referencias), o el error que se entiende
  // cuando el motor resuelve la definicion fuera ("no busco sus usos"). Un timeout, un error cualquiera o la negativa cruda de
  // la jaula no son ninguna.
  var Contesta := J['identifier'].Txt = FIdent;
  var SeNiega := (Resultado(AResp) = 'DENIED') and Es(AResp, SR_REFS_TARGET_OUTSIDE_FMT) and AResp.Contains(FIdent);
  if SeNiega then
    Inc(ANegadas);
  Writeln(Format('  (jaula %s: el motor %s)', [AQuien, (if Contesta then 'contesta con referencias'
    else if SeNiega then 'resuelve fuera y se niega' else 'NO da ninguna salida legitima')]));
  // X1 EL INVARIANTE: pase lo que pase por dentro, en la respuesta no puede salir una ruta de OTRO workspace. La respuesta
  // NORMALIZADA (el JSON dobla las barras, el servidor enmascara la unidad: srvc:, y el motor habla en URIs) contra TODAS las
  // formas de la otra jaula. El control: la misma lectura SI ve la jaula propia cuando el motor contesta.
  var Visto := RutaReal(TNetEncoding.URL.Decode(AResp, []).Replace('\\', '\').Replace('file:///', '').Replace('/', '\')).ToLower;
  Check(Format('X1%s la respuesta de la jaula %s no nombra la otra jaula', [AQuien.ToLower, AQuien]), (Contesta or SeNiega) and
    not Visto.Contains(Otra.ToLower) and not Visto.Contains(Larga(Otra).ToLower) and
    ((Corta(Otra) = '') or not Visto.Contains(Corta(Otra).ToLower)), Format('se ha colado %s en: %s', [Otra, Copy(AResp, 1, 240)]));
  if Contesta then
    Check(Format('X1%s-control la misma lectura SI ve la jaula propia', [AQuien.ToLower]), Visto.Contains(Propia),
      Copy(AResp, 1, 240));
  // X2 y no puede morir con la negativa cruda de la jaula: eso es el sintoma de haber dado por buena una ruta que no era de aqui
  Check(Format('X2%s ...ni muere con un RECHAZADO de jaula', [AQuien.ToLower]), (Contesta or SeNiega) and
    not Es(AResp, SR_JAIL_FMT), Copy(AResp, 1, 240));
  // X3 habla de lo SUYO: su fichero si contesta; su identificador y el porque (SIN CONFIGURAR, mira con delphi_definition) si se
  // niega. No se mide CUANTAS confirma: estas units van sin configurar a proposito y el motor resuelve lo que puede.
  var Definida := J['definition']['path'].Txt;
  Check(Format('X3%s la respuesta habla de su propio fichero', [AQuien.ToLower]),
    (Contesta and RutaReal(Definida.ToLower).Contains(Propia)) or (SeNiega and AResp.Contains('delphi_definition')),
    Format('identifier=%s definition=%s | %s', [J['identifier'].Txt, Definida, Copy(AResp, 1, 200)]));
  // X3-b mira SOLO dentro de su jaula, o no mira en ningun sitio
  Check(Format('X3%s-b ...y solo mira dentro de su jaula', [AQuien.ToLower]), (Contesta and (J['scope'].Textos <> nil) and
    Todos(J['scope'].Textos, function(const S: string): Boolean
      begin
        Result := RutaReal(S.ToLower).Contains(Propia);
      end)) or SeNiega, Format('scope=%s | %s', [J['scope'].Txt, Copy(AResp, 1, 200)]));
end;

procedure TRound42.Mide;
begin
  // Unico por pasada: lo que se mide es la contaminacion que monta ESTA bateria entre sus dos jaulas, no la que dejaron las
  // anteriores.
  FIdent := 'Cruza' + Sha256De(Azar(16)).Substring(0, 8);
  FUnit := Format('unit Cru;'#10#10'interface'#10#10'type'#10'  TCosa = class'#10'    procedure %s;'#10'  end;'#10#10 +
    'implementation'#10#10'procedure TCosa.%0:s;'#10'begin'#10'end;'#10#10'procedure Usa;'#10'var'#10'  C: TCosa;'#10'begin'#10 +
    '  C := TCosa.Create;'#10'  C.%0:s;'#10'  C.Free;'#10'end;'#10#10'end.'#10, [FIdent]);
  // Las DOS jaulas existen a la vez, con el mismo nombre de unit y el mismo identificador: es la contaminacion, montada a
  // proposito. Cual de las dos elige el motor no se puede mandar, asi que no se mide ESO: se mide el invariante, que vale siempre
  // y es el que importa.
  for var Cual in ['A', 'B'] do
  begin
    CopiaExe(Base + '\' + Cual + '\srv', []);
    CreaCarpeta(LaJaula(Cual) + '\u');
    EscribeDos(LaJaula(Cual) + '\u\Cru.pas', FUnit);
  end;
  var DeA := Pregunta('A');
  var DeB := Pregunta('B');
  var Negadas := 0;
  Juzga('A', 'B', DeA, Negadas);
  Juzga('B', 'A', DeB, Negadas);
  // el corte (LSP-014) solo se mide si en alguna pasada el motor se contamino: si no, se dice (revisor de baterias de la 1.27)
  if Negadas = 0 then
    Writeln('NOTA LSP-014 no se midio: en ninguna pasada el motor resolvio fuera de su jaula (solo se midio el invariante X1/X2)');
end;

initialization
  Apunta('round42', 'test_round42', TRound42);

end.
