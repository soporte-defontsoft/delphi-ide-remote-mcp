"""1.38: quien escribe un fichero que el IDE tiene con cambios SIN GUARDAR lo sabe (SYS-050, R10).

La senal es del IDE. Medido con David en el 13.1 el 23-dic-2026: con un cambio sin guardar en UMain.pas, unos diez
minutos despues de abrir el IDE dejo junto a la unit __recovery\\UMain.pas (con el cambio), __recovery\\UMain.dfm y
__recovery\\__recovery.ini; al guardar todo, en el mismo segundo, los tres se fueron y la carpeta vacia se quedo. Aqui se
planta eso mismo. Sin copia no se dice nada: el cambio puede tener menos minutos. Y una copia HUERFANA, la de un IDE que
se cayo, tampoco (David, ese dia): cuenta si hay un IDE en marcha que ya lo estaba cuando se hizo. El de aqui es un ping.exe
copiado como bds.exe, sin ventana, que se acaba solo; si el de verdad esta abierto en la maquina, nada cambia.

  I1 una edicion de una unit asi se HACE y lleva la nota con su nombre (ROJO: la 1.37 no decia nada)
  I2 ...y la de su form, que el IDE guarda con ella: en un JSON va en su campo unsavedInIde y sigue siendo JSON (ROJO)
  I3 otra unit de la carpeta, que el IDE no tiene a medias: sin nota
  I4 un changeset de las dos: nombra solo la que lo esta (ROJO)
  I5 una edicion que se niega: sin nota (no dejo nada en el disco)
  I6 una lectura: sin nota
  I7 tras guardar (la carpeta, vacia): sin nota
  I8 un __recovery que es un enlace a una carpeta de fuera de la jaula: sin nota, no se mira
  I10 la copia de antes de que arrancara ningun IDE en marcha, huerfana: sin nota, aunque sea mas nueva que el fichero
  I11 un rename que escribe la unit a medias, falla en otra y lo deshace todo: sin nota, que nada quedo en el disco (ROJO en
     la r3: "What this call wrote is on disk"; la respuesta es un JSON con su "error", y solo se miraba la prosa)
  I12 delphi_upload encima de una unit asi: tambien lo dice (ROJO en la r3)
  I9 un borrado: sin nota (lo borrado esta en la papelera), y la copia del IDE sigue donde estaba

Uso:  python tests/python/test_sin_guardar_en_el_ide_138.py [ruta-a-DelphiLspMcp.exe]
"""
import base64
import os
import shutil
import subprocess
import time
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('sin_guardar_en_el_ide_138')
J = os.path.join(BASE, 'jail')
FUERA = os.path.join(BASE, 'fuera')
for d in (J, FUERA):
    os.makedirs(d)
s = mc.Stdio(mc.copia_exe(os.path.join(BASE, 'srv')), mc.entorno({'DELPHI_MCP_ROOTS': J}), nombre='sin-guardar-138', t=120)
IDE = os.path.join(BASE, 'bds.exe')
shutil.copyfile(os.path.join(os.environ['SystemRoot'], 'System32', 'PING.EXE'), IDE)
ide = subprocess.Popen([IDE, '-n', '240', '127.0.0.1'], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                       stderr=subprocess.DEVNULL, creationflags=subprocess.CREATE_NO_WINDOW)
time.sleep(1.5)
NOTA = 'SN_SIN_GUARDAR_EN_EL_IDE_FMT'
UNIT = 'unit %s;\r\n\r\ninterface\r\n\r\nconst\r\n  UNO = 1;\r\n\r\nimplementation\r\n\r\nend.\r\n'
FORM = ('unit UMain;\r\n\r\ninterface\r\n\r\nuses\r\n  System.Classes, Vcl.Controls, Vcl.Forms;\r\n\r\ntype\r\n'
        '  TFormMain = class(TForm)\r\n  end;\r\n\r\nvar\r\n  FormMain: TFormMain;\r\n\r\nconst\r\n  UNO = 1;\r\n\r\n'
        'implementation\r\n\r\n{$R *.dfm}\r\n\r\nend.\r\n')
DFM = "object FormMain: TFormMain\r\n  Left = 0\r\n  Top = 0\r\n  Caption = 'FormMain'\r\n  ClientHeight = 420\r\n  ClientWidth = 620\r\nend\r\n"


def en(*p):
    return os.path.join(J, *p)


def planta(nombre, texto):
    mc.escribe_bytes(en(nombre), texto.encode('ascii'))


def a_medias():
    """Lo que deja el IDE con UMain sin guardar: la copia de la unit, la de su form y el indice."""
    os.makedirs(en('__recovery'), exist_ok=True)
    mc.escribe_bytes(en('__recovery', 'UMain.pas'), FORM.replace('\r\nend.', '\r\n// a medias\r\n\r\nend.').encode('ascii'))
    mc.escribe_bytes(en('__recovery', 'UMain.dfm'), DFM.encode('ascii'))
    mc.escribe_bytes(en('__recovery', '__recovery.ini'), ('[UMain.pas]\r\nSaveTime=23/12/2026 18:31:37\r\nFileCount=2\r\nFile0=%s\r\nFile1=%s\r\n'
                                                          % (en('UMain.pas'), en('UMain.dfm'))).encode('ascii'))


def guardado():
    """Lo que queda al guardar: la carpeta, vacia."""
    for n in os.listdir(en('__recovery')):
        os.remove(en('__recovery', n))


def cambia(nombre, de, a):
    return s.call('delphi_edit', {'path': en(nombre), 'old': '  UNO = %s;' % de, 'new': '  UNO = %s;' % a})


def nombra(r):
    """Lo que nombra la nota, de su frase; '' si no hay nota."""
    ini, _, resto = r.partition('[SYS-050]')
    return resto.split(': a person')[0] if resto else ''


try:
    check('fixture: el IDE de mentira esta en marcha', ide.poll() is None)
    planta('UMain.pas', FORM)
    planta('UMain.dfm', DFM)
    planta('UOtra.pas', UNIT % 'UOtra')
    a_medias()

    r = cambia('UMain.pas', 1, 2)
    check('I1 la edicion se hace', not mc.fallo(r) and 'UNO = 2;' in mc.lee(en('UMain.pas')), r[:300])
    check('I1 ...y dice que el IDE la tiene sin guardar (ROJO: nada)', mc.es(r, NOTA) and 'UMain.pas' in nombra(r), r[-500:])
    check('I1 ...y de cuando es su copia', time.strftime('(its copy of %Y-%m-%d ') in nombra(r), nombra(r))
    check('I1 ...con su ruta como la ve el agente', nombra(r) and not mc.fuga_de_letra(nombra(r)), nombra(r))

    r = s.call('delphi_designer', {'command': 'set', 'path': en('UMain.dfm'), 'component': 'FormMain', 'prop': 'Caption', 'value': 'Otro'}, t=120)
    j = mc.como_json(r) or {}
    check('I2 el form, que el IDE guarda con ella: se escribe', not mc.fallo(r) and "'Otro'" in mc.lee(en('UMain.dfm')), r[:300])
    check('I2 ...y la nota va en su campo de un JSON que sigue siendolo (ROJO)',
          mc.es(str(j.get('unsavedInIde')), NOTA) and 'UMain.dfm' in nombra(str(j.get('unsavedInIde'))), r[-500:])

    r = cambia('UOtra.pas', 1, 2)
    check('I3 otra unit de la carpeta: sin nota', not mc.fallo(r) and 'UNO = 2;' in mc.lee(en('UOtra.pas')) and mc.no_es(r, NOTA), r[-400:])

    ident = mc.id_changeset(s.call('delphi_changeset', {'command': 'begin'}))
    s.call('delphi_changeset', {'command': 'stage', 'id': ident, 'ops': [
        {'kind': 'edit', 'path': en(n), 'old': '  UNO = 2;', 'new': '  UNO = 3;'} for n in ('UMain.pas', 'UOtra.pas')]})
    s.call('delphi_changeset', {'command': 'preview', 'id': ident})
    r = s.call('delphi_changeset', {'command': 'commit', 'id': ident})
    check('I4 un changeset de las dos: hecho', not mc.fallo(r) and all('UNO = 3;' in mc.lee(en(n)) for n in ('UMain.pas', 'UOtra.pas')), r[:300])
    check('I4 ...y nombra solo la que esta a medias (ROJO)', 'UMain.pas' in nombra(r) and 'UOtra.pas' not in nombra(r), r[-500:])

    r = cambia('UMain.pas', 77, 78)
    check('I5 una edicion que se niega: sin nota', mc.abre(r, 'SR_ANCLA_NO_ESTA_FMT') and mc.no_es(r, NOTA), r[-300:])
    r = s.call('delphi_read', {'path': en('UMain.pas')})
    check('I6 una lectura: sin nota', 'UNO = 3;' in r and mc.no_es(r, NOTA), r[-300:])

    guardado()
    r = cambia('UMain.pas', 3, 4)
    check('I7 tras guardar en el IDE (la carpeta, vacia): sin nota', not mc.fallo(r) and os.path.isdir(en('__recovery'))
          and mc.no_es(r, NOTA), r[-300:])

    os.rmdir(en('__recovery'))
    mc.escribe_bytes(os.path.join(FUERA, 'UMain.pas'), b'// de fuera\r\n')
    mc.junction(en('__recovery'), FUERA)
    check('fixture: el enlace llega a la de fuera', os.path.isfile(en('__recovery', 'UMain.pas')))
    r = cambia('UMain.pas', 4, 5)
    check('I8 un __recovery que es un enlace a fuera de la jaula: sin nota, no se mira',
          not mc.fallo(r) and 'UNO = 5;' in mc.lee(en('UMain.pas')) and mc.no_es(r, NOTA), r[-300:])
    os.rmdir(en('__recovery'))
    check('I8 ...y lo de fuera sigue igual', mc.bytes_de(os.path.join(FUERA, 'UMain.pas')) == b'// de fuera\r\n')

    # la huerfana: mas nueva que su fichero (como la de verdad), y de antes que todo IDE en marcha
    a_medias()
    os.utime(en('UMain.pas'), (1577872800, 1577872800))
    os.utime(en('__recovery', 'UMain.pas'), (1577873400, 1577873400))
    r = cambia('UMain.pas', 5, 6)
    check('I10 una copia huerfana, de antes de que arrancara el IDE: la edicion se hace, sin nota',
          not mc.fallo(r) and 'UNO = 6;' in mc.lee(en('UMain.pas')) and mc.no_es(r, NOTA), r[-400:])
    a_medias()
    r = cambia('UMain.pas', 6, 7)
    check('I10 ...y la del IDE en marcha vuelve a decirse, aunque el fichero que escribio el agente sea mas nuevo (ROJO)',
          'UMain.pas' in nombra(r), r[-400:])
    # ---- I11, I12
    s.call('delphi_create', {'kind': 'project-console', 'name': 'Ap', 'dir': en('Ap')}, t=180)
    mc.escribe_bytes(en('Ap', 'UUno.pas'), b'unit UUno;\r\ninterface\r\nconst\r\n  TRES = 3;\r\nimplementation\r\nend.\r\n')
    mc.escribe_bytes(en('Ap', 'UZeta.pas'), b'unit UZeta;\r\ninterface\r\nuses UUno;\r\nconst\r\n  SEIS = TRES * 2;\r\nimplementation\r\nend.\r\n')
    mc.escribe_bytes(en('Ap', 'Ap.dpr'), b"program Ap;\r\n{$APPTYPE CONSOLE}\r\nuses\r\n  UUno in 'UUno.pas',\r\n  UZeta in 'UZeta.pas';\r\nbegin\r\n  Writeln(SEIS);\r\nend.\r\n")
    os.makedirs(en('Ap', '__recovery'))
    mc.escribe_bytes(en('Ap', '__recovery', 'UUno.pas'), b'unit UUno; // a medias\r\n')
    cambio = {'path': en('Ap', 'UUno.pas'), 'line': 3, 'character': 2, 'newname': 'CUATRO', 'mode': 'apply'}
    with mc.bloqueado(en('Ap', 'UZeta.pas'), lectura=True):
        r = s.call('delphi_rename_symbol', cambio, t=300)
    j = mc.como_json(r) or {}
    check('I11 fixture: el rename falla al escribir la otra y lo devuelve todo', j.get('applied') is False and mc.es(r, 'SR_RENAME_APPLY_FAILED_FMT')
          and 'TRES = 3' in mc.lee(en('Ap', 'UUno.pas')) and 'TRES * 2' in mc.lee(en('Ap', 'UZeta.pas')), r[:900])
    check('I11 ...y no dice que lo suyo este en el disco (ROJO en la r3)', 'unsavedInIde' not in j and mc.no_es(r, NOTA), r[-500:])
    r = s.call('delphi_rename_symbol', cambio, t=300)
    check('I11 ...y cuando si se aplica, lo dice, y solo de la que esta a medias', 'CUATRO = 3' in mc.lee(en('Ap', 'UUno.pas')) and
          'UUno.pas' in nombra(r) and 'UZeta.pas' not in nombra(r), r[-500:])
    r = s.call('delphi_upload', {'path': en('Ap', 'UUno.pas'), 'chunkbase64': base64.b64encode(b'unit UUno;\r\ninterface\r\nimplementation\r\nend.\r\n').decode()}, t=60)
    check('I12 una subida encima: hecha, y lo dice (ROJO en la r3)', not mc.fallo(r) and 'CUATRO' not in mc.lee(en('Ap', 'UUno.pas'))
          and 'UUno.pas' in nombra(r), r[-600:])

    a_medias()
    r = s.call('delphi_delete', {'path': en('UMain.pas')})
    check('I9 un borrado: hecho, a la papelera, y sin nota', not mc.fallo(r) and not os.path.exists(en('UMain.pas')) and mc.no_es(r, NOTA), r[-500:])
    check('I9 ...y la copia del IDE no se toca', os.path.isfile(en('__recovery', 'UMain.pas')))
finally:
    s.cierra()
    ide.kill() # el nuestro, por su handle
    ide.wait(10)

mc.borra(BASE)
mc.fin('un fichero que el IDE tiene sin guardar (1.38)')
