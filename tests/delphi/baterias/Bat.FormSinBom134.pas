unit Bat.FormSinBom134;

{ 1.34 (O1, visto al medir C4 con David en el IDE): el IDE guarda los .dfm y .fmx SIN BOM y en ASCII puro (sus
  cadenas en #N; medido en oct-2026 y otra vez el 14-dic, FMX y VCL, aun con un form que nacio con BOM), y
  delphi_create los nacia con el BOM de los fuentes (la codificacion configurada en el IDE): al primer guardado
  del IDE cambiaba su primera linea. Ahora un form en ASCII nace sin BOM, los bytes que deja el escritor del IDE.

    F1 un proyecto VCL: su .dfm sin BOM y en ASCII. ROJO contra la 1.33.0
    F2 un proyecto FMX: su .fmx igual
    F3 un frame FMX y un modulo de datos: igual
    F4 el create de un changeset de un .dfm en ASCII: igual (el gemelo de delphi_create)
    F5 control: un form con el nombre acentuado (no es ASCII) sigue naciendo como antes, y el parser del IDE lo lee
    F1/F2 tambien: CREATE-024 nombra la codificacion del form (decia "Sources in utf8-bom" con el form sin BOM)
    F6 control: un proyecto sin form no lleva esa nota

  De tests\python\test_form_sin_bom_134.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TFormSinBom134 = class(TPrueba)
  strict private
    BOM: string;
    function ComoElIde(const P: string): Boolean;
  public
    procedure Mide; override;
  end;

{ Sin BOM y en ASCII: los bytes que deja el escritor del IDE. }
function TFormSinBom134.ComoElIde(const P: string): Boolean;
begin
  if not Existe(P) then
    Exit(False);
  var B := Crudo(P);
  Result := not B.StartsWith(BOM) and EsAscii(B);
end;

procedure TFormSinBom134.Mide;
begin
  BOM := 'ï»¿';
  Arranca([], 180);
  var VCL := Jaula + '\Vcl';
  var R := Llama('delphi_create', ['kind', 'project-vcl', 'name', 'AppVcl', 'dir', VCL]);
  Exige(Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), R);
  Check('F1 el .dfm de un proyecto VCL nace sin BOM y en ASCII, como lo guarda el IDE (ROJO contra la 1.33.0)',
    ComoElIde(VCL + '\UMain.dfm'), Copy(Crudo(VCL + '\UMain.dfm'), 1, 8));
  // (en vivo tras desplegar O1, 14-dic) CREATE-024 decia "Sources in utf8-bom" con el form ya sin BOM: ahora nombra la del
  // form MEDIDA del disco, la etiqueta de delphi_read (D9 del cierre de la 1.34: decia "utf8")
  var NotaForm := TrozoDeFormato(SF_CREATE_FORM_ENC_FMT, 0, [SF_TEXT_ASCII_COMPATIBLES]);
  Check('F1 ...y CREATE-024 lo dice: el form en ascii, como lo guarda el IDE', R.Contains(NotaForm), Copy(R, 1, 400));
  var FMX := Jaula + '\Fmx';
  R := Llama('delphi_create', ['kind', 'project-fmx', 'name', 'AppFmx', 'dir', FMX]);
  Exige(Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), R);
  Check('F2 el .fmx de un proyecto FMX igual, y CREATE-024 lo dice', ComoElIde(FMX + '\UMain.fmx') and R.Contains(NotaForm),
    Dice([Copy(Crudo(FMX + '\UMain.fmx'), 1, 8), Copy(R, 1, 400)]));
  R := Llama('delphi_create', ['kind', 'project-console', 'name', 'AppCon', 'dir', Jaula + '\Consola']);
  Check('F6 control: un proyecto sin form (consola) no lleva la nota del form', Abre(R, SK_CREATE_CREADO_PROYECTO_FMT) and
    not R.Contains(TrozosDeFormato(SF_CREATE_FORM_ENC_FMT)[0]), Copy(R, 1, 400));
  var Dproj := FMX + '\AppFmx.dproj';
  R := Llama('delphi_create', ['kind', 'frame-fmx', 'name', 'UMarco', 'project', Dproj]);
  Exige(not Fallo(R), R);
  R := Llama('delphi_create', ['kind', 'datamodule', 'name', 'UDatos', 'project', Dproj]);
  Exige(not Fallo(R), R);
  var Disenos := Cada(LosQue(Nombres(FMX), function(const N: string): Boolean
begin
  Result := (N.StartsWith('UMarco.') or N.StartsWith('UDatos.')) and (N.EndsWith('.dfm') or N.EndsWith('.fmx'));
end), function(N: string): string
begin
  Result := FMX + '\' + N;
end);
  Check('F3 un frame FMX y un modulo de datos igual', (Length(Disenos) = 2) and
    Todos(Disenos, function(const P: string): Boolean
begin
  Result := ComoElIde(P);
end), Dice([Copy(Junta(Disenos), 1, 400)]));
  // F4: el gemelo, el create de un changeset
  var Nuevo := Jaula + '\Suelto.dfm';
  R := Llama('delphi_changeset', ['command', 'begin']);
  var Cid: string;
  if R.Contains('CHANGESET ') then
    Cid := (R.Split(['CHANGESET '])[1]).Split([' '])[0]
  else
    Cid := '';
  Exige(Cid <> '', R);
  Llama('delphi_changeset', ['command', 'stage', 'id', Cid, 'kind', 'create', 'path', Nuevo, 'content',
    'object Suelto: TSuelto'#13#10'  Caption = ''Suelto'''#13#10'end'#13#10]);
  Llama('delphi_changeset', ['command', 'preview', 'id', Cid]);
  R := Llama('delphi_changeset', ['command', 'commit', 'id', Cid]);
  Check('F4 el create de un changeset de un .dfm en ASCII: sin BOM', Abre(R, SN_CHANGESET_COMMITTED_FMT) and ComoElIde(Nuevo),
    Dice([Copy(R, 1, 300), (if Existe(Nuevo) then Copy(Crudo(Nuevo), 1, 8) else '')]));
  // F5: control, un nombre acentuado no cabe en ASCII: el camino de antes
  R := Llama('delphi_create', ['kind', 'form-vcl', 'name', 'UConfig', 'formname', 'Configuración', 'project', VCL +
    '\AppVcl.dproj']);
  var Dfm := VCL + '\UConfig.dfm';
  var B: string;
  if Existe(Dfm) then
    B := Crudo(Dfm)
  else
    B := '';
  // (delphi_create pregunta al parser del IDE antes de escribir un form y lo niega si no lo lee:
  // SR_DSGN_PARSER_NO_ESCRIBE_FMT; creado sin fallo = el IDE lo lee) (B3 del revisor de baterias de la 1.34: miraba solo que
  // no fuera ASCII, y lo salvaba la letra) un NOMBRE con acento solo lo lee el parser del IDE en UTF-8 con BOM - en la ANSI no
  // hay letra alta en un nombre -, sea cual sea la preferencia del IDE: EncDeFormNuevo pregunta al parser y cae ahi
  Check('F5 control: un form con el nombre acentuado nace en UTF-8 con BOM (no es ASCII) y el IDE lo lee', not Fallo(R) and
    not Es(R, SR_DSGN_PARSER_NO_ESCRIBE_FMT) and B.StartsWith(BOM) and not EsAscii(B) and
    DeUtf8(B.Substring(3)).Contains('Configuración'), Dice([Copy(R, 1, 300), Copy(B, 1, 40)]));
end;

initialization
  Apunta('form_sin_bom_134', 'un form nace sin BOM, como lo guarda el IDE (O1 de la 1.34)', TFormSinBom134);

end.
