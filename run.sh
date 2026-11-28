#!/bin/sh
set -eu
DIR="$(cd "$(dirname "$0")" && pwd)"
exec perl -I"$DIR/lib" -I"$DIR/local/lib/perl5" "$@"
