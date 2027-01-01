unit Bat.UnidadRenombrada141;

{ 1.41: cambiarle el nombre a una unidad, y moverla en un proyecto que la nombra sin su 'in'.

  Encontrado el 1-ene-2027 con operaciones al azar sobre los ejemplos del IDE. Renombrar una unidad no es una operacion
  del servidor desde la 1.23 (un move toca lo que se le nombra), y quien lo pide recibe el camino a mano; el camino no
  llevaba a ninguna parte:
    1. delphi_rename_symbol sobre el nombre en su cabecera, donde apunta cualquiera, contestaba LSP-003 ("you are pointing
       at text that is not a symbol") y no RENAME-041, que solo salia desde un uses.
    2. RENAME-041 mandaba a fix-references, que busca el fichero por su NOMBRE: el de una renombrada no lo encuentra, y el
       proyecto se quedaba sin compilar.
    3. fix-references no miraba las unidades que el .dpr o el .dpk nombra sin su 'in' (contains UConsts;): movida una,
       "0 re-pointed, 0 that do not appear", con el proyecto roto.

      R1 rename sobre la cabecera: RENAME-041, con lo que hay que hacer. Nada escrito
      R2 ...y desde el uses de otra unidad, lo mismo
      R3 control: un simbolo de esa unidad se sigue renombrando, y el nombre nuevo ilegal dice lo suyo (RENAME-001, 002)
      P1 los pasos que dice, uno a uno, con un form que no es el principal y otra unidad que la usa: el proyecto compila, el
         .dpr conserva el orden y los CreateForm, y el .dproj lista la nueva y no la vieja
      P2 fix-references, a medio camino: dice que una renombrada no se busca, y que hacer
      F1 un .dpr que nombra una unidad sin su 'in', y la unidad movida a una subcarpeta: fix-references la re-apunta en los
         dos ficheros y el proyecto compila
      F2 ...y en un paquete (.dpk)
      F3 control: otra vez fix-references, 0 cambios y ni un byte
      F4 el .dpr ya arreglado a mano, y el .dproj no: fix-references cambia su entrada, y no anade otra a cada llamada
      F5 control: un proyecto sano con su .dpr en otra carpeta (MainSource src\App.dpr): 0 cambios y ni un byte
      F6 el .dpr bien, el .dproj viejo, y una copia antigua de la unidad en otra carpeta: la del .dpr manda, y el .dpr ni un
         byte (por su nombre daba con la copia y cambiaba el .dpr); F7 la entrada nueva ya en el .dproj: no se pone dos veces
      F8 el .dpr nombra otra unidad de fuera de las raices, con su entrada vieja en el .dproj: fix-references sigue con las
         demas, y contesta lo mismo exista o no ese fichero (GUARD-002 y nada mas, en la r4)
      R4 rename sobre el nombre de un programa: RENAME-055 (save-as), no los pasos de una unidad
         (F4, F5 y R4, del segundo lector de la 1.41: rojas contra la r2; F6, contra la r3)

  Rojo contra la 1.40.0: R1, P2, F1 y F2.

  De tests\python\test_unidad_renombrada_141.py. }

interface

implementation

uses
  System.SysUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TUnidadRenombrada141 = class(TPrueba)
  strict private
    FDir, FDproj, FDpr: string;
    function Renombra(const AFichero: string; ALinea, AColumna: Integer; const ANuevo: string; const AModo: string = 'apply'): string;
    function Cfg(const AComando: string; const APath: string = ''): string;
    function Compila: Boolean;
    function LineaCon(const AFichero, ATrozo: string): Integer;
    function Lista(const AUnidad: string): Boolean;
    procedure SinSuIn(const ALetra, AClase, AExt, AQue: string);
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function TUnidadRenombrada141.SitioDelExe: string;
begin
  Result := 'srv';
end;

function TUnidadRenombrada141.Renombra(const AFichero: string; ALinea, AColumna: Integer; const ANuevo, AModo: string): string;
begin
  Result := Llama('delphi_rename_symbol', ['path', FDir + '\' + AFichero, 'line', ALinea, 'character', AColumna, 'newname', ANuevo,
    'mode', AModo]);
end;

function TUnidadRenombrada141.Cfg(const AComando, APath: string): string;
begin
  if APath = '' then
    Result := Llama('delphi_config', ['command', AComando, 'project', FDproj])
  else
    Result := Llama('delphi_config', ['command', AComando, 'project', FDproj, 'path', FDir + '\' + APath]);
end;

function TUnidadRenombrada141.Compila: Boolean;
begin
  Result := TJson.De(Llama('delphi_build', ['project', FDproj]))['success'].Algo;
end;

{ La primera linea (0-based) de un fichero que lleva ATrozo; -1 si ninguna. }
function TUnidadRenombrada141.LineaCon(const AFichero, ATrozo: string): Integer;
begin
  var L := Lineas(TextoUtf8(AFichero));
  for var I := 0 to High(L) do
    if L[I].Contains(ATrozo) then
      Exit(I);
  Result := -1;
end;

{ Si el .dproj lista esa unidad, con esa ruta. }
function TUnidadRenombrada141.Lista(const AUnidad: string): Boolean;
begin
  Result := TextoUtf8(FDproj).Contains('<DCCReference Include="' + AUnidad + '"');
end;

procedure TUnidadRenombrada141.SinSuIn(const ALetra, AClase, AExt, AQue: string);
begin
  FDir := Jaula + '\' + ALetra;
  FDproj := FDir + '\Pro' + ALetra + '.dproj';
  var Principal := FDir + '\Pro' + ALetra + AExt;
  // dos ficheros con el mismo nombre en el workspace no se adivinan
  var Un := 'UConsts' + ALetra;
  Llama('delphi_create', ['kind', AClase, 'name', 'Pro' + ALetra, 'dir', FDir]);
  Llama('delphi_create', ['kind', 'unit', 'name', Un, 'dir', FDir, 'project', FDproj]);
  Llama('delphi_edit', ['path', Principal, 'atline', LineaCon(Principal, Un + '.pas') + 1,
    'fragment', Format('%0:s in ''%0:s.pas''', [Un]), 'new', Un]);
  var SinIn := not TextoUtf8(Principal).Contains(Un + ' in') and Compila;
  Llama('delphi_move', ['path', FDir + '\' + Un + '.pas', 'dest', FDir + '\comun\' + Un + '.pas']);
  var R := Cfg('fix-references');
  Check(Format('%s %s que nombra la unidad sin su ''in'', y ella movida: re-apuntada en los dos ficheros, y compila. ROJO contra 1.40.0',
    [ALetra, AQue]), SinIn and TextoUtf8(Principal).Contains(Format('%0:s in ''comun\%0:s.pas''', [Un])) and
    Lista('comun\' + Un + '.pas') and not Lista(Un + '.pas') and Compila, Copy(R, 1, 400));
  var Foto := Crudo(Principal) + Crudo(FDproj);
  R := Cfg('fix-references');
  Check(Format('F3 control: otra vez, nada que hacer y ni un byte (%s)', [AExt]), (Crudo(Principal) + Crudo(FDproj) = Foto) and
    R.Contains(': 0 re-pointed, 0 that'), R);
end;

procedure TUnidadRenombrada141.Mide;
begin
  Arranca([], 200);
  FDir := Jaula + '\uno';
  FDproj := FDir + '\App.dproj';
  FDpr := FDir + '\App.dpr';
  Llama('delphi_create', ['kind', 'project-vcl', 'name', 'App', 'dir', FDir]);
  Llama('delphi_create', ['kind', 'form-vcl', 'name', 'UFicha', 'dir', FDir, 'project', FDproj]);
  Llama('delphi_create', ['kind', 'unit', 'name', 'UUsa', 'dir', FDir, 'project', FDproj]);
  var Usa := FDir + '\UUsa.pas';
  Llama('delphi_edit', ['path', Usa, 'adduses', 'UFicha']);
  var EnUses := LineaCon(Usa, 'UFicha');
  var SuUses := Lineas(TextoUtf8(Usa))[EnUses];
  var DprAntes := TextoUtf8(FDpr);
  var Antes := Crudo(FDpr) + Crudo(FDproj) + Crudo(FDir + '\UFicha.pas');
  Check('(preparacion) el proyecto compila', Compila);
  var R := Renombra('UFicha.pas', 0, 7, 'UCliente');
  Check('R1 rename sobre la cabecera de la unidad: RENAME-041, con que hacer. ROJO contra 1.40.0', Es(R, SR_RENAME_UNIDAD_FMT) and
    not Es(R, SR_REFS_NO_DEFINITION_FMT), Copy(R, 1, 500));
  R := Renombra('UUsa.pas', EnUses, SuUses.IndexOf('UFicha') + 1, 'UCliente');
  Check('R2 ...y desde el uses de otra unidad', Es(R, SR_RENAME_UNIDAD_FMT), Copy(R, 1, 500));
  Check('R2 ...sin escribir nada', Crudo(FDpr) + Crudo(FDproj) + Crudo(FDir + '\UFicha.pas') = Antes);
  R := Renombra('UFicha.pas', 0, 7, 'begin');
  var R2 := Renombra('UFicha.pas', 0, 7, '1A');
  Check('R3 control: el nombre nuevo ilegal dice lo suyo', Es(R, SR_RENAME_RESERVED_FMT) and Es(R2, SR_RENAME_BAD_IDENT_FMT),
    Copy(R, 1, 200) + Copy(R2, 1, 200));
  R := Renombra('App.dpr', 0, 9, 'Otro');
  Check('R4 rename sobre el nombre de un programa: RENAME-055, no los pasos de una unidad', Es(R, SR_RENAME_PROYECTO_FMT) and
    not Es(R, SR_RENAME_UNIDAD_FMT), Copy(R, 1, 400));
  var Clase := TRegEx.Match(TextoUtf8(FDir + '\UFicha.pas'), '(\w+) = class\(TForm\)').Groups[1].Value;
  var EnClase := LineaCon(FDir + '\UFicha.pas', Clase + ' = class');
  R := Renombra('UFicha.pas', EnClase, Lineas(TextoUtf8(FDir + '\UFicha.pas'))[EnClase].IndexOf(Clase) + 1, Clase + 'Nueva', 'preview');
  Check('R3 control: un simbolo de la unidad se sigue pudiendo renombrar', TJson.De(R)['applicable'].Algo, Copy(R, 1, 400));

  // P: los pasos de RENAME-041
  for var Ext in ['.pas', '.dfm'] do
    Llama('delphi_move', ['path', FDir + '\UFicha' + Ext, 'dest', FDir + '\UCliente' + Ext]);
  Llama('delphi_edit', ['path', FDir + '\UCliente.pas', 'old', 'unit UFicha;', 'new', 'unit UCliente;']);
  R := Cfg('fix-references');
  Check('P2 fix-references a medio camino: una renombrada no se busca, y que hacer. ROJO contra 1.40.0',
    Es(R, SN_ARREGLA_RENOMBRADAS) and R.Contains('UFicha.pas'), R);
  var Entrada := Lineas(TextoUtf8(FDpr))[LineaCon(FDpr, 'UFicha.pas')];
  Llama('delphi_edit', ['path', FDpr, 'old', Entrada, 'new', Entrada.Replace('UFicha in', 'UCliente in').Replace('UFicha.pas', 'UCliente.pas')]);
  Cfg('add-unit', 'UCliente.pas');
  Cfg('remove-unit', 'UFicha.pas');
  Llama('delphi_edit', ['path', Usa, 'old', SuUses, 'new', SuUses.Replace('UFicha', 'UCliente')]);
  Check('P1 los pasos que dice RENAME-041: el proyecto compila', Compila);
  Check('P1 ...el .dpr, como estaba con el nombre nuevo (orden y CreateForm)',
    TextoUtf8(FDpr) = DprAntes.Replace('UFicha in', 'UCliente in').Replace('UFicha.pas', 'UCliente.pas'), TextoUtf8(FDpr));
  Check('P1 ...y el .dproj lista la nueva y no la vieja', Lista('UCliente.pas') and not Lista('UFicha.pas'));

  SinSuIn('F1', 'project-vcl', '.dpr', 'un .dpr');
  SinSuIn('F2', 'project-package', '.dpk', 'un .dpk');

  FDir := Jaula + '\F4';
  FDproj := FDir + '\ProF4.dproj';
  FDpr := FDir + '\ProF4.dpr';
  Llama('delphi_create', ['kind', 'project-vcl', 'name', 'ProF4', 'dir', FDir]);
  Llama('delphi_create', ['kind', 'unit', 'name', 'UConstsF4', 'dir', FDir, 'project', FDproj]);
  Llama('delphi_move', ['path', FDir + '\UConstsF4.pas', 'dest', FDir + '\sub\UConstsF4.pas']);
  Entrada := Lineas(TextoUtf8(FDpr))[LineaCon(FDpr, 'UConstsF4.pas')];
  Llama('delphi_edit', ['path', FDpr, 'old', Entrada, 'new', Entrada.Replace('''UConstsF4.pas''', '''sub\UConstsF4.pas''')]);
  R := Cfg('fix-references');
  var UnaSola := Lista('sub\UConstsF4.pas') and not Lista('UConstsF4.pas') and
    (TRegEx.Matches(TextoUtf8(FDproj), 'DCCReference Include="[^"]*UConstsF4').Count = 1);
  R2 := Cfg('fix-references');
  Check('F4 el .dpr arreglado a mano y el .dproj no: su entrada pasa a la nueva, una sola, y la segunda vez nada que hacer',
    UnaSola and R2.Contains(': 0 re-pointed, 0 that') and Compila, Dice([Copy(R, 1, 300), Copy(R2, 1, 200)]));

  FDir := Jaula + '\F6';
  FDproj := FDir + '\ProF6.dproj';
  FDpr := FDir + '\ProF6.dpr';
  Llama('delphi_create', ['kind', 'project-vcl', 'name', 'ProF6', 'dir', FDir]);
  Llama('delphi_create', ['kind', 'unit', 'name', 'UConstsF6', 'dir', FDir, 'project', FDproj]);
  Llama('delphi_move', ['path', FDir + '\UConstsF6.pas', 'dest', FDir + '\viejo\UConstsF6.pas', 'copy', True]);
  Llama('delphi_move', ['path', FDir + '\UConstsF6.pas', 'dest', FDir + '\bueno\UConstsF6.pas']);
  Entrada := Lineas(TextoUtf8(FDpr))[LineaCon(FDpr, 'UConstsF6.pas')];
  Llama('delphi_edit', ['path', FDpr, 'old', Entrada, 'new', Entrada.Replace('''UConstsF6.pas''', '''bueno\UConstsF6.pas''')]);
  var DprBueno := Crudo(FDpr);
  var LaBuena: TFunc<Boolean> := function: Boolean
    begin
      Result := Lista('bueno\UConstsF6.pas') and (TRegEx.Matches(TextoUtf8(FDproj), 'DCCReference Include="[^"]*UConstsF6').Count = 1);
    end;
  R := Cfg('fix-references');
  Check('F6 el .dpr bien y una copia vieja en otra carpeta: el .dproj a la del .dpr, y el .dpr ni un byte', LaBuena() and
    (Crudo(FDpr) = DprBueno) and Compila, Copy(R, 1, 400));
  EscribeCrudo(FDpr, DprBueno.Replace('''bueno\UConstsF6.pas''', '''UConstsF6.pas'''));
  Borra(FDir + '\viejo\UConstsF6.pas');
  R := Cfg('fix-references');
  Check('F7 la entrada nueva ya en el .dproj y el .dpr viejo: el .dpr, arreglado, y una sola', LaBuena() and
    TextoUtf8(FDpr).Contains('''bueno\UConstsF6.pas''') and Compila, Copy(R, 1, 400));

  FDir := Jaula + '\F8';
  FDproj := FDir + '\ProF8.dproj';
  FDpr := FDir + '\ProF8.dpr';
  Llama('delphi_create', ['kind', 'project-vcl', 'name', 'ProF8', 'dir', FDir]);
  for var Un in ['UFueraF8', 'UMovidaF8'] do
    Llama('delphi_create', ['kind', 'unit', 'name', Un, 'dir', FDir, 'project', FDproj]);
  CreaCarpeta(Base + '\fuera');
  CreaCarpeta(FDir + '\sub');
  EscribeCrudo(Base + '\fuera\UFueraF8.pas', Crudo(FDir + '\UFueraF8.pas'));
  EscribeCrudo(FDir + '\sub\UMovidaF8.pas', Crudo(FDir + '\UMovidaF8.pas'));
  Borra(FDir + '\UFueraF8.pas');
  Borra(FDir + '\UMovidaF8.pas');
  var ElDpr := Crudo(FDpr).Replace('''UFueraF8.pas''', '''..\..\fuera\UFueraF8.pas''');
  var ElDproj := Crudo(FDproj);
  var Dichos: TArray<string> := [];
  for var Existe in [True, False] do
  begin
    EscribeCrudo(FDpr, ElDpr);
    EscribeCrudo(FDproj, ElDproj);
    if not Existe then
      Borra(Base + '\fuera\UFueraF8.pas');
    Dichos := Dichos + [Cfg('fix-references')];
  end;
  Check('F8 una unidad de fuera de las raices: las demas, re-apuntadas, y la misma respuesta exista o no', (Dichos[0] = Dichos[1]) and
    Dichos[0].Contains(': 1 re-pointed') and Lista('sub\UMovidaF8.pas') and not Dichos[0].Contains('UFueraF8'),
    Dice([Copy(Dichos[0], 1, 300), Copy(Dichos[1], 1, 300)]));

  FDir := Jaula + '\F5';
  FDproj := FDir + '\ProF5.dproj';
  FDpr := FDir + '\src\ProF5.dpr';
  Llama('delphi_create', ['kind', 'project-console', 'name', 'ProF5', 'dir', FDir]);
  Llama('delphi_create', ['kind', 'unit', 'name', 'UConstsF5', 'dir', FDir, 'project', FDproj]);
  CreaCarpeta(FDir + '\src');
  for var F in ['ProF5.dpr', 'UConstsF5.pas'] do
  begin
    EscribeCrudo(FDir + '\src\' + F, Crudo(FDir + '\' + F));
    Borra(FDir + '\' + F);
  end;
  EscribeCrudo(FDpr, Crudo(FDpr).Replace('UConstsF5 in ''UConstsF5.pas''', 'UConstsF5'));
  EscribeCrudo(FDproj, Crudo(FDproj).Replace('<MainSource>ProF5.dpr</MainSource>', '<MainSource>src\ProF5.dpr</MainSource>').Replace(
    'Include="UConstsF5.pas"', 'Include="src\UConstsF5.pas"'));
  var Foto := Crudo(FDpr) + Crudo(FDproj);
  R := Cfg('fix-references');
  Check('F5 control: el .dpr en otra carpeta y todo en su sitio: nada que hacer, y ni un byte', (Foto = Crudo(FDpr) + Crudo(FDproj)) and
    Foto.Contains('src\UConstsF5.pas') and R.Contains(': 0 re-pointed, 0 that'), Copy(R, 1, 400));
end;

initialization
  Apunta('unidad_renombrada_141', 'unidad renombrada 1.41', TUnidadRenombrada141);

end.
