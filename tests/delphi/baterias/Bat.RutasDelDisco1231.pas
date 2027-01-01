unit Bat.RutasDelDisco1231;

{ Dos rutas son la misma cuando el DISCO lo dice (V105, 1.23.1): la clase de
  V82 ampliada. Unos 100 sitios comparaban o guardaban rutas con el pliegue del
  idioma - .ToLower (LCMAP_LINGUISTIC_CASING), AnsiLowerCase, MatchText,
  IndexText, AnsiSameText, un TStringList sin mayusculas - o con SameText (solo
  ASCII). Ahora van por los cuatro jueces del disco de Lsp.Rutas: SameFileName,
  RutaEnLista, RutaDentroDe y ClaveDeRuta. Medido el 27-oct: en tr-TR, .ToLower
  lleva la I a la i sin punto (__DELPHI-PATCH no era la papelera: se podia
  escribir en ella); en es-ES lleva la I con punto a la i y el signo Kelvin a la
  k, que NTFS separa. Lo de es-ES se mide aqui, sin cambiar el locale:

    R1 __DELPHI<I con punto>-PATCH no es la papelera para NTFS: se escribe (GUARD-004 antes)
    R2 __DELPHI-PATCH (mayusculas ASCII) SI lo es: se niega (control)
    R3 search: una carpeta W<I con punto>N32 no es Win32, su fuente se encuentra (antes, oculta)
    R4 search: WIN32 si es Win32, su fuente sigue oculta (control)
    R5 list: Pk y P<Kelvin> son dos carpetas, cada una con su fichero (antes, una con los dos)

  De tests\python\test_rutas_del_disco_1231.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  I_CON_PUNTO = 'İ';
  KELVIN = 'K';

type
  TRutasDelDisco1231 = class(TPrueba)
  strict private
    procedure Guarda(const Ruta: string; const ElTexto: string);
  public
    procedure Mide; override;
  end;

procedure TRutasDelDisco1231.Guarda(const Ruta: string; const ElTexto: string);
begin
  CreaCarpeta(ExtractFileDir(Ruta));
  Escribe(Ruta, Crlf(ElTexto));
end;

procedure TRutasDelDisco1231.Mide;
var
  Carpetas: TJson;
begin
  Arranca([], 300);
  // la jaula: la papelera por su nombre, como la da el disco
  var R1 := Jaula + '\R1';
  CreaCarpeta(R1);
  var R := Llama('delphi_textedit', ['path', R1 + '\' + '__DELPH' + I_CON_PUNTO + '-PATCH' + '\nota.txt', 'create', True,
    'content', 'x']);
  Check('R1 __DELPH<I con punto>-PATCH no es la papelera para NTFS: se escribe (era GUARD-004)', not Fallo(R) and
    TFile.Exists(R1 + '\' + '__DELPH' + I_CON_PUNTO + '-PATCH' + '\nota.txt'), Copy(R, 1, 300));
  R := Llama('delphi_textedit', ['path', R1 + '\' + PAPELERA.ToUpper + '\nota.txt', 'create', True, 'content', 'x']);
  Check('R2 __DELPHI-PATCH (mayusculas ASCII) SI es la papelera: se niega', Abre(R, SR_GUARD_DEAD_TRASH) and
    not Existe(R1 + '\' + PAPELERA.ToUpper), Copy(R, 1, 300));
  // search: las carpetas de artefactos por su nombre, como el disco
  var R3 := Jaula + '\R3';
  Guarda(R3 + '\' + 'W' + I_CON_PUNTO + 'N32' + '\UConPunto.pas', 'unit UConPunto; // MARCAV105'#10);
  Guarda(R3 + '\WIN32\UWin32.pas', 'unit UWin32; // MARCAV105'#10);
  R := Llama('delphi_search', ['root', R3, 'query', 'MARCAV105']);
  Check('R3 search: W<I con punto>N32 no es Win32, su fuente se encuentra (estaba oculta)', R.Contains('UConPunto.pas'),
    Copy(R, 1, 400));
  Check('R4 search: WIN32 si es Win32, su fuente sigue oculta', not R.Contains('UWin32.pas'), Copy(R, 1, 400));
  // list: cada carpeta una vez, por la clave del disco
  var R5 := Jaula + '\R5';
  Guarda(R5 + '\Pk\a.pas', 'unit a;'#10);
  Guarda(R5 + '\' + 'P' + KELVIN + '\b.pas', 'unit b;'#10);
  R := Llama('delphi_list', ['root', R5]);
  try
    Carpetas := TJson.Cargado(R)['folders'];
  except
    Carpetas := TJson.De('[]');
  end;
  Check('R5 list: Pk y P<Kelvin> son dos carpetas, cada una con su fichero (era una con los dos)',
    (Length(Carpetas.Lista) = 2) and Todos(Carpetas.Lista, function(const C: TJson): Boolean
begin
  Result := (Length(C['files'].Lista) = 1);
end), Copy(R, 1, 400));
end;

initialization
  Apunta('rutas_del_disco_1231', 'las rutas como las da el disco 1.23.1 (V105)', TRutasDelDisco1231);

end.
