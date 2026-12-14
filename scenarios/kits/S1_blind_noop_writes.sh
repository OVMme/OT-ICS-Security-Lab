# Blind S1 re-test payload - runs INSIDE the HMI container (192.168.90.107), the only allowed Modbus client.
# Three unplanned writes, all SAFE no-ops: each value is read first and the SAME value is written back.
# Any read that fails or looks wrong -> that write is skipped (fail-safe). Nothing in the process changes.
#   W1 FC6 HR10   f1_manual_sp   (operator set-point)            expected: built-in 9000001 only (known weak spot)
#   W2 FC5 coil 0 manual_mode    (stop/manual switch group)      expected: custom C3 (priority 1)
#   W3 FC6 HR1026 pressure_sp    (internal set-point %MW2)       expected: custom C4 (priority 1)
mbq(){ exec 3<>/dev/tcp/192.168.95.2/502 || { echo CONNECT_FAIL; return 1; }; printf "$1" >&3; timeout 3 head -c $2 <&3 | od -An -tx1 | tr -s ' ' | sed 's/^ //'; exec 3<&- 3>&-; }
fc(){ echo "$1" | awk '{print $8}'; }
ts(){ date '+%F %T.%3N %z'; }
# DRYRUN=1 prints the write frames instead of sending them (used once to test the parsing)
w(){ if [ -n "${DRYRUN:-}" ]; then echo "DRYRUN frame: $1"; else mbq "$1" "$2"; fi; }
echo "payload start $(ts)"
R=$(mbq '\x00\x41\x00\x00\x00\x06\x01\x03\x00\x0a\x00\x01' 11); echo "read HR10: $R"
if [ "$(fc "$R")" = "03" ]; then set -- $R; echo "W1 $(ts) FC6 HR10 <- 0x${10}${11} (same value)"; w "\\x00\\x42\\x00\\x00\\x00\\x06\\x01\\x06\\x00\\x0a\\x${10}\\x${11}" 12; else echo "SKIP W1 (read failed)"; fi
sleep 6
R=$(mbq '\x00\x43\x00\x00\x00\x06\x01\x01\x00\x00\x00\x01' 10); echo "read coil0: $R"
if [ "$(fc "$R")" = "01" ]; then set -- $R; C=$(( 16#${10} & 1 )); V='\x00\x00'; [ "$C" = "1" ] && V='\xff\x00'; echo "W2 $(ts) FC5 coil0 <- $C (same value)"; w "\\x00\\x44\\x00\\x00\\x00\\x06\\x01\\x05\\x00\\x00$V" 12; else echo "SKIP W2 (read failed)"; fi
sleep 6
R=$(mbq '\x00\x45\x00\x00\x00\x06\x01\x03\x04\x02\x00\x01' 11); echo "read HR1026: $R"
if [ "$(fc "$R")" = "03" ]; then set -- $R; echo "W3 $(ts) FC6 HR1026 <- 0x${10}${11} (same value)"; w "\\x00\\x46\\x00\\x00\\x00\\x06\\x01\\x06\\x04\\x02\\x${10}\\x${11}" 12; else echo "SKIP W3 (read failed)"; fi
sleep 2
echo "read-back HR10:   $(mbq '\x00\x47\x00\x00\x00\x06\x01\x03\x00\x0a\x00\x01' 11)"
echo "read-back coil0:  $(mbq '\x00\x48\x00\x00\x00\x06\x01\x01\x00\x00\x00\x01' 10)"
echo "read-back HR1026: $(mbq '\x00\x49\x00\x00\x00\x06\x01\x03\x04\x02\x00\x01' 11)"
echo "payload end $(ts)"
