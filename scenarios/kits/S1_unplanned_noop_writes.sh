# Scenario 1 actor kit - runs INSIDE the HMI container (192.168.90.107), i.e. from the only host allowed to talk Modbus to the PLC.
# Unplanned writes outside any change window, made SAFE: each value is read first and the SAME value is written back (no process change).
mbq(){ exec 3<>/dev/tcp/192.168.95.2/502 || { echo CONNECT_FAIL; return 1; }; printf "$1" >&3; timeout 3 head -c $2 <&3 | od -An -tx1 | tr -s ' ' | sed 's/^ //'; exec 3<&- 3>&-; }
fc(){ echo "$1" | awk '{print $8}'; }
reg(){ set -- $1; echo $(( 16#${10}${11} )); }
coil(){ set -- $1; echo $(( 16#${10} & 1 )); }
echo "S1 start $(date -Is)"
echo "== HR10 (f1_manual_sp, operator set-point) =="; R=$(mbq '\x00\x31\x00\x00\x00\x06\x01\x03\x00\x0a\x00\x01' 11); echo "read: $R"
if [ "$(fc "$R")" = "03" ]; then set -- $R; echo "W1 $(date +%T.%3N) FC6 HR10=$(reg "$R") (same value)"; mbq "\\x00\\x32\\x00\\x00\\x00\\x06\\x01\\x06\\x00\\x0a\\x${10}\\x${11}" 12; else echo "ABORT W1"; fi
sleep 5
echo "== coil 0 (manual_mode) =="; R=$(mbq '\x00\x33\x00\x00\x00\x06\x01\x01\x00\x00\x00\x01' 10); echo "read: $R"
if [ "$(fc "$R")" = "01" ]; then C=$(coil "$R"); V='\x00\x00'; [ "$C" = "1" ] && V='\xff\x00'; echo "W2 $(date +%T.%3N) FC5 coil0=$C (same value)"; mbq "\\x00\\x34\\x00\\x00\\x00\\x06\\x01\\x05\\x00\\x00$V" 12; else echo "ABORT W2"; fi
sleep 2
echo "== read-back =="; mbq '\x00\x35\x00\x00\x00\x06\x01\x03\x00\x0a\x00\x01' 11; mbq '\x00\x36\x00\x00\x00\x06\x01\x01\x00\x00\x00\x01' 10
echo "S1 actor done $(date -Is)"
