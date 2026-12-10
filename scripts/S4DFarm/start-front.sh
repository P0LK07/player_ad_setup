#!/usr/bin/env bash
set -euo pipefail

if (( $# > 1 )); then
    echo "Использование: $0 [каталог S4DFarm]" >&2
    exit 2
fi
cd -- "${1:-.}"
if [[ ! -f server/docker/front/Dockerfile ]]; then
    echo 'Укажите корневой каталог S4DFarm с server/docker/front/Dockerfile.' >&2
    exit 2
fi

image=$(docker build --quiet --file server/docker/front/Dockerfile ./server)
printf '%s\n' 'Фронтенд доступен после запуска на http://127.0.0.1:5137. Для остановки нажмите Ctrl+C.' >&2
exec docker run --rm --publish 127.0.0.1:5137:80 "$image"
