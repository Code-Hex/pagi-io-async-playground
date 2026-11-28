#!/bin/sh
set -eu

CURL_BIN="${CURL_BIN:-/opt/homebrew/opt/curl/bin/curl}"
if [ ! -x "$CURL_BIN" ]; then
  CURL_BIN="curl"
fi

URL="${1:-https://127.0.0.1:8443/}"

case "$URL" in
  https://*)
    exec "$CURL_BIN" -skiN --http3-only "$URL"
    ;;
  *)
    exec "$CURL_BIN" -siN "$URL"
    ;;
esac
