# IO::Async & PAGI Playground

`IO::Async` と `PAGI`（`PAGI::Server`）をそれぞれ手を動かして確認するためのミニ環境です。
依存モジュール（`IO::Async`, `Future::AsyncAwait`, `PAGI`, `PAGI::Server`, `Net::Async::HTTP`）はこのフォルダ内の `local/` にインストール済みなので、`./run.sh` でそのまま実行できます。

```sh
cd ~/Desktop/pagi-io-async-playground
```

---

## 01. IO::Async 単体（イベントループと Future::AsyncAwait）

### 1) 複数タイマーの並行動作
```sh
./run.sh 01-io-async/01_timer_loop.pl
```
0.3秒周期と 0.8秒周期のタイマーが、1つのイベントループ上でブロックせず並行に動きます（2.5秒で自動終了）。

### 2) 1件ずつ待つ vs まとめて開始（`Future->needs_all`）
```sh
./run.sh 01-io-async/02_async_await_parallel.pl
```
100ms かかる3件の非同期処理を直列（約 300ms）と並列（約 100ms）で実測比較します。

### 3) 素の非同期 TCP エコーサーバー
```sh
./run.sh 01-io-async/03_tcp_echo.pl
```
別ターミナル（2つ以上でもOK）から接続して、1プロセスで複数接続を同時にさばける様子を確認できます：
```sh
nc 127.0.0.1 9000
```

---

## 02. PAGI（`$scope`, `$receive`, `$send`, ミドルウェア, WebSocket, SSE）

### 1) 最小の PAGI HTTP アプリ
```sh
./run.sh 02-pagi/01_hello_http.pl
# 別ターミナルで:
curl -i http://127.0.0.1:5000/
```

### 2) ミドルウェアで `x-yapc: 1` ヘッダーを足す（`$send` を包む）
```sh
./run.sh 02-pagi/02_middleware_header.pl
# 別ターミナルで:
curl -i http://127.0.0.1:5001/
```

### 3) POST ボディを `await $receive->()` のループで読む（`more => 1 / 0`）
```sh
./run.sh 02-pagi/03_post_body_stream.pl
# 別ターミナルで:
curl -X POST -d 'Hello PAGI stream!' http://127.0.0.1:5002/echo
```

### 4) WebSocket エコー（スライド 11 のループそのまま）
```sh
./run.sh 02-pagi/04_websocket_echo.pl
# ブラウザで開いて Hello を送ってみる:
open http://127.0.0.1:5003/
```

### 5) HTTP ストリーミング / SSE（`more => 1` で1秒ごとに送信）
```sh
./run.sh 02-pagi/05_sse_clock.pl
# 別ターミナル（2つ同時でもOK）で:
curl -N http://127.0.0.1:5004/
```

---

## 03. スライド 6・37 のリアルタイム配信デモ（`more => 1` ＋ `x-yapc: 1`）

### HTTP/3（自作 `PAGI::Server::HTTP3` / `Net::Quiche`）で動かす
```sh
./run.sh 03-http3-demo/stream_demo.pl
# 別ターミナル（2つ同時でも並列に流れます）で:
./03-http3-demo/curl_demo.sh
# または:
/opt/homebrew/opt/curl/bin/curl -skiN --http3-only https://127.0.0.1:8443/
```
※ `~/go/src/github.com/Code-Hex/p5-Net-Quiche` に `blib/` があると自動で読み込みます。

### 同じアプリをそのまま HTTP/1.1（公式 `PAGI::Server`）で動かす
```sh
./run.sh 03-http3-demo/stream_demo.pl --http1
# 別ターミナルで:
./03-http3-demo/curl_demo.sh http://127.0.0.1:5005/
```
