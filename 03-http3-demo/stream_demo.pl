#!/usr/bin/env perl
use strict;
use warnings;
use feature 'signatures';
no warnings 'experimental::signatures';

use Getopt::Long qw(GetOptions);
use IO::Async::Loop;
use Future::AsyncAwait;

# スライド 6・37 の「more => 1 で HTTP/3 リアルタイム配信」デモ。
# 同じ PAGI アプリ + x-yapc: 1 ミドルウェアを、
#   デフォルト: 自作 HTTP/3 サーバー (PAGI::Server::HTTP3 / Net::Quiche)
#   --http1   : 公式 PAGI::Server (HTTP/1.1)
# のどちらでもそのまま動かせる。

my $repo_dir    = $ENV{NET_QUICHE_REPO} // "$ENV{HOME}/go/src/github.com/Code-Hex/p5-Net-Quiche";
my $use_http1   = 0;
my $host        = '127.0.0.1';
my $port;
my $interval    = 0.3;
my $certificate = "$repo_dir/t/fixtures/cert.crt";
my $private_key = "$repo_dir/t/fixtures/cert.key";

GetOptions(
    'http1'         => \$use_http1,
    'host=s'        => \$host,
    'port=i'        => \$port,
    'interval=f'    => \$interval,
    'certificate=s' => \$certificate,
    'private-key=s' => \$private_key,
) or die "Usage: $0 [--http1] [--host 127.0.0.1] [--port 8443] [--interval 0.3]\n";

$port //= $use_http1 ? 5005 : 8443;

my $loop = IO::Async::Loop->new;

# ---- PAGI アプリ本体（more => 1 で 5 チャンクを順に送る） ----
my $inner_app = async sub ($scope, $receive, $send) {
    return unless $scope->{type} eq 'http';

    await $send->({
        type    => 'http.response.start',
        status  => 200,
        headers => [
            ['content-type',  'text/plain; charset=utf-8'],
            ['cache-control', 'no-cache'],
        ],
    });

    my $ver = $scope->{http_version} // 'unknown';
    for my $i (1 .. 5) {
        await $loop->delay_future(after => $interval);
        await $send->({
            type => 'http.response.body',
            body => "[$i/5] Hello over HTTP/$ver\n",
            more => ($i < 5 ? 1 : 0),
        });
    }
};

# ---- ミドルウェア（$send を包んで x-yapc: 1 を付与） ----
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

# ---- サーバー起動（--http1 or HTTP/3） ----
my $server;
if ($use_http1) {
    require PAGI::Server;
    $server = PAGI::Server->new(
        app   => $app,
        host  => $host,
        port  => $port,
        quiet => 1,
    );
    $loop->add($server);
    $server->listen->get;
    print STDERR "PAGI HTTP/1.1 streaming demo listening on http://$host:$port/\n";
    print STDERR "試す:  curl -siN http://$host:$port/\n";
} else {
    if (-d "$repo_dir/blib/lib") {
        unshift @INC, "$repo_dir/blib/lib", "$repo_dir/blib/arch";
    }
    eval {
        require Net::Quiche;
        require PAGI::Server::HTTP3;
        1;
    } or die "Net::Quiche / PAGI::Server::HTTP3 が見つかりません。\n"
           . "先に $repo_dir で `perl Build.PL && ./Build` を実行するか、`--http1` で試してください。\n"
           . "詳細: $@";

    my $config = Net::Quiche->config(
        certificate_chain                  => $certificate,
        private_key                        => $private_key,
        max_idle_timeout                   => 30_000,
        max_recv_udp_payload_size          => 1_350,
        max_send_udp_payload_size          => 1_350,
        initial_max_data                   => 10_000_000,
        initial_max_stream_data_bidi_local => 1_000_000,
        initial_max_stream_data_bidi_remote => 1_000_000,
        initial_max_stream_data_uni        => 1_000_000,
        initial_max_streams_bidi           => 100,
        initial_max_streams_uni            => 100,
        disable_active_migration           => 1,
    );

    $server = PAGI::Server::HTTP3->new(
        app    => $app,
        config => $config,
        host   => $host,
        port   => $port,
    );
    $loop->add($server);
    $server->listen->get;

    my $bound_port = $server->bound_port;
    print STDERR "PAGI HTTP/3 streaming demo listening on https://$host:$bound_port/\n";
    print STDERR "試す:  curl -skiN --http3-only https://$host:$bound_port/\n";
}

print STDERR "Ctrl+C で終了\n";

my $shutdown;
my $begin_shutdown = sub {
    return if $shutdown;
    $shutdown = $server->can('shutdown') ? $server->shutdown(grace => 2) : undef;
    if ($shutdown && eval { $shutdown->can('on_ready') }) {
        $shutdown->on_ready(sub { $loop->stop });
    } else {
        $loop->stop;
    }
};
$loop->watch_signal(INT  => $begin_shutdown);
$loop->watch_signal(TERM => $begin_shutdown);

$loop->run;
