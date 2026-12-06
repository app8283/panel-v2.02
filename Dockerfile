
# =========================
# build frontend
# =========================
FROM node AS web_image

WORKDIR /build

RUN npm install -g pnpm@9.15.9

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
    && mkdir -p /app/runtime/runlog /app/runtime/temp /app/uploads \
    && chmod 755 /app/sun-panel \
    && chmod -R 777 /app \
    && ./sun-panel -config-reset \
    && mkdir -p /app/runtime/runlog /app/runtime/temp /app/uploads \
    && chmod -R 777 /app/runtime /app/uploads

CMD ["sh", "-c", "cd /app && mkdir -p /app/runtime/runlog /app/runtime/temp /app/uploads && chmod -R 777 /app/runtime /app/uploads && exec /app/sun-panel"]
