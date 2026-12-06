
# ==========================================
# 1. Frontend build
# ==========================================
FROM node:20 AS web_image

RUN npm install -g pnpm@9.15.9

WORKDIR /build

COPY package.json pnpm-lock.yaml ./

RUN pnpm install --frozen-lockfile

COPY . .

RUN pnpm run build


# ==========================================
# 2. Backend build
# ==========================================
FROM golang:1.21-alpine3.18 AS server_image

WORKDIR /build

COPY ./service .

RUN sed -i 's/^http_port=3002$/http_port=8000/' assets/conf.example.ini

RUN apk add --no-cache bash curl gcc git musl-dev

RUN go env -w GO111MODULE=on \
    && export PATH=$PATH:/go/bin \
    && go install -a -v github.com/go-bindata/go-bindata/...@latest \
    && go install -a -v github.com/elazarl/go-bindata-assetfs/...@latest \
    && go-bindata-assetfs -o=assets/bindata.go -pkg=assets assets/... \
    && go mod tidy \
    && go build -o sun-panel --ldflags="-X sun-panel/global.RUNCODE=release -X sun-panel/global.ISDOCKER=true" main.go


# ==========================================
# 3. Runtime
# ==========================================
FROM alpine

RUN apk add --no-cache bash ca-certificates su-exec tzdata

# 使用临时可写目录，避开 /app 只读限制
WORKDIR /tmp/sun-panel

COPY --from=web_image /build/dist ./web

COPY --from=server_image /build/sun-panel ./sun-panel

EXPOSE 8000

RUN mkdir -p \
    runtime/runlog \
    runtime/temp \
    conf \
    database \
    uploads \
    custom \
    web/custom \
    && chmod -R 777 /tmp/sun-panel \
    && chmod +x ./sun-panel \
    && ./sun-panel -config-reset

CMD ["./sun-panel"]
