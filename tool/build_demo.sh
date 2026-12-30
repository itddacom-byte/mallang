#!/usr/bin/env bash
# 웹 체험판 빌드: 서버 없이 가짜 데이터로 도는 버전 (build/web)
# 어디서든 열리도록 base href, 서비스 워커, 쓰지 않는 렌더러 파일을 뺍니다.
set -euo pipefail
cd "$(dirname "$0")/.."
flutter build web -t lib/main_demo.dart --no-web-resources-cdn --release --no-wasm-dry-run
cd build/web
sed -i 's#  <base href="/">##' index.html
sed -i 's#<title>cheotdaum</title>#<title>첫닿음 체험판</title>\n  <meta name="claude:search" content="첫닿음 소개팅 앱의 웹 체험판입니다. 가짜 회원 프로필을 넘겨 보고, 첫 질문에 한마디로 답해 대화를 신청하고, 채팅과 내 정보 화면을 직접 눌러 볼 수 있습니다. 휴대폰 앱 화면 모양의 채팅 소개팅 앱 시제품입니다.">#; s#content="A new Flutter project."#content="첫닿음 체험판"#' index.html
python3 - <<'PY'
s = open('flutter_bootstrap.js').read()
open('flutter_bootstrap.js', 'w').write(s[:s.index('_flutter.loader.load({')] + '_flutter.loader.load({});\n')
PY
# 아티팩트로 올릴 수 없는 형식(웹에서는 쓰이지 않음)도 뺍니다
rm -rf assets/AssetManifest.bin assets/NOTICES assets/shaders assets/packages/material_ui
rm -f canvaskit/*.symbols canvaskit/*/*.symbols canvaskit/skwasm* canvaskit/wimp* flutter_service_worker.js ./*.map
echo "built build/web"
