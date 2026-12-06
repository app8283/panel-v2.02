
# ==========================================
# 1. Build Frontend
# ==========================================
FROM node:20 AS web_image

# 固定 pnpm 版本，避免 pnpm 10 的构建脚本限制
RUN npm install -g pnpm@9.15.9

WORKDIR /build

COPY package.json pnpm-lock.yaml ./

RUN pnpm install --frozen-lockfile

COPY . .

RUN pnpm run build


# ==========================================
# 2. Build Backend
# ==========================================
FROM golang:1.21-alpine3.18 AS server_image

WORKDIR /build

COPY ./service .

# 将 Sun-Panel 默认端口 3002 改为 Hostless 的 8000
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

WORKDIR /app

COPY --from=web_image /build/dist /app/web

COPY --from=server_image /build/sun-panel /app/sun-panel

EXPOSE 8000

# 创建运行目录，解决日志、数据库和上传目录写入问题
RUN apk add --no-cache bash ca-certificates su-exec tzdata \
    && mkdir -p \
       /app/runtime/runlog \
       /app/runtime/temp \
       /app/conf \
       /app/database \
       /app/uploads \
       /app/custom \
       /app/web/custom \
    && chmod -R 777 \
       /app/runtime \
       /app/conf \
       /app/database \
       /app/uploads \
       /app/custom \
       /app/web/custom \
    && chmod +x /app/sun-panel \
    && ./sun-panel -config-reset

# 启动时再次检查目录和权限
CMD ["sh", "-c", "mkdir -p /app/runtime/runlog /app/runtime/temp /app/conf /app/database /app/uploads /app/custom /app/web/custom && chmod -R 777 /app/runtime /app/conf /app/database /app/uploads /app/custom /app/web/custom && exec ./sun-panel"]
