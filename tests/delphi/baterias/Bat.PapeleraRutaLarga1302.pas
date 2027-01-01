unit Bat.PapeleraRutaLarga1302;

{ Una copia de la papelera que el servidor no podria ni restaurar ni purgar no se hace (1.31.0, GUARD-047).

  Medido el 3-dic-2026: el exe no declara longPathAware y Windows le abre rutas de hasta 259 caracteres (A24 de
  la 1.29); para LISTAR una carpeta le pide su ruta mas '\*'. La papelera alarga cada ruta (su carpeta, el dia, el
  cajon y el sello). Un delphi_delete de una carpeta de prueba de Hermes del 14-nov (226 en su sitio) la dejo en la
  papelera con 268, y desde entonces la purga avisaba en cada arranque de produccion que el dia se quedaba
  (GUARD-040 en una carpeta de 258): ni se restauraba ni se purgaba.

    P1 (guarda, la frontera) carpeta cuya copia pide 259 a Windows: se borra, se restaura con delphi_move, se borra
       otra vez y la copia se purga
    P2 la misma con 260: GUARD-047, la carpeta intacta y nada en la papelera (ROJO contra 1.30.1: la borraba y la
       purga de su copia no podia)
    P3 un fichero suelto cuya copia tendria 260: GUARD-047, sigue en su sitio (ROJO contra 1.30.1)
    P4 (guarda) el mismo con 259: se borra y su copia la purga el operador. Un agente no: esa copia no lleva marca
       de dueno (la copia + '.by' pasa del tope del escritor atomico) y desde K4 del cierre de la 1.32.0 una copia
       sellada sin marca no la purga ningun agente (FILE-054)
    P5 delphi_move que MEZCLA en una carpeta que existe: la copia previa del origen no cabria (el destino si):
       GUARD-047, origen y destino como estaban, nada en la papelera
    P6 delphi_upload que PISA un fichero entero cuya copia no cabria: GUARD-047, el fichero con su contenido
    P7 (S1e del cierre de la 1.32.0) el delete de un changeset de ese fichero: GUARD-047 ya en el PREVIEW (se apilaba
       con el preview limpio y lo decia el commit)

  De tests\python\test_papelera_ruta_larga_1302.py. }

interface

implementation

uses
  System.SysUtils, System.Math, Lsp.Papelera, Bat.Ide, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  TOPE = 259;
  SELLO = '-123456789';

type
  TPapeleraRutaLarga1302 = class(TPrueba)
  strict private
    function Extra(const Cajon: string): Integer;
    procedure CarpetaHonda(out ASale1: string; out ASale2: string; const Raiz: string; const Nombre: string; Pedida: Integer; const Cajon: string = CAJON_BORRADOS);
    function FicheroDe(const Raiz: string; Pedida: Integer; const Cajon: string): string;
    function LosFicheros(const Dir: string): TArray<string>;
  public
    procedure Mide; override;
  end;

{ Lo que la papelera anade a la ruta de lo que guarda, con los nombres de sus nombradores. }
function TPapeleraRutaLarga1302.Extra(const Cajon: string): Integer;
begin
  Result := Length(PAPELERA + '\' + FormatDateTime('yyyymmdd', Date) + '\' + Cajon + '\') +
    Length(SELLO);
end;

{ raiz\nombre con una carpeta honda que tiene dentro un fichero de UNA letra: su copia en la papelera pide a Windows exactamente <pedida> caracteres (el fichero y el patron de listar su carpeta miden lo mismo). Devuelve (carpeta, fichero honda). }
procedure TPapeleraRutaLarga1302.CarpetaHonda(out ASale1: string; out ASale2: string; const Raiz: string; const Nombre: string; Pedida: Integer; const Cajon: string = CAJON_BORRADOS);
begin
  var Top := Raiz + '\' + Nombre;
  var Honda := (Pedida - Extra(Cajon)) - Length('\*');
  var D := Top;
  while Length(D) < Honda do
  begin
    // lo que cabe en el nombre de la siguiente carpeta
    var Resto := (Honda - Length(D)) - 1;
    var Seg := Min(40, Resto);
    // no dejar 1: otra carpeta necesita separador y nombre
    if Resto - Seg = 1 then
      Dec(Seg);
    D := D + '\' + StringOfChar('x', Seg);
  end;
  Exige(Length(D) = Honda, Dice([Length(D), Honda]));
  CreaCarpeta(D);
  var F := D + '\a';
  EscribeCrudo(F, 'hondo'#10);
  ASale1 := Top;
  ASale2 := F;
end;

{ Un fichero bajo raiz cuya copia en el cajon pide a Windows exactamente <pedida> caracteres. }
function TPapeleraRutaLarga1302.FicheroDe(const Raiz: string; Pedida: Integer; const Cajon: string): string;
begin
  var N := Pedida - Extra(Cajon);
  var Pref := Raiz + '\' + Format('f%d_', [Pedida]);
  var P := Pref + StringOfChar('z', N - Length(Pref));
  Exige(Length(P) = N, Dice([Length(P), N]));
  EscribeCrudo(P, 'original'#10);
  Result := P;
end;

function TPapeleraRutaLarga1302.LosFicheros(const Dir: string): TArray<string>;
begin
  Result := Ordena(Cada(Debajo(Dir), function(Ruta: string): string
begin
  Result := ExtractRelativePath(Dir + '\', Ruta);
end));
end;

procedure TPapeleraRutaLarga1302.Mide;
var
  Sigue: Boolean;
begin
  // en su forma LARGA: la que mide el servidor
  Jaula := Larga(Jaula);
  // RUTA_MAX_DE_WINDOWS de Lsp.Guard: lo que Windows abre a este proceso (A24 de la 1.29, medido)
  // la forma del sello de TrashStampedName (hhnnsszzz): solo su largo
  var Srv_: TCliente := Arranca;
  // P1: la frontera, 259
  var Top1: string;
  var F1: string;
  CarpetaHonda(Top1, F1, Jaula, 'c259', TOPE);
  var R := Srv_.Call('delphi_delete', ['path', Top1]);
  var Copia1 := Copias(Jaula, 'c259', CAJON_BORRADOS);
  Check('P1 (guarda) 259: la carpeta se borra a la papelera', not Fallo(R) and not Existe(Top1) and (Length(Copia1) = 1),
    Copy(R, 1, 200));
  if Copia1 <> nil then
  begin
    R := Srv_.Call('delphi_move', ['path', Copia1[0], 'dest', Top1]);
    Check('P1 (guarda) 259: su copia se restaura con delphi_move', not Fallo(R) and TFile.Exists(F1), Copy(R, 1, 200));
    R := Srv_.Call('delphi_delete', ['path', Top1]);
    Copia1 := Copias(Jaula, 'c259', CAJON_BORRADOS);
    if Copia1 <> nil then
      R := Srv_.Call('delphi_delete', ['path', Copia1[0], 'purge', True])
    else
      R := 'sin copia';
    Check('P1 (guarda) 259: y su copia se purga', not Fallo(R) and (Copias(Jaula, 'c259', CAJON_BORRADOS) = nil),
      Copy(R, 1, 200));
  end;
  // P2: 260
  var Top2: string;
  var F2: string;
  CarpetaHonda(Top2, F2, Jaula, 'c260', TOPE + 1);
  var Antes := LosFicheros(Top2);
  R := Srv_.Call('delphi_delete', ['path', Top2]);
  Check('P2 260: GUARD-047, la carpeta intacta y nada en la papelera', Rechazado(R) and
    Es(R, SR_PAPELERA_COPIA_NO_SE_ABRE_FMT) and Iguales(LosFicheros(Top2), Antes) and
    (Copias(Jaula, 'c260', CAJON_BORRADOS) = nil), Copy(R, 1, 260));
  Check('P2 260: la negativa nombra la ruta mas honda que tendria la copia y lo que pediria a Windows',
    R.Contains(PAPELERA) and R.Contains('c260') and R.Contains(IntToStr(TOPE + 1)) and R.Contains(IntToStr(TOPE)),
    Copy(R, 1, 400));
  // P3 y P4: un fichero suelto
  var P260 := FicheroDe(Jaula, TOPE + 1, CAJON_BORRADOS);
  R := Srv_.Call('delphi_delete', ['path', P260]);
  Check('P3 un fichero cuya copia pediria 260: GUARD-047 y sigue en su sitio', Rechazado(R) and
    Es(R, SR_PAPELERA_COPIA_NO_SE_ABRE_FMT) and TFile.Exists(P260), Copy(R, 1, 260));
  var P259 := FicheroDe(Jaula, TOPE, CAJON_BORRADOS);
  R := Srv_.Call('delphi_delete', ['path', P259]);
  var Copia4 := Copias(Jaula, ExtractFileName(P259), CAJON_BORRADOS);
  var R2: string;
  if Copia4 <> nil then
    R2 := Srv_.Call('delphi_delete', ['path', Copia4[0], 'purge', True])
  else
    R2 := 'sin copia';
  Check('P4 (guarda) 259: se borra a la papelera', not Fallo(R) and not Existe(P259) and (Length(Copia4) = 1), Copy(R, 1, 160));
  Check('P4 su copia de 259 va sin marca de dueno (K4): el agente no la purga (FILE-054) y sigue', (Length(Copia4) = 1) and
    not Existe(MarcaDe(Copia4[0])) and Rechazado(R2) and
    Es(R2, SR_FILE_PURGE_SIN_DUENO_FMT) and TFile.Exists(Copia4[0]), Copy(R2, 1, 200));
  // P5: delphi_move que mezcla en una carpeta que existe (la copia previa del origen va a la papelera)
  var Mov := Jaula + '\mov';
  CreaCarpeta(Mov);
  var S5: string;
  var F5: string;
  CarpetaHonda(S5, F5, Mov, 's', TOPE + 1);
  var T5 := Mov + '\t';
  CreaCarpeta(T5);
  EscribeCrudo(T5 + '\otro.txt', 'del destino'#10);
  var AntesS := LosFicheros(S5);
  var AntesT := LosFicheros(T5);
  R := Srv_.Call('delphi_move', ['path', S5, 'dest', T5]);
  Check('P5 move que mezcla: GUARD-047, origen y destino como estaban y nada en la papelera', Rechazado(R) and
    Es(R, SR_PAPELERA_COPIA_NO_SE_ABRE_FMT) and Iguales(LosFicheros(S5), AntesS) and Iguales(LosFicheros(T5), AntesT) and
    (Copias(Mov, 's', CAJON_BORRADOS) = nil), Copy(R, 1, 300));
  // P6: delphi_upload que pisa un fichero entero (su copia va al cajon de lo sustituido)
  var Sub := Jaula + '\sub';
  CreaCarpeta(Sub);
  var P6 := FicheroDe(Sub, TOPE + 1, CAJON_SUSTITUIDOS);
  R := Srv_.Call('delphi_upload', ['path', P6, 'offset', 0, 'chunkbase64', EnBase64('nuevo'#10)]);
  Sigue := (Crudo(P6) = 'original'#10);
  Check('P6 upload que pisa: GUARD-047 y el fichero con su contenido', Rechazado(R) and
    Es(R, SR_PAPELERA_COPIA_NO_SE_ABRE_FMT) and Sigue, Copy(R, 1, 260));
  // P7 (S1e del cierre de la 1.32.0): el delete de un changeset de un fichero cuya copia pediria 260 lo dice el PREVIEW, no
  // solo el commit: se apilaba con el preview limpio y el commit daba GUARD-047
  var Cs := Jaula + '\cs';
  CreaCarpeta(Cs);
  var P7 := FicheroDe(Cs, TOPE + 1, CAJON_BORRADOS);
  var Cid := IdDeChangeset(Srv_.Call('delphi_changeset', ['command', 'begin']));
  Srv_.Call('delphi_changeset', ['command', 'stage', 'id', Cid, 'kind', 'delete', 'path', P7]);
  var Pv := Srv_.Call('delphi_changeset', ['command', 'preview', 'id', Cid]);
  Srv_.Call('delphi_changeset', ['command', 'rollback', 'id', Cid]);
  Check('P7 (S1e) el delete de un changeset cuya copia pediria 260: el PREVIEW lo dice (GUARD-047) y el fichero sigue ' +
      '(ROJO contra la 1.32.0 de antes: preview limpio)', Es(Pv, SR_PAPELERA_COPIA_NO_SE_ABRE_FMT) and TFile.Exists(P7),
    Copy(Pv, 1, 400));
  // P4 (guarda): el operador (stdio SIN nombre) si purga la copia de 259 - Windows se la abre al servidor
  var Op: TCliente := Arranca([], 120, '', '', SIN_NOMBRE);
  if Copia4 <> nil then
    R := Op.Call('delphi_delete', ['path', Copia4[0], 'purge', True])
  else
    R := 'sin copia';
  Check('P4 (guarda) 259: y el operador la purga: el servidor la alcanza', Abre(R, SN_FILE_PURGED_FMT) and
    (Copias(Jaula, ExtractFileName(P259), CAJON_BORRADOS) = nil), Copy(R, 1, 160));
end;

initialization
  Apunta('papelera_ruta_larga_1302', '1.31.0: la copia de la papelera que no se podria restaurar ni purgar no se hace',
    TPapeleraRutaLarga1302);

end.
