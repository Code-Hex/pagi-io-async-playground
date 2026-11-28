#!/usr/bin/env perl
use strict;
use warnings;
use feature 'signatures';
no warnings 'experimental::signatures';

use IO::Async::Loop;
use Future::AsyncAwait;
use PAGI::Server;

# スライド 11「次の『Hello』まで、何が動く？」のミニマムな WebSocket エコー。
# ブラウザで http://127.0.0.1:5003/ を開くとそのままテストできる。

my $HTML = <<'HTML';
<!doctype html>
<meta charset="utf-8">
<title>PAGI WebSocket Echo</title>
<style>
  body { font-family: system-ui, sans-serif; max-width: 640px; margin: 2rem auto; background: #1e2a38; color: #f2f6fa; }
  input, button { font-size: 1rem; padding: 0.5rem 0.8rem; }
  pre { background: #101a23; padding: 1rem; min-height: 180px; border-radius: 8px; }
</style>
<h2>PAGI WebSocket Echo</h2>
<form id="f">
  <input id="msg" value="Hello" autocomplete="off">
  <button>Send</button>
</form>
<pre id="log"></pre>
<script>
  const log = (s) => document.getElementById('log').textContent += s + '\n';
  const ws = new WebSocket(`ws://${location.host}/ws`);
  ws.onopen    = () => log('[open] connected to /ws');
  ws.onmessage = (e) => log('[recv] ' + e.data);
  ws.onclose   = () => log('[close]');
  document.getElementById('f').onsubmit = (e) => {
    e.preventDefault();
    const v = document.getElementById('msg').value;
    ws.send(v);
    log('[send] ' + v);
  };
</script>
HTML

my $app = async sub ($scope, $receive, $send) {
    if ($scope->{type} eq 'http') {
        await $send->({
            type    => 'http.response.start',
            status  => 200,
            headers => [['content-type', 'text/html; charset=utf-8']],
        });
        await $send->({
            type => 'http.response.body',
            body => $HTML,
        });
        return;
    }

    if ($scope->{type} eq 'websocket') {
        my $connect = await $receive->();
        return unless $connect->{type} eq 'websocket.connect';

        await $send->({ type => 'websocket.accept' });
        print "[ws] accepted $scope->{path}\n";

        # ここがスライド 11 のループ
        while (1) {
            my $ev = await $receive->();
            if ($ev->{type} eq 'websocket.disconnect') {
                print "[ws] disconnected\n";
                last;
            }
            if ($ev->{type} eq 'websocket.receive') {
                my $text = $ev->{text} // '';
                print "[ws] recv: $text -> echo back\n";
                await $send->({
                    type => 'websocket.send',
                    text => $text,
                });
            }
        }
    }
};

my $port = $ENV{PORT} // 5003;
my $loop = IO::Async::Loop->new;
my $server = PAGI::Server->new(
    app   => $app,
    host  => '127.0.0.1',
    port  => $port,
    quiet => 1,
);

$loop->add($server);
$server->listen->get;

print "PAGI WebSocket Echo listening on http://127.0.0.1:$port\n";
print "ブラウザで開く:  open http://127.0.0.1:$port/\n";
print "Ctrl+C で終了\n";
$loop->run;
