unit Bat.BindingSinTabla135;

{ 1.35: check-binding sin la tabla del disenador dice que no se sabe, no que la herencia salga de la unidad.

  Medido el 16-dic-2026 (F1 de la 1.35, sonda_cadena): con la tabla generandose, check-binding de un frame decia
  DSGN-033 "the inheritance goes outside this unit (TFichaArticulo -> TFrame)" y en el servicio, con su tabla, no lo
  decia. La cadena no era del motor: DeLaInstalacion preguntaba a la tabla SIN esperarla y, sin ella, tomaba TFrame por
  una base del usuario en otra unidad. Ahora sin tabla se dice ASI (DSGN-267, con la razon de MetaTable), y con ella,
  nada.

    B1 un servidor con su cache VACIA (la tabla por generar) y un form que hereda de TForm: check-binding al momento
       dice DSGN-267, no DSGN-033 (ROJO contra la 1.34: DSGN-033 con "-> TForm")
    B2 con la tabla ya lista, el mismo form: sin nota de "a medias" (TForm es de la instalacion)

  De tests\python\test_binding_sin_tabla_135.py. }

interface

implementation

uses
  System.SysUtils, System.RegularExpressions, Bat.Ide, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TBindingSinTabla135 = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure TBindingSinTabla135.Mide;
begin
  // tambien si algo lanza a mitad (revisor de la 1.35)
  var VCL := Jaula + '\vcl';
  var Cache := Base + '\cache';
  CreaCarpeta(VCL);
  CreaCarpeta(Cache);
  // su cache, VACIA: la tabla del disenador se genera desde cero (la de las baterias ya la tiene)
  Arranca(['LOCALAPPDATA=' + Cache], 300);
  Llama('delphi_create', ['kind', 'project-vcl', 'name', 'Bt', 'dir', VCL]);
  var F := Ficheros(VCL, '*.dfm')[0];
  // B1
  var R := Llama('delphi_designer', ['command', 'check-binding', 'path', F]);
  var J := TJson.De(R);
  var Nota := J['partialNote'].Txt;
  // que la tabla NO estaba, medido aparte y en el DISCO: la tabla solo pasa de no estar a estar, asi que si DESPUES aun no hay
  // fichero, tampoco estaba para check-binding. Sin esto, un arreglo que no dijera nada sin tabla dejaba B1 sin medir y la
  // bateria verde (revisor de la 1.35). Se preguntaba a info, que ESPERA la tabla hasta 30 s: con la maquina libre se genera
  // en 28 y B1 no se media nunca (la puerta de la 1.37, 22-dic-2026)
  var Version := TJson.De(Llama('delphi_workspace', []))['activeDelphi'];
  var Patron := PatronDeTablas(Version.Txt, 'vcl');
  if Version.Algo and (LosQue(SoloNombres(Debajo(Cache)), function(const FLeido: string): Boolean
begin
  Result := TRegEx.IsMatch(FLeido, Patron);
end) = nil) then
    Check('B1 sin tabla todavia, la herencia que para en TForm: DSGN-267 (no se sabe, y por que), no DSGN-033 (ROJO ' +
        'contra la 1.34)', Es(Nota, SN_DESIGNER_BINDING_SIN_TABLA_FMT), Copy(R, 1, 500))
  else
    Writeln(Format('NOTA: B1 no se mide: la tabla ya estaba cuando llego check-binding (%s)', [Copy(R, 1, 200)]));
  // B2
  for var Fw in ['vcl', 'fmx'] do
  begin
    var RLeido := EsperaTabla(Srv, Fw);
  end;
  R := Llama('delphi_designer', ['command', 'check-binding', 'path', F]);
  J := TJson.De(R);
  Check('B2 con la tabla, el mismo form: sin nota de "a medias" (TForm es de la instalacion)', not Fallo(R) and
    not (J['partialNote'].Algo) and J['clean'].Si, Copy(R, 1, 500));
end;

initialization
  Apunta('binding_sin_tabla_135', '1.35: check-binding sin la tabla del disenador', TBindingSinTabla135);

end.
