# -*- coding: utf-8 -*-
"""El arnes del banco del renombrado (test_banco_del_rename_138.py): escribe el proyecto de un caso, lo compila con dcc
a pelo y lo ejecuta. El juez de un rename es el COMPILADOR y lo que el programa escribe, no un texto de la respuesta."""
import os, re, shutil, subprocess

# el dcc64 de la instalacion activa: lo pone la bateria (delphi_installs)
DCC = ''
DPROJ = '''<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">
    <PropertyGroup>
        <ProjectGuid>{%s}</ProjectGuid>
        <MainSource>%s</MainSource>
        <Base>True</Base>
        <Config Condition="'$(Config)'==''">Debug</Config>
        <TargetedPlatforms>3</TargetedPlatforms>
        <AppType>Console</AppType>
        <FrameworkType>%s</FrameworkType>
        <ProjectVersion>20.3</ProjectVersion>
        <Platform Condition="'$(Platform)'==''">Win64</Platform>
    </PropertyGroup>
    <PropertyGroup Condition="'$(Config)'=='Base' or '$(Base)'!=''">
        <Base>true</Base>
    </PropertyGroup>
    <PropertyGroup Condition="'$(Config)'=='Debug' or '$(Cfg_1)'!=''">
        <Cfg_1>true</Cfg_1>
        <CfgParent>Base</CfgParent>
        <Base>true</Base>
    </PropertyGroup>
    <PropertyGroup Condition="'$(Base)'!=''">
        <DCC_Namespace>System;Xml;Data;Datasnap;Web;Soap;Winapi;Vcl;$(DCC_Namespace)</DCC_Namespace>
        <DCC_UnitSearchPath>%s;$(DCC_UnitSearchPath)</DCC_UnitSearchPath>
        <DCC_Define>%s;$(DCC_Define)</DCC_Define>
    </PropertyGroup>
    <ItemGroup>
        <DelphiCompile Include="$(MainSource)">
            <MainSource>MainSource</MainSource>
        </DelphiCompile>
%s        <BuildConfiguration Include="Base">
            <Key>Base</Key>
        </BuildConfiguration>
        <BuildConfiguration Include="Debug">
            <Key>Cfg_1</Key>
            <CfgParent>Base</CfgParent>
        </BuildConfiguration>
    </ItemGroup>
    <ProjectExtensions>
        <Borland.Personality>Delphi.Personality.12</Borland.Personality>
        <Borland.ProjectType>%s</Borland.ProjectType>
        <BorlandProject>
            <Delphi.Personality>
                <Source>
                    <Source Name="MainSource">%s</Source>
                </Source>
            </Delphi.Personality>
            <Platforms>
                <Platform value="Win32">False</Platform>
                <Platform value="Win64">True</Platform>
            </Platforms>
        </BorlandProject>
        <ProjectFileVersion>12</ProjectFileVersion>
    </ProjectExtensions>
    <Import Project="$(BDS)\\Bin\\CodeGear.Delphi.Targets" Condition="Exists('$(BDS)\\Bin\\CodeGear.Delphi.Targets')"/>
</Project>
'''
GRUPO = '''<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">
    <PropertyGroup>
        <ProjectGuid>{B0000000-0000-0000-0000-%012d}</ProjectGuid>
    </PropertyGroup>
    <ItemGroup>
%s    </ItemGroup>
    <ProjectExtensions>
        <Borland.Personality>Default.Personality.12</Borland.Personality>
        <Borland.ProjectType/>
        <BorlandProject>
            <Default.Personality.12/>
        </BorlandProject>
    </ProjectExtensions>
    <Import Project="$(BDS)\\Bin\\CodeGear.Group.Targets" Condition="Exists('$(BDS)\\Bin\\CodeGear.Group.Targets')"/>
</Project>
'''
N = [0]

def esc(ruta, t):
    os.makedirs(os.path.dirname(ruta), exist_ok=True)
    with open(ruta, 'wb') as f:
        f.write(t.replace('\r\n', '\n').replace('\n', '\r\n').encode('utf-8-sig' if any(ord(c) > 127 for c in t) else 'ascii'))

def dproj(base, rel, busca, define='', main=None, fw='None', tipo='Application'):
    N[0] += 1
    dpr = os.path.join(base, *rel.split('/'))
    main = main or os.path.basename(dpr)
    refs = ''
    for m in re.finditer(r"\b([\w.]+)\s+in\s+'([^']+)'(?:\s*\{(\w+)\})?", open(dpr, encoding='utf-8-sig').read()):
        refs += '        <DCCReference Include="%s"%s\r\n' % (m.group(2), '>\r\n            <Form>%s</Form>\r\n        </DCCReference>' % m.group(3) if m.group(3) else '/>')
    esc(os.path.splitext(dpr)[0] + '.dproj', DPROJ % ('A0000000-0000-0000-0000-%012d' % N[0], main, fw, ';'.join(busca) or '.', define, refs, tipo, main))

def grupo(base, nombre, rels):
    """El project group NOMBRE en BASE con el .dproj de cada programa de RELS: el alcance de un rename (1.38)."""
    N[0] += 1
    esc(os.path.join(base, nombre), GRUPO % (N[0], ''.join(
        '        <Projects Include="%s">\n            <Dependencies/>\n        </Projects>\n' % (os.path.splitext(r)[0].replace('/', '\\') + '.dproj') for r in rels)))

def compila(base, rel, busca, define=''):
    dpr = os.path.join(base, *rel.split('/'))
    out = os.path.join(base, '_out', os.path.basename(dpr)[:-4])
    shutil.rmtree(out, ignore_errors=True)
    os.makedirs(out)
    d = os.path.dirname(dpr)
    U = [os.path.normpath(os.path.join(d, b)) for b in busca]
    a = [DCC, '-Q', '-B', '-NSSystem;Winapi;Vcl;Data;Xml', '-E' + out, '-N0' + out]
    if U:
        a += ['-U' + ';'.join(U), '-I' + ';'.join(U)]
    if define:
        a += ['-D' + define]
    p = subprocess.run(a + [os.path.basename(dpr)], cwd=d, capture_output=True, text=True, errors='replace', stdin=subprocess.DEVNULL, timeout=120)
    sal = p.stdout + p.stderr
    err = [l for l in sal.splitlines() if re.search(r'(Error|Fatal|error|fatal)[: ]', l)]
    avi = sorted(set(re.findall(r'\bW\d{4}\b', sal)))
    exe = os.path.join(out, os.path.basename(dpr)[:-4] + '.exe')
    if p.returncode != 0:
        return 'NO COMPILA: ' + ' | '.join(err)[:400], avi
    if not os.path.exists(exe):
        return 'compilado (sin exe)', avi
    try:
        q = subprocess.run([exe], cwd=out, capture_output=True, text=True, errors='replace', stdin=subprocess.DEVNULL, timeout=20)
        return (q.stdout.strip().replace('\n', ' / ') + (' [rc %d %s]' % (q.returncode, q.stderr.strip()[:200]) if q.returncode else '')), avi
    except Exception as e:
        return 'NO EJECUTA %s' % e, avi

def donde(base, rel, aguja, ident):
    f = os.path.join(base, *rel.split('/'))
    ls = open(f, encoding='utf-8-sig').read().split('\n')
    k = next(i for i, l in enumerate(ls) if aguja in l)
    return {'path': f, 'line': k, 'character': re.search(r'(?i)(?<!\w)' + re.escape(ident) + r'(?!\w)', ls[k][ls[k].index(aguja):]).start() + ls[k].index(aguja) + (1 if len(ident) > 1 else 0)}

def foto(base):
    return {os.path.join(a, f): open(os.path.join(a, f), 'rb').read() for a, ds, fs in os.walk(base) if '__delphi' not in a and '_out' not in a for f in fs}
