#!/usr/bin/env perl
use strict;
use warnings;
use feature 'signatures';
no warnings 'experimental::signatures';

use IO::Async::Loop;
use IO::Async::Listener;
use IO::Async::Stream;

# IO::Async だけで書く素の非同期 TCP エコーサーバー。
# 複数端末から同時に `nc 127.0.0.1 9000` で繋いでも、
# 1つのイベントループで並行にさばける様子を確認できる。

my $port = $ENV{PORT} // 9000;
my $loop = IO::Async::Loop->new;
my $conn_id = 0;

my $listener = IO::Async::Listener->new(
    on_stream => sub ($self, $stream) {
        my $id = ++$conn_id;
        print "[conn #$id] connected\n";

        $stream->configure(
            on_read => sub ($st, $buffref, $eof) {
                while ($$buffref =~ s/^(.*\n)//) {
                    my $line = $1;
                    chomp(my $clean = $line);
                    print "[conn #$id] recv: $clean\n";
                    $st->write("echo #$id: $line");
                }
                if ($eof) {
                    print "[conn #$id] closed\n";
                }
                return 0;
            },
        );
        $loop->add($stream);
    },
);

$loop->add($listener);
$listener->listen(
    addr => { family => 'inet', socktype => 'stream', ip => '127.0.0.1', port => $port },
)->get;

print "TCP echo server listening on 127.0.0.1:$port\n";
print "別のターミナルで試す:  nc 127.0.0.1 $port\n";
print "Ctrl+C で終了\n";
$loop->run;
