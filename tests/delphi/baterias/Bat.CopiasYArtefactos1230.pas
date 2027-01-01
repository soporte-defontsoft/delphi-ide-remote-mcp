unit Bat.CopiasYArtefactos1230;

{ Lo que es una copia muerta y un artefacto, en UNA casa (A10 de la 1.23).

  Las copias muertas del IDE (__history, __recovery) se reconocian a mano en
  tres sitios con tres formas: la puerta de escribir (GUARD-005), la segunda
  barrera de delphi_edit (EDIT-033, el mismo hecho con otro codigo, y la
  papelera, EDIT-065 frente a GUARD-004: medido que no se alcanzan, la puerta
  de la jaula va antes tambien en una tanda; la barrera se queda, preguntando
  lo mismo) y el buscador de las fuentes de una unit que falta (FuentesBajo),
  que ademas se saltaba toda carpeta cuya ruta
  llevase '\backup' - una gramatica propia, sin juez: el IDE no escribe
  carpetas "backup", y casaba con \BackupService\ - y juzgaba los artefactos
  por la ruta ABSOLUTA, asi que una raiz que cuelga de una carpeta Release no
  daba ninguna candidata (la regla de SkipBajoLaRaiz, M1 de la 1.18.2, que aqui
  no estaba).

    C1  (control) la unit de una carpeta vendor de la raiz tiene su carpeta
        como candidata (BUILD-042)
    C2  ...y la de una carpeta \BackupService\ tambien: no es una copia
    C3  ...y la de una raiz que cuelga de una carpeta Release tambien: lo que
        es un artefacto se juzga bajo la raiz
    C4  (guarda) una TANDA de delphi_edit sobre un fuente de __history:
        GUARD-005, el mismo codigo que una edicion suelta, y nada escrito
    C5  (guarda) ...sobre una copia de la papelera: GUARD-004
    C6  (guarda) la edicion suelta sobre __history: GUARD-005
    C7  (guarda, V112 de la 1.23.1) crear POR una union de la raiz a la carpeta
        del dia de la papelera: GUARD-004 y nada en ella (la guarda miraba solo
        el texto, y el fichero quedaba plantado donde restore lo traeria)
    C8  ...y editar una copia por esa union: GUARD-004 y nada escrito

  De tests\python\test_copias_y_artefactos_1230.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TCopiasYArtefactos1230 = class(TPrueba)
  strict private
    function Unidad(const Nombre: string): string;
    procedure Guarda(const P: string; const ElTexto: string);
    procedure Candidatas(out ASale1: TArray<string>; out ASale2: string; const Dproj: string; const UnidadLeido: string);
  public
    procedure Mide; override;
  end;

function TCopiasYArtefactos1230.Unidad(const Nombre: string): string;
begin
  Result := Format('unit %s;'#10#10'interface'#10#10'function Dame: Integer;'#10#10'implementation'#10#10'function ' +
      'Dame: Integer;'#10'begin'#10'  Result := 1;'#10'end;'#10#10'end.'#10, [Nombre]);
end;

procedure TCopiasYArtefactos1230.Guarda(const P: string; const ElTexto: string);
begin
  CreaCarpeta(ExtractFileDir(P));
  Escribe(P, Crlf(ElTexto));
end;

{ Las carpetas candidatas de la unit que falta (BUILD-042), por su nombre, y el texto del build. }
procedure TCopiasYArtefactos1230.Candidatas(out ASale1: TArray<string>; out ASale2: string; const Dproj: string; const UnidadLeido: string);
begin
  var R := Llama('delphi_build', ['project', Dproj, 'platform', 'Win64', 'config', 'Debug'], 300);
  var J := TJson.De(R);
  var M := Primero(J['missingUnits'].Lista, function(const X: TJson): Boolean
begin
  Result := (X['unit'].Txt = UnidadLeido);
end);
  ASale1 := Cada(M['sourceFolders'].Textos, function(D: string): string
begin
  Result := ExtractFileName(RutaReal(D).TrimRight(['\']));
end);
  ASale2 := R;
end;

procedure TCopiasYArtefactos1230.Mide;
var
  Antes: string;
  Que: string;
begin
  // una segunda raiz que cuelga de una carpeta llamada Release
  var REL := Base + '\Release\jail2';
  for var D in [Jaula, REL] do
    CreaCarpeta(D);
  Guarda(Jaula + '\vendor\UVendorC.pas', Unidad('UVendorC'));
  Guarda(Jaula + '\BackupService\UBackupC.pas', Unidad('UBackupC'));
  Guarda(REL + '\vendor\UReleaseC.pas', Unidad('UReleaseC'));
  Arranca(['DELPHI_MCP_ROOTS=' + Jaula + ';' + REL], 300);
  var R := Llama('delphi_create', ['kind', 'project-console', 'name', 'PCopias', 'dir', Jaula + '\P']);
  var Dprs := Ficheros(Jaula + '\P', 'PCopias.dpr', True);
  Check('C1 (preparacion) el proyecto de consola nace', Dprs <> nil, Copy(R, 1, 300));
  if Dprs <> nil then
  begin
    var DPR := Dprs[0];
    var Dproj_2 := DPR.Substring(0, Length(DPR) - 4) + '.dproj';
    var DPR0 := TextoUtf8(DPR);
    // C1-C3 una unit que falta por build: F2613 para el compilador en la primera
    var Filas1: TArray<TArray<string>> := [
      ['UVendorC', 'vendor', 'C1 (control) la unit de una carpeta vendor de la raiz: su carpeta es candidata'],
      ['UBackupC', 'BackupService', 'C2 ...y la de una carpeta \BackupService\ tambien: no es una copia'],
      ['UReleaseC', 'vendor', 'C3 ...y la de una raiz que cuelga de una carpeta Release tambien: el artefacto se juzga ' +
          'bajo la raiz']];
    for var Fila in Filas1 do
    begin
      var UnidadLeido := Fila[0];
      var Dir := Fila[1];
      Que := Fila[2];
      Escribe(DPR, Crlf(StringReplace(DPR0, 'uses', Format('uses'#10'  %s,', [UnidadLeido]), [])));
      var Cs: TArray<string>;
      Candidatas(Cs, R, Dproj_2, UnidadLeido);
      Check(Que, MatchStr(Dir, Cs), Dice([Junta(Cs), Copy(R, 1, 300)]));
    end;
    Escribe(DPR, Crlf(DPR0));
    // C4-C6
    var Hist := ExtractFileDir(DPR) + '\__history\UHist.pas';
    Guarda(Hist, Unidad('UHist'));
    var Papel := ExtractFileDir(DPR) + '\' + PAPELERA + '\' + FormatDateTime('yyyymmdd', Date) + '\UPapel.pas';
    Guarda(Papel, Unidad('UPapel'));
    var Tanda := EnJson(Lista([Obj(['old', 'function Dame: Integer;', 'new', 'function Dame: Integer; // x', 'occurrence',
      1])]));
    var Filas2: TArray<TArray<string>> := [
      [Hist, SR_GUARD_DEAD_IDE, 'C4 (guarda) una TANDA sobre un fuente de __history: GUARD-005 y nada escrito'],
      [Papel, SR_GUARD_DEAD_TRASH, 'C5 (guarda) ...sobre una copia de la papelera: GUARD-004 y nada escrito']];
    for var Fila in Filas2 do
    begin
      var P := Fila[0];
      var Msg := Fila[1];
      Que := Fila[2];
      Antes := Crudo(P);
      R := Llama('delphi_edit', ['path', P, 'edits', TJson.Cargado(Tanda).Txt]);
      Check(Que, Abre(R, Msg) and (Crudo(P) = Antes), Copy(R, 1, 300));
    end;
    Antes := Crudo(Hist);
    R := Llama('delphi_edit', ['path', Hist, 'old', 'unit UHist;', 'new', 'unit UHist; // x']);
    Check('C6 (guarda) la edicion suelta sobre __history: GUARD-005', Abre(R, SR_GUARD_DEAD_IDE) and (Crudo(Hist) = Antes),
      Copy(R, 1, 300));
    // C7-C8
    var LNK := Jaula + '\lnk-papelera';
    Check('C7 (preparacion) la union de la raiz a la carpeta del dia de la papelera', Junction(LNK, ExtractFileDir(Papel)),
      LNK);
    try
      R := Llama('delphi_textedit', ['path', LNK + '\plantado.txt', 'create', True, 'content', 'x']);
      Check('C7 (guarda) crear POR la union en la papelera: GUARD-004 y nada en ella', Abre(R, SR_GUARD_DEAD_TRASH) and
        not Existe(ExtractFileDir(Papel) + '\plantado.txt'), Copy(R, 1, 300));
      Antes := Crudo(Papel);
      R := Llama('delphi_edit', ['path', LNK + '\UPapel.pas', 'old', 'unit UPapel;', 'new', 'unit UPapel; // x']);
      Check('C8 (guarda) editar una copia POR la union: GUARD-004 y nada escrito', Abre(R, SR_GUARD_DEAD_TRASH) and
        (Crudo(Papel) = Antes), Copy(R, 1, 300));
    finally
      if TDirectory.Exists(LNK) then
      begin
        // quita el ENLACE, no lo de detras
        Borra(LNK);
      end;
    end;
  end;
end;

initialization
  Apunta('copias_y_artefactos_1230', 'copias y artefactos 1.23.0 battery', TCopiasYArtefactos1230);

end.
