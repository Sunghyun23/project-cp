"""APK 시작 코드가 호출하는 Browser API의 바이너리 호환성을 검사한다."""
import argparse
import os
from pathlib import Path
import re
import subprocess
import tempfile
import zipfile

parser = argparse.ArgumentParser()
parser.add_argument('--browser-version', default='1.9.0')
args = parser.parse_args()
cache = Path(os.environ['GRADLE_USER_HOME']) / 'caches/modules-2/files-2.1'
java = Path(os.environ['JAVA_HOME']) / 'bin/javap'
helper = next((cache / 'com.google.androidbrowserhelper/androidbrowserhelper/2.6.2').rglob('*.aar'))
browser = next((cache / ('androidx.browser/browser/' + args.browser_version)).rglob('*.aar'))
with tempfile.TemporaryDirectory(prefix='cp-android-linkage-') as temporary:
    jars = []
    for number, aar in enumerate((helper, browser)):
        jar = Path(temporary) / f'{number}.jar'
        with zipfile.ZipFile(aar) as archive:
            jar.write_bytes(archive.read('classes.jar'))
        jars.append(jar)
    def inspect(jar, *options):
        return subprocess.check_output([str(java), '-classpath', str(jar), *options], text=True)
    calls = inspect(jars[0], '-c', '-p', 'com.google.androidbrowserhelper.trusted.LauncherActivity')
    required = set(re.findall(r'Method androidx/browser/trusted/TrustedWebActivityIntentBuilder\.(\w+):(\S+)', calls))
    api = inspect(jars[1], '-s', '-public', 'androidx.browser.trusted.TrustedWebActivityIntentBuilder')
    available = set(re.findall(r'(\w+)\([^\n]*\);\s+descriptor: (\S+)', api))
    missing = sorted(required - available)
    if missing:
        raise SystemExit('FAIL Android startup API missing: ' + ', '.join(name for name, _ in missing))
    print(f'PASS Android startup linkage: {len(required)} Browser APIs available ({args.browser_version})')
