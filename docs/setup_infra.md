# Настройка инфраструктуры команды

## S4DFarm

Если команда уже развернула S4DFarm, откройте её веб-интерфейс по адресу, который выдаст ответственный за ферму. У него же возьмите пароль. Чтобы проверить сборку интерфейса перед игрой, достаточно локального Docker с BuildKit. [Проект S4DFarm](https://github.com/C4T-BuT-S4D/S4DFarm)

### Настройка и запуск

Из корня этого руководства скачайте S4DFarm в отдельный каталог. Перед первой сборкой обновите в нём `server/docker/front/Dockerfile` по сноске.[^s4d-front]

```bash
guide_dir=$PWD
mkdir -p "$HOME/ctf-tools"
git clone https://github.com/C4T-BuT-S4D/S4DFarm.git "$HOME/ctf-tools/S4DFarm"
```

После правки запустите в том же терминале команду ниже. Скрипт соберёт фронтенд и откроет порт 5137 на локальном компьютере. Оставьте терминал открытым, пока пользуетесь интерфейсом. [Скрипт запуска фронтенда](../scripts/S4DFarm/start-front.sh)

```bash
"$guide_dir/scripts/S4DFarm/start-front.sh" "$HOME/ctf-tools/S4DFarm"
```

### Проверка интерфейса

Откройте `http://127.0.0.1:5137/login`. Страницу также можно проверить из второго терминала. Код `200` означает, что Nginx отдаёт страницу. Для входа и загрузки игровых данных нужен сервер API действующей фермы. Локальный контейнер можно остановить сочетанием `Ctrl+C` в первом терминале. [Конфигурация Nginx](https://github.com/C4T-BuT-S4D/S4DFarm/blob/master/server/docker/front/app.conf)

```bash
curl -fsS -o /dev/null -w '%{http_code}\n' http://127.0.0.1:5137/login
```

После входа в действующую ферму страница `/` показывает список флагов, а `/teams` — сводку по командам. [Страницы командного интерфейса](https://github.com/C4T-BuT-S4D/S4DFarm/blob/master/server/front/src/router/index.js)

## Packmate

Packmate собирает пакеты в соединения и показывает запросы и ответы по каждому сервису. Выберите место запуска по тому, где доступен трафик. [Режимы Packmate](https://gitlab.com/packmate/Packmate/-/blob/master/docs/SETUP.md)

| Задача | Режим | Где запустить |
| --- | --- | --- |
| Смотреть трафик непосредственно на игровом интерфейсе | `LIVE` | На вулнбоксе |
| Разбирать трафик на компьютере аналитика | `FILE` | Локально. На вулнбоксе достаточно `tcpdump` |
| Вернуться к ранее разобранным соединениям | `VIEW` | Рядом с уже заполненной базой Packmate |

### Простая настройка

На выбранной Linux-машине понадобятся Git, Docker и Compose v2. Скачайте официальный стартер и создайте каталог для дампов от своего пользователя. Файл `.env` уже входит в стартер. Задайте в нём свои `PACKMATE_WEB_LOGIN` и `PACKMATE_WEB_PASSWORD`. Приложение использует сеть хоста и слушает порт 65000 на его интерфейсах, поэтому откройте доступ только участникам команды. [Стартер Packmate](https://gitlab.com/packmate/starter) · [Настройки контейнеров](https://gitlab.com/packmate/starter/-/blob/master/docker-compose.yml)

```bash
mkdir -p "$HOME/ctf-tools"
git clone https://gitlab.com/packmate/starter.git "$HOME/ctf-tools/packmate-starter"
cd "$HOME/ctf-tools/packmate-starter"
mkdir -p -m 700 ./pcaps
```

Для `LIVE` выполните `ip -br -4 addr` на вулнбоксе. Найдите интерфейс, через который приходят запросы к сервисам, и укажите в `.env` его имя и адрес. Здесь и далее `ens18`, `10.20.1.1` и порты `8080`, `9090` приведены для примера. Для локального сбора выберите параметры из раздела «Экономия ресурсов».

```dotenv
PACKMATE_MODE=LIVE
PACKMATE_INTERFACE=ens18
PACKMATE_LOCAL_IP=10.20.1.1
```

```bash
docker compose up -d
docker compose ps
```

Откройте `http://127.0.0.1:65000` на машине с Packmate и войдите с данными из `.env`. Нажмите **+** в верхней панели, введите имя и порт сервиса. Если сервис слушает два порта, создайте две записи. Packmate сохраняет соединения для зарегистрированных портов. В режиме `LIVE` сделайте обычный запрос к своему сервису и откройте появившееся соединение в боковой панели. [Интерфейс и регистрация сервисов](https://gitlab.com/packmate/Packmate/-/blob/master/docs/USAGE.md)

### Удаление старых записей

В режиме `LIVE` можно, например, хранить последние четыре часа игры и раз в минуту удалять завершённые соединения старше этого срока. Возраст считается от конца соединения. Если запись нужна для разбора после игры, пометьте её звёздочкой до очистки. Packmate сохраняет избранное. [Настройка очистки](https://gitlab.com/packmate/Packmate/-/blob/master/docs/SETUP.md) · [Условие удаления](https://gitlab.com/packmate/Packmate/-/blob/master/src/main/java/ru/serega6531/packmate/repository/StreamRepository.java)

```dotenv
PACKMATE_OLD_STREAMS_CLEANUP_ENABLED=true
PACKMATE_OLD_STREAMS_CLEANUP_INTERVAL=1
PACKMATE_OLD_STREAMS_CLEANUP_THRESHOLD=240
```

`INTERVAL` задаёт частоту проверки в минутах, `THRESHOLD` — срок хранения в минутах. Чтобы отключить очистку, задайте `PACKMATE_OLD_STREAMS_CLEANUP_ENABLED=false`. После изменения `.env` пересоздайте контейнер приложения при работающей базе.

```bash
docker compose up -d --force-recreate --no-deps packmate
```

В `FILE` и `VIEW` эта очистка отключена. Разобранные соединения остаются в локальной базе, файлы `.pcap` хранятся отдельно в `./pcaps/`. Срок хранения исходных пакетов при сборе задаёт ротация файлов, описанная ниже. [Настройки Packmate](https://gitlab.com/packmate/Packmate/-/blob/master/docs/SETUP.md)

### Экономия ресурсов

Оставьте на своём вулнбоксе только захват. Скрипт запускает там `tcpdump` через SSH и передаёт на компьютер аналитика TCP- и UDP-пакеты указанных сервисов. Он отбирает пакеты по IPv4-адресу вулнбокса и портам в обоих направлениях и исключает TCP-порт SSH. Локальный `dumpcap` пишет обычные файлы PCAP. С ключом `--packmate` скрипт одновременно передаёт те же пакеты в Packmate через именованный канал (FIFO). [Скрипт сбора](../scripts/Packmate/capture.sh) · [Ротация в dumpcap для Debian 12](https://manpages.debian.org/bookworm/wireshark-common/dumpcap.1.en.html)

**На вулнбоксе** установите `tcpdump` командой `sudo apt install tcpdump`. Для скрипта нужна SSH-учётная запись с правом запустить `sudo -n tcpdump` или уже предоставленный доступ под `root`. С компьютера аналитика один раз войдите по SSH, сверьте ключ хоста и проверьте интерфейс. Замените `player@vulnbox` своим SSH-адресом или псевдонимом. Для автоматического сбора должен работать вход по ключу без запроса пароля.

```bash
ssh player@vulnbox 'ip -br -4 addr'
```

**На компьютере аналитика** подготовьте стартер по разделу «Простая настройка». Выполните следующие команды из корня этого руководства. FIFO создаётся один раз до запуска Packmate и должен лежать в смонтированном каталоге `pcaps`.

```bash
collector="$PWD/scripts/Packmate/capture.sh"
sudo apt install openssh-client wireshark-common
cd "$HOME/ctf-tools/packmate-starter"
mkdir -p -m 700 ./pcaps
mkfifo -m 600 ./pcaps/vulnbox-feed.pcap
```

В локальном `.env` укажите адрес **вулнбокса, видимый в пакетах**. По нему Packmate определяет направление соединения. Для `PACKMATE_PCAP_FILE` укажите имя внутри `pcaps`. [Настройки чтения PCAP](https://gitlab.com/packmate/Packmate/-/blob/master/docs/SETUP.md)

```dotenv
PACKMATE_MODE=FILE
PACKMATE_LOCAL_IP=10.20.1.1
PACKMATE_PCAP_FILE=vulnbox-feed.pcap
```

1. Запустите локальный Packmate командой `docker compose up -d`. В браузере откройте `http://127.0.0.1:65000` и через **+** зарегистрируйте каждый порт, который собираетесь читать.
2. В том же терминале, где задан `collector`, запустите сбор. Оставьте команду работать и нажмите **Начать анализ** в боковой панели Packmate. Сбор начнётся, когда Packmate откроет канал.

    ```bash
    "$collector" --packmate player@vulnbox ens18 10.20.1.1 8080 9090
    ```

3. Для проверки сделайте обычный запрос к TCP-сервису своей команды и закройте соединение. Выберите его порт в интерфейсе. При остановке сбора через `Ctrl+C` Packmate дочитает поток и сохранит оставшиеся соединения. Перед следующим сеансом пересоздайте приложение командой `docker compose up -d --force-recreate --no-deps packmate` и снова нажмите **Начать анализ**. [Чтение до конца потока в Packmate](https://gitlab.com/packmate/Packmate/-/blob/master/src/main/java/ru/serega6531/packmate/pcap/FilePcapWorker.java)

Если SSH-соединение оборвётся, скрипт завершится с ошибкой. Закрытые дампы останутся в `./pcaps/`. Для возобновления в режиме `--packmate` пересоздайте приложение, запустите скрипт и нажмите **Начать анализ**.

Если во время игры нужны только файлы, опустите `--packmate`. В этом варианте достаточно каталога стартера, SSH и `dumpcap`. Можно запустить Packmate позже, когда понадобится разобрать конкретный интервал.

```bash
"$collector" player@vulnbox ens18 10.20.1.1 8080 9090
```

Скрипт печатает путь к каждому закрытому дампу. Он открывает следующий файл через пять минут или при достижении 16 000 кБ. За один запуск сохраняются последние 12 файлов, около 192 МБ при полной загрузке. При высокой нагрузке это может быть меньше часа трафика. Скопируйте нужный дамп до его вытеснения. После перезапуска начинается новый набор файлов, а архивы предыдущих запусков остаются на диске.

### Чтение сохранённого дампа

Если нужные соединения уже видны в Packmate после сбора через FIFO, просмотрите их в режиме `VIEW`. Повторный импорт тех же пакетов в ту же базу может создать дубликаты. [Сохранение соединений](https://gitlab.com/packmate/Packmate/-/blob/master/src/main/java/ru/serega6531/packmate/service/StreamService.java)

Для разбора нового интервала выберите **закрытый** файл из вывода скрипта в каталоге стартера. Если ротация продолжается, сначала сохраните отдельную копию файла в `./pcaps/`. Если Packmate сейчас читает FIFO, завершите этот сеанс и дождитесь появления последних соединений в интерфейсе.

В `.env` оставьте `PACKMATE_MODE=FILE` и IP вулнбокса. Укажите в `PACKMATE_PCAP_FILE` точное имя выбранного файла без префикса `./pcaps/`. Файл должен существовать до запуска контейнера. Выполните команды ниже при работающей базе.

```bash
docker compose up -d --force-recreate --no-deps packmate
docker compose logs -f packmate
```

В браузере проверьте список портов и нажмите **Начать анализ**. Строка `All packets processed` в журнале означает, что прочитан последний пакет. Закрытые соединения появятся в боковой панели выбранного сервиса. Для следующего дампа смените имя и повторите шаги. Для просмотра уже сохранённых соединений переключитесь в `VIEW` и пересоздайте приложение. [Руководство по интерфейсу](https://gitlab.com/packmate/Packmate/-/blob/master/docs/USAGE.md)

[^s4d-front]: Для корректной сборки фронтенда замените содержимое `server/docker/front/Dockerfile` в своей копии S4DFarm. Строка `RUN corepack use pnpm@8.x` выбирает нужную ветку pnpm до установки зависимостей.

    ```dockerfile
    FROM node:20-slim AS front-base
    ENV PNPM_HOME="/pnpm"
    ENV PATH="$PNPM_HOME:$PATH"
    RUN corepack enable

    COPY front /app
    WORKDIR /app

    FROM front-base AS front-build
    RUN corepack use pnpm@8.x
    RUN --mount=type=cache,id=pnpm,target=/pnpm/store pnpm install --frozen-lockfile
    RUN pnpm run build

    FROM nginx:1.21.0-alpine

    COPY ./docker/front/proxy_params /etc/nginx/proxy_params
    COPY ./docker/front/app.conf /etc/nginx/conf.d/default.conf
    COPY --from=front-build /app/dist /front
    ```
