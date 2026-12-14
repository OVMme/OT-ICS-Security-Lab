# runs in HMI: FC4 read IR108-109 (pressure, level); prints "p l" or ERR
exec 3<>/dev/tcp/192.168.95.2/502 2>/dev/null || { echo ERR; exit 0; }
printf '\x00\x31\x00\x00\x00\x06\x01\x04\x00\x6c\x00\x02' >&3
R=$(timeout 2 head -c 13 <&3 | od -An -tx1 | tr -s ' ' | sed 's/^ //'); exec 3<&- 3>&-
set -- $R; [ "$8" = "04" ] && echo "$(( 16#${10}${11} )) $(( 16#${12}${13} ))" || echo ERR
