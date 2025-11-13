#!/bin/bash

echo "🚀 Starting Chrome with HTTP/3 Support (Alt-Svc Discovery)"
echo "=========================================================="

# Kill any existing Chrome instances
pkill chrome 2>/dev/null
sleep 2

# Clear Chrome cache and QUIC session cache
rm -rf ~/.cache/google-chrome/Default/Cache/* 2>/dev/null
rm -rf ~/.config/google-chrome/Default/TransportSecurity 2>/dev/null

echo "✅ Cleared Chrome cache"
echo ""

# Start Chrome with HTTP/3 enabled (discover via Alt-Svc, not forced)
google-chrome \
  --enable-quic \
  https://192.168.122.10:9443/ &

echo ""
echo "✅ Chrome started with HTTP/3 enabled!"
echo ""
echo "📋 How HTTP/3 works with Alt-Svc:"
echo "   1. First request: Uses HTTP/2 (h2)"
echo "   2. Server responds with: Alt-Svc: h3=\":9443\""
echo "   3. Chrome learns server supports HTTP/3"
echo "   4. Subsequent requests: Use HTTP/3 (h3)"
echo ""
echo "📋 Verification steps:"
echo "   1. Press F12 (DevTools)"
echo "   2. Go to Network tab"
echo "   3. Right-click column headers → Enable 'Protocol' column"
echo "   4. First page load: Will show h2"
echo "   5. RELOAD page (Ctrl+R): Should show h3 for most/all requests"
echo "   6. Look for 'alt-svc' header in Response Headers"
echo ""
echo "💡 This is normal HTTP/3 discovery behavior!"
echo "   - First visit: h2 (HTTP/2)"
echo "   - After Alt-Svc: h3 (HTTP/3)"
echo ""
