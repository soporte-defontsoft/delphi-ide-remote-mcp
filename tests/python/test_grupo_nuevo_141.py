# -*- coding: utf-8 -*-
r"""1.41 (C4): un grupo de proyectos nace con delphi_create kind=project-group.

Ninguna tool lo hacia: dos clientes de prueba tardaron seis llamadas en tener uno, escribiendolo a mano. El juez, un grupo
que escribio el IDE (un ejemplo de RAD Studio con dos proyectos): con los mismos, el nuestro es igual salvo el GUID.

  G1 add-project sobre un grupo que no esta: dice como nace uno, y no crea nada
  G2 project-group: CREATE-043, vacio; con la extension puesta, el mismo nombre, y no se sobrescribe
  G3 con dos proyectos, igual que el del IDE
  G4 sin ninguno otra vez, y otra vez con ellos: igual que el del IDE
  G5 negativas, sin crear nada: una carpeta relativa, un nombre que no es de fichero, fuera de las raices, content
  G6 uno sin proyectos escrito a mano, con el ItemGroup vacio detras de otra etiqueta: el que entra, dentro, y el XML entero

Uso:  python tests/python/test_grupo_nuevo_141.py [exe]
"""
import os
import re
import xml.etree.ElementTree as ET
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('grupo_nuevo_141')
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'))
s = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='grupo-nuevo-141', t=120)
GRUPO = os.path.join(JAIL, 'Todo-junto.groupproj')
DEL_IDE = r"""<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">
    <PropertyGroup>
        <ProjectGuid>{GUID}</ProjectGuid>
    </PropertyGroup>
    <ItemGroup>
        <Projects Include="Uno\Uno.dproj">
            <Dependencies/>
        </Projects>
        <Projects Include="Dos\Dos.dproj">
            <Dependencies/>
        </Projects>
    </ItemGroup>
    <ProjectExtensions>
        <Borland.Personality>Default.Personality.12</Borland.Personality>
        <Borland.ProjectType/>
        <BorlandProject>
            <Default.Personality/>
        </BorlandProject>
    </ProjectExtensions>
    <Target Name="Uno">
        <MSBuild Projects="Uno\Uno.dproj"/>
    </Target>
    <Target Name="Uno:Clean">
        <MSBuild Projects="Uno\Uno.dproj" Targets="Clean"/>
    </Target>
    <Target Name="Uno:Make">
        <MSBuild Projects="Uno\Uno.dproj" Targets="Make"/>
    </Target>
    <Target Name="Dos">
        <MSBuild Projects="Dos\Dos.dproj"/>
    </Target>
    <Target Name="Dos:Clean">
        <MSBuild Projects="Dos\Dos.dproj" Targets="Clean"/>
    </Target>
    <Target Name="Dos:Make">
        <MSBuild Projects="Dos\Dos.dproj" Targets="Make"/>
    </Target>
    <Target Name="Build">
        <CallTarget Targets="Uno;Dos"/>
    </Target>
    <Target Name="Clean">
        <CallTarget Targets="Uno:Clean;Dos:Clean"/>
    </Target>
    <Target Name="Make">
        <CallTarget Targets="Uno:Make;Dos:Make"/>
    </Target>
    <Import Project="$(BDS)\Bin\CodeGear.Group.Targets" Condition="Exists('$(BDS)\Bin\CodeGear.Group.Targets')"/>
</Project>
"""


def cfg(command, **k):
    return s.call('delphi_config', dict(k, command=command, project=GRUPO))


def crea(**k):
    return s.call('delphi_create', dict(k, kind='project-group'))


def como_el_del_ide():
    t = open(GRUPO, 'rb').read().decode('utf-8-sig')
    return re.sub(r'<ProjectGuid>\{[0-9A-F-]{36}\}', '<ProjectGuid>{GUID}', t) == DEL_IDE.replace('\n', '\r\n')


def mete_los_dos():
    return [cfg('add-project', path='%s\\%s.dproj' % (n, n)) for n in ('Uno', 'Dos')]


try:
    for n in ('Uno', 'Dos'):
        r = s.call('delphi_create', {'kind': 'project-console', 'name': n, 'dir': os.path.join(JAIL, n)})
        check('fixture: el proyecto %s nace' % n, not mc.fallo(r), r[:300])
    r = cfg('add-project', path='Uno\\Uno.dproj')
    check('G1 add-project sobre un grupo que no esta: CFG-094 con como nace uno, y no crea nada',
          mc.abre(r, 'SR_CFG_NO_EXISTE_PROYECTO_FMT') and 'delphi_create kind=project-group' in r and not os.path.exists(GRUPO), r[:500])
    r = crea(name='Todo-junto', dir=JAIL)
    v = mc.como_json(cfg('view')) or {}
    check('G2 project-group: CREATE-043, y un grupo vacio', mc.abre(r, 'SK_CREATE_GRUPO_FMT') and os.path.isfile(GRUPO) and
          v.get('projects') == [], (r[:300], v))
    antes = open(GRUPO, 'rb').read()
    r = crea(name='Todo-junto.groupproj', dir=JAIL)
    check('G2 ...otra vez, con la extension puesta: CREATE-027, y el que habia sigue',
          mc.abre(r, 'SR_CREATE_YA_EXISTE_SOBREESCRIBE_FMT') and open(GRUPO, 'rb').read() == antes, r[:300])
    r = mete_los_dos()
    check('G3 con dos proyectos, igual que el que escribe el IDE', not any(mc.fallo(x) for x in r) and como_el_del_ide(), [x[:200] for x in r])
    r = [cfg('remove-project', path='%s\\%s.dproj' % (n, n)) for n in ('Uno', 'Dos')]
    v = mc.como_json(cfg('view')) or {}
    r += mete_los_dos()
    check('G4 sin ninguno otra vez, y otra vez con ellos: igual que el del IDE',
          not any(mc.fallo(x) for x in r) and v.get('projects') == [] and como_el_del_ide(), ([x[:200] for x in r], v))
    habia = sorted(os.listdir(JAIL))
    r = [crea(name='Otro', dir='sub'), crea(name='a\\b', dir=JAIL), crea(name='Otro', dir=BASE), crea(name='Otro', dir=JAIL, content='x')]
    check('G5 negativas: carpeta relativa, un nombre que no es de fichero, fuera de las raices y content: cada una la suya, y nada creado',
          mc.abre(r[0], 'SR_CREATE_SUELTO_DIR') and mc.abre(r[1], 'SR_CREATE_SUELTO_NOMBRE_FMT') and mc.abre(r[2], 'SR_JAIL_FMT') and
          mc.abre(r[3], 'SR_CREATE_NO_VA_CON_KIND_FMT') and sorted(os.listdir(JAIL)) == habia and
          not os.path.exists(os.path.join(BASE, 'Otro.groupproj')), [x[:200] for x in r])
    open(GRUPO, 'wb').write(antes.replace(b'    </PropertyGroup>\r\n', b'    </PropertyGroup><ItemGroup/>\r\n', 1))
    r = cfg('add-project', path='Uno\\Uno.dproj')
    x = ET.parse(GRUPO).getroot()
    check('G6 un ItemGroup vacio detras de otra etiqueta: el proyecto entra y el fichero sigue siendo XML',
          not mc.fallo(r) and b'<ItemGroup/>' in open(GRUPO, 'rb').read() and
          [p.get('Include') for p in x.iter('{http://schemas.microsoft.com/developer/msbuild/2003}Projects')] == ['Uno\\Uno.dproj'], r[:300])
finally:
    s.cierra()
mc.fin('grupo nuevo 1.41')
