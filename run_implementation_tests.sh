#!/bin/bash
# ============================================================================
# IMPLEMENTATION TESTING COMMANDS
# Run these commands and screenshot the output for your presentation
# ============================================================================

echo "==============================================="
echo "TEST 1: Round-Robin Pattern (12 requests)"
echo "==============================================="
for i in {1..12}; do
  backend=$(curl -k --http3 https://192.168.122.10:9443 2>/dev/null | grep -o "Backend Server [0-9]")
  printf "Request %2d → %s\n" $i "$backend"
  sleep 0.3
done

echo ""
echo "==============================================="
echo "TEST 2: Distribution (1000 requests)"
echo "==============================================="
echo "Running 1000 requests... (this takes ~2 minutes)"
for i in {1..1000}; do
  curl -k --http3 https://192.168.122.10:9443 2>/dev/null | grep -o "Backend Server [0-9]"
done | sort | uniq -c

echo ""
echo "==============================================="
echo "TEST 3: HTTP/3 Protocol Verification"
echo "==============================================="
curl -k -v --http3 https://192.168.122.10:9443/ 2>&1 | grep -E "Using HTTP|GET /|HTTP/3|alt-svc|x-backend|x-quic"

echo ""
echo "==============================================="
echo "TEST 4: Alt-Svc Header Check"
echo "==============================================="
curl -k -I https://192.168.122.10:9443/ 2>&1 | grep -i "http\|alt-svc"

echo ""
echo "==============================================="
echo "All tests completed!"
echo "==============================================="



