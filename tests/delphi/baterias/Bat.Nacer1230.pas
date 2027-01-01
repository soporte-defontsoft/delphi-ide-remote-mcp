unit Bat.Nacer1230;

{ Como NACE un fichero, una regla (A21 y A38 de la 1.23).

    N1 (A21) un .deployproj creado por un changeset nace en UTF-8 con BOM, como lo
       escribe el IDE (ROJO hasta la 1.23: sin BOM). Era un .dproj hasta que la 1.26
       dejo de crearlo por un changeset (EDIT-128, lo mide CI4 de test_capacidades_126);
       el manifiesto sigue por el mismo camino (EsXmlDelIde -> EncDeFicheroNuevo)
    N2 (A21, guarda) un .txt creado por un changeset y por delphi_textedit nace en
       UTF-8 sin BOM
    N3 (A38, guarda) eol=lf en el create de delphi_create (una unit; era el
       createunit de delphi_edit hasta la 1.28) y de delphi_textedit: los bytes en LF
       y la respuesta dice LF; sin eol, CRLF; eol=cr se niega en los dos

  De tests\python\test_nacer_1230.py. }

interface

implementation

uses
  System.SysUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba;

{$TEXTBLOCK LF}

const
  DPROJ = '''
    <Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">
        <PropertyGroup>
            <ProjectGuid>{0A0B0C0D-0000-0000-0000-000000000001}</ProjectGuid>
        </PropertyGroup>
    </Project>

    ''';

type
  TNacer1230 = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure TNacer1230.Mide;
begin
  var BOM := 'ï»¿';
  Arranca([], 300);
  var R := Llama('delphi_changeset', ['command', 'begin']);
  var Cid := IdDeChangeset(R);
  var Pd := Jaula + '\Nuevo.deployproj';
  var Pt := Jaula + '\notas.txt';
  Llama('delphi_changeset', ['command', 'stage', 'id', Cid, 'kind', 'create', 'path', Pd, 'content', DPROJ]);
  Llama('delphi_changeset', ['command', 'stage', 'id', Cid, 'kind', 'create', 'path', Pt, 'content', 'hola'#10]);
  Llama('delphi_changeset', ['command', 'preview', 'id', Cid], 120);
  R := Llama('delphi_changeset', ['command', 'commit', 'id', Cid], 120);
  Check('N1 un .deployproj creado por un changeset nace con BOM, como lo escribe el IDE', Existe(Pd) and
    Crudo(Pd).StartsWith(BOM), Dice([Copy(R, 1, 300), Existe(Pd)]));
  var Pt2 := Jaula + '\notas2.txt';
  Llama('delphi_textedit', ['path', Pt2, 'create', True, 'content', 'hola'#10]);
  Check('N2 (guarda) un .txt nace sin BOM, por changeset y por delphi_textedit', Existe(Pt) and
    not Crudo(Pt).StartsWith(BOM) and Existe(Pt2) and not Crudo(Pt2).StartsWith(BOM), Copy(R, 1, 300));
  var Pu := Jaula + '\ULf.pas';
  var R1 := Llama('delphi_create', ['kind', 'unit', 'name', 'ULf', 'dir', Jaula, 'eol', 'lf']);
  var Pl := Jaula + '\lf.txt';
  var R2 := Llama('delphi_textedit', ['path', Pl, 'create', True, 'content', 'a'#13#10'b'#13#10, 'eol', 'lf']);
  var Pc := Jaula + '\crlf.txt';
  var R3 := Llama('delphi_textedit', ['path', Pc, 'create', True, 'content', 'a'#10'b'#10]);
  var R4 := Llama('delphi_textedit', ['path', Jaula + '\cr.txt', 'create', True, 'content', 'a', 'eol', 'cr']);
  var R5 := Llama('delphi_create', ['kind', 'unit', 'name', 'UCr', 'dir', Jaula, 'eol', 'cr']);
  var B1: string;
  if Existe(Pu) then
    B1 := Crudo(Pu)
  else
    B1 := '';
  var B2: string;
  if Existe(Pl) then
    B2 := Crudo(Pl)
  else
    B2 := '';
  var B3: string;
  if Existe(Pc) then
    B3 := Crudo(Pc)
  else
    B3 := '';
  // LF como palabra: 'LF' in r salia tambien de un CRLF (revisor de baterias de la 1.27)
  Check('N3 (guarda) eol=lf en los dos create: LF y lo dicen; sin eol, CRLF; eol=cr, negado en los dos',
    not B1.Contains(#13#10) and B1.Contains(#10) and TRegEx.Match(R1, '\bLF\b').Success and (B2 = 'a'#10'b'#10) and
    TRegEx.Match(R2, '\bLF\b').Success and (B3 = 'a'#13#10'b'#13#10) and Rechazado(R4) and Rechazado(R5),
    Dice([Copy(R1, 1, 150), Copy(R2, 1, 150), Copy(R4, 1, 150), Copy(R5, 1, 150)]));
end;

initialization
  Apunta('nacer_1230', 'como nace un fichero, A21 y A38 de la 1.23', TNacer1230);

end.
