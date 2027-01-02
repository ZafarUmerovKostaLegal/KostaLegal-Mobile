#!/bin/bash
# Сборка неподписанного IPA на Mac (Odevio). Подпись ставит Sideloadly на ПК.
# Запуск на Mac: bash scripts/build_ios_unsigned.sh
set -euo pipefail

cd "$(dirname "$0")/.."
ROOT="$PWD"

if [ "$(uname)" != "Darwin" ]; then
  echo "Этот скрипт нужно запускать на Mac." >&2
  exit 1
fi

# Odevio не загружает .env на Mac, а без него сборка падает.
if [ ! -s .env ]; then
  echo "Файла .env нет. Возьмите значения из .env на своём ПК."
  read -r -p "AZURE_TENANT_ID: " tenant
  read -r -p "AZURE_CLIENT_ID: " client
  if [ -z "$tenant" ] || [ -z "$client" ]; then
    echo "Оба значения обязательны, иначе вход через Microsoft не заработает." >&2
    exit 1
  fi
  cat > .env <<ENV
GATEWAY_BASE_URL=https://ticketsback.kostalegal.com
AZURE_TENANT_ID=$tenant
AZURE_CLIENT_ID=$client
AUTH_REDIRECT_URI_IOS=msauth.com.kostalegal.tickets://auth/callback
ENV
fi

flutter --version
flutter pub get
flutter build ios --release --no-codesign

APP="$ROOT/build/ios/iphoneos/Runner.app"
[ -d "$APP" ] || { echo "Не найден $APP" >&2; exit 1; }

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
mkdir "$WORK/Payload"
cp -R "$APP" "$WORK/Payload/"
rm -f "$ROOT/kosta_legal_unsigned.ipa"
(cd "$WORK" && zip -qry "$ROOT/kosta_legal_unsigned.ipa" Payload)

echo
echo "Готово: $ROOT/kosta_legal_unsigned.ipa"
ls -lh "$ROOT/kosta_legal_unsigned.ipa"
