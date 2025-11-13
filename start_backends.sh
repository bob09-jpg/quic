#!/bin/bash
# Script to start all 3 backend servers

echo "🚀 Starting QUIC Backend Servers..."

# Kill any existing backend processes
pkill -f "backend_server.go"

# Start Backend 1
echo "Starting Backend 1 on port 8441..."
cd /home/rith/intern/1/quic_
go run backend_server.go 1 > backend1.log 2>&1 &
BACKEND1_PID=$!
echo "  Backend 1 started (PID: $BACKEND1_PID)"

# Start Backend 2
echo "Starting Backend 2 on port 8442..."
go run backend_server.go 2 > backend2.log 2>&1 &
BACKEND2_PID=$!
echo "  Backend 2 started (PID: $BACKEND2_PID)"

# Start Backend 3
echo "Starting Backend 3 on port 8443..."
go run backend_server.go 3 > backend3.log 2>&1 &
BACKEND3_PID=$!
echo "  Backend 3 started (PID: $BACKEND3_PID)"

# Wait for servers to start
echo ""
echo "⏳ Waiting for backends to initialize..."
sleep 3

# Test each backend
echo ""
echo "🔍 Testing backends..."
for port in 8441 8442 8443; do
    if curl -k -s -m 2 "https://localhost:$port/health" > /dev/null 2>&1; then
        echo "  ✅ Backend on port $port is responding"
    else
        echo "  ❌ Backend on port $port is NOT responding"
    fi
done

echo ""
echo "📊 Backend Processes:"
ps aux | grep -E "backend_server.go [123]" | grep -v grep

echo ""
echo "📝 Logs saved to:"
echo "  - backend1.log"
echo "  - backend2.log"
echo "  - backend3.log"

echo ""
echo "To view logs in real-time:"
echo "  tail -f backend1.log"
echo ""
echo "To stop all backends:"
echo "  pkill -f 'backend_server.go'"
