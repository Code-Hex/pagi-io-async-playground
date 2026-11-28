#!/usr/bin/env perl
use strict;
use warnings;
use feature 'signatures';
no warnings 'experimental::signatures';

use IO::Async::Loop;
use Future::AsyncAwait;
use PAGI::Server;

# HTTP ストリーミング（Server-Sent Events 形式）の例。
# more => 1 で 1秒ごとに5回イベントを流し、最後に more => 0 で閉じる。
# 2つのターミナルから同時に curl しても、イベントループ上で並行に流れる。

my $port = $ENV{PORT} // 5004;
my $loop = IO::Async::Loop->new;

my $app = async sub ($scope, $receive, $send) {
    return unless $scope->{type} eq 'http';

    await $send->({
        type    => 'http.response.start',
        status  => 200,
        headers => [
            ['content-type',  'text/event-stream; charset=utf-8'],
            ['cache-control', 'no-cache'],
        ],
    });

    for my $i (1 .. 5) {
        await $send->({
            type => 'http.response.body',
            body => "data: tick $i\n\n",
            more => ($i < 5 ? 1 : 0),
        });
        await $loop->delay_future(after => 1.0) if $i < 5;
    }
};

my $server = PAGI::Server->new(
    app   => $app,
    host  => '127.0.0.1',
    port  => $port,
    quiet => 1,
);

$loop->add($server);
$server->listen->get;

print "PAGI SSE stream listening on http://127.0.0.1:$port\n";
print "試す:  curl -N http://127.0.0.1:$port/\n";
print "Ctrl+C で終了\n";
$loop->run;
