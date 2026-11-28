#!/usr/bin/env perl
use strict;
use warnings;
use feature 'signatures';
no warnings 'experimental::signatures';

use IO::Async::Loop;
use Future::AsyncAwait;
use PAGI::Server;

# 最小の PAGI HTTP アプリ。
# 1) http.response.start（ステータスとヘッダー）
# 2) http.response.body（ボディ）
# の2つのイベントを順に await $send->(...) で渡す。

my $app = async sub ($scope, $receive, $send) {
    return unless $scope->{type} eq 'http';

    await $send->({
        type    => 'http.response.start',
        status  => 200,
        headers => [
            ['content-type', 'text/plain; charset=utf-8'],
        ],
    });
    await $send->({
        type => 'http.response.body',
        body => "Hello, PAGI! (path=$scope->{path})\n",
    });
};

my $port = $ENV{PORT} // 5000;
my $loop = IO::Async::Loop->new;
my $server = PAGI::Server->new(
    app   => $app,
    host  => '127.0.0.1',
    port  => $port,
    quiet => 1,
);

$loop->add($server);
$server->listen->get;

print "PAGI hello server listening on http://127.0.0.1:$port\n";
print "試す:  curl -i http://127.0.0.1:$port/\n";
print "Ctrl+C で終了\n";
$loop->run;
