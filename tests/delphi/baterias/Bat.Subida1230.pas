unit Bat.Subida1230;

{ A11 de la 1.23: LA subida por carpetas. Buscar hacia arriba el proyecto de
  una unidad estaba escrito tres veces con tres topes: el motor (BuscaDproj) subia
  8 carpetas y delete/move (SubeCarpetas) y la mudanza 12. Una unidad a 10 niveles
  de su proyecto era del proyecto para delete y de ninguno para el motor:
  diagnostics contestaba que no tenia ajustes (LSP-035). Ahora sube Ancestros con
  UN tope, NIVELES_DE_SUBIDA (12 carpetas, la de partida incluida).

    S1 diagnostics de una unidad a 10 carpetas de su proyecto la analiza con sus
       ajustes, no LSP-035 (ROJO hasta la 1.23: el motor subia 8)
    S2 (guarda) una unidad a 3 carpetas, igual
    S3 (guarda) a 13 carpetas, fuera del tope: LSP-035 - el tope es uno y se cumple
    S4 (guarda) delete de la unidad a 10: la nota nombra el .dpr que la lista, el
       mismo proyecto que ven las demas tools (desde V19 el borrado no lo toca; antes
       la quitaba del .dpr)

  De tests\python\test_subida_1230.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TSubida1230 = class(TPrueba)
  strict private
    Dproj: string;
    Proy: string;
    function Unidad(const Nombre: string; Subcarpetas: Integer): string;
    function Diagnostics(const Ruta: string): string;
    function Analizada(const T: string): Boolean;
  public
    procedure Mide; override;
  end;

{ Una unidad del proyecto en a\b\... (tantas carpetas como se pidan). }
function TSubida1230.Unidad(const Nombre: string; Subcarpetas: Integer): string;
begin
  var Sub := string.Join('\', ['a', 'b', 'c', 'd', 'e', 'f', 'g', 'h', 'i', 'j', 'k', 'l', 'm', 'n', 'o', 'p', 'q', 'r', 's', 't'], 0, Subcarpetas);
  var R := Llama('delphi_create', ['kind', 'unit', 'name', Nombre, 'project', Dproj, 'dir', Sub], 120);
  Check(Format('fixture: %s a %d carpetas del proyecto', [Nombre, Subcarpetas + 1]),
    Existe(Proy + '\' + Sub + '\' + Nombre + '.pas'), Copy(R, 1, 300));
  Result := Proy + '\' + Sub + '\' + Nombre + '.pas';
end;

function TSubida1230.Diagnostics(const Ruta: string): string;
begin
  var T := Llama('delphi_diagnostics', ['path', Ruta], 240);
  // el primer lint de un motor frio
  if TJson.De(T)['status'].Txt = 'in-progress' then
    T := Llama('delphi_diagnostics', ['path', Ruta], 240);
  Result := T;
end;

{ El lint CONTESTO, con los ajustes de P (su 'project'): "no es LSP-035" a secas pasaba tambien con otra negativa, un INTERNAL o el in-progress de un motor frio (revisor de baterias de la 1.27). }
function TSubida1230.Analizada(const T: string): Boolean;
begin
  var J := TJson.De(T);
  Result := J.Trae('diagnostics') and J['project'].Txt.ToLower.EndsWith('\p.dproj');
end;

procedure TSubida1230.Mide;
begin
  Proy := Jaula + '\P';
  Dproj := Proy + '\P.dproj';
  var DPR := Proy + '\P.dpr';
  Arranca([], 300);
  var R := Llama('delphi_create', ['kind', 'project-console', 'name', 'P', 'dir', Proy], 120);
  Check('fixture: el proyecto P', Existe(Dproj), Copy(R, 1, 300));
  // su carpeta + 9 = el .dproj en la carpeta 10
  var Honda := Unidad('UHonda', 9);
  // en la carpeta 3
  var Corta_ := Unidad('UCorta', 2);
  // en la carpeta 13: por encima del tope
  var Fuera := Unidad('UFuera', 12);
  var T := Diagnostics(Honda);
  Check('S1 diagnostics de una unidad a 10 carpetas de su proyecto la analiza con sus ajustes, no LSP-035',
    not Es(T, SR_LSP_LINT_SIN_AJUSTES_FMT) and Analizada(T), Copy(T, 1, 300));
  T := Diagnostics(Corta_);
  Check('S2 (guarda) una unidad a 3 carpetas, igual', not Es(T, SR_LSP_LINT_SIN_AJUSTES_FMT) and Analizada(T), Copy(T, 1, 300));
  T := Diagnostics(Fuera);
  Check('S3 (guarda) a 13 carpetas, fuera del tope: LSP-035 (el tope es uno y se cumple)', Es(T, SR_LSP_LINT_SIN_AJUSTES_FMT),
    Copy(T, 1, 300));
  var Antes := TextoUtf8(DPR);
  R := Llama('delphi_delete', ['path', Honda], 120);
  var Despues := TextoUtf8(DPR);
  Check('S4 (guarda) delete de la unidad a 10: la nota nombra el .dpr, que no se toca', Antes.Contains('UHonda') and
    (Despues = Antes) and not Existe(Honda) and Es(R, SN_REFERENCIAS_A_LO_BORRADO_FMT) and R.Contains('P.dpr ('), Cola(R, 500));
end;

initialization
  Apunta('subida_1230', 'la subida por carpetas, A11 de la 1.23', TSubida1230);

end.
