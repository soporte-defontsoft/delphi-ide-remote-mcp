unit Bat.LogMaskV163;

{ V163 (1.23.1): the log masker reads keys the way the binder does.

  The transports log the raw request body before the tool gate runs, masking the
  value of secret-named keys. The masker matched the LITERAL key ("password",
  "token"...), but the binder normalizes keys (NormalizeKey: lowercase, drop '_'),
  so "pass_word":"x" and "pa\u0073sword":"x" - bound as Password - were written in
  cleartext in the log. The masker now parses the body and masks the value of any
  key whose normalized form is a secret (falling back to the literal scan for a
  body that is not valid JSON).

    P1 a secret passed as "pass_word" is NOT in the log (RED against 06f59ce: it is)
    P2 (control) the literal "password" is masked too (was already)
    P3 (control) a non-secret value ("name") is still readable in the log

  The instance has its OWN logs next to its exe; production is untouched.

  De tests\python\test_log_mask_v163.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba;

type
  TLogMaskV163 = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure TLogMaskV163.Mide;
begin
  var Work := Base + '\work';
  CreaCarpeta(Work);
  Arranca(['DELPHI_MCP_ROOTS=' + Work], 120);
  Llama('delphi_paserver', ['command', 'add-profile', 'name', 'perfilVISIBLE', 'platform', 'Linux64', 'host', '192.0.2.9',
    'pass_word', 'probe123SECRETO']);
  Llama('delphi_paserver', ['command', 'add-profile', 'name', 'perfilCONTROL', 'platform', 'Linux64', 'host', '192.0.2.9',
    'password', 'probe456CONTROL']);
  Sleep(500);
  var ElTexto: string := '';
  for var F in Ficheros(ExtractFileDir(Exe) + '\logs', '*.log') do
  begin
    try
      ElTexto := ElTexto + TextoUtf8(F);
    except
    end;
  end;
  Check('P1 (V163) un secreto con clave "pass_word" NO sale en claro en el log (como lo lee el binder)',
    not ElTexto.Contains('probe123SECRETO'), Cola(ElTexto, 400));
  Check('P2 control: la clave literal "password" tambien queda enmascarada', not ElTexto.Contains('probe456CONTROL') and
    ElTexto.Contains('perfilCONTROL'), Cola(ElTexto, 400));
  Check('P3 control: un valor NO secreto ("name") sigue legible en el log (no se sobre-enmascara)',
    ElTexto.Contains('perfilVISIBLE'), Cola(ElTexto, 400));
end;

initialization
  Apunta('log_mask_v163', 'V163 log mask battery', TLogMaskV163);

end.
