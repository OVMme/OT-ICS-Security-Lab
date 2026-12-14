# Modbus baseline - T2_modbus_dmz_side.pcap

- Capture window: 298.1 s; Modbus PDUs: 900 (450 requests, 450 responses)
- Clients (source of requests): ['192.168.90.107']
- Servers (answer on TCP/502): ['192.168.95.2']
- Unit IDs used: ['1']
- TCP client source ports seen: ['43138']
- Exceptions returned: 0

## Requests by function code

| FC | Name | Count | Rate (req/s) |
|---|---|---|---|
| 1 | Read Coils | 150 | 0.50 |
| 3 | Read Holding Registers | 150 | 0.50 |
| 4 | Read Input Registers | 150 | 0.50 |

## Distinct request signatures (client -> server, FC, start address, quantity) and polling interval

| Client | Server | FC | Start ref | Qty | Count | Mean interval (s) | Min | Max |
|---|---|---|---|---|---|---|---|---|
| 192.168.90.107 | 192.168.95.2 | 1 | 0 | 41 | 150 | 2.000 | 1.475 | 2.528 |
| 192.168.90.107 | 192.168.95.2 | 4 | 100 | 13 | 150 | 2.000 | 1.431 | 2.555 |
| 192.168.90.107 | 192.168.95.2 | 3 | 10 | 4 | 150 | 2.000 | 1.431 | 2.557 |

## Write operations (0)


## Sample of values read (cleartext) - last 10 responses

| Server->Client | FC | Register values (uint16) |
|---|---|---|
| 192.168.95.2->192.168.90.107 | 3 | 0,0,65535,65535 |
| 192.168.95.2->192.168.90.107 | 1 |  |
| 192.168.95.2->192.168.90.107 | 4 | 65535,41972,0,0,58240,52274,65535,27873,55311,28863,31216,1479,32839 |
| 192.168.95.2->192.168.90.107 | 3 | 0,0,65535,65535 |
| 192.168.95.2->192.168.90.107 | 1 |  |
| 192.168.95.2->192.168.90.107 | 4 | 65535,41972,0,0,0,0,65535,27865,55278,28848,31216,1477,32841 |
| 192.168.95.2->192.168.90.107 | 3 | 0,0,65535,65535 |
| 192.168.95.2->192.168.90.107 | 1 |  |
| 192.168.95.2->192.168.90.107 | 4 | 65535,41972,0,0,14719,13200,65535,27851,55225,28834,31216,1474,32843 |
| 192.168.95.2->192.168.90.107 | 3 | 0,0,65535,65535 |
