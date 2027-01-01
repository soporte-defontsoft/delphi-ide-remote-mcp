unit Bat.ReferencesArtefacto129;

{ 1.29 (EH3 del revisor del paisaje): references y rename saltaban, por su NOMBRE, las carpetas que se llaman
  como un artefacto (win32, win64, debug, release, dcu) tambien cuando tenian una unidad que el proyecto lista en
  su .dpr: el uso de alli no salia (medido el 7-nov-2026: 2 ficheros escaneados) y un rename lo dejaba con el
  nombre viejo. Lo que el proyecto lista es suyo, este donde este.

    A1 references desde la declaracion: el uso en debug\UEnDebug.pas (unidad del .dpr) sale confirmado
    A2 control: una unidad en debug\ que el proyecto NO lista sigue sin escanearse (la lista de artefactos vale)

  De tests\python\test_references_artefacto_129.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba;

type
  TReferencesArtefacto129 = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure TReferencesArtefacto129.Mide;
begin
  var P := Base + '\jail\MideEH3';
  CreaCarpeta(P + '\debug');
  Arranca(['DELPHI_MCP_ROOTS=' + Base + '\jail'], 180);
  var R := Llama('delphi_create', ['kind', 'project-console', 'name', 'MideEH3', 'dir', P]);
  var Dproj := P + '\MideEH3.dproj';
  Llama('delphi_create', ['kind', 'unit', 'name', 'UFuente', 'project', Dproj]);
  Llama('delphi_create', ['kind', 'unit', 'name', 'UEnDebug', 'dir', 'debug', 'project', Dproj]);
  var Fuente := P + '\UFuente.pas';
  var ENDebug := P + '\debug\UEnDebug.pas';
  Llama('delphi_edit', ['path', Fuente, 'old', 'interface', 'new', 'interface'#13#10#13#10'function MideSimbolo: Integer;']);
  Llama('delphi_edit', ['path', Fuente, 'old', 'implementation', 'new',
    'implementation'#13#10#13#10'function MideSimbolo: Integer;'#13#10'begin'#13#10'  Result := 1;'#13#10'end;']);
  Llama('delphi_edit', ['path', ENDebug, 'old', 'implementation', 'new',
    'implementation'#13#10#13#10'uses'#13#10'  UFuente;'#13#10#13#10'function UsaElSimbolo: ' +
        'Integer;'#13#10'begin'#13#10'  Result := MideSimbolo + 1;'#13#10'end;']);
  // una unidad en debug\ que el proyecto NO lista: la lista de artefactos sigue valiendo para ella
  Escribe(P + '\debug\Suelta.pas', Crlf('unit ' +
      'Suelta;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'uses UFuente;'#13#10#13#10'procedure ' +
      'X;'#13#10'begin'#13#10'  MideSimbolo;'#13#10'end;'#13#10#13#10'end.'#13#10));
  R := Llama('delphi_references', ['path', Fuente, 'line', 4, 'character', 10], 150);
  var J := TJson.De(R);
  var LosFicheros := Cada(J.Hondo(['confirmed', 'files']) + J.Hondo(['unverified', 'files']), function(const F: TJson): string
    begin
      Result := F['name'].Txt;
    end);
  Check('A1 el uso en debug\UEnDebug.pas (unidad del .dpr) sale. ROJO contra 958be0fe: no se escaneaba',
    MatchStr('UEnDebug.pas', LosFicheros), Dice([Junta(LosFicheros), Copy(R, 1, 300)]));
  Check('A2 control: debug\Suelta.pas, que el proyecto no lista, sigue fuera', not MatchStr('Suelta.pas', LosFicheros),
    Junta(LosFicheros));
  // A3 (revisor de regresiones de la 1.29): el .dpr que escribe una unidad con otras mayusculas que el disco no hace que se
  // lea dos veces (salian sus usos repetidos)
  var DPR := P + '\MideEH3.dpr';
  var ElTexto := TextoUtf8(DPR);
  EscribeCrudo(DPR, #$EF#$BB#$BF + AUtf8(Crlf(ElTexto.Replace('''UFuente.pas''', '''UFUENTE.PAS'''))));
  R := Llama('delphi_references', ['path', Fuente, 'line', 4, 'character', 10], 150);
  J := TJson.De(R);
  var LasLineas: TArray<string> := nil;
  for var F in J.Hondo(['confirmed', 'files']) + J.Hondo(['unverified', 'files']) do
    for var H in F['hits'].Lista do
      LasLineas := LasLineas + [F['name'].Txt.ToLower + ' ' + H['line'].Txt];
  Check('A3 una unidad que el .dpr escribe con otras mayusculas no sale dos veces',
    TextoUtf8(DPR).Contains('''UFUENTE.PAS''') and (Length(LasLineas) = Length(Menos(LasLineas, nil))) and
    MatchStr('uendebug.pas 12', LasLineas), Dice([Junta(LasLineas), Copy(R, 1, 200)]));
end;

initialization
  Apunta('references_artefacto_129', 'references en una carpeta con nombre de artefacto (1.29)', TReferencesArtefacto129);

end.
