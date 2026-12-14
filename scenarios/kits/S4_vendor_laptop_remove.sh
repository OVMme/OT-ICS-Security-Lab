#!/bin/bash
# Scenario 4 containment/recovery: remove the unauthorised DMZ device
echo "S4 containment $(date -Is)"; docker rm -f vendor-laptop && echo removed; docker ps --format '{{.Names}}' | grep -c vendor-laptop || echo "vendor-laptop gone"
