"""Prepare and export the offline public Android APK in a new working directory."""
from pathlib import Path
import argparse
import os
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
PACKAGE = 'org.example.nightlinerush'
VERSION_CODE = 41


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument('work', type=Path, help='A new, empty directory outside the checkout')
    cli.add_argument('--godot', default=os.environ.get('GODOT', 'godot'))
    cli.add_argument('--template', required=True, type=Path, help='Godot 4.7.2 android_source.zip')
    args = cli.parse_args()
    work = args.work.resolve()
    if work.is_relative_to(ROOT) or work.exists():
        raise SystemExit('Use a new directory outside the checkout.')
    template = args.template.resolve(strict=True)
    if template.name != 'android_source.zip':
        raise SystemExit('Expected android_source.zip from Godot 4.7.2.')
    work.mkdir(parents=True)
    ignore = shutil.ignore_patterns('.godot', '.git', 'node_modules', '__pycache__', '*.log', '*.keystore',
                                    '*.jks', '*.p12', '*.key', '*.env', '*.aab', '*.apk', 'build')
    for directory in ['android', 'ios', 'app', 'server', 'tools/play-games']:
        shutil.copytree(ROOT / directory, work / directory, ignore=ignore)
    (work / 'tools/black21').mkdir()
    shutil.copyfile(ROOT / 'tools/black21/store.py', work / 'tools/black21/store.py')

    def run(*cmd):
        subprocess.run(list(map(str, cmd)), cwd=work, check=True)

    py = sys.executable
    run(py, '-B', 'android/patch_game.py', 'app', VERSION_CODE)
    run('node', ROOT / 'android/compile.mjs', work / 'android/nightline_engine.js')
    run(py, '-B', 'android/overlay.py', 'app', template)
    # Use the upstream adapter's offline configuration. The example APK has
    # a separate package so it cannot replace a store installation.
    run(py, '-B', 'tools/play-games/install.py', 'app')
    pg = work / 'app/android/build/mars-pgs/java/tw/mars/pgs/GameConfig.java'
    settings = pg.read_text('utf8')
    if 'boolean LIVE = false;' not in settings or settings.count('PACKAGE = "tw.mars.nightlinerush"') != 1:
        raise ValueError('Unexpected Play Games build configuration')
    pg.write_text(settings.replace('PACKAGE = "tw.mars.nightlinerush"', f'PACKAGE = "{PACKAGE}"'), encoding='utf8')
    run(args.godot, '--headless', '--audio-driver', 'Dummy', '--path', work / 'app', '--editor', '--import')
    path = work / 'NightlineRush-unsigned.apk'
    run(args.godot, '--headless', '--audio-driver', 'Dummy', '--path', work / 'app',
        '--export-release', 'Android APK', path)
    if not path.is_file():
        raise SystemExit('Godot did not export an APK')
    print('Unsigned APK:', path)


if __name__ == '__main__':
    main()
