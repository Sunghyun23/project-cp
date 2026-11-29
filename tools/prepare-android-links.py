"""빌드 APK의 공개 인증서로 TWA 연결 문서를 만든다. 비밀 키는 읽거나 복사하지 않는다."""
import json
import os
from pathlib import Path
import re
import subprocess

sdk = Path(os.environ.get('ANDROID_HOME', '.tools/android/sdk'))
result = subprocess.check_output([
    str(sdk / 'build-tools/35.0.1/apksigner'), 'verify', '--print-certs',
    'builds/android/project-cp.apk',
], text=True)
digest = re.search(r'certificate SHA-256 digest: ([0-9a-fA-F]{64})', result)[1].upper()
fingerprint = ':'.join(digest[i:i+2] for i in range(0, 64, 2))
data = [{
    'relation': ['delegate_permission/common.handle_all_urls'],
    'target': {
        'namespace': 'android_app', 'package_name': 'io.projectcp.camping',
        'sha256_cert_fingerprints': [fingerprint],
    },
}]
Path('builds/android/assetlinks.json').write_text(json.dumps(data, indent=2) + '\n')
