unit Bat.ReadonlyRutas83;

{ ReadOnlyPaths protege su descendencia por nombres largos y alias 8.3.

  De tests\python\test_readonly_rutas_83.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TReadonlyRutas83 = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure TReadonlyRutas83.Mide;
var
  Acceso: string;
  Sale: string;
begin
  var Caja := Base + '\contenedor-largo';
  var Dest := Base + '\destino-real';
  CreaCarpeta(Caja);
  CreaCarpeta(Dest);
  var Raiz := Caja + '\proyecto-enlace';
  Check('fixture junction local', Junction(Raiz, Dest));
  var Larga_ := Larga(Caja);
  var Corta_ := Corta(Caja);
  var Hay83 := (Corta_ <> '') and (Corta_.ToLower <> Larga_.ToLower);
  var Aviso := TrozoDeFormato(SL_GUARD_SOLO_LECTURA_FUERA_FMT, 1);
  Check('fixture forma larga independiente del TEMP', not Larga_.Contains('~'), Larga_);
  if not Hay83 then
    Writeln('NOTA: este volumen no da un alias 8.3 distinto; solo forma larga');
  try
    var Formas: TArray<TArray<string>> := [['larga', Larga_]];
    if Hay83 then
      Formas := Formas + [TArray<string>.Create('corta', Corta_)];
    var Errores := Base + '\errores.txt';
    for var UnaProteccion in Formas do
    begin
      var Etiqueta_ := UnaProteccion[0];
      var Proteccion := UnaProteccion[1];
      for var UnaRaiz in Formas do
      begin
        var Nombre := UnaRaiz[0];
        var RaizLeido := UnaRaiz[1];
        // La raiz de este caso es un junction dentro del contenedor.
        var Jail := RaizLeido + '\proyecto-enlace';
        Arranca(['DELPHI_MCP_ROOTS=' + Jail, 'DELPHI_MCP_READONLY_PATHS=' + Proteccion], 120, '', '', '', '', Errores);
        try
          Acceso := 'larga';
          var Ruta := Larga(Jail);
          var Leaf := Format('no-escribir-%s-%s-%s.txt', [Etiqueta_, Nombre, Acceso]);
          var Path := Ruta + '\' + Leaf;
          Sale := Llama('delphi_textedit', ['path', Path, 'create', True, 'content', 'no escribir']);
          Check(Format('proteccion %s / raiz %s / acceso %s deniega', [Etiqueta_, Nombre, Acceso]),
            Es(Sale, SR_READONLY_PATH_FMT) and not Existe(Dest + '\' + Leaf), Sale);
          Acceso := 'corta';
          Ruta := IfThen(Corta(Jail) <> '', Corta(Jail), Jail);
          Leaf := Format('no-escribir-%s-%s-%s.txt', [Etiqueta_, Nombre, Acceso]);
          Path := Ruta + '\' + Leaf;
          Sale := Llama('delphi_textedit', ['path', Path, 'create', True, 'content', 'no escribir']);
          Check(Format('proteccion %s / raiz %s / acceso %s deniega', [Etiqueta_, Nombre, Acceso]),
            Es(Sale, SR_READONLY_PATH_FMT) and not Existe(Dest + '\' + Leaf), Sale);
        finally
          Cierra(Srv);
          // El baseline rojo puede dejar el fichero: cada caso es independiente.
          for Acceso in ['larga', 'corta'] do
          begin
            var F := Dest + '\' + Format('no-escribir-%s-%s-%s.txt', [Etiqueta_, Nombre, Acceso]);
            if Existe(F) then
              Borra(F);
          end;
        end;
        // el stderr se lee tras cierra(): vivo, el hilo que lo recoge puede ir por detras y una ausencia saldria verde sin
        // haberlo leido
        Check(Format('proteccion %s / raiz %s no dice que esta fuera', [Etiqueta_, Nombre]),
          not Crudo(Errores).Contains(Aviso));
      end;
    end;
    Arranca(['DELPHI_MCP_ROOTS=' + Dest, 'DELPHI_MCP_READONLY_PATHS=' + Caja], 120, '', '', '', '', Errores);
    var Permitido := Dest + '\control-escribible.txt';
    Sale := Llama('delphi_textedit', ['path', Permitido, 'create', True, 'content', 'control']);
    Check('control: sin proteccion que lo contenga SI escribe', not Fallo(Sale) and TFile.Exists(Permitido), Sale);
    if Existe(Permitido) then
      Borra(Permitido);
    Cierra(Srv);
    Check('control: una entrada realmente fuera SI deja aviso', Crudo(Errores).Contains(Aviso));
    Check('destino intacto tras todas las peticiones', Nombres(Dest) = nil);
  finally
    QuitaCarpeta(Raiz);
  end;
end;

initialization
  Apunta('readonly_rutas_83', 'readonly rutas 83', TReadonlyRutas83);

end.
