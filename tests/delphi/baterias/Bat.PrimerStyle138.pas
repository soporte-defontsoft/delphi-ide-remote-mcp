unit Bat.PrimerStyle138;

{ 1.38 (R4): el PRIMER .style de un proyecto lo crea delphi_styles insert, con su estilo dentro.

  insert sin style crea un estilo de primer nivel (1.36), pero el fichero tenia que existir y empezar por un
  TStyleContainer (STYLE-001, STYLE-085), y ninguna de las dos decia como se siembra: en el completo de la 1.37 un modelo
  leyo un .style de Redist y escribio la raiz con delphi_textedit, unas seis llamadas.

    N1 insert sin style en un .style que no esta: el fichero nuevo, con su contenedor y el estilo, y lo dice (ROJO: STYLE-001)
    N2 el siguiente estilo va al mismo fichero, y view y lint lo leen
    N3 con acentos en el nombre: se lee igual
    N4 lo que FMX no cargaria no deja un fichero a medias
    N5 en una carpeta que no esta, la crea con el; (guarda) los demas comandos sobre uno que no esta: STYLE-001
    N6 (guarda) fuera de la jaula: negado, y nada escrito

  De tests\python\test_primer_style_138.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TPrimerStyle138 = class(TPrueba)
  strict private
    function Styles(const Cmd: string; const Path: string; const K: array of const): string;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TPrimerStyle138.Ayudantes: TArray<string>;
begin
  Result := [CONVERSOR] + RENDERIZADORES;
end;

function TPrimerStyle138.Styles(const Cmd: string; const Path: string; const K: array of const): string;
begin
  Result := Llama('delphi_styles', Une(['command', Cmd, 'path', Path], K), 120);
end;

procedure TPrimerStyle138.Mide;
begin
  var Fuera := Base + '\fuera';
  var D := Jaula + '\estilos';
  CreaCarpeta(D);
  CreaCarpeta(Fuera);
  Arranca([], 200);
  var F := D + '\App.style';
  var R := Styles('insert', F, ['name', 'tarjeta', 'classname', 'TLayout', 'props', 'Align=Center;Size.Width=120']);
  var T: string;
  if Existe(F) then
    T := TalCual(F)
  else
    T := '';
  var L := Lineas(T);
  Check('N1 el fichero nace con su TStyleContainer y el estilo dentro (ROJO en la 1.37: STYLE-001)',
    Iguales(Copy(L, 0, 3), ['object TStyleContainer', '  object TLayout', '    StyleName = ''tarjeta''']) and
    Iguales(Copy(L, Length(L) - 2, 2), ['  end', 'end']), Dice([Copy(R, 1, 300), T]));
  Check('N1 ...y lo dice: STYLE-090 y STYLE-086', Es(R, SN_STYLES_FICHERO_NUEVO_FMT) and
    R.Contains('App.style is a new file') and Es(R, SN_STYLES_ESTILO_INSERTADO_FMT), Copy(R, 1, 400));
  R := Styles('insert', F, ['name', 'boton', 'classname', 'TRectangle', 'props', 'Fill.Color=xFF204060']);
  Check('N2 el siguiente, en el mismo, sin decir que es nuevo', Es(R, SN_STYLES_ESTILO_INSERTADO_FMT) and
    not Es(R, SN_STYLES_FICHERO_NUEVO_FMT), Copy(R, 1, 300));
  var V := Styles('view', F, []);
  var Li := Styles('lint', D, []);
  Check('N2 view los da y lint no se queja', V.Contains('tarjeta') and V.Contains('boton') and TJson.De(Li)['clean'].Si,
    Dice([Copy(V, 1, 300), Copy(Li, 1, 300)]));
  var G := D + '\Acentos.style';
  R := Styles('insert', G, ['name', 'sección_año', 'classname', 'TLayout']);
  Check('N3 con acentos en el nombre: view lo lee igual', Es(R, SN_STYLES_FICHERO_NUEVO_FMT) and
    IfThen(TJson.De(Styles('view', G, [])).Algo, TJson.De(Styles('view', G, [])).Txt,
    Styles('view', G, [])).Contains('sección_año'), Dice([Copy(R, 1, 300), Copy(Styles('view', G, []), 1, 300)]));
  var M := D + '\Mala.style';
  R := Styles('insert', M, ['name', 'x', 'classname', 'TNoExisteEnFmx']);
  Check('N4 una clase que FMX no tiene: negado y sin fichero', Abre(R, SR_STYLES_FMX_LO_IGNORARIA_FMT) and not Existe(M),
    Copy(R, 1, 300));
  R := Styles('insert', M, ['name', 'x', 'classname', 'TLayout', 'props', 'NoEsta=1']);
  Check('N4 una propiedad que no tiene: lo mismo', Abre(R, SR_STYLES_FMX_LO_IGNORARIA_FMT) and not Existe(M), Copy(R, 1, 300));
  var N := Jaula + '\nueva\de dos\A.style';
  R := Styles('insert', N, ['name', 'x', 'classname', 'TNoExisteEnFmx']);
  Check('N4 en una carpeta que no esta, negado: ni la carpeta', Abre(R, SR_STYLES_FMX_LO_IGNORARIA_FMT) and
    not Existe(Jaula + '\nueva'), Copy(R, 1, 300));
  R := Styles('insert', N, ['name', 'x', 'classname', 'TLayout']);
  Check('N5 en una carpeta que no esta: la crea con el fichero (ROJO: STYLE-001; Haiku, cuatro intentos)',
    Es(R, SN_STYLES_FICHERO_NUEVO_FMT) and TFile.Exists(N), Copy(R, 1, 300));
  var LosC1: TArray<string> := ['view', 'get', 'insert', 'clone'];
  var LosK1: TArray<TJson> := [Dic([]), Dic(['style', 'x']), Dic(['style', 'x', 'name', 'y', 'classname', 'TLayout']),
    Dic(['style', 'x', 'name', 'y'])];
  for var N1 := 0 to 3 do
  begin
    var C := LosC1[N1];
    var K := LosK1[N1];
    R := Llama('delphi_styles', Con(Dic(['command', C, 'path', M]), K), 120);
    Check(Format('N5 (guarda) %s sobre uno que no esta: STYLE-001', [C]), Es(R, SR_STYLES_MISSING_FMT) and not Existe(M),
      Copy(R, 1, 200));
  end;
  R := Styles('insert', D + '\A.txt', ['name', 'x', 'classname', 'TLayout']);
  Check('N5 (guarda) un .txt no es un .style', Abre(R, SR_STYLES_MISSING_FMT) and not Existe(D + '\A.txt'), Copy(R, 1, 200));
  var Z := Fuera + '\Z.style';
  R := Styles('insert', Z, ['name', 'x', 'classname', 'TLayout']);
  Check('N6 (guarda) fuera de la jaula: negado y nada escrito', Rechazado(R) and Es(R, SR_JAIL_FMT) and not Existe(Z),
    Copy(R, 1, 200));
end;

initialization
  Apunta('primer_style_138', '1.38: el primer .style', TPrimerStyle138);

end.
