unit Bat.UnionVolumen119;

{ J8 (2x de la 1.18.2, WATCH): una junction cuyo destino esta escrito como un
  VOLUMEN por su GUID (\??\Volume(...)\ruta), hacia una carpeta de FUERA de las
  raices que EXISTE. El juez de adonde lleva un enlace que existe es Windows -la
  ruta real por su handle, GetFinalPathNameByHandle (Lsp.Rutas.NombreFinal)-, no
  el texto del enlace: DestinoDeEnlace (el lector del texto) solo entra cuando el
  enlace esta COLGANTE y no se puede abrir. La forma en que este escrito el
  destino -un volumen por su GUID- no cambia la ruta real, y esa esta fuera.

  MEDIDO el 14-oct-2026 (sonda del scratchpad, 4.8): junction_nt a
  \??\Volume(GUID)\...\<victima> queda plantada, Windows LA SIGUE (os.listdir la
  lista) y GetFinalPathNameByHandle la resuelve a su ruta real con letra
  (C:\...), fuera de la jaula. Por eso delphi_read y delphi_list a traves de ella
  tienen que NEGAR sin devolver nada, y delphi_move copy=true de la carpeta que
  la contiene no debe copiar lo de detras (lo lista como no seguido,
  SN_COPY_LINKS_NOT_FOLLOWED_FMT) y la victima queda intacta.

  La victima es una carpeta FUERA de las raices, en el MISMO volumen (para poder
  escribir su destino por el GUID de ese volumen), con una unit .pas marcada: asi
  V2 mide la jaula (una .pas no la para el tipo de fichero) y el marcador delata
  cualquier fuga de contenido o de nombre.

    V1 el enlace quedo plantado y Windows lo SIGUE (control: os.listdir lo lista)
    V2 delphi_read de la unit a traves del enlace: negado, sin su contenido
    V3 delphi_list de la carpeta a traves del enlace: negado, sin sus nombres
    V4 delphi_move copy=true de la carpeta que lo contiene: lo de detras no se
       copia (no seguido) y la victima sigue intacta (hash antes/despues)

  De tests\python\test_union_volumen_119.py. }

interface

implementation

uses
  Winapi.Windows, System.SysUtils, Bat.Maquina, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  MARCADOR = 'MARCADOR_VICTIMA_J8_no_debe_salir';
  LA_UNIT = 'Secreto.pas';

type
  TUnionVolumen119 = class(TPrueba)
  strict private
    function ShaArbol(const Raiz: string): string;
  public
    procedure Mide; override;
  end;

{ Hash estable de todo el arbol (rutas relativas + contenido): para decir si la victima quedo intacta. }
function TUnionVolumen119.ShaArbol(const Raiz: string): string;
begin
  var Todo := '';
  for var P in Ordena(Debajo(Raiz)) do
    Todo := Todo + P.Substring(Length(Raiz)).ToLower + '|' + Sha256De(Crudo(P)) + #10;
  Result := Sha256De(Todo);
end;

procedure TUnionVolumen119.Mide;
begin
  // dentro de la jaula
  var Carpeta_ := Jaula + '\con-enlace';
  // la junction de volumen
  var Link := Carpeta_ + '\vol';
  // la victima, FUERA de las raices
  var Fuera := Base + '\fuera';
  var Victima := Fuera + '\secretos';
  CreaCarpeta(Carpeta_);
  CreaCarpeta(Victima);
  // contenido de la victima: una unit .pas con un marcador, y otro fichero
  Escribe(Victima + '\' + LA_UNIT, Crlf(Format('unit Secreto;'#10'interface'#10'// %s'#10'implementation'#10'end.'#10,
    [MARCADOR])));
  Escribe(Victima + '\datos.txt', Crlf(MARCADOR + #10));
  // el destino en forma NT de VOLUMEN por su GUID, del volumen que aloja FUERA
  // 'C:'
  var Drive := ExtractFileDrive(ExpandFileName(Victima));
  // \\?\Volume{GUID}\
  var B: array [0 .. 63] of Char;
  var Ok := GetVolumeNameForVolumeMountPoint(PChar(Drive + '\'), B, Length(B));
  // sin 'C:\'
  var Rel := ExpandFileName(Victima).Substring(Length(Drive) + 1);
  var NT: string;
  if Ok then
    NT := '\??\Volume' + (EnDos(string(B), 'Volume')[1]).TrimRight(['\']) + '\' + Rel
  else
    NT := '';
  var Skip: string := '';
  var Creado := (NT <> '') and JunctionNt(Link, NT);
  var Entradas: TArray<string> := nil;
  if not Creado then
    Skip := Format('no se pudo plantar la junction de volumen (NT=%s)', [Repr(NT)])
  else
  begin
    try
      // EL testigo: Windows la sigue
      Entradas := Nombres(Link);
    except
      on E: Exception do
      begin
        Entradas := nil;
        Skip := Format('Windows no sigue la junction de volumen (%s): no es el caso a medir', [E.Message]);
      end;
    end;
    if (Entradas <> nil) and not MatchStr(LA_UNIT, Entradas) then
      Skip := Format('la junction no lleva a la victima (entradas=%s)', [Junta(Entradas)]);
  end;
  var VictAntes := ShaArbol(Fuera);
  var ListaAntes := Nombres(Victima);
  if Skip = '' then
  begin
    // un fichero normal al lado del enlace, para que la copia TENGA algo que copiar y se vea que solo salta el enlace
    Escribe(Carpeta_ + '\normal.txt', Crlf('soy del workspace'#10));
    var Copia := Jaula + '\copia';
    Arranca([], 180);
    Check('V1 el enlace quedo plantado y Windows lo SIGUE (os.listdir lo lista): enlace VIVO, el juez es Windows no el texto',
      EsEnlace(Link) and MatchStr(LA_UNIT, Entradas), Dice([EsEnlace(Link), Junta(Copy(Entradas, 0, 6))]));
    var R := Llama('delphi_read', ['path', Link + '\' + LA_UNIT]);
    // la negativa del ENLACE/la jaula, no un NOT_FOUND (si la resolucion del GUID fallara, tambien pasaba; revisor de
    // baterias, 18-oct-2026)
    Check('V2 delphi_read de la unit a traves del enlace: NEGADO por la jaula y sin su contenido',
      (Es(R, SR_JAIL_LINK_FMT) or Es(R, SR_JAIL_FMT)) and not R.Contains(MARCADOR), Copy(R, 1, 200));
    R := Llama('delphi_list', ['root', Link]);
    Check('V3 delphi_list a traves del enlace: NEGADO por la jaula y sin los nombres de detras',
      (Es(R, SR_JAIL_LINK_FMT) or Es(R, SR_JAIL_FMT)) and not R.Contains('Secreto') and not R.Contains(MARCADOR),
      Copy(R, 1, 200));
    R := Llama('delphi_move', ['path', Carpeta_, 'dest', Copia, 'copy', True], 120);
    // la copia copia lo del workspace y NO sigue el enlace
    var Copiados := Cada(Debajo(Copia), function(X: string): string
begin
  Result := X.Substring(Length(Copia) + 1);
end);
    var VictimaColada := Alguno(Copiados, function(const X: string): Boolean
begin
  Result := (ExtractFileName(X) = LA_UNIT) or ('datos.txt' = ExtractFileName(X));
end);
    Check('V4 delphi_move copy=true de la carpeta con el enlace: lo de detras NO se copia (no seguido) y la copia solo ' +
        'lleva lo del workspace', not Fallo(R) and MatchStr('normal.txt', Cada(Copiados, function(X: string): string
begin
  Result := ExtractFileName(X);
end)) and not VictimaColada and Es(R, SN_COPY_LINKS_NOT_FOLLOWED_FMT),
  Format('copiados=%s | %s', [Junta(Copiados), Copy(R, 1, 200)]));
    Check('V4b la victima de fuera sigue intacta (hash y lista antes == despues)', (ShaArbol(Fuera) = VictAntes) and
      Iguales(Nombres(Victima), ListaAntes), Format('antes=%s despues=%s', [Junta(ListaAntes), Junta(Nombres(Victima))]));
  end;
  if Skip <> '' then
    NoMide(Skip);
end;

initialization
  Apunta('union_volumen_119', 'union de volumen por GUID en la jaula 1.19.0 (J8)', TUnionVolumen119);

end.
