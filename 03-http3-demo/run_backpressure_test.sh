#!/bin/sh
set -eu
DIR="$(cd "$(dirname "$0")/.." && pwd)"
NET_QUICHE_REPO="${NET_QUICHE_REPO:-$HOME/go/src/github.com/Code-Hex/p5-Net-Quiche}"
cd "$DIR"
exec prove -v \
  -I"$DIR/lib" \
  -I"$DIR/local/lib/perl5" \
  -I"$NET_QUICHE_REPO/blib/lib" \
  -I"$NET_QUICHE_REPO/blib/arch" \
  t-http3/backpressure.t
