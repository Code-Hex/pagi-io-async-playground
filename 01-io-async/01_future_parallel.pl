#!/usr/bin/env perl
use strict;
use warnings;
use feature qw/signatures say/;
no warnings 'experimental::signatures';

use Time::HiRes qw(time);
use IO::Async::Loop;
use Future;

# 3つの非同期タスク（A: 0.6s, B: 0.2s, C: 0.4s）を同時に開始し、
# 終わった順（B -> C -> A）に on_done が呼ばれ、
# 合計が 1.2s ではなく約 0.6s で終わることを確認する。

my $loop  = IO::Async::Loop->new;
my $start = time;

sub elapsed () { sprintf '%5.2fs', time - $start }

sub start_task ($name, $sec) {
    my $f = Future->new;
    say "[@{[elapsed]}] start $name (${sec}s)";

    # イベントループにタイマーを登録して、すぐ未完了の Future を返す
    $loop->watch_time(
        after => $sec,
        code  => sub {
            $f->done("$name finished");
        },
    );

    return $f;
}

# 3つを同時に開始する（ここではまだどれも終わっていない）
my @futures = (
    start_task('A', 0.6),
    start_task('B', 0.2),
    start_task('C', 0.4),
);

# それぞれが終わった瞬間に表示する
for my $f (@futures) {
    $f->on_done(sub ($msg) {
        say "[@{[elapsed]}] done  $msg";
    });
}

# 3つすべてが終わるのを待つ Future を作り、完了したらループを止める
my $all = Future->needs_all(@futures);
$all->on_ready(sub {
    say "[@{[elapsed]}] all done! (直列なら 1.20s かかる)";
    $loop->stop;
});

$loop->run;
