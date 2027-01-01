unit Bat.CreateLargo135;

{ Z2#5 de las revisiones de la 1.35 (W3c): delphi_create de un PROYECTO en una carpeta tan honda que
  solo algunos de sus ficheros pasan del largo que escribe el servidor (GUARD-028) negaba, y dejaba
  escritos los de antes: medio proyecto (medido el 17-dic con sonda_z2_5.py: con 222-226 caracteres
  quedaban P.dpr y P.dproj). CreateDelphiProject miraba antes de escribir los choques con lo que ya
  existe, no la puerta de cada fichero; ahora cada destino pasa por WriteTargetDenied antes de crear
  nada (la carpeta tampoco).

    L1 en cada largo de carpeta alrededor del limite, kind=vcl (el que mas ficheros escribe): o crea
       el proyecto ENTERO, o niega y no deja NADA (ni ficheros ni la carpeta).
       ROJA contra el build sin el arreglo: en algun largo niega y quedan ficheros.
    L2 la medida es util: hay largos que crean y largos que niegan con GUARD-028.
    L3 lo que crea, entero: el .dpr, el .dproj, la unidad y su .dfm (L1 solo miraba lo que niega;
       revisor del paisaje de la ronda de la 1.35).

  De tests\python\test_create_largo_135.py. }

interface

implementation

uses
  System.SysUtils, System.Math, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  TITULO = '1.35: W3c, delphi_create de un proyecto, todo o nada tambien por el largo';

type
  TCreateLargo135 = class(TPrueba)
  strict private
    function CarpetaDe(Largo: Integer): string;
    function LoQueQueda: TArray<string>;
  public
    procedure Mide; override;
  end;

function TCreateLargo135.CarpetaDe(Largo: Integer): string;
begin
  var D := Jaula;
  while Length(D) < Largo do
    D := D + '\' + StringOfChar('x', Min(20, (Largo - Length(D)) - 1));
  Result := D;
end;

function TCreateLargo135.LoQueQueda: TArray<string>;
begin
  var Quedan: TArray<string> := nil;
  Quedan := Debajo(Jaula);
  Result := Quedan;
end;

procedure TCreateLargo135.Mide;
begin
  Arranca([], 300);
  // largos que niegan y dejan algo
  var Medias: TArray<string> := nil;
  // largos que crean y les falta algo
  var Incompletos: TArray<string> := nil;
  var Crean := 0;
  var Niegan := 0;
  for var Largo := 200 to 245 do
  begin
    var D := CarpetaDe(Largo);
    var R := Llama('delphi_create', ['kind', 'project-vcl', 'name', 'P', 'dir', D]);
    if Abre(R, SK_CREATE_CREADO_PROYECTO_FMT) then
    begin
      Inc(Crean);
      var Exts := Ordena(Cada(LoQueQueda, function(Q: string): string
begin
  Result := ExtractFileExt(Q).ToLower;
end));
      if not ((Menos(['.dpr', '.dproj', '.pas', '.dfm'], Menos(Exts, nil)) = nil)) then
        Incompletos := Incompletos + [Junta([IntToStr(Length(D)), Junta(Exts)])];
    end
    else
    begin
      if Es(R, SR_GUARD_RUTA_LARGA_FMT) then
        Inc(Niegan);
      if (LoQueQueda <> nil) or TDirectory.Exists(D) then
        Medias := Medias + [Junta([IntToStr(Length(D)), Junta(Ordena(Cada(LoQueQueda, function(Q: string): string
begin
  Result := ExtractFileName(Q);
end)))])];
    end;
    Borra(Jaula);
    CreaCarpeta(Jaula);
  end;
  Check('L1 en cada largo, kind=vcl: el proyecto entero o nada (ni ficheros ni carpeta)', Medias = nil,
    Junta(Copy(Medias, 0, 5)));
  Check(Format('L2 la medida es util: hay largos que crean (%d) y largos que niegan con GUARD-028 (%d)', [Crean, Niegan]),
    (Crean > 0) and (Niegan > 0), Dice([Crean, Niegan]));
  Check('L3 cada proyecto que crea esta entero: .dpr, .dproj, la unidad y su .dfm', Incompletos = nil,
    Junta(Copy(Incompletos, 0, 5)));
end;

initialization
  Apunta('create_largo_135', '1.35: W3c, delphi_create de un proyecto, todo o nada tambien por el largo', TCreateLargo135);

end.
