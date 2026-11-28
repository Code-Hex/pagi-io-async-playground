#!/usr/bin/env perl
use strict;
use warnings;
use feature 'signatures';
no warnings 'experimental::signatures';

use IO::Async::Loop;
use Future::AsyncAwait;
use PAGI::Server;

# スライドの「curl で見つける目印を付ける」のそのままの実装。
# 内側のアプリは変更せず、外側のミドルウェアで $send を包んで
# http.response.start に x-yapc: 1 を足す。

my $inner_app = async sub ($scope, $receive, $send) {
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
        body => "Hello, PAGI!\n",
    });
};

sub wrap_add_header ($app, $name, $value) {
    return async sub ($scope, $receive, $send) {
        my $wrapped_send = async sub ($e) {
            if ($e->{type} eq 'http.response.start') {
                my @h = @{ $e->{headers} // [] };
                $e = { %$e, headers => [@h, [$name, $value]] };
            }
            await $send->($e);
        };
        await $app->($scope, $receive, $wrapped_send);
    };
}

my $app = wrap_add_header($inner_app, 'x-yapc', '1');

my $port = $ENV{PORT} // 5001;
my $loop = IO::Async::Loop->new;
my $server = PAGI::Server->new(
    app   => $app,
    host  => '127.0.0.1',
    port  => $port,
    quiet => 1,
);

$loop->add($server);
$server->listen->get;

print "PAGI middleware server listening on http://127.0.0.1:$port\n";
print "試す:  curl -i http://127.0.0.1:$port/\n";
print "Ctrl+C で終了\n";
$loop->run;
