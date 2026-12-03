#!/usr/bin/env python3
"""Package an existing native Flutter bundle. No SDK installation or publication."""
import argparse
import hashlib
import json
import os
import platform
import sys
from pathlib import Path
import re
import shutil
import struct
import subprocess
import tempfile


def run(args, **kwargs):
    result = subprocess.run(args, text=True, capture_output=True, **kwargs)
    if result.stderr:
        sys.stderr.write(result.stderr)
    result.check_returncode()
    return result.stdout


def version_parts(value):
    match = re.fullmatch(r'(\d+\.\d+\.\d+)(?:-([0-9A-Za-z.-]+))?\+(\d+)', value)
    if not match:
        raise ValueError('Expected an explicit version and build number')
    core, pre, build = match.groups()
    return core, build, core + ('~' + pre if pre else '') + '-' + build


def load_config(project):
    config = json.loads((project / 'linux/packaging/debian.json').read_text())
    allowed = {
        'tv.battlestation.bstv': ('battlestation-tv', 'BattleStation-TV'),
        'com.getetv.player': ('get-etv', 'GET-ETV'),
    }
    expected = allowed.get(config.get('application_id'))
    if not expected or (config.get('package'), config.get('prefix')) != expected:
        raise ValueError('Unknown or mixed edition identity')
    if config.get('binary') != config['package']:
        raise ValueError('Unexpected binary identity')
    return config


def check_maintainer(value):
    if not re.fullmatch(r'[^<>\r\n]+ <[^<>\s@]+@[^<>\s@]+>', value):
        raise ValueError('Provide an approved public DEB_MAINTAINER: Name <email>')
    return value


def validate_bundle(bundle, config):
    required = [config['binary'], 'lib/libflutter_linux_gtk.so', 'lib/libapp.so',
                'data/flutter_assets/version.json', 'data/flutter_assets/NOTICES.Z']
    missing = [item for item in required if not (bundle / item).is_file()]
    if missing:
        raise ValueError('Incomplete native Flutter release bundle at ' + str(bundle) + ': ' + ', '.join(missing))
    for item in bundle.rglob('*'):
        if item.is_symlink():
            if os.path.isabs(os.readlink(item)) or not item.resolve().is_relative_to(bundle.resolve()) or not item.exists():
                raise ValueError('Bundle contains an external or broken symbolic link')
        if item.is_file() and (item.name in {'.env', 'key.properties', 'downloads.json'} or
                               item.suffix in {'.jks', '.keystore', '.sqlite', '.tvbackup'}):
            raise ValueError('Private configuration or user data must not enter a package')
    header = (bundle / config['binary']).read_bytes()[:20]
    if len(header) < 20 or header[:6] != b'\x7fELF\x02\x01' or struct.unpack_from('<H', header, 18)[0] != 62:
        raise ValueError('The runner is not a native x86-64 ELF executable')


def stage_payload(project, bundle, stage, config):
    target = stage / 'opt' / config['package']
    shutil.copytree(bundle, target, symlinks=True)
    for folder in ('usr/bin', 'usr/share/applications', 'usr/share/pixmaps',
                   'usr/share/doc/' + config['package'], 'DEBIAN'):
        (stage / folder).mkdir(parents=True, exist_ok=True)
    wrapper = stage / 'usr/bin' / config['binary']
    wrapper.write_text('#!/bin/sh\nset -eu\n'
                       'if [ "$(id -u)" = 0 ]; then echo "Run this application as your normal desktop user, not root." >&2; exit 77; fi\n'
                       'exec /opt/' + config['package'] + '/' + config['binary'] + ' "$@"\n')
    source = project / 'linux/packaging'
    for extension, destination in (('desktop', 'usr/share/applications'), ('png', 'usr/share/pixmaps')):
        shutil.copy2(source / (config['application_id'] + '.' + extension), stage / destination)
    docs = stage / 'usr/share/doc' / config['package']
    shutil.copy2(project / 'LICENSE', docs / 'LICENSE')
    for notice in project.glob('*NOTICE*.md'):
        shutil.copy2(notice, docs / notice.name)
    (docs / 'copyright').write_text(
        'Project: ' + config['name'] + '\nHomepage: ' + config['homepage'] + '\n'
        'Project license: see LICENSE. Flutter and Dart dependency notices are retained in '
        '/opt/' + config['package'] + '/data/flutter_assets/NOTICES.Z.\n'
        'System runtime dependencies retain their distribution-provided license notices.\n')
    (docs / 'SOURCE.md').write_text(
        'Development candidate, not an official release. Distribution must satisfy the '
        'project and third-party corresponding-source obligations. No credentials, private '
        'configuration or signing keys are part of this package.\n')
    for item in stage.rglob('*'):
        if not item.is_symlink():
            item.chmod(0o755 if item.is_dir() else 0o644)
    wrapper.chmod(0o755)
    (target / config['binary']).chmod(0o755)
    # No maintainer scripts: package removal owns only these payload paths,
    # never a user's XDG configuration, keyring, Downloads or recording files.
    return target


def package(project, bundle, output, maintainer):
    if platform.system() != 'Linux' or platform.machine() != 'x86_64':
        raise ValueError('Build DEBs on a native Linux x86-64 runner')
    config = load_config(project)
    maintainer = check_maintainer(maintainer)
    version = re.search(r'^version:\s*(\S+)', (project / 'pubspec.yaml').read_text(), re.M).group(1)
    core, build, deb_version = version_parts(version)
    validate_bundle(bundle, config)
    metadata = json.loads((bundle / 'data/flutter_assets/version.json').read_text())
    if metadata.get('version') != core or str(metadata.get('build_number')) != build:
        raise ValueError('Compiled bundle version does not match current source')
    output.mkdir(parents=True, exist_ok=True)
    filename = f"{config['prefix']}-{core}-Build{build}-R5-Linux-amd64.deb"
    result = output / filename
    if result.exists():
        raise ValueError('Refusing to overwrite an existing package')
    with tempfile.TemporaryDirectory(prefix='deb-stage-') as directory:
        work = Path(directory)
        stage = work / 'debian' / config['package']
        target = stage_payload(project, bundle, stage, config)
        source_control = ('Source: ' + config['package'] + '\nSection: video\nPriority: optional\n'
                          'Maintainer: ' + maintainer + '\n\nPackage: ' + config['package'] +
                          '\nArchitecture: amd64\nDescription: Native desktop IPTV and media player\n')
        (work / 'debian/control').write_text(source_control)
        binaries = []
        environment = dict(os.environ, LD_LIBRARY_PATH=str(target / 'lib'))
        for item in target.rglob('*'):
            if not item.is_file() or item.is_symlink():
                continue
            with item.open('rb') as stream:
                is_elf = stream.read(4) == b'\x7fELF'
            if not is_elf:
                continue
            dynamic = run(['readelf', '-d', str(item)])
            if '(NEEDED)' not in dynamic:
                continue
            deps = run(['ldd', str(item)], env=environment)
            if 'not found' in deps:
                raise ValueError('Unresolved native library: ' + item.name)
            binaries.append('-e' + str(item))
        if not binaries:
            raise ValueError('No native dynamic dependencies found')
        substvars = run(['dpkg-shlibdeps', '-O', '-l' + str(target / 'lib'),
                         '-S' + str(stage), '-x' + config['package'], *binaries], cwd=work)
        shlibs = next((line.partition('=')[2] for line in substvars.splitlines()
                       if line.startswith('shlibs:Depends=')), '')
        if not shlibs:
            raise ValueError('Runtime dependency generation failed')
        # libmpv is loaded dynamically by media_kit and may not appear in NEEDED.
        dependencies = shlibs + ', libmpv2, libsecret-1-0, xdg-utils, ca-certificates'
        installed_size = sum(p.stat().st_size for p in stage.rglob('*') if p.is_file()) // 1024
        control = (f"Package: {config['package']}\nVersion: {deb_version}\nArchitecture: amd64\n"
                   f"Maintainer: {maintainer}\nSection: video\nPriority: optional\n"
                   f"Homepage: {config['homepage']}\nInstalled-Size: {installed_size}\n"
                   f"Depends: {dependencies}\nRecommends: gnome-keyring\nDescription: {config['name']} native desktop media player\n"
                   ' Native Flutter application with local preferences, IPTV playback,\n'
                   ' downloads and DVR. Existing user data is preserved on upgrades and removal.\n')
        (stage / 'DEBIAN/control').write_text(control)
        (stage / 'DEBIAN/control').chmod(0o644)
        run(['desktop-file-validate', str(stage / 'usr/share/applications' / (config['application_id'] + '.desktop'))])
        run(['dpkg-deb', '--root-owner-group', '-Zxz', '--build', str(stage), str(result)])
    fields = run(['dpkg-deb', '--field', str(result), 'Package', 'Version', 'Architecture'])
    expected = {'Package': config['package'], 'Version': deb_version, 'Architecture': 'amd64'}
    actual = dict(line.split(': ', 1) for line in fields.strip().splitlines())
    if actual != expected:
        raise ValueError('Built package metadata mismatch')
    digest = hashlib.sha256(result.read_bytes()).hexdigest()
    (output / (filename + '.sha256')).write_text(f'{digest}  {filename}\n')
    (output / 'SHA256SUMS.txt').write_text(f'{digest}  {filename}\n')
    print(json.dumps({'file': str(result), 'sha256': digest, **expected}))


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--bundle', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    package(Path(__file__).resolve().parents[2], args.bundle.resolve(), args.output.resolve(),
            os.environ.get('DEB_MAINTAINER', ''))
