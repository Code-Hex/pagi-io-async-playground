#!/usr/bin/env perl
use strict;
use warnings;
use feature qw/signatures say/;
no warnings 'experimental::signatures';
use Future;

my $future = Future->new;

sub perform_some_operation {
    my ($arg) = @_;
    my $f = Future->new;

    # 実際はタイマーやI/Oイベントのコールバック内で完了を通知する
    if ($arg) {
        $f->done("成功結果: $arg");
    } else {
        $f->fail("エラー: 引数が空です");
    }

    return $f;
}

perform_some_operation(
   on_complete => sub {
      $future->done( @_ );
   }
)->on_done(sub {
  my ($result) = @_;
  print "成功しました -> $result\n";
})->on_fail(sub {
  my ($error) = @_;
  warn "失敗しました -> $error\n";
});

for my $i (1..100) {
  $future->on_ready( sub ($f) {
     say "$i: The operation is complete: " . $f->state;
  });
}


say "done を呼ぶ前: is_ready=".($future->is_ready ? 1 : 0);

$future->done("Hello Future");


=pod
use Time::HiRes qw(time);
use IO::Async::Loop;
use IO::Async::Timer::Periodic;

# 1つのイベントループ上で、周期が違う2つのタイマーと終了タイマーが
# 互いにブロックせず並行に動く様子を確認する。

my $loop  = IO::Async::Loop->new;
my $start = time;

sub elapsed () { sprintf '%5.2fs', time - $start }

my $fast = IO::Async::Timer::Periodic->new(
    interval => 0.3,
    on_tick  => sub {
        print "[@{[elapsed]}] fast timer (0.3s)\n";
    },
);

my $slow = IO::Async::Timer::Periodic->new(
    interval => 0.8,
    on_tick  => sub {
        print "[@{[elapsed]}]   slow timer (0.8s)\n";
    },
);

$loop->add($fast);
$loop->add($slow);
$fast->start;
$slow->start;

# 2.5秒後にループを止める
$loop->watch_time(
    after => 2.5,
    code  => sub {
        print "[@{[elapsed]}] done! stop loop\n";
        $loop->stop;
    },
);

print "Start IO::Async::Loop (runs for 2.5s)...\n";
$loop->run;
