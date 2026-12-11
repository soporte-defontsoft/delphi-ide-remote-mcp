# -*- coding: utf-8 -*-
"""P2 de los revisores de la 1.33: una unidad que el uses lleva SOLO dentro de un condicional no esta puesta.

Medido el 10-dic-2026 en el sandbox, contra produccion: un form VCL con
`Vcl.Dialogs {$IFDEF DEBUG}, Data.DB{$ENDIF};` en el uses de la interfaz; `insert` de un TDataSource no anadio
nada ni dijo nada (el lector de la unidad junta las ramas: Data.DB "estaba"), y el proyecto compilo en Debug y en
Release fallo con E2003 'TDataSource'. La casa (UsesConUnidades / LocateEntry) tenia la misma ceguera: adduses
decia "ya esta". Ahora UnidadSoloEnCondicional (Lsp.ProjectUnits, por EL lector de directivas) lo ve: USES-027,
nada escrito; el insert lo anota.

  U1 insert de TDataSource con Data.DB solo bajo {$IFDEF DEBUG}: la respuesta trae USES-027 (ROJO contra el build
     de las 14:12: callaba)
  U2 delphi_edit adduses Data.DB en ese .pas: USES-027 y el fichero sin tocar (ROJO: "ya estaba")
  U3 control: adduses de una unidad que esta SIN condicional (System.Classes): ya estaba, como siempre
  U4 control: una unidad DETRAS del {$ENDIF} ({$IFDEF X} Vcl.ExtCtrls, {$ENDIF} Vcl.StdCtrls): no es condicional
  U5 adduses SIN section (la implementacion) de la unidad que la INTERFAZ lleva solo en el condicional: USES-027
     nombrando la interfaz (medido el 11-dic-2026 recorriendo el dirigido: decia USES-009 "ya esta en la interfaz",
     y en Release no esta; ROJO contra el build del 10-dic 22:54)
  U6 control: a la implementacion, una que la interfaz lleva sin condicional: USES-009 como siempre
  U7 control: a la interfaz, una que la IMPLEMENTACION lleva en un condicional: USES-009 (quitarla de alli) como
     siempre - la implementacion nunca sirve a la interfaz

Uso:  python tests/test_uses_condicional_133.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('uses_condicional_133')
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), con_render=True)
RAIZ = os.path.join(BASE, 'raiz')
os.makedirs(RAIZ)
srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': RAIZ}), nombre='uses-condicional', t=300)
call = srv.call

try:
    d = os.path.join(RAIZ, 'P')
    r = call('delphi_create', {'kind': 'project-vcl', 'name': 'PCond', 'dir': d}, 300)
    check('preparacion: proyecto VCL', not mc.fallo(r), r[:200])
    pas, dfm = os.path.join(d, 'UMain.pas'), os.path.join(d, 'UMain.dfm')
    t = open(pas, 'rb').read()
    cond = t.replace(b'Vcl.Dialogs;', b'Vcl.Dialogs {$IFDEF DEBUG}, Data.DB{$ENDIF};', 1)
    check('preparacion: Data.DB solo bajo {$IFDEF DEBUG} en el uses de la interfaz', cond != t, t[:300])
    open(pas, 'wb').write(cond)

    r = call('delphi_designer', {'command': 'insert', 'path': dfm, 'classname': 'TDataSource',
                                 'component': 'DataSource1'}, 300)
    check('U1 insert de TDataSource con Data.DB solo en DEBUG: la respuesta lo dice (USES-027; ROJO contra el build '
          'de las 14:12)', mc.es(r, 'SR_USES_EN_CONDICIONAL_FMT') and 'Data.DB' in r, r[:600])

    antes = open(pas, 'rb').read()
    r = call('delphi_edit', {'path': pas, 'adduses': 'Data.DB', 'section': 'interface'})
    check('U2 adduses Data.DB: USES-027 y el fichero sin tocar (ROJO: decia que ya estaba)',
          mc.rechazado(r) and mc.es(r, 'SR_USES_EN_CONDICIONAL_FMT') and open(pas, 'rb').read() == antes, r[:400])

    r = call('delphi_edit', {'path': pas, 'adduses': 'System.Classes', 'section': 'interface'})
    check('U3 control: una unidad SIN condicional (System.Classes) ya estaba, como siempre',
          not mc.rechazado(r) and not mc.es(r, 'SR_USES_EN_CONDICIONAL_FMT') and open(pas, 'rb').read() == antes,
          r[:400])

    r = call('delphi_edit', {'path': pas, 'adduses': 'Data.DB'})
    check('U5 adduses Data.DB SIN section (la implementacion) con Data.DB solo en DEBUG en la interfaz: USES-027 '
          'nombrando la interfaz, y el fichero sin tocar (ROJO contra el build del 10-dic 22:54: USES-009 "ya esta '
          'en la interfaz")',
          mc.rechazado(r) and mc.es(r, 'SR_USES_EN_CONDICIONAL_FMT') and 'interface uses' in r
          and open(pas, 'rb').read() == antes, r[:400])

    r = call('delphi_edit', {'path': pas, 'adduses': 'System.Classes'})
    check('U6 control: a la implementacion una unidad que la interfaz lleva SIN condicional: USES-009, como siempre',
          mc.es(r, 'SN_ADDUSES_PRESENT_OTHER_FMT') and not mc.es(r, 'SR_USES_EN_CONDICIONAL_FMT')
          and open(pas, 'rb').read() == antes, r[:400])

    t = open(pas, 'rb').read()
    impl = t.replace(b'implementation\r\n', b'implementation\r\n\r\nuses System.StrUtils {$IFDEF DEBUG}, System.Math{$ENDIF};\r\n', 1)
    check('preparacion U7: System.Math solo bajo {$IFDEF DEBUG} en el uses de la implementacion', impl != t, t[-200:])
    open(pas, 'wb').write(impl)
    r = call('delphi_edit', {'path': pas, 'adduses': 'System.Math', 'section': 'interface'})
    check('U7 control: a la interfaz una unidad que la implementacion lleva en un condicional: USES-009 (quitarla '
          'de alli), como siempre - la implementacion nunca sirve a la interfaz',
          mc.es(r, 'SN_ADDUSES_PRESENT_OTHER_FMT') and not mc.es(r, 'SR_USES_EN_CONDICIONAL_FMT')
          and open(pas, 'rb').read() == impl, r[:400])

    t = open(pas, 'rb').read()
    otro = t.replace(b'Vcl.Graphics,', b'{$IFDEF X} Vcl.ExtCtrls, {$ENDIF} Vcl.Graphics,', 1)
    check('preparacion U4: una unidad detras de un {$ENDIF}', otro != t, t[:300])
    open(pas, 'wb').write(otro)
    r = call('delphi_edit', {'path': pas, 'adduses': 'Vcl.Graphics', 'section': 'interface'})
    check('U4 control: la unidad detras del {$ENDIF} no es condicional: ya estaba',
          not mc.rechazado(r) and not mc.es(r, 'SR_USES_EN_CONDICIONAL_FMT') and open(pas, 'rb').read() == otro,
          r[:400])
finally:
    srv.cierra()

mc.borra(BASE)
mc.fin('una unidad solo dentro de un condicional del uses no esta puesta (P2, 1.33)')
