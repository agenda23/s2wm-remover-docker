# PyTorchとCUDAがセットアップ済みの公式イメージをベースに使用
FROM pytorch/pytorch:2.2.1-cuda12.1-cudnn8-runtime

# uvのインストール (バイナリのコピー)
COPY --from=ghcr.io/astral-sh/uv:latest /uv /uvx /bin/

# タイムゾーン等のインタラクティブな入力を回避
ENV DEBIAN_FRONTEND=noninteractive

# システム依存関係（FFmpeg, OpenCV, コンパイルツール）のインストール
RUN apt-get update && apt-get install -y \
    ffmpeg \
    libsm6 \
    libxext6 \
    libgl1-mesa-glx \
    git \
    wget \
    build-essential \
    cmake \
    pkg-config \
    libprotobuf-dev \
    protobuf-compiler \
    && rm -rf /var/lib/apt/lists/*

# 作業ディレクトリの設定
WORKDIR /app

# uvを使用して依存パッケージをインストール
# --system フラグを使用してベースイメージのPython環境に直接インストール
RUN uv pip install --system --no-cache \
    click \
    opencv-python \
    pillow \
    transformers \
    iopaint \
    torch \
    tqdm \
    loguru \
    psutil \
    pyyaml \
    "huggingface-hub~=0.24.0" \
    requests \
    beautifulsoup4

# lamaモデルの事前ダウンロード
# これを実行しておかないと iopaint.ModelManager 起動時に認識されない
RUN iopaint download --model lama

# コンテナ起動時のデフォルトコマンド（bashシェルへ入る）
CMD ["/bin/bash"]
