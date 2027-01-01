unit Bat.UsesAmbitos1231;

{ UNA regla de "ya esta en el uses": la de dcc, con los ambitos del proyecto
  (V79, 1.23.1). adduses comparaba el nombre exacto (LocateEntry), el .dpr con
  su propio bucle, e insert y check-binding el ultimo trozo de cualquier ambito
  (UnidadEnUses). Medido con dcc el 26-oct: adduses=StdCtrls sobre un uses con
  Vcl.StdCtrls entraba (USES-013) y el build daba E2004 "Identifier redeclared".
  dcc resuelve un nombre TAL CUAL si esa unidad existe y, si no, con el primero
  de los ambitos del proyecto (DCC_Namespace) con el que exista: medido el
  27-oct, un proyecto con SU unidad Messages compila "uses Winapi.Messages,
  Messages".

    U1 adduses Forms (interface) con Vcl.Forms en el interface: ya esta, nada escrito
    U2 adduses Forms (implementation) con Vcl.Forms en el interface: en la otra, nada escrito
    U3 adduses Messages con Winapi.Messages en un proyecto con SU Messages: entra (otra unidad)
    U4 adduses Vcl.Forms;Forms en una unidad sin ellas: entra UNA
    U5 removeuses Forms quita Vcl.Forms (la misma unidad)
    U6 el proyecto compila despues de todo (sin E2004)

  De tests\python\test_uses_ambitos_1231.py. }

interface

implementation

uses
  System.SysUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TUsesAmbitos1231 = class(TPrueba)
  strict private
    function BytesDe(const P: string): string;
  public
    procedure Mide; override;
  end;

function TUsesAmbitos1231.BytesDe(const P: string): string;
begin
  Result := Crudo(P);
end;

procedure TUsesAmbitos1231.Mide;
begin
  Arranca([], 300);
  var Proy := Jaula + '\Amb';
  var R := Llama('delphi_create', ['kind', 'project-vcl', 'name', 'Amb', 'dir', Proy], 120);
  Check('preparacion: un proyecto VCL nuevo', not Fallo(R), Copy(R, 1, 300));
  var DPR := Proy + '\Amb.dpr';
  // la unidad del form principal: la que lleva Vcl.Forms en su interface
  var Main: string := '';
  for var N in Nombres(Proy) do
  begin
    if N.ToLower.EndsWith('.pas') and BytesDe(Proy + '\' + N).Contains('Vcl.Forms') then
      Main := Proy + '\' + N;
  end;
  Check('preparacion: la unidad principal usa Vcl.Forms', Main <> '', Junta(Nombres(Proy)));
  var Antes := BytesDe(Main);
  R := Llama('delphi_edit', ['path', Main, 'adduses', 'Forms', 'section', 'interface']);
  Check('U1 adduses Forms con Vcl.Forms en el interface: ya esta (era USES-013 y el build E2004), nada escrito',
    Abre(R, SN_ADDUSES_PRESENT_FMT) and (BytesDe(Main) = Antes), Copy(R, 1, 300));
  R := Llama('delphi_edit', ['path', Main, 'adduses', 'Forms', 'section', 'implementation']);
  Check('U2 adduses Forms en implementation con Vcl.Forms en el interface: en la otra, nada escrito',
    Abre(R, SN_ADDUSES_PRESENT_OTHER_FMT) and (BytesDe(Main) = Antes), Copy(R, 1, 300));
  // el contraejemplo medido: con SU unidad Messages, Messages es otra unidad
  R := Llama('delphi_create', ['kind', 'unit', 'name', 'Messages', 'project', DPR, 'content',
    'unit Messages;'#13#10#13#10'interface'#13#10#13#10'const'#13#10'  PROPIA = ' +
        '1;'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10]);
  Check('preparacion: la unidad Messages del proyecto', not Fallo(R), Copy(R, 1, 300));
  R := Llama('delphi_create', ['kind', 'unit', 'name', 'UUsa', 'project', DPR, 'content',
    'unit UUsa;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  Winapi.Messages;'#13#10#13#10'const'#13#10'  DOS = ' +
        'WM_USER;'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10]);
  var USA := Proy + '\UUsa.pas';
  R := Llama('delphi_edit', ['path', USA, 'adduses', 'Messages', 'section', 'interface']);
  Check('U3 adduses Messages con Winapi.Messages y SU unidad Messages en el proyecto: entra (otra unidad)',
    Abre(R, SN_ADDUSES_ADDED_FMT) and TRegEx.Match(BytesDe(USA), 'Winapi\.Messages,\s*Messages;').Success, Copy(R, 1, 300));
  R := Llama('delphi_create', ['kind', 'unit', 'name', 'UVacia', 'project', DPR]);
  var Vacia := Proy + '\UVacia.pas';
  R := Llama('delphi_edit', ['path', Vacia, 'adduses', 'Vcl.Forms;Forms', 'section', 'implementation']);
  var V := BytesDe(Vacia);
  Check('U4 adduses Vcl.Forms;Forms en una unidad sin ellas: entra UNA (las dos son la misma)',
    Abre(R, SN_ADDUSES_ADDED_FMT) and (Veces('Forms', V) = 1), Dice([Copy(R, 1, 300), Cola(V, 200)]));
  R := Llama('delphi_edit', ['path', Vacia, 'removeuses', 'Forms', 'section', 'implementation']);
  Check('U5 removeuses Forms quita la que hay (Vcl.Forms, la misma unidad)', Abre(R, SN_REMOVEUSES_REMOVED_FMT) and
    not BytesDe(Vacia).Contains('Forms'), Copy(R, 1, 300));
  // EH2 (revisor del paisaje de la 1.29): la palabra de la seccion se buscaba con \w y \b, que son ASCII; en 'procedure
  // MenuImplementation;' con su acento, 'Implementation' era la seccion y adduses escribio el uses dentro de esa declaracion
  // del interface ('procedure MenuImplementation uses System.Classes;;'). U6 compila.
  var Ident := 'Men' + #250 + 'Implementation';
  R := Llama('delphi_create', ['kind', 'unit', 'name', 'UAcento', 'project', DPR, 'content',
    Format('unit UAcento;'#13#10#13#10'interface'#13#10#13#10'procedure ' +
        '%s;'#13#10#13#10'implementation'#13#10#13#10'procedure %s;'#13#10'begin'#13#10'end;'#13#10#13#10'end.'#13#10,
    [Ident, Ident])]);
  var Acento := Proy + '\UAcento.pas';
  R := Llama('delphi_edit', ['path', Acento, 'adduses', 'System.Classes', 'section', 'implementation']);
  var T := TextoUtf8(Acento);
  Check(Format('U7 EH2 adduses en implementation con un %s en el interface: el uses va detras de implementation',
    [DeUtf8('Men\xfaImplementation')]), Abre(R, SN_ADDUSES_ADDED_FMT) and
    T.Contains(Format('procedure %s;', [Ident])) and TRegEx.Match(T, 'implementation\s+uses\s+System\.Classes;').Success,
    Dice([Copy(R, 1, 300), Copy(T, 1, 400)]));
  R := Llama('delphi_build', ['project', DPR, 'platform', 'Win32', 'config', 'Debug'], 240);
  Check('U6 el proyecto compila despues de todo (sin E2004)', R.Replace(' ', '').Contains('"success":true'), Copy(R, 1, 600));
end;

initialization
  Apunta('uses_ambitos_1231', 'uses con los ambitos del proyecto 1.23.1 (V79)', TUsesAmbitos1231);

end.
