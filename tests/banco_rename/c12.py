from c1 import prog, uni
import ctypes, os
CASOS = []
def caso(n, f, en, nuevo, **k):
    CASOS.append(dict(n=n, f=f, en=en, nuevo=nuevo, **k))
MOT = uni('UMotor', 'procedure Lanza(O: TObject);', "procedure Lanza(O: TObject);\nvar\n  M: TMethod;\nbegin\n  M.Code := O.MethodAddress('AlIniciar');\n  M.Data := O;\n  if M.Code = nil then\n    Writeln('nadie')\n  else\n    TProcedure(M.Code);\n  if M.Code <> nil then\n    Writeln('lanzado');\nend;\n").replace('    TProcedure(M.Code);\n', "    Write('');\n")
APP = uni('UApp', 'type\n  {$M+}\n  TMia = class\n  published\n    procedure AlIniciar;\n  end;', "procedure TMia.AlIniciar;\nbegin\n  Writeln('hola');\nend;\n")
caso('cadena_en_libreria', {'App/P.dpr': prog("UMotor, UApp in 'UApp.pas'", '  Lanza(TMia.Create);'), 'App/UApp.pas': APP, 'Lib/UMotor.pas': MOT},
  ('App/UApp.pas', 'procedure AlIniciar', 'AlIniciar'), 'AlArrancar', busca=['..\\Lib'], ver=1)
caso('cadena_misma_carpeta', {'App/P.dpr': prog("UMotor in 'UMotor.pas', UApp in 'UApp.pas'", '  Lanza(TMia.Create);'), 'App/UApp.pas': APP, 'App/UMotor.pas': MOT},
  ('App/UApp.pas', 'procedure AlIniciar', 'AlIniciar'), 'AlArrancar')
def mira(s, base, j, r):
    import ctypes.wintypes as w
    k = ctypes.WinDLL('kernel32', use_last_error=True); k.LoadLibraryW.restype = w.HMODULE; k.GetProcAddress.argtypes = [w.HMODULE, ctypes.c_char_p]; k.GetProcAddress.restype = ctypes.c_void_p; k.FreeLibrary.argtypes=[w.HMODULE]
    h = k.LoadLibraryW(os.path.join(base, '_out', 'P', 'P.dll'))
    print('   DLL: exporta Suma =', bool(k.GetProcAddress(h, b'Suma')), ', Total =', bool(k.GetProcAddress(h, b'Total'))); k.FreeLibrary(h)
    print('   warnings:', j.get('warnings'))
caso('exports_dll', {'App/P.dpr': "library P;\nuses UD in 'UD.pas';\nexports Suma;\nbegin\nend.\n", 'App/UD.pas': uni('UD', 'function Suma(A, B: Integer): Integer; stdcall;', 'function Suma(A, B: Integer): Integer; stdcall;\nbegin\n  Result := A + B;\nend;\n')},
  ('App/UD.pas', 'function Suma', 'Suma'), 'Total', luego=mira)
# implements por delegacion, interfaz desde el uso
caso('implements_deleg', {'App/P.dpr': prog("UFoo in 'UFoo.pas', UImpl", '  var F: IFoo := TImpl.Create;\n  F.Pinta;'),
  'App/UFoo.pas': uni('UFoo', 'type\n  IFoo = interface\n    procedure Pinta;\n  end;', ''),
  'Lib/UInner.pas': uni('UInner', 'type\n  TInner = class\n    procedure Pinta;\n  end;', 'procedure TInner.Pinta;\nbegin\n  Writeln(1);\nend;\n'),
  'Lib/UImpl.pas': uni('UImpl', 'type\n  TImpl = class(TInterfacedObject, IFoo)\n    FIn: TInner;\n    constructor Create;\n    property Dentro: TInner read FIn implements IFoo;\n  end;', 'constructor TImpl.Create;\nbegin\n  FIn := TInner.Create;\nend;\n', 'UFoo, UInner')},
  ('App/P.dpr', 'F.Pinta', 'Pinta'), 'Dibuja', busca=['..\\Lib', '.'], ver=1)
