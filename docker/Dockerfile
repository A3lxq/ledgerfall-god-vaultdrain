FROM debian:12-slim

ENV DEBIAN_FRONTEND=noninteractive
ENV PATH="/root/.foundry/bin:${PATH}"

RUN apt-get update && apt-get install -y --no-install-recommends \
        curl ca-certificates git build-essential \
        openssh-server sudo nano \
        python3 python3-pip python3-venv \
    && rm -rf /var/lib/apt/lists/*

# Foundry (forge/cast/anvil) -- installed at image-build time, needs
# network access (confirmed reachable on this build host).
RUN curl -L https://foundry.paradigm.xyz | bash \
    && /root/.foundry/bin/foundryup

RUN python3 -m venv /opt/venv \
    && /opt/venv/bin/pip install --no-cache-dir web3 flask

WORKDIR /opt/build
COPY docker/foundry.toml ./foundry.toml
COPY docker/src ./src
RUN /root/.foundry/bin/forge build

RUN mkdir -p /opt/out /opt/src \
    && cp -r /opt/build/out/* /opt/out/ \
    && cp /opt/build/src/GodVault.sol /opt/src/GodVault.sol

COPY docker/flagd.py /opt/flagd.py
COPY flags/generate_flags.py /opt/generate_flags.py
COPY docker/entrypoint.sh /opt/entrypoint.sh
RUN chmod +x /opt/entrypoint.sh

EXPOSE 8545 8547 22

ENTRYPOINT ["/opt/entrypoint.sh"]
