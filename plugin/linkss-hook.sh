# Z calendar opt-in hook. Leave LinkSS's return status unchanged.
if [ -d /mnt/us/extensions/calendar-native-control/native-at-boot ] && \
   [ ! -L /mnt/us/extensions/calendar-native-control/native-at-boot ] && \
   [ -f /mnt/us/extensions/calendar-native-control/native-daily-v4.sh ] && \
   [ ! -L /mnt/us/extensions/calendar-native-control/native-daily-v4.sh ]; then
    nohup /bin/sh /mnt/us/extensions/calendar-native-control/native-daily-v4.sh restore \
        </dev/null >/dev/null 2>&1 &
fi
