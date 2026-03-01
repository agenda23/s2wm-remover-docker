# Sora2WatermarkRemover 操作マニュアル

本ツールは、VLM（Florence-2）による透かし検出と、強力なインペイントモデル（LaMa）を組み合わせることで、Soraで生成された動画の右下にある透かしを自動的に除去するツールです。

---

## 1. セットアップ (Docker)

本ツールは GPU (NVIDIA) を利用するため、WSL2 / Linux 環境の Docker での実行を推奨します。

### 1.1. ビルド
リポジトリ直下にて、高速なパッケージ管理ツール `uv` を統合した Docker イメージをビルドします。

```bash
docker build -t sora2watermark-remover:v1 .
```

### 1.2. 準備事項
動画データのマウント用およびモデルキャッシュ用のディレクトリを用意します。

```bash
mkdir data       # 処理する動画の配置先
mkdir hf_cache   # 学習済みモデルの保存先
```

---

## 2. 基本的な使い方 (ローカルファイル)

透かしを除去したい動画（例: `input.mp4`）を `data` ディレクトリに配置し、以下のコマンドを実行します。

```bash
docker run --rm -i --gpus all \
  -v $(pwd)/app:/app \
  -v $(pwd)/data:/app/data \
  -v $(pwd)/hf_cache:/root/.cache/huggingface \
  sora2watermark-remover:v1 \
  python remwm.py /app/data/input.mp4 /app/data/output.mp4
```

- **初回実行時**: モデルのダウンロードが自動的に行われます。2回目以降は `hf_cache` が利用されるため即座に開始されます。
- **ディレクトリ指定**: 入力にディレクトリを指定すると、その中の全ての動画・画像をバルク処理します。

---

## 3. 応用的な使い方 (Sora共有リンク / URL)

Soraの共有リンク（`https://sora.chatgpt.com/p/...`）を直接コマンドに渡すことが可能です。

```bash
# 共有リンクを直接渡す
python remwm.py https://sora.chatgpt.com/p/s_69a0e2cef77c8191bf67e9098728e123 /app/data/result.mp4
```

### ボット対策（403 Forbidden）への対処
Soraのサイト側で強力なアクセス制限（Cloudflare等）がかかっている場合、ツールからの自動抽出が拒否されることがあります。その場合は以下の手順で **「動画の直接URL」** を取得して渡してください。

1. ブラウザで Sora の共有ページを開く。
2. 動画の上で **右クリック**。
3. **「動画のアドレスをコピー」** を選択。
4. 取得したURL（`videos.openai.com` で始まる非常に長いURL）をツールに渡す。
    - *このURLはCDN直通のため、確実に自動ダウンロードが可能です。*

---

## 4. 主要なCLIオプション

`remwm.py` の実行時に以下のオプションを指定することで、処理速度や品質を調整できます。

| オプション | デフォルト | 説明 |
| :--- | :--- | :--- |
| `--frame-step <N>` | `1` | 処理するフレームの間隔。`10`なら10フレームに1回だけ透かし位置を再計算します（高速化に有効）。 |
| `--target-fps <FPS>` | `0` (維持) | 出力動画のフレームレートを指定します。 |
| `--transparent` | `False` | 透かしを除去せず、その領域をアルファチャンネル（透過）に変換します。 |
| `--overwrite` | `False` | バルク処理時に既存の出力ファイルを上書きします。 |
| `--max-bbox-percent` | `10.0` | 透かしとして認識する最大サイズ制限（画面に対する％）。誤検知防止用。 |

**実行例 (処理速度優先):**
```bash
python remwm.py /app/data/input.mp4 /app/data/fast_result.mp4 --frame-step 20
```

---

## 5. トラブルシューティング

- **GPUが認識されない**:
    - ホスト側に最新の NVIDIA グラフィックドライバがインストールされているか、`nvidia-smi` コマンドがWSL2上で通るか確認してください。
- **Out of Memory (OOM)**:
    - VRAMが不足している場合、`--frame-step` を大きくする、またはホスト側で他のGPUアプリを終了させてください。
- **モデル読み込みエラー (`lama`)**:
    - `Dockerfile` のビルドが最新（`RUN iopaint download --model lama` が含まれている状態）か確認してください。
