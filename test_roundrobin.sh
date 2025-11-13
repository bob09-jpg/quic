#!/bin/bash

echo "🧪 QUIC Load Balancer - Round-Robin Test"
echo "========================================="
echo ""

# Colors for output
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Test 1: Check if all services are running
echo "📋 Step 1: Checking if all services are running..."
echo ""

# Check load balancer
echo -n "Load Balancer (192.168.122.10:9443): "
if curl -k -s -m 2 https://192.168.122.10:9443/health &>/dev/null; then
    echo -e "${GREEN}✅ Running${NC}"
else
    echo -e "${RED}❌ NOT Running${NC}"
    echo "Start it: ssh ubuntu@192.168.122.10 'cd quic_ && ./quic_lb'"
fi

# Check backends
for i in 1 2 3; do
    ip="192.168.122.1$i"
    port="844$i"
    echo -n "Backend $i ($ip:$port): "
    if curl -k -s -m 2 https://$ip:$port/health 2>/dev/null | grep -q "OK"; then
        echo -e "${GREEN}✅ Running${NC}"
    else
        echo -e "${RED}❌ NOT Running${NC}"
        echo "   Start it: ssh ubuntu@$ip 'cd quic_ && go run backend_server_quic.go $i'"
    fi
done

echo ""
echo "========================================="
echo ""

# Test 2: Send multiple requests to test round-robin
echo "📋 Step 2: Testing Round-Robin Load Distribution"
echo "Sending 9 requests to see the rotation pattern..."
echo ""

for i in {1..9}; do
    echo -n "Request $i: "
    
    # Make request and extract backend info
    response=$(curl -k -s https://192.168.122.10:9443/ 2>/dev/null)
    
    # Try to find which backend served the request
    if echo "$response" | grep -q "Backend Server 1"; then
        echo -e "${GREEN}Backend 1${NC}"
    elif echo "$response" | grep -q "Backend Server 2"; then
        echo -e "${YELLOW}Backend 2${NC}"
    elif echo "$response" | grep -q "Backend Server 3"; then
        echo -e "${RED}Backend 3${NC}"
    else
        # Try to get from X-Backend-ID header
        backend_id=$(curl -k -s -I https://192.168.122.10:9443/ 2>/dev/null | grep -i "X-Backend-ID" | cut -d: -f2 | tr -d ' \r')
        if [ -n "$backend_id" ]; then
            echo "Backend $backend_id (from header)"
        else
            echo "⚠️  Could not determine backend"
        fi
    fi
    
    sleep 0.3
done

echo ""
echo "========================================="
echo ""

# Test 3: Check HTTP/3 support
echo "📋 Step 3: Checking HTTP/3 Advertisement"
echo ""

alt_svc=$(curl -k -s -I https://192.168.122.10:9443/ 2>/dev/null | grep -i "alt-svc" | head -1)
if echo "$alt_svc" | grep -q "h3"; then
    echo -e "${GREEN}✅ HTTP/3 is advertised:${NC}"
    echo "   $alt_svc"
else
    echo -e "${RED}❌ HTTP/3 NOT advertised${NC}"
fi

echo ""
echo "========================================="
echo ""

# Test 4: Show load balancer logs hint
echo "📋 Step 4: View Load Balancer Logs"
echo ""
echo "To see the actual round-robin selection in action:"
echo -e "${YELLOW}ssh ubuntu@192.168.122.10${NC}"
echo ""
echo "Look for lines like:"
echo "  🔄 Round-robin selected backend 1 (https://192.168.122.11:8441)"
echo "  🔄 Round-robin selected backend 2 (https://192.168.122.12:8442)"
echo "  🔄 Round-robin selected backend 3 (https://192.168.122.13:8443)"
echo ""

echo "========================================="
echo ""
echo "✅ Test Complete!"
echo ""
echo "Expected Result: Requests should rotate 1→2→3→1→2→3..."
echo ""
