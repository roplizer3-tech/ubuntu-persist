FROM ubuntu:24.04

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates \
    curl \
    wget \
    git \
    nano \
    vim \
    htop \
    sudo \
    bash \
    zstd \
    python3 \
    python3-psycopg2 \
    && rm -rf /var/lib/apt/lists/*

# Install ttyd static binary (x86_64)
RUN curl -fsSL https://github.com/tsl0922/ttyd/releases/download/1.7.7/ttyd.x86_64 -o /usr/bin/ttyd \
    && chmod +x /usr/bin/ttyd

COPY pg_persist.py /pg_persist.py
COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /pg_persist.py /entrypoint.sh

EXPOSE 7681

ENTRYPOINT ["/entrypoint.sh"]
