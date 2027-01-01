unit Bat.RutaControles;

{ Controles en rutas: la regla se cumple con y sin jaula antes de Win32.

  De tests\python\test_ruta_controles.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TRutaControles = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure TRutaControles.Mide;
var
  Sale: string;
begin
  var Mine := Base + '\mio';
  var Victim := Base + '\victima';
  CreaCarpeta(Mine);
  CreaCarpeta(Victim);
  EscribeDos(Mine + '\local.txt', 'local');
  EscribeDos(Victim + '\privado.txt', 'intacto');
  var Link := Mine + '\enlace';
  Check('fixture junction hacia victima fuera', Junction(Link, Victim));
  try
    for var Jailed in [True, False] do
    begin
      if Jailed then
        Arranca(['DELPHI_MCP_ROOTS=' + Mine])
      else
        Arranca(['DELPHI_MCP_ROOTS=']);
      for var N := 0 to 31 do
      begin
        var Bad := Mine + string(Char(N));
        Sale := Llama('delphi_list', ['root', Bad]);
        Check(Format('control %d al final, jaula=%s', [N, BoolToStr(Jailed, True)]),
          Es(Sale, SR_GUARD_CONTROL_EN_RUTA_FMT) and Rechazado(Sale), Sale);
      end;
      Sale := Llama('delphi_read', ['path', Mine + '\local.txt']);
      Check(Format('ruta normal sigue legible, jaula=%s', [BoolToStr(Jailed, True)]), Sale.Contains('local') and
        not Fallo(Sale), Sale);
      if Jailed then
      begin
        Sale := Llama('delphi_read', ['path', Link + '\privado.txt']);
        // la negativa del ENLACE (revisor de baterias, 18-oct-2026): "ni nombra" no se puede medir aqui (la ruta pedida ya
        // lleva el nombre)
        Check('junction no lee a la victima (negado por el enlace)', Es(Sale, SR_JAIL_LINK_FMT) and
          not Sale.Contains('intacto'), Sale);
      end;
    end;
    Check('victima intacta', Iguales(Nombres(Victim), ['privado.txt']) and (TalCual(Victim + '\privado.txt') = 'intacto'));
  finally
    Borra(Link);
  end;
  Recoge;
  Check('BASE eliminada con su copia del exe', not Existe(Base), Base);
end;

initialization
  Apunta('ruta_controles', 'ruta controles', TRutaControles);

end.
