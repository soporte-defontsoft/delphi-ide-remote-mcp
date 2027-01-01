unit Bat.JaulaLectoresGuardas;

{ Guardas de los lectores auditados: victima fuera, respuestas y bytes.

  De tests\python\test_jaula_lectores_guardas.py. }

interface

implementation

uses
  System.SysUtils, Lsp.Papelera, Bat.Ide, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TJaulaLectoresGuardas = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure TJaulaLectoresGuardas.Mide;
begin
  var Mine := Base + '\mio';
  var OUT_ := Base + '\victima';
  CreaCarpeta(Mine);
  CreaCarpeta(OUT_);
  // la marca de dueno por SU nombrador (era '.by' a mano: si cambiaba la extension, el cruce no se probaba y la ausencia
  // pasaba; revisor de baterias, 18-oct-2026)
  var Files := Dic(['JaulaVictima.pas', '''
    unit JaulaVictima;
    interface
    implementation
    StyleLookup := 'JaulaVictimaLookup';
    end.

    ''', 'JaulaVictima.fmx', '''
    object JaulaVictima: TForm
     StyleLookup = 'JaulaVictimaLookup'
    end

    ''', 'copia.txt', 'privado', MarcaDe('copia.txt'), 'JaulaVictimaDueno']);
  for var N in Files.Textos do
  begin
    var T := Files.Debe(N);
    EscribeDos(OUT_ + '\' + N, T.Txt);
  end;
  var Before := DicDe(Files.Textos, function(N: string): string
begin
  Result := Crudo(OUT_ + '\' + N);
end);
  Arranca(['DELPHI_MCP_ROOTS=' + Mine]);
  var Link := Mine + '\enlace';
  Check('fixture junction a victima de fuera', Junction(Link, OUT_));
  try
    var Style := Mine + '\Local.style';
    EscribeDos(Style, '''
      object Local: TLayout
       StyleName = 'local'
      end

      ''');
    // (revisor de baterias de la 1.27) el control: un form de DENTRO con un lookup que el estilo no tiene SI sale en
    // lookupsWithoutStyle; sin el, "no muestra nombres de fuera" pasaba con un lint que no miraba nada
    EscribeCrudo(Mine + '\ULocalGuarda.fmx', #$EF#$BB#$BF +
      AUtf8('object F: TForm'#13#10'  object B: TButton'#13#10'    StyleLookup = ''LocalGuardaLookup'''#13#10'  ' +
          'end'#13#10'end'#13#10));
    var R := Llama('delphi_styles', ['command', 'lint', 'path', Style, 'project', Mine]);
    Check('Styles: filtro previo no muestra nombres de fuera, y si los de dentro', not Fallo(R) and not SinRespuesta(R) and
      not R.Contains('JaulaVictima') and (TJson.De(R)['lookupsWithoutStyle'].Txt).Contains('LocalGuardaLookup'), R);
    var Delete := Mine + '\borrar';
    CreaCarpeta(Delete);
    var Dlink := Delete + '\enlace';
    Check('fixture junction en carpeta por borrar', Junction(Dlink, OUT_));
    // un proyecto que LISTA la unit de detras del enlace: lo unico que nombra algo de dentro al borrar es la nota de
    // proyectos, y sin el la ausencia no podia fallar; y el borrado OCURRE (revisor de baterias, 18-oct-2026)
    var Pdpr := Mine + '\P.dpr';
    EscribeDos(Pdpr, '''
      program P;
      uses
        JaulaVictima in 'borrar\enlace\JaulaVictima.pas';
      begin
      end.

      ''');
    var PdprLeido := Crudo(Pdpr);
    try
      R := Llama('delphi_delete', ['path', Delete]);
      Check('delete carpeta no muestra nombres de fuera, y borra (a la papelera)', Abre(R, SK_FILE_BORRADO_PAPELERA_FMT) and
        not Existe(Delete) and not R.Contains('JaulaVictima') and (Crudo(Pdpr) = PdprLeido), R);
    finally
      if Existe(Dlink) then
        QuitaCarpeta(Dlink);
    end;
    var Trash := Mine + '\' + PAPELERA + '\20990101\' + CAJON_BORRADOS + '\carpeta';
    CreaCarpeta(Trash);
    var Tlink := Trash + '\enlace';
    Check('fixture junction en papelera propia', Junction(Tlink, OUT_));
    // PROPIA: con la marca que el servidor escribio a este agente en la copia de 'borrar' (sin marca no la purga ningun
    // agente, K4 del cierre de la 1.32.0); la de fuera ('JaulaVictimaDueno') sigue tras el enlace
    var Reales := Copias(Mine, 'borrar', CAJON_BORRADOS);
    Check('fixture la copia de borrar tiene su marca', (Length(Reales) = 1) and
      TFile.Exists(MarcaDe(Reales[0])), Junta(Reales));
    if Reales <> nil then
      MarcaComo(Reales[0], Trash);
    try
      R := Llama('delphi_delete', ['path', Trash, 'purge', True]);
      Check('purge no lee ni anuncia el dueno de fuera, y purga', Abre(R, SN_FILE_PURGED_FMT) and not Existe(Trash) and
        not R.Contains('JaulaVictima'), R);
    finally
      if Existe(Tlink) then
        QuitaCarpeta(Tlink);
    end;
    Check('victima conserva nombres y bytes', Iguales(Nombres(OUT_), Ordena(Files.Textos)) and
      Todos(Before.Textos, function(const N: string): Boolean
begin
  Result := (Crudo(OUT_ + '\' + N) = Before.Debe(N).Txt);
end));
  finally
    Cierra(Srv);
    QuitaCarpeta(Link);
  end;
  Recoge;
  Check('BASE eliminada con su copia del exe', not Existe(Base), Base);
end;

initialization
  Apunta('jaula_lectores_guardas', 'jaula lectores guardas', TJaulaLectoresGuardas);

end.
