#!/bin/bash
# Run this script on the load balancer VM to start with HTTP/3 end-to-end

cd /home/ubuntu/quic_

# Stop any existing load balancer
echo "🛑 Stopping existing load balancer..."
pkill quic_lb

# Set environment variables for TLS certificates
echo "🔐 Setting certificate paths..."
export TLS_CERT_FILE="$PWD/localhost+4.pem"
export TLS_KEY_FILE="$PWD/localhost+4-key.pem"

# IMPORTANT: Set HTTPS backend URLs for HTTP/3 end-to-end
echo "🚀 Configuring HTTP/3 backends..."
export BACKEND_1_URL="https://192.168.122.11:8441"
export BACKEND_2_URL="https://192.168.122.12:8442"
export BACKEND_3_URL="https://192.168.122.13:8443"

echo ""
echo "📋 Configuration Summary:"
echo "  TLS_CERT_FILE: $TLS_CERT_FILE"
echo "  TLS_KEY_FILE: $TLS_KEY_FILE"
echo "  BACKEND_1_URL: $BACKEND_1_URL"
echo "  BACKEND_2_URL: $BACKEND_2_URL"
echo "  BACKEND_3_URL: $BACKEND_3_URL"
echo ""

# Build the load balancer
echo "🔨 Building load balancer..."
go build -o quic_lb main.go

if [ $? -eq 0 ]; then
    echo "✅ Build successful!"
    echo ""
    echo "🚀 Starting QUIC Load Balancer with HTTP/3 end-to-end..."
    echo "📊 Look for these messages:"
    echo "   ✅ '🚀 Configured HTTP/3 transport for backend: https://192.168.122.11:8441'"
    echo "   ✅ '🚀 Configured HTTP/3 transport for backend: https://192.168.122.12:8442'"
    echo "   ✅ '🚀 Configured HTTP/3 transport for backend: https://192.168.122.13:8443'"
    echo ""
    echo "❌ If you see '⚠️ Backend http://localhost:... is not HTTPS' - environment vars failed!"
    echo ""
    echo "Press Ctrl+C to stop the load balancer"
    echo "=================================================="
    echo ""
    ./quic_lb
else
    echo "❌ Build failed!"
    exit 1
fi
