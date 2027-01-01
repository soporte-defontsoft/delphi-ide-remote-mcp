unit Bat.PackageSujeta135;

{ 1.35, J4 (revisores del cierre de la 1.34): delphi_package arma el zip junto a su destino FUERA del cerrojo -
  lo que tarda el empaquetado -, y entre la pregunta a la puerta y abrir el intermedio otra llamada podia cambiar la
  carpeta del destino (la carrera estrecha). Ahora la pregunta y la apertura van de un golpe bajo el cerrojo de
  escritura; abierto, el intermedio SUJETA su carpeta mientras se empaqueta (medido el 16-dic-2026 en NTFS y en el
  NAS: renombrarla o renombrar la de encima 5, borrarla 145, cambiarla por una union 5).

  La carrera misma dura microsegundos y no se reproduce por tiempo (NOTA): esta bateria guarda lo que la hace segura.
    S1 package de una carpeta grande; con el intermedio ya abierto, la carpeta de salida no se puede renombrar
       DESDE FUERA del servidor (os.rename: el juez es Windows). S1 se lanza cuando el intermedio EXISTE: si un
       cambio lo abriese tarde, S1 no lo veria a tiempo y lo diria con una NOTA, no en rojo (R1c#8 de la 1.35)
    S1b ...y por el servidor, delphi_move la niega con SYS-043 (la operacion larga en curso, Lsp.EnCurso): otra
       barrera, la del registro de la 1.29.1 (revisor de baterias de la 1.35: S1 era verde POR ESTA, no por la de
       Windows)
    S2 el paquete sale entero (testzip y sus FICHEROS entradas), en su sitio, sin intermedios en ninguna parte
    S3 el control: sin empaquetar, la carpeta de salida se mueve
    S4 una union (mc.junction, comprobada) de la carpeta de salida a una victima FUERA de las raices: package la
       niega (DENIED) y la victima sale intacta, sin intermedio

  Margenes de tiempo: S1 se lanza cuando el intermedio EXISTE (no tras una espera fija); si el empaquetado acaba
  antes de verlo, no se mide S1 y lo dice (NOTA), no da un verde falso. Sube FICHEROS si salta.

  De tests\python\test_package_sujeta_135.py. }

interface

implementation

uses
  System.SysUtils, System.Zip, System.JSON, Bat.Ide, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  LA_FICHEROS = 3000;
  TOKEN = 'sujeta-135';

type
  TPackageSujeta135 = class(TPrueba)
  strict private
    LA_JAIL: string;
    ZIP: string;
    Cli: TCliente;
    Paquete: string;
    Dura: Double;
    function Intermedios(const Dir: string): TArray<string>;
    procedure Empaqueta_;
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function TPackageSujeta135.SitioDelExe: string;
begin
  Result := '';
end;

function TPackageSujeta135.Intermedios(const Dir: string): TArray<string>;
begin
  Result := LosQue(Entradas(Dir, '.*'), function(const P: string): Boolean
begin
  Result := P.EndsWith(CadenaDelFuente('Server/Lsp.Puertas.pas', 'TEMPORAL_DE_SUSTITUCION_EXT'));
end);
end;

procedure TPackageSujeta135.Empaqueta_;
begin
  var T0 := Segundos;
  Paquete := Cli.Call('delphi_package', ['dir', LA_JAIL + '\src', 'outfile', ZIP], 600);
  Dura := Segundos - T0;
end;

procedure TPackageSujeta135.Mide;
begin
  // el empaquetado tiene que durar segundos
  // bytes por fichero (poco comprimibles)
  var TAM := 40 * 1024;
  LA_JAIL := Base + '\jaula';
  var Fuera := Base + '\fuera';
  var Victima := Fuera + '\victima';
  CreaCarpeta(LA_JAIL + '\src');
  CreaCarpeta(LA_JAIL + '\salida');
  CreaCarpeta(Victima);
  EscribeDos(Victima + '\dato.txt', 'no se toca');
  EscribeDos(Base + '\settings.ini', Format('[Workspace.Bateria]'#10'Token=%s'#10'Roots=%s'#10, [TOKEN, LA_JAIL]));
  for var I := 0 to LA_FICHEROS - 1 do
  begin
    EscribeCrudo(LA_JAIL + '\src\' + Format('f%.5d.bin', [I]), Azar(TAM));
  end;
  var Port := PuertoLibre;
  ArrancaHttp(Port, ['DELPHI_MCP_BIND_IP=127.0.0.1']);
  Cli := Cliente(Port, TOKEN, 600);
  var Salida := LA_JAIL + '\salida';
  ZIP := Salida + '\P.zip';
  Writeln('NOTA: la pregunta a la puerta BAJO el cerrojo (J4) no se mide: la ventana que cierra son microsegundos y no ' +
      'se reproduce por tiempo; aqui se mide lo que la hace segura (S1) y lo de alrededor');
  var Hilo := EnHilo(procedure
begin
  Empaqueta_;
end);
  Hilo.Start;
  // S1 se lanza cuando el intermedio EXISTE: lo que se mide es que, abierto, sujeta su carpeta
  var Visto := False;
  var Limite := Segundos + 60;
  while Hilo.Vivo and (Segundos < Limite) do
  begin
    if Intermedios(Salida) <> nil then
    begin
      Visto := True;
      Break;
    end;
    Sleep(50);
  end;
  var Ida := LA_JAIL + '\salida_ida';
  var Renombrada := False;
  var ErrorRename: string := '';
  var Mov: string := '';
  if Visto and Hilo.Vivo then
  begin
    try
      // el juez: Windows, sin pasar por el servidor
      Renombra(Salida, Ida);
      Renombrada := True;
    except
      on E: Exception do
      begin
        ErrorRename := E.Message;
      end;
    end;
    if Renombrada then
    begin
      // deshace, para no estropear el resto
      Renombra(Ida, Salida);
    end;
    Mov := Cli.Call('delphi_move', ['path', Salida, 'dest', Ida], 600);
  end;
  var Seguia := Hilo.Vivo;
  Hilo.Espera;
  var Pkg := Paquete;
  if not Visto or not Seguia then
    Writeln(Format('NOTA: S1 no se mide: el empaquetado acabo en %.1f s antes de medir con el intermedio abierto ' +
        '(visto=%s; sube FICHEROS)', [Dura, BoolToStr(Visto, True)]))
  else
  begin
    Check('S1 con el intermedio abierto, Windows no deja renombrar la carpeta de salida (la sujeta)', not Renombrada and
      (ErrorRename <> ''), Dice([Renombrada, ErrorRename]));
    Check('S1b ...y por el servidor, delphi_move la niega con SYS-043 (la operacion larga en curso)',
      Abre(Mov, SR_SYS_OPERACION_EN_CURSO_FMT) and TDirectory.Exists(Salida) and not TDirectory.Exists(Ida), Copy(Mov, 1, 400));
  end;
  var Entradas := -1;
  var Roto := 'sin zip';
  if TFile.Exists(ZIP) then
  begin
    // el lector de Delphi comprueba el CRC de lo que saca
    Entradas := Length(NombresDelZip(ZIP));
    Roto := ZipRoto(ZIP);
  end;
  Check(Format('S2 el paquete sale entero en su sitio (testzip, sus %d entradas), sin intermedios en ninguna parte',
    [LA_FICHEROS]), not Fallo(Pkg) and (Roto = '') and (Entradas = LA_FICHEROS) and (Intermedios(LA_JAIL) = nil) and
    (Intermedios(Fuera) = nil), Dice([Copy(Pkg, 1, 300), Roto, Entradas, Junta(Intermedios(LA_JAIL)),
    Junta(Intermedios(Fuera))]));
  Mov := Cli.Call('delphi_move', ['path', Salida, 'dest', LA_JAIL + '\salida_ida'], 600);
  Check('S3 el control: sin empaquetar, la carpeta de salida se mueve', not Fallo(Mov) and
    TDirectory.Exists(LA_JAIL + '\salida_ida'), Copy(Mov, 1, 400));
  // S4: la salida es una union a una victima fuera de las raices (S3 la movio: el nombre esta libre)
  var Plantada := Junction(Salida, Victima);
  Pkg := Cli.Call('delphi_package', ['dir', LA_JAIL + '\src', 'outfile', ZIP], 600);
  // DENIED y no cualquier negativa: un NOT_FOUND (una carpeta que falta) tambien es mc.rechazado, y la comprobacion pasaba por
  // el motivo equivocado (R1c#8 de la 1.35)
  Check('S4 una union de la salida a una victima fuera: negado (DENIED), la victima intacta y sin intermedio', Plantada and
    (Resultado(Pkg) = 'DENIED') and Iguales(Nombres(Victima), ['dato.txt']) and (Texto(Victima + '\dato.txt') = 'no se toca'),
    Dice([Plantada, Copy(Pkg, 1, 400), Junta(Nombres(Victima))]));
  if Plantada then
  begin
    // quita la union, nunca lo de detras
    QuitaCarpeta(Salida);
  end;
end;

initialization
  Apunta('package_sujeta_135', 'package: la carpeta de salida sujeta (J4 de la 1.35)', TPackageSujeta135);

end.
