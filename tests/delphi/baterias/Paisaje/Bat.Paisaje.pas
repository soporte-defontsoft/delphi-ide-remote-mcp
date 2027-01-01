unit Bat.Paisaje;

{ El paisaje, vigilado: cada FORMATO vive en UN sitio (su nombrador, su lanzador) y no se compone a mano en otro (CLAUDE.md,
  "un solo nombrador"). David, 6-oct-2026: los revisores miran el DIFF, y las cinco llamadas a paclient que se construian a mano
  entraron en versiones distintas, cada una sola y correcta: ninguna revision las vio juntas. "Lo que nos falto fue un revisor
  inicial del codigo previo al revisor": esta bateria es ese revisor, y una copia nueva cae el dia que entra.

  Las reglas, en Bat.Paisaje.Reglas; sus otras formas, en Bat.Paisaje.Formas; lo que no es un formato, en Bat.Paisaje.Sueltas.
  Lo que vigila como estan escritas las baterias de Python (tests\python\test_paisaje.py, REGLAS_PY y lo que sigue) se queda alli: leer
  Python lo hace Python. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, System.IOUtils, System.Threading, Bat.Arnes, Bat.Paisaje.Reglas, Bat.Paisaje.Buscador,
  Bat.Paisaje.Formas, Bat.Paisaje.Sueltas;

{ La copia plantada de una regla, y la misma en un comentario: caza la primera y no la segunda. }
procedure SuMutante(const R: TRegla);
var
  Vacias: TArray<string>;
begin
  var P := TFuente.Create('Plantado.pas', 'unit Plantado;'#10'implementation'#10'procedure CopiaAMano;'#10'begin'#10'  // ' +
    R.Plantado + #10 + R.Plantado + #10'end;'#10'end.'#10);
  try
    var Cazados := FueraDeCasa(R, Aciertos(R, [P]), Vacias);
    Check(Format('mutante "%s": la copia plantada se caza (y el comentario no)', [R.Nombre]),
      (Length(Cazados) = 1) and Cazados[0].Contains(':6 '), string.Join(' || ', Cazados));
  finally
    P.Free;
  end;
end;

procedure Bateria;
var
  Reglas: TArray<TRegla>;
  Fuentes: TArray<TFuente>;
  Hallados: TArray<TArray<TAcierto>>;
  Vacias: TArray<string>;
begin
  Reglas := ReglasDelPaisaje;
  Fuentes := LeeFuentes(Repo);
  try
    var DeVendor := 0;
    var Esta := False;
    for var F in Fuentes do
      if ContainsText(F.Ruta, '\vendor\') then
      begin
        Inc(DeVendor);
        Esta := Esta or (F.Nombre = 'MCPServer.ToolsManager.pas');
      end;
    Check(Format('fuentes(): las unidades de vendor que nombra un .dpr del servidor entran (%d), MCPServer.ToolsManager entre ellas',
      [DeVendor]), Esta);
    Check('las fuentes del grupo se leen (83 unidades el 6-oct-2026: al menos 70)', Length(Fuentes) >= 70, Length(Fuentes).ToString);

    // buscar es lo caro, y cada regla va por su cuenta: a la vez, una por nucleo. Las comprobaciones, despues y en orden
    SetLength(Hallados, Length(Reglas));
    TParallel.For(0, Integer(High(Reglas)),
      procedure(I: Integer)
      begin
        Hallados[I] := Aciertos(Reglas[I], Fuentes);
      end);
    for var K := 0 to High(Reglas) do
    begin
      SuMutante(Reglas[K]);
      var Fuera := FueraDeCasa(Reglas[K], Hallados[K], Vacias);
      Check(Format('"%s" solo en su casa - %s', [Reglas[K].Nombre, Reglas[K].PorQue]), Fuera = nil, string.Join(' || ', Fuera));
      Check(Format('"%s": cada casa declarada tiene uso (la deuda solo puede encoger)', [Reglas[K].Nombre]), Vacias = nil,
        string.Join(' || ', Vacias));
    end;
    Tramo('las otras formas de una regla', MideLasFormas);
    MideLasSueltas(Fuentes);
  finally
    for var F in Fuentes do
      F.Free;
  end;
end;

initialization
  Apunta('paisaje', 'el paisaje, vigilado', Bateria, True);

end.
