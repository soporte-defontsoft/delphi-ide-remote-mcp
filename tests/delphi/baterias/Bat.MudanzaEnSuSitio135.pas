unit Bat.MudanzaEnSuSitio135;

{ 1.35, hallado como CLIENTE validando produccion (18-dic-2026): la nota MOVE-023 (lo que cruza el
  borde de lo movido y "ahora lleva a otro sitio") nombraba un .dproj RENOMBRADO EN SU CARPETA: "P.dproj
  (2 path(s))". Esas dos eran DCC_ExeOutput y DCC_DcuOutput, `.\$(Platform)\$(Config)` como las escribe
  el IDE (y nuestro scaffold): desde el mismo sitio llevan al mismo sitio.

  CAUSA MEDIDA (leida y reproducida en produccion): Lsp.Mudanzas.RutaReapuntada comparaba TEXTO, no
  destino: la ruta recompuesta desde el sitio nuevo (IncludeFor) sale sin el `.\`, no es el texto escrito
  y se contaba. Lo mismo con una directiva `($I .\Defs.inc)` de una unidad renombrada en su carpeta
  (DirectivasQueCruzan, el mismo helper). Arreglo: si la ruta escrita, leida desde el sitio nuevo, ya
  lleva a donde esta su destino, no hay nada que re-apuntar.

    R1 move P.dproj -> Q.dproj en su carpeta: sin MOVE-023. ROJA contra el build de 023be608.
    R2 move UDef.pas (con ($I .\Defs.inc)) -> UDef2.pas en su carpeta: sin MOVE-023. ROJA igual.
    R3 control: rename P.dpr -> R.dpr en su carpeta (in 'UMain.pas'): sin MOVE-023 (ya iba).
    R4 control (regla 7: lo que ya funcionaba): Q.dproj a sub\: MOVE-023 lo nombra (sus salidas
       relativas llevan ahora a sub\...).
    R5 control: R.dpr a sub\: MOVE-023 lo nombra (UMain.pas se queda fuera).

  De tests\python\test_mudanza_en_su_sitio_135.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  TITULO = '1.35: MOVE-023 y un renombrado en su carpeta';

type
  TMudanzaEnSuSitio135 = class(TPrueba)
  strict private
    function Nombra(const R: string; const Fichero: string): Boolean;
  public
    procedure Mide; override;
  end;

{ MOVE-023 y, en ella, la ruta entera de fichero - por su forma LARGA, la que escribe el servidor (con %TEMP% en 8.3 la de la bateria no casaba: mc.larga). }
function TMudanzaEnSuSitio135.Nombra(const R: string; const Fichero: string): Boolean;
begin
  Result := Es(R, SN_REFERENCIAS_CRUZAN_FMT) and R.ToLower.Contains(Larga(Fichero).ToLower);
end;

procedure TMudanzaEnSuSitio135.Mide;
begin
  var APP := Base + '\app';
  var SUB := APP + '\sub';
  Arranca(['DELPHI_MCP_ROOTS=' + APP], 300);
  var R := Llama('delphi_create', ['kind', 'project-vcl', 'name', 'P', 'dir', APP]);
  Exige(not Fallo(R), Copy(R, 1, 400));
  Exige(TextoUtf8(APP + '\P.dproj').Contains('.\$(Platform)\$(Config)'), 'el .dproj nuevo ya no escribe .\$(Platform)');
  R := Llama('delphi_create', ['kind', 'include', 'name', 'Defs', 'dir', APP, 'content', '{ nada }']);
  Exige(not Fallo(R), Copy(R, 1, 400));
  R := Llama('delphi_create', ['kind', 'unit', 'name', 'UDef', 'dir', APP, 'content',
    'unit UDef;'#13#10#13#10'interface'#13#10#13#10'{$I .\Defs.inc}'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10]);
  Exige(not Fallo(R), Copy(R, 1, 400));
  R := Llama('delphi_move', ['path', APP + '\P.dproj', 'dest', APP + '\Q.dproj']);
  Check('R1 P.dproj -> Q.dproj en su carpeta: renombrado y SIN MOVE-023 (sus .\$(Platform) llevan al mismo sitio)',
    not Fallo(R) and TFile.Exists(APP + '\Q.dproj') and not Es(R, SN_REFERENCIAS_CRUZAN_FMT), Copy(R, 1, 600));
  R := Llama('delphi_move', ['path', APP + '\UDef.pas', 'dest', APP + '\UDef2.pas']);
  Check('R2 UDef.pas ({$I .\Defs.inc}) -> UDef2.pas en su carpeta: SIN MOVE-023', not Fallo(R) and
    TFile.Exists(APP + '\UDef2.pas') and not Es(R, SN_REFERENCIAS_CRUZAN_FMT), Copy(R, 1, 600));
  R := Llama('delphi_move', ['path', APP + '\P.dpr', 'dest', APP + '\R.dpr']);
  Check('R3 control: P.dpr -> R.dpr en su carpeta: SIN MOVE-023', not Fallo(R) and TFile.Exists(APP + '\R.dpr') and
    not Es(R, SN_REFERENCIAS_CRUZAN_FMT), Copy(R, 1, 600));
  R := Llama('delphi_move', ['path', APP + '\Q.dproj', 'dest', SUB + '\Q.dproj']);
  Check('R4 control: Q.dproj a sub\: MOVE-023 lo nombra (sus salidas llevan ahora a sub\)', not Fallo(R) and
    Nombra(R, SUB + '\Q.dproj'), Copy(R, 1, 600));
  R := Llama('delphi_move', ['path', APP + '\R.dpr', 'dest', SUB + '\R.dpr']);
  Check('R5 control: R.dpr a sub\: MOVE-023 lo nombra (UMain.pas se quedo fuera)', not Fallo(R) and Nombra(R, SUB + '\R.dpr'),
    Copy(R, 1, 600));
end;

initialization
  Apunta('mudanza_en_su_sitio_135', '1.35: MOVE-023 y un renombrado en su carpeta', TMudanzaEnSuSitio135);

end.
