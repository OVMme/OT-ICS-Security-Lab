# Modbus baseline - T3_modbus_after_firewall.pcap

- Capture window: 296.1 s; Modbus PDUs: 894 (447 requests, 447 responses)
- Clients (source of requests): ['192.168.90.107']
- Servers (answer on TCP/502): ['192.168.95.2']
- Unit IDs used: ['1']
- TCP client source ports seen: ['43138']
- Exceptions returned: 0

## Requests by function code

| FC | Name | Count | Rate (req/s) |
|---|---|---|---|
| 1 | Read Coils | 149 | 0.50 |
| 3 | Read Holding Registers | 149 | 0.50 |
| 4 | Read Input Registers | 149 | 0.50 |

## Distinct request signatures (client -> server, FC, start address, quantity) and polling interval

| Client | Server | FC | Start ref | Qty | Count | Mean interval (s) | Min | Max |
|---|---|---|---|---|---|---|---|---|
| 192.168.90.107 | 192.168.95.2 | 1 | 0 | 41 | 149 | 2.000 | 1.768 | 2.231 |
| 192.168.90.107 | 192.168.95.2 | 4 | 100 | 13 | 149 | 2.000 | 1.771 | 2.266 |
| 192.168.90.107 | 192.168.95.2 | 3 | 10 | 4 | 149 | 2.000 | 1.769 | 2.268 |

## Write operations (0)


## Sample of values read (cleartext) - last 10 responses

| Server->Client | FC | Register values (uint16) |
|---|---|---|
| 192.168.95.2->192.168.90.107 | 3 | 0,0,65535,65535 |
| 192.168.95.2->192.168.90.107 | 1 |  |
| 192.168.95.2->192.168.90.107 | 4 | 65535,41972,0,0,19456,17433,30133,12794,55176,28919,31241,609,33683 |
| 192.168.95.2->192.168.90.107 | 3 | 0,0,65535,65535 |
| 192.168.95.2->192.168.90.107 | 1 |  |
| 192.168.95.2->192.168.90.107 | 4 | 65535,41972,0,0,0,0,36892,15680,55226,28920,31241,609,33684 |
| 192.168.95.2->192.168.90.107 | 3 | 0,0,65535,65535 |
| 192.168.95.2->192.168.90.107 | 1 |  |
| 192.168.95.2->192.168.90.107 | 4 | 65535,41972,0,0,49279,44241,42801,18208,55342,28918,31241,609,33684 |
| 192.168.95.2->192.168.90.107 | 3 | 0,0,65535,65535 |
