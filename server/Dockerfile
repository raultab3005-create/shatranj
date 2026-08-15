# Stockfish API server for Shatranj.
# The image bundles the GPL Stockfish binary, but you only *operate* it as a
# network service — you do not distribute it to end users — so your Flutter app
# stays closed-source. (Stockfish is GPL-3.0, not AGPL, so running it as a
# service does not require publishing this server's source. Not legal advice.)
FROM node:20-slim

# Install the Stockfish engine from Debian.
RUN apt-get update \
    && apt-get install -y --no-install-recommends stockfish \
    && rm -rf /var/lib/apt/lists/*

ENV STOCKFISH_PATH=/usr/games/stockfish
ENV PORT=8080
ENV POOL_SIZE=2

WORKDIR /app
COPY package.json ./
RUN npm install --omit=dev
COPY . .

EXPOSE 8080
CMD ["node", "index.js"]
