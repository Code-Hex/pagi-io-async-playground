#!/usr/bin/env perl
use strict;
use warnings;
use feature 'signatures';
no warnings 'experimental::signatures';

use Time::HiRes qw(time);
use IO::Async::Loop;
use Future;
use Future::AsyncAwait;

# スライドの「3件のレスポンスを、どう待つ？」のミニ版。
# 各100msかかる独立した3件の非同期処理を
#   1) 1件ずつ待つ（直列: 約 300ms）
#   2) まとめて開始して needs_all で待つ（並列: 約 100ms）
# で比べてみる。

my $loop = IO::Async::Loop->new;

async sub fetch_part ($name, $ms = 100) {
    my $t0 = time;
    await $loop->delay_future(after => $ms / 1000);
    my $took = (time - $t0) * 1000;
    return sprintf('%s (%.1f ms)', $name, $took);
}

my @parts = qw(profile schedule notifications);

async sub run_serial () {
    my $t0 = time;
    my @results;
    for my $p (@parts) {
        push @results, await fetch_part($p);
    }
    my $total = (time - $t0) * 1000;
    printf "[1件ずつ待つ]   total = %6.1f ms  (%s)\n", $total, join(', ', @results);
}

async sub run_parallel () {
    my $t0 = time;
    my @jobs    = map { fetch_part($_) } @parts;
    my @results = await Future->needs_all(@jobs);
    my $total   = (time - $t0) * 1000;
    printf "[まとめて開始] total = %6.1f ms  (%s)\n", $total, join(', ', @results);
}

run_serial()->get;
run_parallel()->get;
