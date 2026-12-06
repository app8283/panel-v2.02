
# =========================
# build frontend
# =========================
FROM node AS web_image

RUN npm install -g pnpm@9.15.9

WORKDIR /build

COPY ./package.json /build/package.json
COPY ./pnpm-lock.yaml /build/pnpm-lock.yaml

RUN pnpm install

COPY . /build

RUN pnpm run build


# =========================
# build backend
# =========================
FROM golang:1.21-alpine3.18 AS server_image

WORKDIR /build

COPY ./service .

RUN apk add --no-cache bash curl gcc git musl-dev

RUN go env -w GO111MODULE=on \
    && export PATH=$PATH:/go/bin \
    && go install -a -v github.com/go-bindata/go-bindata/...@latest \
    && go install -a -v github.com/elazarl/go-bindata-assetfs/...@latest \
    && go-bindata-assetfs -o=assets/bindata.go -pkg=assets assets/... \
    && go mod tidy \
    && go build -o sun-panel --ldflags="-X sun-panel/global.RUNCODE=release -X sun-panel/global.ISDOCKER=true" main.go


# =========================
# run image
# =========================
FROM alpine

WORKDIR /app

COPY --from=web_image /build/dist /app/web
COPY --from=server_image /build/sun-panel /app/sun-panel

EXPOSE 8000

RUN apk add --no-cache bash ca-certificates su-exec tzdata \
    && chmod +x /app/sun-panel

# =========================
# 启动：可写目录 + 8000端口
# =========================
CMD ["sh", "-c", "set -e; umask 000; mkdir -p /tmp/sun-panel/runtime/runlog /tmp/sun-panel/runtime/temp /tmp/sun-panel/uploads /tmp/sun-panel/web; cp -a /app/web/. /tmp/sun-panel/web/; cd /tmp/sun-panel; if [ ! -f conf/conf.ini ]; then /app/sun-panel -config-reset; fi; sed -i 's/^[[:space:]]*http_port[[:space:]]*=.*/http_port = 8000/' conf/conf.ini; exec /app/sun-panel"]
