#!/usr/bin/env perl
use strict;
use warnings;
use feature 'signatures';
no warnings 'experimental::signatures';

use IO::Async::Loop;
use Future::AsyncAwait;
use PAGI::Server;

# スライドの「POST で空文字が来た。もう読み終わり？」の体感。
# http.request イベントの body は空文字のこともあるため、
# 終わりは more => 0 で判断する。

my $app = async sub ($scope, $receive, $send) {
    return unless $scope->{type} eq 'http';

    my $full_body = '';
    my @log;
    my $n = 0;

    while (1) {
        my $ev = await $receive->();
        last if $ev->{type} eq 'http.disconnect';
        next unless $ev->{type} eq 'http.request';

        $n++;
        my $chunk = $ev->{body} // '';
        my $more  = $ev->{more} ? 1 : 0;
        $full_body .= $chunk;

        my $entry = sprintf "event #%d: len=%d, more=%d", $n, length($chunk), $more;
        push @log, $entry;
        print "[POST $scope->{path}] $entry\n";

        last unless $more;
    }

    my $resp = join("\n",
        "method: $scope->{method}",
        "total bytes: " . length($full_body),
        "events:",
        (map { "  $_" } @log),
        "body: $full_body",
        "",
    );

    await $send->({
        type    => 'http.response.start',
        status  => 200,
        headers => [['content-type', 'text/plain; charset=utf-8']],
    });
    await $send->({
        type => 'http.response.body',
        body => $resp,
    });
};

my $port = $ENV{PORT} // 5002;
my $loop = IO::Async::Loop->new;
my $server = PAGI::Server->new(
    app   => $app,
    host  => '127.0.0.1',
    port  => $port,
    quiet => 1,
);

$loop->add($server);
$server->listen->get;

print "PAGI POST stream server listening on http://127.0.0.1:$port\n";
print "試す:  curl -X POST -d 'Hello PAGI stream!' http://127.0.0.1:$port/echo\n";
print "チャンク送信を試す:\n";
print "  curl -X POST -H 'Transfer-Encoding: chunked' -d 'chunked hello!' http://127.0.0.1:$port/echo\n";
print "Ctrl+C で終了\n";
$loop->run;
