unit Bat.Round38;

{ E2E battery: el virtual y su override son EL MISMO metodo.

  La v1.0.4 arreglo el primer gemelo: una rutina Pascal tiene DOS lineas de
  definicion (declaracion e implementacion) y preguntar desde una tiraba las
  referencias de la otra. Queda el SEGUNDO, un nivel mas arriba: un metodo
  virtual y el que lo sobrescribe.

  Una llamada por una variable de la clase HIJA resuelve siempre a la hija. Asi
  que preguntando por el virtual de la BASE, la tool contestaba:

      confirmed: solo sus dos lineas de declaracion  -> "no lo llama nadie"
      rejected : el override y LAS DOS LLAMADAS REALES, como homonimos

  Un agente lee eso, concluye que el virtual es codigo muerto y borra la base de
  la jerarquia. Es el mismo desenlace del bug de la v1.0.4.

    V1  preguntando por el VIRTUAL de la base, las llamadas reales se confirman
    V2  ...marcadas con via:"override", no camufladas como usos directos
    V3  ...y con una nota que avisa de lo que implica al renombrar
    V4  preguntando por el OVERRIDE se sigue contestando bien (no se ha roto
        el sentido que ya funcionaba)
    V5  dos clases SIN parentesco con un metodo del mismo nombre siguen siendo
        homonimos: la union exige herencia, no solo el nombre
    V6  la jerarquia de tres alturas tambien (nieta -> hija -> base)

  De tests\python\test_round38.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  LA_UNIT = '''
    unit Ov;

    interface

    type
      TBase = class
      public
        procedure Pinta; virtual;
      end;

      THija = class(TBase)
      public
        procedure Pinta; override;
      end;

      TNieta = class(THija)
      public
        procedure Pinta; override;
      end;

      TAjena = class
      public
        procedure Pinta;
      end;

    procedure Usa;

    implementation

    procedure TBase.Pinta;
    begin
    end;

    procedure THija.Pinta;
    begin
      inherited;
    end;

    procedure TNieta.Pinta;
    begin
      inherited;
    end;

    procedure TAjena.Pinta;
    begin
    end;

    procedure Usa;
    var
      H: THija;
      N: TNieta;
      A: TAjena;
    begin
      H := THija.Create;
      H.Pinta;
      H.Pinta;
      N := TNieta.Create;
      N.Pinta;
      A := TAjena.Create;
      A.Pinta;
      H.Free;
      N.Free;
      A.Free;
    end;

    end.

    ''';
  DPR = '''
    program P38;

    uses
      Ov in 'Ov.pas';

    begin
    end.

    ''';
  DPROJ = '''
    <?xml version="1.0" encoding="utf-8"?>
    <Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">
      <PropertyGroup>
        <MainSource>P38.dpr</MainSource>
        <Platform>Win32</Platform>
        <DCC_UnitSearchPath>.</DCC_UnitSearchPath>
      </PropertyGroup>
    </Project>

    ''';
  TOK = 'r38';

type
  TRound38 = class(TPrueba)
  strict private
    L: TArray<string>;
    PAS: string;
    Cli: TCliente;
    function Linea0(const ElTexto: string; Desde: Integer = 0): Integer;
    function Refs(Line0: Integer): TJson;
    function Tiene(const J: TJson; const LaLista: string; const ElTexto: string): Boolean;
    function Llamadas(const J: TJson): TArray<TJson>;
  public
    procedure Mide; override;
  end;

{ 0-based line of the first line whose stripped text equals texto. }
function TRound38.Linea0(const ElTexto: string; Desde: Integer = 0): Integer;
begin
  for var I := Desde to Length(L) - 1 do
  begin
    if L[I].Trim = ElTexto then
      Exit(I);
  end;
  raise EBateria.Create('no encuentro ' + ElTexto);
end;

function TRound38.Refs(Line0: Integer): TJson;
begin
  var Col := L[Line0].ToLower.IndexOf('pinta') + 1;
  var R := Cli.Call('delphi_references', ['path', PAS, 'line', Line0, 'character', Col]);
  try
    Exit(TJson.Cargado(R));
  except
    Exit(TJson.De(EnJson(Obj(['error', Copy(R, 1, 300)]))));
  end;
end;

{ Algun ancla de j[lista] ('confirmed' / 'rejected') contiene texto. }
function TRound38.Tiene(const J: TJson; const LaLista: string; const ElTexto: string): Boolean;
begin
  Result := Alguno(Aciertos(J, LaLista), function(const C: TJson): Boolean
begin
  Result := C['text'].Trae(ElTexto);
end);
end;

{ Las LLAMADAS confirmadas (H.Pinta / N.Pinta), no las declaraciones. }
function TRound38.Llamadas(const J: TJson): TArray<TJson>;
begin
  Result := LosQue(Aciertos(J, 'confirmed'), function(const C: TJson): Boolean
begin
  Result := C['text'].Trae('.Pinta;') and not (C['text'].Txt.Trim.StartsWith('procedure'));
end);
end;

procedure TRound38.Mide;
begin
  var Exedir := Base + '\srv';
  CreaCarpeta(Exedir);
  // TBase.Pinta virtual -> THija override -> TNieta override. TAjena.Pinta NO tiene nada que ver: mismo nombre, otra familia.
  // La unit va con su PROYECTO al lado. Sin el va SIN CONFIGURAR y el motor resuelve la declaracion y poco mas, que no es lo
  // que mide esta bateria. Hasta el 2026-09-21 colaba igual, pero por accidente: la busqueda de configuracion subia ocho
  // niveles sin mirar la jaula y adoptaba un "fuera-de-la-jaula.dproj" de 10 bytes que otra bateria habia dejado en %TEMP%. Al
  // cerrar esa subida (PuedoSubirA) esta bateria se quedo sin el apoyo prestado y se vio lo que de verdad necesitaba.
  CreaCarpeta(Jaula + '\u');
  PAS := Jaula + '\u\Ov.pas';
  EscribeDos(PAS, LA_UNIT);
  EscribeDos(Jaula + '\u\P38.dpr', DPR);
  EscribeDos(Jaula + '\u\P38.dproj', DPROJ);
  L := LA_UNIT.Split([#10]);
  var Port := PuertoLibre;
  EscribeDos(Exedir + '\settings.ini', string.Join(#10,
    ['[Server]', 'BindIP=127.0.0.1', '', '[Workspace.R38]', Format('Token=%s', [TOK]), Format('Roots=%s', [Jaula]), '']));
  ArrancaHttp(Port, nil);
  // el plazo de esta bateria
  Cli := Cliente(Port, TOK, 300, 'r38');
  var LaBase := Linea0('procedure Pinta; virtual;');
  var Hija := Linea0('procedure Pinta; override;');
  var Ajena := Linea0('procedure Pinta;');
  // V1
  var J := Refs(LaBase);
  var Ll := Llamadas(J);
  Check('V1 el virtual de la base ve las llamadas reales', Length(Ll) >= 3,
    Format('confirmed=%s', [Copy(J['confirmed'].Txt, 1, 260)]));
  Check('V1b ...y NO dice que no lo llama nadie', Length(Aciertos(J, 'confirmed')) > 2, Copy(J.Txt, 1, 260));
  // V2
  Check('V2 las de la familia van marcadas via:"override"', Todos(Ll, function(const C: TJson): Boolean
begin
  Result := (C['via'].Txt = 'override');
end) and (Ll <> nil), Copy(Juntos(Ll), 1, 260));
  // V3
  Check('V3 la respuesta avisa de lo que implica al renombrar', Abre(J['familyNote'].Txt, SN_REFS_FAMILY_NOTE),
    Copy(J['familyNote'].Txt, 1, 200));
  // V5 Los negativos exigen que la respuesta EXISTA: la llamada ajena tiene que estar clasificada como homonimo (rejected), no
  // solo ausente de confirmed - un refs() fallido ({'error': ...}) no tiene ni una cosa ni la otra.
  Check('V5 la clase SIN parentesco sigue siendo homonimo', Tiene(J, 'rejected', 'A.Pinta') and
    not Tiene(J, 'confirmed', 'A.Pinta'), Copy(SoloEsos(J, ['confirmed', 'rejected', 'error']), 1, 260));
  // V6
  Check('V6 la jerarquia de tres alturas tambien cuenta', Alguno(Aciertos(J, 'confirmed'), function(const C: TJson): Boolean
begin
  Result := C['text'].Trae('N.Pinta');
end), Copy(J['confirmed'].Txt, 1, 260));
  // V4
  var J2 := Refs(Hija);
  Check('V4 preguntando por el override se sigue contestando bien', Length(Llamadas(J2)) >= 2,
    Copy(J2['confirmed'].Txt, 1, 260));
  Check('V4b ...y la clase ajena tampoco entra ahi', Tiene(J2, 'rejected', 'A.Pinta') and
    not Tiene(J2, 'confirmed', 'A.Pinta'), Copy(SoloEsos(J2, ['confirmed', 'rejected', 'error']), 1, 260));
  // y desde la clase ajena, solo lo suyo
  var J3 := Refs(Ajena);
  // ...y la pregunta SI resolvio su propia familia: su llamada confirmada y las de la otra familia clasificadas como homonimos
  Check('V5b desde la clase ajena no entra nada de la otra familia', Tiene(J3, 'confirmed', 'A.Pinta') and
    Tiene(J3, 'rejected', 'H.Pinta') and Tiene(J3, 'rejected', 'N.Pinta') and
    not (Tiene(J3, 'confirmed', 'H.Pinta') or Tiene(J3, 'confirmed', 'N.Pinta')),
    Copy(SoloEsos(J3, ['confirmed', 'rejected', 'error']), 1, 260));
end;

initialization
  Apunta('round38', 'test_round38', TRound38);

end.
