unit Bat.Menores132;

{ 1.32: los menores de texto y contrato del test completo de Hermes con qwen4-35b-a3b-ud-q4_k_xl (5-dic-2026),
  medidos uno a uno por los verificadores: cada uno decia algo que no era o callaba lo que un agente necesitaba.

    M1 delphi_read de un fichero sin saltos: eol=none (decia CRLF); control: uno con CRLF sigue diciendo CRLF
    M2 HELP-007 lista las tools en orden alfabetico (salian en el del registro)
    M3 designer info: totalProperties y totalEvents junto a total, que cuenta las dos cosas
    M4 PAS-039 dice por que profiles no ensena el host de cada perfil
    M5 VAULT-021 no manda a enlazar desde un indice que puede ser MEMORY.md (VAULT-009 lo niega); VAULT-018 y
       VAULT-025 dicen que la copia es la de antes del PRIMER cambio en la ventana de copias del servidor (decian
       "de la sesion", y la carpeta es del PROCESO, compartida y renovada tras 4 h sin escribir: A14 de la
       auditoria externa de la 1.35)
    M6 signature sin firma (LSP-052): dice donde cae la posicion, con la "|" en la linea
    M7 la regla 15 de las de la casa nombra delphi_completion entre las listas sin pagina

  ROJAS contra la 1.31.0: M1-M7 (M1 y M2 sin su control).

  De tests\python\test_menores_132.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TMenores132 = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure TMenores132.Mide;
begin
  var Vault := Base + '\vault';
  CreaCarpeta(Vault + '\notas');
  var SIN := Jaula + '\sin_saltos.txt';
  EscribeCrudo(SIN, 'una sola linea sin salto');
  var CON := Jaula + '\con_saltos.txt';
  EscribeCrudo(CON, 'uno'#13#10'dos'#13#10);
  var PAS := Jaula + '\UMenores.pas';
  Escribe(PAS, Crlf('''
    unit UMenores;

    interface

    procedure Haz;

    implementation

    procedure Haz;
    var
      X: Integer;
    begin
      X := 1;
    end;

    end.

    '''));
  Escribe(Vault + '\notas\una.md', '''
    # Una

    primera linea

    ''');
  Arranca(['DELPHI_MCP_VAULT_PATH=' + Vault, 'DELPHI_MCP_VAULT_READONLY=0'], 180);
  var A := Llama('delphi_read', ['path', SIN]);
  var B := Llama('delphi_read', ['path', CON]);
  Check('M1 delphi_read sin saltos: eol=none; con CRLF, eol=CRLF', A.Contains('eol=none') and B.Contains('eol=CRLF'),
    Dice([Copy(A, 1, 160), Copy(B, 1, 160)]));
  var R := Llama('delphi_help', ['command', 'tool']);
  var LaLista := Cada(LosQue(((EnDos(R, #10#10)[High(EnDos(R, #10#10))]).Split([#10])[0]).Split([',']),
    function(const X: string): Boolean
begin
  Result := (X.Trim <> '');
end), function(X: string): string
begin
  Result := X.Trim;
end);
  Check('M2 HELP-007 lista las tools en orden alfabetico', Abre(R, SR_HELP_NEED_NAME) and (Length(LaLista) > 30) and
    Iguales(LaLista, Ordena(LaLista)), Junta(Copy(LaLista, 0, 8)));
  var J := TJson.De(Llama('delphi_designer', ['command', 'info', 'classname', 'TButton', 'framework', 'vcl']));
  Check('M3 designer info: totalProperties + totalEvents = total, y cada uno lo que lista', J['total'].Algo and
    (J['totalProperties'].Num(0) + J['totalEvents'].Num = J['total'].Num) and
    (J['truncated'].Algo or ((J['totalProperties'].Num = Length(J['properties'].Lista)) and
    (J['totalEvents'].Num = Length(J['events'].Lista)))),
    SoloEsos(J, ['total', 'totalProperties', 'totalEvents', 'truncated']));
  R := Llama('delphi_paserver', ['command', 'profiles']);
  Check('M4 PAS-039 dice que profiles no ensena el host y donde sale (add-profile, la negativa del escritorio)',
    Es(R, SN_PAS_PROFILES_EN_DISCO) and R.Contains('host of each profile is not listed') and
    R.Contains('add-profile shows it') and R.Contains(Etiqueta(SR_DESKTOP_HOST_DENIED_FMT)), Cola(R, 400));
  var C := Llama('vault_create', ['path', 'notas/nueva-132.md', 'content', '''
    # Nueva

    texto

    ''']);
  var Ap := Llama('vault_append', ['path', 'notas/una.md', 'content', 'segunda linea']);
  var Pa := Llama('vault_patch', ['path', 'notas/una.md', 'old_text', 'primera linea', 'new_text', 'linea primera']);
  Check('M5 VAULT-021 no manda a un indice que puede ser MEMORY.md; VAULT-018/025 dicen de que momento es la copia',
    C.Contains('MEMORY.md') and C.Contains(Etiqueta(SR_VAULT_GOVERNANCE)) and not C.Contains('matching index') and
    Todos([Ap, Pa], function(const X: string): Boolean
begin
  Result := X.Contains('first change in the server''s backup window') and X.Contains('after 4 h without vault writes');
end), Dice([Copy(C, 1, 250), Copy(Ap, 1, 200), Copy(Pa, 1, 200)]));
  R := Llama('delphi_signature', ['path', PAS, 'line', 12, 'character', 4], 180);
  Check('M6 signature sin firma: LSP-052 dice donde cae la posicion, con la "|"', Es(R, SN_LSP_NULL_SIGNATURE_NOTE) and
    R.Contains('falls at the "|"') and R.Contains('  X |:= 1;'), Cola(R, 300));
  R := Llama('delphi_help', ['command', 'conventions']);
  Check('M7 la regla 15 nombra delphi_completion entre las listas sin pagina',
    R.Contains('delphi_completion, by the letters typed before the cursor'), Cola(R, 600));
end;

initialization
  Apunta('menores_132', 'los menores del test completo 1.32', TMenores132);

end.
