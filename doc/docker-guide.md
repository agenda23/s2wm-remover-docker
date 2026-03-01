# Sora2WatermarkRemover Docker化運用作業指示書（WSL2 / NVIDIA GPU環境向け）

本ドキュメントは、先行実装である `Sora2WatermarkRemover` (VLMおよびInpaintingモデルを用いた動画透かし除去ツール) を、ホスト環境を汚さずにWSL2上のDockerコンテナで動作させるための構築手順と運用構成を定義します。

## 1. 動作要件・前提条件
*   **ホストOS:** Windows (WSL2 / Ubuntu環境)
*   **ハードウェア要件:** NVIDIA GPU (推奨VRAM: 8GB以上。RTX 4060 16GB等であれば十分に動作可能)
*   **ソフトウェア要件:**
    *   Windowsホスト側に最新のNVIDIAグラフィックドライバがインストールされていること。
    *   WSL2上に Docker Engine がインストールされていること。
    *   WSL2上に NVIDIA Container Toolkit が設定され、コンテナからGPUが認識可能（`docker run --gpus all ...`）であること。

## 2. Docker環境の構築

### 2.1. プロジェクトの準備
WSL2のターミナル上で、作業ディレクトリを作成しリポジトリをクローンします。
```bash
# 作業用ディレクトリの作成
mkdir -p ~/workspace/sora_remover_docker
cd ~/workspace/sora_remover_docker

# 先行実装リポジトリのクローン
git clone https://github.com/GitHub30/Sora2WatermarkRemover.git app
```

### 2.2. Dockerfileの作成
クローンしたソースコードを実行するため、PyTorch公式のCUDA対応イメージをベースにした Dockerfile を作成します。
`~/workspace/sora_remover_docker` 直下に以下の内容で `Dockerfile` を作成します。

```dockerfile
# PyTorchとCUDAがセットアップ済みの公式イメージをベースに使用
FROM pytorch/pytorch:2.2.1-cuda12.1-cudnn8-runtime

# タイムゾーン等のインタラクティブな入力を回避
ENV DEBIAN_FRONTEND=noninteractive

# システム依存関係（FFmpeg, OpenCV用ライブラリ）のインストール
RUN apt-get update && apt-get install -y \
    ffmpeg \
    libsm6 \
    libxext6 \
    libgl1-mesa-glx \
    git \
    wget \
    && rm -rf /var/lib/apt/lists/*

# 作業ディレクトリの設定
WORKDIR /app

# PyPI依存パッケージのインストール
# remwm.py および remwmgui.py に必要なライブラリ群
RUN pip install --no-cache-dir --upgrade pip && \
    pip install --no-cache-dir \
    click \
    opencv-python \
    pillow \
    transformers \
    iopaint \
    torch \
    tqdm \
    loguru \
    psutil \
    pyyaml

# コンテナ起動時のデフォルトコマンド（bashシェルへ入る）
CMD ["/bin/bash"]
```

> **Note:** 上記の構成はGUI機能（PyQt6）を除外しています。LinuxコンテナからWindowsホストへのX11転送等によるGUI表示は複雑になるため、CLI版（`remwm.py`）での運用を前提としています。

### 2.3. Dockerイメージのビルド
以下のコマンドでDockerイメージをビルドします。
```bash
cd ~/workspace/sora_remover_docker
docker build -t sora2watermark-remover:v1 .
```

## 3. コンテナの運用手順

### 3.1. マウント用ディレクトリの準備
動画ファイルの受け渡しや、モデルファイルのキャッシュ（毎回数GBのダウンロードが発生するのを防ぐため）用のディレクトリをホスト側に作成します。

```bash
cd ~/workspace/sora_remover_docker
mkdir data       # 処理する動画の配置先
mkdir hf_cache   # HuggingFaceモデルのキャッシュ先
```

処理したいSoraの透かし入り動画（例: `sample.mp4`）を `data` ディレクトリに配置してください。

### 3.2. コンテナの起動と処理の実行
設定したディレクトリをマウントし、GPUを有効にしてコンテナを起動・処理を実行します。

```bash
docker run --rm -it \
  --gpus all \
  -v $(pwd)/app:/app \
  -v $(pwd)/data:/app/data \
  -v $(pwd)/hf_cache:/root/.cache/huggingface \
  sora2watermark-remover:v1
```

**コンテナ内のシェルに移行後、CLIツールを実行:**
```bash
# 実行コマンドの例 (入力: input.mp4, 出力: output.mp4)
python remwm.py /app/data/sample.mp4 /app/data/output_clean.mp4
```

*   **初回実行時:** Florence-2モデルおよびLaMaモデルのダウンロードが走ります（`hf_cache` ディレクトリに保存されるため、2回目以降はスキップされます）。
*   **処理経過:** `tqdm` プログレスバーとともに、1フレームごとの推論・インペイント処理が実行され、完了後に音声が再結合されて `output_clean.mp4` が生成されます。
*   **終了:** 処理が完了したら `exit` コマンドでコンテナを抜けます。生成された動画はホスト側の `data` ディレクトリで確認できます。

## 4. トラブルシューティング
*   **`docker run` でGPUが認識されない場合:**
    WSL2上で NVIDIA Container Toolkit が正しくセットアップされているか確認してください。
*   **Out Of Memory (OOM) エラーが発生する場合:**
    RTX 4060 (16GB) であれば発生する可能性は低いですが、もし発生した場合は `remwm.py` 内のパラメータチューニング、もしくはバッチサイズの制限が必要になる場合があります。
