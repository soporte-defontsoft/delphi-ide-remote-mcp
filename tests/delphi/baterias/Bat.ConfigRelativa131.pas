unit Bat.ConfigRelativa131;

{ delphi_config: add-unit, add-project y remove-project toman la ruta RELATIVA (1.31).

  Informe de campo del 3-dic-2026 (un agente FMX): remove-unit acepto Fichas\X.pas, relativa al proyecto, y add-unit
  con esa misma ruta la nego (GUARD-021, "ruta relativa"); hubo que darla entera. El campo path de delphi_config
  promete "relativa a la carpeta del proyecto" ([RutaRelativa]) y sus hermanos - add-searchpath, add-deployfile,
  remove-deployfile - la resolvian por EL resolutor de la tool (RutaEnLaCarpeta); add-unit la pasaba cruda a la
  puerta de lectura y a TPath.GetFullPath, que la resuelve contra la carpeta del PROCESO. add-project y remove-project
  de un grupo, igual (TPath.GetFullPath en Lsp.Mudanzas): ahora relativa a la carpeta del .groupproj, que es como el
  grupo las lista.

    U1 add-unit con Sub\UExtra.pas, relativa a la carpeta del proyecto: entra (ROJO contra 1.30.1: GUARD-021)
    U2 ...y el .dpr la lista con esa ruta, como el IDE
    U3 (guarda) remove-unit con la misma relativa la quita
    U4 (guarda) add-unit con la ruta completa, como siempre
    U5 una a medias (\Sub\UExtra.pas, de la raiz de la unidad) se niega con CFG-109, su motivo, y nada se
       escribe (contra 1.30.1 salia GUARD-021, "relativa")
    G1 add-project con rel\Rel.dproj, relativa a la carpeta del grupo: entra (ROJO contra 1.30.1)
    G2 remove-project con la misma relativa la quita (ROJO contra 1.30.1)

  K6 del cierre (medido en produccion, 1.31.0): remove-unit pasaba path CRUDO al nucleo (RemoveProjectUnit) y
  add-unit por EL resolutor de la tool (RutaEnLaCarpeta). Con ..\Shared\UShared.pas listada:
    U6  remove-unit con espacios alrededor la quita, como add-unit (ROJO contra 1.31.0: CFG-036, "no es una .pas")
    U7  una a medias (\...\Shared\UShared.pas): CFG-109 y nada escrito, como add-unit y remove-deployfile (ROJO
        contra 1.31.0: la quitaba, CFG-054)
    U8  Sub\U|x.pas: la negativa del catalogo (CFG-017), nada escrito (ROJO contra 1.31.0: SYS-011, la excepcion
        cruda de TPath.GetExtension)
    U9  una ruta rara (srvX:..\Shared\UShared.pas: la unidad virtual sin su barra no se traduce, y queda un ":" en
        un tramo de carpeta): la negativa del catalogo (CFG-017), como U8, y nada se escribe. Hasta la 1.35 se quitaba
        por su nombre (CFG-054), porque el resolutor aceptaba ese texto; desde el resolutor unico de la ronda 4 de la
        1.35, lo que Windows no abre no nombra un fichero (ROJO contra 1.31.0: CFG-125, "lies outside", del Include)
    U10 (guarda) el nombre a secas (UShared.pas) sigue quitandola por su nombre: CFG-113 (verde contra 1.31.0)
    U11 una entrada listada FUERA de lo legible y su nombre a secas: CFG-125 exista o no el fichero de fuera, sin
        oraculo de existencia (ROJO contra 1.31.0: CFG-113 "THAT file is still on disk" o CFG-112)

  De tests\python\test_config_relativa_131.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.IOUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TConfigRelativa131 = class(TPrueba)
  strict private
    DPR: string;
    Dproj: string;
    procedure PonShared;
  public
    procedure Mide; override;
  end;

{ Que el proyecto liste ..\Shared\UShared.pas (cada roja, por SU motivo: contra 1.31.0 U7 la quitaba). }
procedure TConfigRelativa131.PonShared;
begin
  if TalCual(DPR).Contains('UShared') then
    Exit;
  var R := Llama('delphi_config', ['project', Dproj, 'command', 'add-unit', 'path', '..\Shared\UShared.pas']);
  Check('fixture: add-unit de ..\Shared\UShared.pas', Abre(R, SN_UNIT_ADDED_FMT) and
    TalCual(DPR).Contains('UShared in ''..\Shared\UShared.pas'''), Copy(R, 1, 300));
end;

procedure TConfigRelativa131.Mide;
begin
  var Mine := Base + '\mio';
  CreaCarpeta(Mine);
  var REL := Mine + '\rel';
  Arranca(['DELPHI_MCP_ROOTS=' + Mine], 300);
  var R := Llama('delphi_create', ['kind', 'project-vcl', 'dir', REL, 'name', 'Rel']);
  Check('fixture: proyecto creado', Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 200));
  Dproj := REL + '\Rel.dproj';
  DPR := REL + '\Rel.dpr';
  CreaCarpeta(REL + '\Sub');
  Escribe(REL + '\Sub\UExtra.pas', 'unit UExtra;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10);
  R := Llama('delphi_config', ['project', Dproj, 'command', 'add-unit', 'path', 'Sub\UExtra.pas']);
  Check('U1 add-unit con Sub\UExtra.pas, relativa al proyecto, entra (ROJO contra 1.30.1: GUARD-021)',
    Abre(R, SN_UNIT_ADDED_FMT), Copy(R, 1, 300));
  Check('U2 ...y el .dpr la lista con esa ruta, como el IDE', TalCual(DPR).Contains('UExtra in ''Sub\UExtra.pas'''),
    Copy(TalCual(DPR), 1, 600));
  R := Llama('delphi_config', ['project', Dproj, 'command', 'remove-unit', 'path', 'Sub\UExtra.pas']);
  Check('U3 (guarda) remove-unit con la misma relativa la quita', not Fallo(R) and not TalCual(DPR).Contains('UExtra'),
    Copy(R, 1, 300));
  R := Llama('delphi_config', ['project', Dproj, 'command', 'add-unit', 'path', REL + '\Sub\UExtra.pas']);
  Check('U4 (guarda) add-unit con la ruta completa, como siempre', Abre(R, SN_UNIT_ADDED_FMT) and
    TalCual(DPR).Contains('UExtra in ''Sub\UExtra.pas'''), Copy(R, 1, 300));
  Llama('delphi_config', ['project', Dproj, 'command', 'remove-unit', 'path', 'Sub\UExtra.pas']);
  var Antes := TalCual(DPR);
  R := Llama('delphi_config', ['project', Dproj, 'command', 'add-unit', 'path', '\Sub\UExtra.pas']);
  Check('U5 una a medias (\Sub\UExtra.pas) se niega con CFG-109 y nada se escribe (1.30.1: GUARD-021)',
    Abre(R, SR_CONFIG_PATH_A_MEDIAS_FMT) and (TalCual(DPR) = Antes), Copy(R, 1, 300));
  // K6: remove-unit toma la ruta por EL resolutor de add-unit, y la entrada se juzga a ELLA
  var Shared := Mine + '\Shared';
  CreaCarpeta(Shared);
  Escribe(Shared + '\UShared.pas', 'unit UShared;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10);
  PonShared;
  R := Llama('delphi_config', ['project', Dproj, 'command', 'remove-unit', 'path', ' ..\Shared\UShared.pas ']);
  Check('U6 remove-unit con espacios alrededor la quita, como add-unit (1.31.0: CFG-036, "no es una .pas")',
    Abre(R, SN_UNIT_REMOVED_FMT) and not TalCual(DPR).Contains('UShared'), Copy(R, 1, 300));
  PonShared;
  Antes := TalCual(DPR);
  var AntesDproj := TalCual(Dproj);
  var AMedias := (Shared + '\UShared.pas').Substring(Length(ExtractFileDrive(Shared + '\UShared.pas')));
  R := Llama('delphi_config', ['project', Dproj, 'command', 'remove-unit', 'path', AMedias]);
  Check('U7 una a medias (\...\Shared\UShared.pas) se niega con CFG-109 y nada se escribe, como add-unit (1.31.0: la ' +
      'quitaba, CFG-054)', Abre(R, SR_CONFIG_PATH_A_MEDIAS_FMT) and (TalCual(DPR) = Antes) and (TalCual(Dproj) = AntesDproj),
    Copy(R, 1, 300));
  PonShared;
  Antes := TalCual(DPR);
  AntesDproj := TalCual(Dproj);
  R := Llama('delphi_config', ['project', Dproj, 'command', 'remove-unit', 'path', 'Sub\U|x.pas']);
  Check('U8 Sub\U|x.pas: la negativa del catalogo (CFG-017), como add-unit, y nada se escribe (1.31.0: SYS-011, la ' +
      'excepcion cruda de TPath.GetExtension)', Abre(R, SR_CONFIG_PATH_MACRO_FMT) and (TalCual(DPR) = Antes) and
    (TalCual(Dproj) = AntesDproj), Copy(R, 1, 300));
  PonShared;
  Antes := TalCual(DPR);
  AntesDproj := TalCual(Dproj);
  var Rara := 'srv' + Copy(ExtractFileDrive(Mine), 1, 1).ToLower + ':..\Shared\UShared.pas';
  R := Llama('delphi_config', ['project', Dproj, 'command', 'remove-unit', 'path', Rara]);
  Check(Format('U9 una ruta rara (%s): la negativa del catalogo (CFG-017), como U8, y nada se escribe (1.31.0: CFG-125, ' +
      '"the path given ... lies outside", del Include; hasta la ronda 4 de la 1.35 se quitaba por su nombre)', [Rara]),
    Abre(R, SR_CONFIG_PATH_MACRO_FMT) and (TalCual(DPR) = Antes) and (TalCual(Dproj) = AntesDproj), Copy(R, 1, 300));
  PonShared;
  R := Llama('delphi_config', ['project', Dproj, 'command', 'remove-unit', 'path', 'UShared.pas']);
  Check('U10 (guarda) el nombre a secas (UShared.pas) sigue quitandola por su nombre: CFG-113, la listada sigue en disco',
    Abre(R, SN_UNIT_REMOVED_OTRA_RUTA_FMT) and not TalCual(DPR).Contains('UShared'), Copy(R, 1, 300));
  // el .dpr lista dos unidades de FUERA de la jaula (MINE), una que existe y otra que no, como un proyecto copiado de otra
  // maquina; el agente da su nombre a secas
  var Fuera := Base + '\fuera';
  CreaCarpeta(Fuera);
  var Secreto := 'SECRETO_K6_FUERA';
  Escribe(Fuera + '\UFuera.pas', Format('unit UFuera;'#13#10#13#10'interface'#13#10#13#10'procedure ' +
      '%s;'#13#10#13#10'implementation'#13#10#13#10'procedure %s;'#13#10'begin'#13#10'end;'#13#10#13#10'end.'#13#10,
    [Secreto, Secreto]));
  var Src := TalCual(DPR);
  var Src2 := Sustituye(Src, '(\buses\s*\r?\n)', function(M: TMatch): string
begin
  Result := M.Groups[1].Value + Format('  UFuera in ''%s'','#13#10'  UFantasma in ''%s'','#13#10,
    [Fuera + '\UFuera.pas', Fuera + '\UFantasma.pas']);
end, 1);
  Check('fixture: el .dpr lista dos unidades de fuera', Src2 <> Src, Copy(Src, 1, 300));
  EscribeCrudo(DPR, #$EF#$BB#$BF + AUtf8(Src2));
  var R1 := Llama('delphi_config', ['project', Dproj, 'command', 'remove-unit', 'path', 'UFuera.pas']);
  var R2 := Llama('delphi_config', ['project', Dproj, 'command', 'remove-unit', 'path', 'UFantasma.pas']);
  Check('U11 una entrada listada FUERA de lo legible, por su nombre a secas: CFG-125 exista o no el fichero de fuera, ' +
      'sin oraculo de existencia ni su contenido (1.31.0: CFG-113 "THAT file is still on disk" y CFG-112)',
    Abre(R1, SN_UNIT_REMOVED_FUERA_FMT) and Abre(R2, SN_UNIT_REMOVED_FUERA_FMT) and not TalCual(DPR).Contains('UFuera') and
    not TalCual(DPR).Contains('UFantasma') and not R1.Contains(Secreto), Copy(R1, 1, 300) + ' | ' + Copy(R2, 1, 300));
  var Grupo := Mine + '\Todo.groupproj';
  EscribeGrupoVacio(Grupo);
  R := Llama('delphi_config', ['project', Grupo, 'command', 'add-project', 'path', 'rel\Rel.dproj']);
  Check('G1 add-project con rel\Rel.dproj, relativa al grupo, entra (ROJO contra 1.30.1)', Abre(R, SN_GRUPO_ANADIDO_FMT) and
    TalCual(Grupo).Contains('rel\Rel.dproj'), Copy(R, 1, 300));
  R := Llama('delphi_config', ['project', Grupo, 'command', 'remove-project', 'path', 'rel\Rel.dproj']);
  Check('G2 remove-project con la misma relativa la quita (ROJO contra 1.30.1)', Abre(R, SN_GRUPO_QUITADO_FMT) and
    not TalCual(Grupo).Contains('Rel.dproj'), Copy(R, 1, 300));
end;

initialization
  Apunta('config_relativa_131', '1.31: delphi_config toma la ruta relativa en add-unit y en los grupos', TConfigRelativa131);

end.
