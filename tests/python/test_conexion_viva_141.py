# -*- coding: utf-8 -*-
r"""1.41: un form con una conexion abierta en diseno (Connected = True) o un conjunto de datos abierto (Active = True).

El segundo lector de la 1.41 (1-ene-2027): el ayudante del disenador corre sin red desde la 1.24, la conexion no se abria
nunca, la VCL y FireDAC se tragan ese fallo en diseno, y el escritor ya no da la linea. Quien tocaba otra cosa de ese
componente (mover su icono) se la quitaba al form, con "the form loads the same with or without them: nothing to undo"; el
programa dejaba de conectar sin que nada lo dijera. Y cada orden del disenador sobre ese form intentaba conectar hasta
agotar el plazo: 50 segundos. Ya no lo intenta, y lo que dice el fichero se queda.

    K1 mover una TFDConnection, un TFDQuery y una TADOConnection: Connected y Active, donde estaban
    K2 ...sin esperar a ninguna base: las tres ordenes en menos de 20 s
    K3 quitarla a proposito (Connected=False, Active=False) la quita; K4 y ponerla la pone, tambien en un lote y al insertar
    K5 tocar otro componente, o el form, no las toca
    K6 control: un TClientDataSet con sus datos dentro del form se sigue abriendo: Active = True lo escribe el escritor
    K7 flatten de un form heredado: la conexion abierta del ancestro, en el aplanado
    K8 en FMX, K1
    K9 control: un TClientDataSet CERRADO con un agregado activo (Active = True dentro de un item): cerrado sigue
    K10 control: Active=True de uno que no se puede abrir por otra causa (sin datos ni consulta): no se escribe
    K11 un modulo con 100 consultas cerradas: un set no tarda por ellas
    K12 un TADOQuery con su propia ConnectionString, abierto: se queda, y sin esperar
        (de la tercera lectura; K9 a K11, rojas contra la r4)
    K13 connected y active en minusculas, como los admite Pascal: cierran, abren una sola vez con su nombre, y se quedan
        (de la cuarta; roja contra la r5)

Rojo contra la 1.40.0: K1, K2, K4, K7, K8 y K12 (despacio: cada orden agota su plazo).

Uso:  python tests/python/test_conexion_viva_141.py [ruta\DelphiLspMcp.exe]
"""
import os, re, time
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('conexion_viva_141')
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
s = mc.Stdio(mc.copia_exe(os.path.join(BASE, 'srv'), con_render=True), mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='conexion_viva_141', t=300)
NL = '\r\n'
TRES = (('Con', 'TFDConnection', 'Connected'), ('Consulta', 'TFDQuery', 'Active'), ('Ado', 'TADOConnection', 'Connected'))


def disena(orden, **k):
    return s.call('delphi_designer', dict(k, command=orden, path=F))


def suyo(nombre):
    """El bloque de un componente del form, tal cual."""
    m = re.search(r'(?ms)^( *)object %s: .*?^\1end\r?$' % nombre, mc.lee(F))
    return m.group(0) if m else ''


def con_ellas(texto):
    """El form con la conexion, la consulta y la de ADO abiertas, contra un servidor que no existe."""
    for que, lineas in (('Con: TFDConnection', "    Params.Strings = (%s      'DriverID=MSSQL'%s      'Server=nohay.invalid')%s    Connected = True%s" % ((NL,) * 4)),
                        ('Consulta: TFDQuery', '    Active = True' + NL),
                        ('Ado: TADOConnection', "    Connected = True%s    ConnectionString = 'Provider=MSOLEDBSQL;Data Source=nohay.invalid'%s" % (NL, NL))):
        texto = texto.replace('  object %s%s' % (que, NL), '  object %s%s%s' % (que, NL, lineas))
    return texto


try:
    for fw in mc.espera_tablas(s.call):
        check('fixture: tabla del disenador %s lista' % fw[0], mc.tabla_lista(fw[1]), fw[1][:200])
    d = os.path.join(JAIL, 'app')
    s.call('delphi_create', {'kind': 'project-vcl', 'name': 'App', 'dir': d})
    F = os.path.join(d, 'UMain.dfm')
    r = disena('insert', items=[{'classname': c, 'component': n} for n, c, _p in TRES] + [{'classname': 'TTimer', 'component': 'Reloj'},
                                                                                            {'classname': 'TClientDataSet', 'component': 'Cds'}])
    disena('set', component='Consulta', prop='Connection', value='Con')
    cerradas = mc.lee(F)
    vivas = con_ellas(cerradas)
    mc.escribe_bytes(F, vivas.encode())
    check('fixture: las tres, abiertas en el fichero', vivas.count(' = True' + NL) == 3, r[:300])

    t0 = time.time()
    for n, _c, p in TRES:
        r = disena('set', component=n, prop='Left', value='99')
        check('K1 mover %s: su %s = True, donde estaba. ROJO contra 1.40.0' % (n, p), '    %s = True' % p in suyo(n)
              and 'Left = 99' in suyo(n) and '"loadRemoved"' not in r, r[:400])
    dt = time.time() - t0
    check('K2 ...las tres sin esperar a ninguna base (%.1f s). ROJO contra 1.40.0' % dt, dt < 20)
    check('K1 ...y cada una en su orden: detras de los Params y delante de Left',
          re.search(r"nohay\.invalid'\)\s+Connected = True\s+Left = 99", suyo('Con')), suyo('Con'))
    for n, _c, p in TRES[:2]:
        r = disena('set', component=n, prop=p, value='False')
        check('K3 %s.%s = False a proposito: la linea se va' % (n, p), p + ' =' not in suyo(n) and suyo(n), r[:400])

    mc.escribe_bytes(F, cerradas.encode())
    r = disena('set', component='Con', prop='Connected', value='True')
    check('K4 Con.Connected = True: escrita. ROJO contra 1.40.0', '    Connected = True' in suyo('Con'), r[:400])
    r = disena('set', items=[{'component': 'Con', 'props': 'Connected=True;LoginPrompt=False'}, {'component': 'Consulta', 'prop': 'Active', 'value': 'True'}])
    check('K4 ...y en un lote, las dos', 'Connected = True' in suyo('Con') and 'LoginPrompt = False' in suyo('Con') and 'Active = True' in suyo('Consulta'), r[:400])
    r = disena('insert', classname='TFDConnection', component='Otra', props='Connected=True')
    check('K4 ...y al insertarla', 'Connected = True' in suyo('Otra'), r[:400])

    mc.escribe_bytes(F, vivas.encode())
    bloques = [suyo(n) for n, _c, _p in TRES]
    r = disena('set', component='Reloj', prop='Interval', value='50') + disena('set', component='FormMain', prop='Width', value='800')
    check('K5 tocar otro componente, o el form, no las toca', bloques == [suyo(n) for n, _c, _p in TRES] and 'Interval = 50' in mc.lee(F), r[:400])

    disena('set', component='Cds', prop='FieldDefs', value="< item Name = 'Num' DataType = ftInteger end >")
    con_datos = mc.lee(F).replace('  object Cds: TClientDataSet' + NL, '  object Cds: TClientDataSet' + NL + '    Active = True' + NL)
    mc.escribe_bytes(F, con_datos.encode())
    r = disena('set', component='Cds', prop='Tag', value='4')
    check('K6 control: un TClientDataSet abierto lo sigue estando', 'Active = True' in suyo('Cds') and 'Tag = 4' in suyo('Cds'), r[:400])

    mc.escribe_bytes(F, cerradas.replace('  object Cds: TClientDataSet' + NL + '    Aggregates = <>', '  object Cds: TClientDataSet' + NL
                                         + NL.join(('    Aggregates = <', '      item', '        Active = True', "        AggregateName = 'Suma'",
                                                    '        Visible = False', '      end>'))).encode())
    r = disena('set', component='Cds', prop='Left', value='99')
    check('K9 control: un TClientDataSet cerrado con un agregado activo sigue cerrado', 'Left = 99' in suyo('Cds') and '        Active = True' in suyo('Cds')
          and NL + '    Active = True' not in suyo('Cds'), suyo('Cds') + r[:300])
    for n in ('Cds', 'Consulta'):
        mc.escribe_bytes(F, cerradas.replace('    Connection = Con' + NL, '').encode())
        r = disena('set', component=n, prop='Active', value='True')
        check('K10 control: %s.Active = True, y no hay que abrir: no se escribe' % n, 'Active = ' not in suyo(n) and suyo(n), r[:400])
    muchas = ''.join('  object Q%d: TFDQuery%s    Connection = Con%s    SQL.Strings = (%s      %s)%s    Left = %d%s    Top = 300%s  end%s' % (
        i, NL, NL, NL, (NL + '      ').join("'select campo%d from tabla'" % k for k in range(90)), NL, i * 4, NL, NL, NL) for i in range(100))
    tiempos = []
    for texto in (cerradas, cerradas[:cerradas.rindex('end')] + muchas + 'end' + NL):
        mc.escribe_bytes(F, texto.encode())
        disena('set', component='Reloj', prop='Interval', value='60')
        t0 = time.time()
        r = disena('set', component='Reloj', prop='Interval', value='70')
        tiempos.append(time.time() - t0)
    check('K11 con 100 consultas cerradas (%d lineas), un set: %.1f s' % (mc.lee(F).count(NL), tiempos[1]), 'Interval = 70' in mc.lee(F) and tiempos[1] < 6, r[:300])
    for n, p in (('Con', 'Connected'), ('Consulta', 'Active')):
        mc.escribe_bytes(F, vivas.encode())
        r = disena('set', component=n, prop=p.lower(), value='False')
        cierra = not re.search('(?i)^    %s =' % p, suyo(n), re.M)
        mc.escribe_bytes(F, cerradas.replace('  object Con: TFDConnection' + NL, "  object Con: TFDConnection%s    Params.Strings = (%s      'DriverID=MSSQL')%s" % (NL, NL, NL)).encode())
        disena('set', component=n, prop=p.lower(), value='True')
        disena('set', component=n, prop='Left', value='99')
        check('K13 %s.%s en minusculas: False la quita, y True la pone una vez, con su nombre, y se queda' % (n, p), cierra
              and re.findall('(?im)^    %s = .*?$' % p, suyo(n).replace(NL, '\n')) == ['    %s = True' % p] and 'Left = 99' in suyo(n), r[:300] + suyo(n))
    mc.escribe_bytes(F, cerradas.encode())
    disena('insert', classname='TADOQuery', component='Suelta')
    mc.escribe_bytes(F, mc.lee(F).replace('  object Suelta: TADOQuery' + NL, '  object Suelta: TADOQuery' + NL + '    Active = True' + NL
                                          + "    ConnectionString = 'Provider=SQLOLEDB.1;Data Source=10.255.255.1'" + NL).replace('    Parameters = <>', "    Parameters = <>" + NL + "    SQL.Strings = (" + NL + "      'select 1')").encode())
    t0 = time.time()
    r = disena('set', component='Suelta', prop='Left', value='99')
    dt = time.time() - t0
    check('K12 un TADOQuery con su propia conexion, abierto: se queda, y sin esperar (%.1f s). ROJO contra 1.40.0' % dt,
          '    Active = True' in suyo('Suelta') and 'Left = 99' in suyo('Suelta') and dt < 10, suyo('Suelta') + r[:300])

    # K7: la conexion la pone el ancestro
    mc.escribe_bytes(F, vivas.encode())
    r = s.call('delphi_create', {'kind': 'form-vcl', 'name': 'UHija', 'project': os.path.join(d, 'App.dproj'), 'ancestor': 'TFormMain'})
    F = os.path.join(d, 'UHija.dfm')
    r = disena('flatten')
    check('K7 flatten de un form heredado: las del ancestro, abiertas. ROJO contra 1.40.0', all('    %s = True' % p in suyo(n) for n, _c, p in TRES), r[:400])

    d = os.path.join(JAIL, 'fmx')
    s.call('delphi_create', {'kind': 'project-fmx', 'name': 'App', 'dir': d})
    F = os.path.join(d, 'UMain.fmx')
    disena('insert', items=[{'classname': c, 'component': n} for n, c, _p in TRES[:2]])
    disena('set', component='Consulta', prop='Connection', value='Con')
    mc.escribe_bytes(F, con_ellas(mc.lee(F)).encode())
    for n, _c, p in TRES[:2]:
        r = disena('set', component=n, prop='Left', value='99')
        check('K8 en FMX, mover %s: su %s = True, donde estaba. ROJO contra 1.40.0' % (n, p), '    %s = True' % p in suyo(n) and 'Left = 99' in suyo(n), r[:400])
finally:
    s.cierra()

mc.borra(BASE)
mc.fin('conexion viva 1.41')
