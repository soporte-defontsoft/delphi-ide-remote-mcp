unit Bat.ChangesetSolape1191;

{ delphi_changeset: el preview ve lo que el commit va a rechazar por SOLAPE
  (1.19.1; Hermes, 15-oct-2026, informe 083258).

  Cada ancla se resuelve contra el fichero de ANTES del lote, y la descripcion de la
  tool lo dice: "an edit cannot anchor on a line an earlier edit of it writes". El
  preview no lo comprobaba: edit de la linea 17 + delete-line de la linea 17 daba
  CHSET-023 limpio con unresolved 0, y el commit caia en CHSET-026 (rollback
  completo). Medido contra 1bdb4d7.

    S1 la secuencia de Hermes (edit 17, create, delete-line 17): el preview la da
       por no resuelta, nombra la linea y la operacion 1, y no hay commit posible
    S2 dos edits que anclan en la misma linea: el segundo, no resuelto
    S3 control: edit de la linea 17 y delete-line de OTRA linea en blanco: limpio,
       y el commit aplica las dos

  De tests\python\test_changeset_solape_1191.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  LA_LARGA = '  Result2 := 123456789012345678; // longline';

type
  TChangesetSolape1191 = class(TPrueba)
  strict private
    Fuente: TArray<string>;
    Nuevo: string;
    U: string;
    procedure Guarda;
    function Cs(const Kw: array of const): string;
    function AbreUna: string;
  public
    procedure Mide; override;
  end;

procedure TChangesetSolape1191.Guarda;
begin
  EscribeDos(U, string.Join(#10, Fuente));
  if Existe(Nuevo) then
    Borra(Nuevo);
end;

function TChangesetSolape1191.Cs(const Kw: array of const): string;
begin
  Result := Llama('delphi_changeset', Kw);
end;

function TChangesetSolape1191.AbreUna: string;
begin
  Result := IdDeChangeset(Cs(['command', 'begin']));
end;

procedure TChangesetSolape1191.Mide;
begin
  U := Jaula + '\UProbe.pas';
  Nuevo := Jaula + '\UNueva.pas';
  Fuente := ['unit UProbe;', '', 'interface', '', 'function Probe: Integer;', '', 'implementation', '',
    'function Probe: Integer;', 'var', '  Result2: Int64;', 'begin', '  Result := 0;', '  Result2 := 0;',
    '  if Result2 > 0 then', '    Exit;', LA_LARGA, '  Result := Integer(Result2 and $FF);', 'end;', '', 'end.', ''];
  Arranca([], 180);
  Guarda;
  var I := AbreUna;
  Cs(['command', 'stage', 'id', I, 'kind', 'edit', 'path', U, 'old', LA_LARGA, 'new', '  Result2 := 0; // was long']);
  Cs(['command', 'stage', 'id', I, 'kind', 'create', 'path', Nuevo, 'content', '''
    unit UNueva;
    interface
    implementation
    end.

    ''']);
  Cs(['command', 'stage', 'id', I, 'kind', 'delete-line', 'path', U, 'atline', 17, 'old', LA_LARGA]);
  var R := Cs(['command', 'preview', 'id', I]);
  var P := TJson.De(R);
  var Op3 := P['operations'].Debe('[2]');
  Check('S1 la secuencia de Hermes: el preview no la da por limpia, nombra la linea 17 y la operacion 1',
    (P['unresolved'].Num = 1) and Op3['anchor'].Txt.Contains('line 17 is the one operation 1'), Copy(R, 1, 500));
  R := Cs(['command', 'commit', 'id', I]);
  Check('...y no hay commit: nada cambio en disco', Abre(R, SR_CHANGESET_NOT_PREVIEWED) and
    (DeAnsi(Crudo(U)) = string.Join(#13#10, Fuente)) and not Existe(Nuevo), Copy(R, 1, 300));
  Cs(['command', 'rollback', 'id', I]);
  Guarda;
  I := AbreUna;
  Cs(['command', 'stage', 'id', I, 'kind', 'edit', 'path', U, 'old', '  Result := 0;', 'new', '  Result := 1;']);
  Cs(['command', 'stage', 'id', I, 'kind', 'edit', 'path', U, 'old', '  Result := 0;', 'new', '  Result := 2;']);
  R := Cs(['command', 'preview', 'id', I]);
  P := TJson.De(R);
  var Op2 := P['operations'].Debe('[1]');
  Check('S2 dos edits que anclan en la misma linea: el segundo, no resuelto (operacion 1)', (P['unresolved'].Num = 1) and
    Op2['anchor'].Txt.Contains('operation 1'), Copy(R, 1, 500));
  Cs(['command', 'rollback', 'id', I]);
  Guarda;
  I := AbreUna;
  Cs(['command', 'stage', 'id', I, 'kind', 'edit', 'path', U, 'old', LA_LARGA, 'new', '  Result2 := 0; // was long']);
  Cs(['command', 'stage', 'id', I, 'kind', 'delete-line', 'path', U, 'atline', 20]);
  R := Cs(['command', 'preview', 'id', I]);
  P := TJson.De(R);
  Check('S3 control: edit de la 17 y delete-line de la 20 (en blanco): limpio', P['unresolved'].Num = 0, Copy(R, 1, 400));
  R := Cs(['command', 'commit', 'id', I]);
  var ElTexto := DeAnsi(Crudo(U));
  Check('...y el commit aplica las dos', not Fallo(R) and ElTexto.Contains('// was long') and
    ElTexto.Contains('end;'#13#10'end.'), Copy(R, 1, 300));
end;

initialization
  Apunta('changeset_solape_1191', 'changeset solape 1.19.1', TChangesetSolape1191);

end.
