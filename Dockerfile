
FROM hslr/sun-panel:2.0.2

WORKDIR /app

EXPOSE 8000

CMD ["sh", "-c", "set -e; mkdir -p /tmp/sun-panel; cp -a /app/. /tmp/sun-panel/; cd /tmp/sun-panel; mkdir -p runtime/runlog runtime/temp uploads; if [ ! -f conf/conf.ini ]; then ./sun-panel -config-reset; fi; sed -i 's/^[[:space:]]*http_port[[:space:]]*=.*/http_port = 8000/' conf/conf.ini; exec ./sun-panel"]
