FROM debian:trixie-slim

RUN apt-get update && \
    apt-get upgrade -y && \
    apt-get install -y --no-install-recommends \
        bash \
        fortune-mod \
        fortunes-min \
        cowsay \
        netcat-openbsd && \
    rm -rf /var/lib/apt/lists/*

ENV PATH="/usr/games:${PATH}"

RUN groupadd --gid 10001 appuser && \
    useradd --uid 10001 --gid 10001 \
        --create-home appuser

WORKDIR /app

COPY --chown=appuser:appuser wisecow.sh .

RUN chmod +x wisecow.sh && \
    chown appuser:appuser /app

USER 10001:10001

EXPOSE 4499

CMD ["./wisecow.sh"]
