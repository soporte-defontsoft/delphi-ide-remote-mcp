unit Bat.UsesComentarios129;

{ 1.29 (AU1): adduses en una clausula con COMENTARIOS la rehacia una unit por linea: cinco units de una
  linea pasaban a cinco lineas por una que se anadia (medido el 7-nov-2026 en Lsp.Conexiones). La compacta se
  editaba en su sitio solo sin comentarios. Ahora, si solo se anade al final, la clausula se queda como esta: la
  ultima entrada cambia su ';' por ',' (con su comentario, que es suyo) y las nuevas van en lineas nuevas.

    U1 la linea compacta y los comentarios intactos; la nueva detras, con la sangria de la clausula
    U2 sin comentario detras del ';': la ultima pasa a ',' y la nueva va en su linea
    U3 control: removeuses en una clausula con comentarios sigue quitando (el camino de siempre)

  1.30.0 (informe de Fable, VM 28-nov-2026): una compacta SIN comentarios dentro y con un // detras del ';'
  (el de la ultima entrada) no la editaba en su sitio nadie: UsesCompacta se retira por ese comentario (11.3)
  y UsesAnadidasAlFinal pedia comentarios DENTRO. ReplaceUses la rehacia una por linea: 22 lineas de diff.
    U4 adduses: la ultima pasa a ',' con su comentario y la nueva va en su linea; lo demas intacto
    U5 removeuses de una que NO es la del comentario: se quita en su sitio, la linea del // intacta
    U6 control: la misma compacta SIN el // sigue anadiendo en su ultima linea (el diff de una linea)

  ...y el test dirigido de Hermes (29-nov-2026): tras ese adduses el // queda DENTRO de la clausula, y un
  removeuses volvia a rehacerla una por linea (UsesQuitadasEnSuSitio):
    U7 quitar una de otra linea: en su sitio, la linea del // intacta
    U8 quitar la ULTIMA de la linea del //: el // es suyo (11.3) y se va con ella
    U9 quitar la ultima de la clausula: el camino de siempre, y el ';' nunca dentro de un comentario
    U10 quitar dos de la misma linea en una llamada: en su sitio

  1.34 (informe de campo de un agente, 12-dic-2026): U9 aceptaba "el camino de siempre", y ese
  camino rehace la clausula una unit por linea. Quitar System.JSON y la ULTIMA de un uses de veinte units con
  dos // fueron 26 lineas de diff. Quitar la ultima tambien se hace en su sitio: el ';' pasa a la nueva
  ultima, delante de su //, y el // de detras del ';' se va con la suya (11.3).
    U9 (endurecido) quitar la ultima: el ';' delante del // de la que queda, todo lo demas intacto
    U11 la forma del informe: una del medio y la ultima, en una clausula con dos //
    U12 una compacta SIN comentarios dentro y con un // detras del ';': quitar la ultima, en su sitio
    U13 control: con un comentario ( ) dentro sigue quitando y cerrando (forma que no se edita en su sitio)

  De tests\python\test_uses_comentarios_129.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba;

const
  CABEZA = 'unit %s;'#13#10#13#10'interface'#13#10#13#10;
  PIE = #13#10'implementation'#13#10#13#10'end.'#13#10;
  CLAUSULA1 = 'uses'#13#10'  System.SysUtils, System.Classes, System.Types,'#13#10'  Lsp.Uno, // el uno'#13#10'  ' +
      'Lsp.Dos; // el dos'#13#10;
  CLAUSULA2 = 'uses'#13#10'  System.SysUtils, System.Classes, // las dos'#13#10'  Lsp.Dos;'#13#10;
  CLAUSULA4 = 'uses'#13#10'  System.SysUtils, System.Classes, System.Types,'#13#10'  FMX.Types, FMX.Menus;   // el del ' +
      'selector'#13#10;
  CLAUSULA7 = 'uses'#13#10'  System.SysUtils, System.Classes, System.Types,'#13#10'  FMX.Types, FMX.Menus,   // el del ' +
      'selector'#13#10'  DFSButton;'#13#10;
  CLAUSULA11 = 'uses'#13#10'  System.Messaging, App.Config, App.Grid, App.Colocar,'#13#10'  App.Tablas,   // el de las ' +
      'tablas'#13#10'  App.Numeros,   // lo tecleado'#13#10'  System.Math,'#13#10'  System.JSON, App.Secretos, ' +
      'App.Operaciones,'#13#10'  App.Controles;'#13#10;
  CLAUSULA13 = 'uses'#13#10'  System.SysUtils, { la de siempre } System.Classes,'#13#10'  System.Types;'#13#10;

type
  TUsesComentarios129 = class(TPrueba)
  strict private
    function Unidad(const Nombre: string; const Clausula: string): string;
  public
    procedure Mide; override;
  end;

function TUsesComentarios129.Unidad(const Nombre: string; const Clausula: string): string;
begin
  var Ruta := Jaula + '\' + Nombre + '.pas';
  Escribe(Ruta, Format(CABEZA, [Nombre]) + Clausula + PIE);
  Result := Ruta;
end;

procedure TUsesComentarios129.Mide;
begin
  var U1 := Unidad('Una', CLAUSULA1);
  var U2 := Unidad('Dos', CLAUSULA2);
  var U3 := Unidad('Tres', CLAUSULA1);
  var U4 := Unidad('Cuatro', CLAUSULA4);
  var U5 := Unidad('Cinco', CLAUSULA4);
  var U6 := Unidad('Seis', CLAUSULA4.Replace('   // el del selector', ''));
  var U7 := Unidad('Siete', CLAUSULA7);
  var U8 := Unidad('Ocho', CLAUSULA7);
  var U9 := Unidad('Nueve', CLAUSULA7);
  var U10 := Unidad('Diez', CLAUSULA7);
  // la forma del informe de la 1.34: varias por linea, dos // en lineas suyas, y la ultima sola en su linea
  var U11 := Unidad('Once', CLAUSULA11);
  var U12 := Unidad('Doce', CLAUSULA4);
  var U13 := Unidad('Trece', CLAUSULA13);
  Arranca([], 60);
  var R := Llama('delphi_edit', ['path', U1, 'adduses', 'System.Math', 'section', 'interface']);
  var Hay := DeUtf8(Crudo(U1));
  var Esperado := Format(CABEZA, ['Una']) + CLAUSULA1.Replace('  Lsp.Dos; // el dos'#13#10,
    '  Lsp.Dos, // el dos'#13#10'  System.Math;'#13#10) + PIE;
  Check('U1 la linea compacta y los comentarios intactos, la nueva detras. ROJO contra 958be0fe: una por linea',
    Hay = Esperado, Dice([Copy(R, 1, 160), Hay]));
  R := Llama('delphi_edit', ['path', U2, 'adduses', 'System.Math', 'section', 'interface']);
  Hay := DeUtf8(Crudo(U2));
  Esperado := Format(CABEZA, ['Dos']) + CLAUSULA2.Replace('  Lsp.Dos;'#13#10, '  Lsp.Dos,'#13#10'  System.Math;'#13#10) + PIE;
  Check('U2 sin comentario detras del ";": la ultima pasa a "," y la nueva en su linea', Hay = Esperado,
    Dice([Copy(R, 1, 160), Hay]));
  R := Llama('delphi_edit', ['path', U3, 'removeuses', 'System.Classes', 'section', 'interface']);
  Hay := DeUtf8(Crudo(U3));
  Check('U3 control: removeuses en una clausula con comentarios sigue quitando', not Fallo(R) and
    not Hay.Contains('System.Classes') and Hay.Contains('Lsp.Dos; // el dos'), Dice([Copy(R, 1, 160), Hay]));
  R := Llama('delphi_edit', ['path', U4, 'adduses', 'DFSButton', 'section', 'interface']);
  Hay := DeUtf8(Crudo(U4));
  Esperado := Format(CABEZA, ['Cuatro']) + CLAUSULA4.Replace('FMX.Menus;   // el del selector'#13#10,
    'FMX.Menus,   // el del selector'#13#10'  DFSButton;'#13#10) + PIE;
  Check('U4 adduses en una compacta con // tras el ";": la clausula intacta y la nueva en su linea. ROJO contra la ' +
      '1.29.3: una por linea', Hay = Esperado, Dice([Copy(R, 1, 160), Hay]));
  R := Llama('delphi_edit', ['path', U5, 'removeuses', 'System.Classes', 'section', 'interface']);
  Hay := DeUtf8(Crudo(U5));
  Esperado := Format(CABEZA, ['Cinco']) + CLAUSULA4.Replace('System.SysUtils, System.Classes, ', 'System.SysUtils, ') + PIE;
  Check('U5 removeuses de otra que la del //: se quita en su sitio, la linea del // intacta. ROJO contra la 1.29.3: una ' +
      'por linea', Hay = Esperado, Dice([Copy(R, 1, 160), Hay]));
  R := Llama('delphi_edit', ['path', U6, 'adduses', 'DFSButton', 'section', 'interface']);
  Hay := DeUtf8(Crudo(U6));
  Esperado := Format(CABEZA, ['Seis']) + CLAUSULA4.Replace('FMX.Menus;   // el del selector'#13#10,
    'FMX.Menus, DFSButton;'#13#10) + PIE;
  Check('U6 control: la compacta sin // anade en su ultima linea, como antes', Hay = Esperado, Dice([Copy(R, 1, 160), Hay]));
  R := Llama('delphi_edit', ['path', U7, 'removeuses', 'System.Classes', 'section', 'interface']);
  Hay := DeUtf8(Crudo(U7));
  Esperado := Format(CABEZA, ['Siete']) + CLAUSULA7.Replace('System.SysUtils, System.Classes, ', 'System.SysUtils, ') + PIE;
  Check('U7 removeuses con el // dentro de la clausula: en su sitio, la linea del // intacta. ROJO contra el exe de las ' +
      '11:42: una por linea', Hay = Esperado, Dice([Copy(R, 1, 160), Hay]));
  R := Llama('delphi_edit', ['path', U8, 'removeuses', 'FMX.Menus', 'section', 'interface']);
  Hay := DeUtf8(Crudo(U8));
  Esperado := Format(CABEZA, ['Ocho']) + CLAUSULA7.Replace('FMX.Types, FMX.Menus,   // el del selector', 'FMX.Types,') + PIE;
  Check('U8 quitar la ultima de la linea del //: el // se va con ella (11.3), lo demas en su sitio', Hay = Esperado,
    Dice([Copy(R, 1, 160), Hay]));
  R := Llama('delphi_edit', ['path', U9, 'removeuses', 'DFSButton', 'section', 'interface']);
  Hay := DeUtf8(Crudo(U9));
  Esperado := Format(CABEZA, ['Nueve']) + CLAUSULA7.Replace('FMX.Menus,   // el del selector'#13#10'  DFSButton;',
    'FMX.Menus;   // el del selector') + PIE;
  Check('U9 quitar la ultima de la clausula: el ";" pasa a la que queda, delante de su //, y lo demas en su sitio. ROJO ' +
      'contra la 1.33.0: una por linea', Hay = Esperado, Dice([Copy(R, 1, 160), Hay]));
  R := Llama('delphi_edit', ['path', U10, 'removeuses', 'System.SysUtils;System.Types', 'section', 'interface']);
  Hay := DeUtf8(Crudo(U10));
  Esperado := Format(CABEZA, ['Diez']) + CLAUSULA7.Replace('System.SysUtils, System.Classes, System.Types,',
    'System.Classes,') + PIE;
  Check('U10 quitar dos de la misma linea en una llamada: en su sitio', Hay = Esperado, Dice([Copy(R, 1, 160), Hay]));
  R := Llama('delphi_edit', ['path', U11, 'removeuses', 'System.JSON;App.Controles', 'section', 'interface']);
  Hay := DeUtf8(Crudo(U11));
  Esperado := Format(CABEZA, ['Once']) + CLAUSULA11.Replace('  System.JSON, App.Secretos, App.Operaciones,'#13#10'  ' +
      'App.Controles;', '  App.Secretos, App.Operaciones;') + PIE;
  Check('U11 la forma del informe: una del medio y la ultima, en su sitio. ROJO contra la 1.33.0: una por linea',
    Hay = Esperado, Dice([Copy(R, 1, 160), Hay]));
  R := Llama('delphi_edit', ['path', U12, 'removeuses', 'FMX.Menus', 'section', 'interface']);
  Hay := DeUtf8(Crudo(U12));
  Esperado := Format(CABEZA, ['Doce']) + CLAUSULA4.Replace('FMX.Types, FMX.Menus;   // el del selector', 'FMX.Types;') + PIE;
  Check('U12 compacta sin comentarios dentro, // detras del ";": quitar la ultima en su sitio, y su // con ella (11.3). ' +
      'ROJO contra la 1.33.0: una por linea', Hay = Esperado, Dice([Copy(R, 1, 160), Hay]));
  R := Llama('delphi_edit', ['path', U13, 'removeuses', 'System.Types', 'section', 'interface']);
  Hay := DeUtf8(Crudo(U13));
  Check('U13 control: con un { } dentro (el camino de siempre) quita la ultima, cierra y el comentario se queda',
    not Fallo(R) and not Hay.Contains('System.Types') and Hay.Contains('System.Classes;') and
    Hay.Contains('{ la de siempre }'), Dice([Copy(R, 1, 160), Hay]));
end;

initialization
  Apunta('uses_comentarios_129', 'adduses en una clausula con comentarios (1.29)', TUsesComentarios129);

end.
