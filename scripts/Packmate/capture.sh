#!/usr/bin/env bash
set -euo pipefail
umask 077

fail() { printf '%s\n' "$*" >&2; exit 2; }

feed=()
if [[ ${1:-} == --packmate ]]; then
    feed=(./pcaps/vulnbox-feed.pcap)
    shift
fi
(( $# >= 4 )) || fail "Использование: $0 [--packmate] SSH-хост интерфейс IPv4 порт [порт ...]"
target=$1
iface=$2
box_ip=$3
shift 3

# OpenSSH передаёт аргументы удалённой оболочке в одной строке.
[[ $target =~ ^[a-zA-Z0-9_][a-zA-Z0-9_.@-]*$ ]] || fail 'Проверьте имя SSH-хоста или его псевдоним.'
[[ $iface =~ ^[a-zA-Z0-9_][a-zA-Z0-9_.:-]*$ ]] || fail 'Проверьте имя сетевого интерфейса.'
[[ $box_ip =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]] || fail 'Требуется IPv4-адрес вулнбокса.'
IFS=. read -r -a octets <<< "$box_ip"
for octet in "${octets[@]}"; do
    [[ $octet == 0 || $octet != 0* ]] && (( 10#$octet <= 255 )) || fail 'Некорректный IPv4-адрес.'
done
for port in "$@"; do
    [[ $port =~ ^[1-9][0-9]{0,4}$ ]] && (( port <= 65535 )) || fail "Некорректный порт: $port"
done

[[ -f docker-compose.yml && -f .env ]] || fail 'Запустите скрипт из каталога packmate-starter.'
for tool in dumpcap ssh flock; do
    command -v "$tool" >/dev/null || fail "Не найдена программа $tool."
done
mkdir -p ./pcaps
exec 9<./pcaps
flock -n 9 || fail 'В этом каталоге уже идёт сбор трафика.'
if (( ${#feed[@]} )); then
    [[ -p ${feed[0]} && ! -L ${feed[0]} ]] || fail 'Создайте FIFO командой mkfifo -m 600 ./pcaps/vulnbox-feed.pcap.'
    echo 'Ожидание кнопки «Начать анализ» в локальном Packmate…' >&2
    # Начинаем захват только после подключения читателя FIFO.
    exec 3>"${feed[0]}"
    feed=(/dev/fd/3)
fi

capture() {
    ssh -T -o BatchMode=yes -o StrictHostKeyChecking=yes -o ConnectTimeout=10 \
        -o ServerAliveInterval=15 -o ServerAliveCountMax=2 -- "$target" \
        bash -s -- "$iface" "$box_ip" "$@" <<'REMOTE'
set -euo pipefail
iface=$1
box_ip=$2
shift 2
ports="port $1"
shift
for port in "$@"; do
    ports+=" or port $port"
done
ssh_port=${SSH_CONNECTION##* }
[[ $ssh_port =~ ^[0-9]+$ ]]
filter="ip and host $box_ip and (tcp or udp) and ($ports) and not (tcp port $ssh_port)"
cmd=(tcpdump)
if (( EUID != 0 )); then
    cmd=(sudo -n tcpdump)
fi
exec "${cmd[@]}" -p -nn -s 0 -U -i "$iface" -w - "$filter"
REMOTE
}

prefix="./pcaps/vulnbox-$(date -u +%Y%m%dT%H%M%SZ)-$$"
capture "$@" | tee --output-error=exit "${feed[@]}" | \
    dumpcap -q -i - -P -b duration:300 -b filesize:16000 -b files:12 \
        -b printname:stdout -w "$prefix.pcap"
