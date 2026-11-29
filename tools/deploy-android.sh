#!/usr/bin/env bash
# 게임 웹 빌드를 바꾸지 않고 검증된 APK만 교체한다.
set -euo pipefail
cd "$(dirname "$0")/.."
: "${CP_SERVER_HOST:?서버 주소를 지정하세요}"
apk=builds/android/project-cp.apk
test -f "$apk"
cmp builds/android/assetlinks.json web/.well-known/assetlinks.json
digest="$(shasum -a 256 "$apk" | cut -d ' ' -f 1)"
release="android-${digest:0:12}"
key="${CP_SSH_KEY:-$HOME/.ssh/project-cp-sydney.pem}"
hosts="${CP_KNOWN_HOSTS:-$HOME/.ssh/project-cp-known-hosts}"
options=(-i "$key" -o IdentitiesOnly=yes -o BatchMode=yes -o StrictHostKeyChecking=yes -o "UserKnownHostsFile=$hosts" -o ConnectTimeout=15)
target="${CP_SERVER_USER:-ubuntu}@$CP_SERVER_HOST"
ssh "${options[@]}" "$target" "umask 077; mkdir -p /opt/project-cp/incoming/$release"
scp "${options[@]}" "$apk" builds/android/project-cp.apk.sha256 builds/android/assetlinks.json "$target:/opt/project-cp/incoming/$release/"
ssh "${options[@]}" "$target" bash -s -- "$release" "$digest" <<'REMOTE'
set -euo pipefail
cd /opt/project-cp
release="$1"; digest="$2"
[[ "$release" =~ ^android-[a-f0-9]{12}$ && "$digest" =~ ^[a-f0-9]{64}$ ]]
exec 9> .deploy.lock
flock -n 9
stage="incoming/$release"
(cd "$stage" && sha256sum -c project-cp.apk.sha256)
test "$(sha256sum "$stage/project-cp.apk" | cut -d ' ' -f 1)" = "$digest"
cmp "$stage/assetlinks.json" builds/web/.well-known/assetlinks.json
backup="backups/android/$(date -u +%Y%m%dT%H%M%SZ)-$release"
mkdir -p "$backup" builds/web/downloads
if [[ -f builds/web/downloads/project-cp.apk ]]; then
  cp builds/web/downloads/project-cp.apk "$backup/"
  cp builds/web/downloads/project-cp.apk.sha256 "$backup/"
fi
install -m 644 "$stage/project-cp.apk" builds/web/downloads/project-cp.apk.new
install -m 644 "$stage/project-cp.apk.sha256" builds/web/downloads/project-cp.apk.sha256.new
mv builds/web/downloads/project-cp.apk.new builds/web/downloads/project-cp.apk
mv builds/web/downloads/project-cp.apk.sha256.new builds/web/downloads/project-cp.apk.sha256
echo "PASS APK replaced: $digest; backup: $backup"
REMOTE
