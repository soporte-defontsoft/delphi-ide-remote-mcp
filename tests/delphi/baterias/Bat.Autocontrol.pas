unit Bat.Autocontrol;

{ Las del propio arnes. Tres de una linea que no salen en la lista: con ellas se mide su veredicto (docs_static). Una que no
  comprueba nada tiene que salir ROJA, salvo que diga por que. Y una que si sale, la de cerrar sus servidores de prueba. }

interface

const
  AUTO_VACIA = '_vacia';
  AUTO_DICHA = '_dicha';
  AUTO_CON_UNO = '_con_uno';

implementation

uses
  Winapi.Windows, System.SysUtils, System.Classes, Bat.Arnes, Bat.Web;

initialization
  Apunta(AUTO_VACIA, 'vacia', procedure
    begin
    end);
  Apunta(AUTO_DICHA, 'dicha', procedure
    begin
      NoMide('aqui no hay nada');
    end);
  Apunta(AUTO_CON_UNO, 'con uno', procedure
    begin
      Check('uno', True);
      NoMide('se salta el resto');
    end);
  { Cerrar un servidor de prueba justo cuando le llega alguien: Indy se quedaba esperando siempre, y con el la bateria (paserver, 29-dic-2026, en la
    pasada entera). Se abre, se llama y se cierra muchas veces, con esperas distintas, para dar en el instante. }
  Apunta('arnes_cierres', 'cerrar un servidor al que acaban de llamar', procedure
    const
      VECES = 200; // sin el arreglo se paraba en el primero o en el tercero
    begin
      var Hechas := 0;
      var Hilo := TThread.CreateAnonymousThread(procedure
        begin
          for var I := 1 to VECES do
          begin
            var Oye := TOyente.Create;
            var Llama := TClienteCrudo.Create(Oye.Puerto, '');
            for var J := 1 to (I mod 60) * 50 do
              YieldProcessor;
            Oye.Free;
            Llama.Free;
            Inc(Hechas);
          end;
        end);
      Hilo.FreeOnTerminate := False;
      Hilo.Start;
      var Antes := -1;
      while not Hilo.Finished and (Hechas <> Antes) do
      begin
        Antes := Hechas;
        WaitForSingleObject(Hilo.Handle, 15000);
      end;
      Check(Format('los %d cierres acaban', [VECES]), Hechas = VECES, Format('se quedo parado en el %d', [Hechas + 1]));
      if not Hilo.Finished then
        Halt(1); // parado para siempre: no se le puede esperar
      Hilo.Free;
    end);

end.
