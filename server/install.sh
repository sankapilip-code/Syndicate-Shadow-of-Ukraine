#!/bin/bash
# Ставить посередника як окрему службу Ubuntu. Запуск: sudo bash install.sh [порт] [шлях до java]
# Прибрати все: sudo bash install.sh remove
set -e
NAME=syndicate-relay
DIR=/opt/$NAME
UNIT=/etc/systemd/system/$NAME.service
[ "$(id -u)" = 0 ] || { echo "Запусти через sudo: sudo bash install.sh"; exit 1; }

if [ "$1" = remove ]; then
	systemctl disable --now $NAME || true
	rm -f "$UNIT" "$DIR/relay.jar"
	rmdir "$DIR" 2>/dev/null || true
	systemctl daemon-reload
	echo "Прибрано. Якщо відкривав порт у ufw: sudo ufw delete allow 24566/udp"
	exit 0
fi

PORT=${1:-24566}
[[ "$PORT" =~ ^[0-9]+$ ]] && [ "$PORT" -ge 1024 ] && [ "$PORT" -le 65535 ] || { echo "Порт має бути від 1024 до 65535"; exit 1; }
JAVA=$(readlink -f "${2:-$(command -v java || true)}" || true)
if [ ! -x "$JAVA" ]; then
	echo "Не знайшов Java. Вкажи ту, з якою працює Minecraft: sudo bash install.sh $PORT /шлях/до/bin/java"
	exit 1
fi
if ! systemctl is-active --quiet $NAME && ss -Hlun "sport = :$PORT" | grep -q .; then
	echo "UDP-порт $PORT уже зайнятий. Вибери інший: sudo bash install.sh 24570"
	exit 1
fi

mkdir -p "$DIR"
install -m 644 "$(dirname "$0")/relay.jar" "$DIR/relay.jar"
# Окремий безправний користувач, обмаль пам'яті, жодного доступу до чужих файлів
cat > "$UNIT" <<U
[Unit]
Description=Syndicate co-op relay
After=network-online.target
Wants=network-online.target

[Service]
ExecStart="$JAVA" -Xmx32m -XX:+UseSerialGC -jar $DIR/relay.jar $PORT
DynamicUser=yes
Restart=always
RestartSec=5
MemoryMax=200M
CPUQuota=50%
NoNewPrivileges=yes
ProtectSystem=strict
ProtectHome=read-only
PrivateTmp=yes
PrivateDevices=yes

[Install]
WantedBy=multi-user.target
U
systemctl daemon-reload
systemctl enable $NAME
systemctl restart $NAME
sleep 2
if ! systemctl is-active --quiet $NAME; then
	echo "Не запустилось. Покажи ці рядки:"
	journalctl -u $NAME -n 15 --no-pager
	exit 1
fi
if command -v ufw >/dev/null && ufw status | grep -q "^Status: active"; then ufw allow "$PORT/udp"; fi
echo
echo "Працює на UDP-порту $PORT. Minecraft не зачеплено."
echo "Якщо в хостингу є свій фаєрвол або сервер стоїть удома за роутером, відкрий там UDP $PORT."
