# Converting to Pure Layer 4 QUIC Load Balancer

## ⚠️ Critical Understanding

**Pure Layer 4 QUIC-LB (as IETF Draft 20 describes) CANNOT work with:**
- ❌ Standard web browsers (Chrome, Firefox, Safari)
- ❌ Standard HTTP/3 clients (curl --http3)
- ❌ Moodle or any web application directly
- ❌ TLS termination at load balancer

**It CAN work with:**
- ✅ Custom QUIC clients that generate QUIC-LB formatted Connection IDs
- ✅ Pure packet forwarding (no application awareness)
- ✅ End-to-end encryption (client → backend directly)

---

## Architecture Comparison

### Current Layer 7 Architecture
```
Client (Chrome) 
    ↓ QUIC/HTTP3 (Random DCID: 0xABCDEF...)
Load Balancer (Layer 7)
    - Terminates TLS
    - Reads HTTP/3 requests
    - Generates QUIC-LB CID: 0x01234...
    - Routes via embedded Server ID
    ↓ QUIC/HTTP3
Backend (Moodle)
```

### Pure Layer 4 Architecture
```
Custom Client
    ↓ QUIC Initial (QUIC-LB formatted DCID: 0x01234...)
Load Balancer (Layer 4)
    - NO TLS termination
    - Reads only packet headers
    - Extracts Server ID from DCID
    - Forwards packet unchanged
    ↓ QUIC (end-to-end encrypted)
Backend (Must handle QUIC + TLS + Moodle)
```

---

## Code Changes Required

### 1. Replace main.go HTTP/3 Server

**Remove (lines ~2200-2305):**
```go
// All HTTP/3 server code
server := &http3.Server{...}
mux := http.NewServeMux()
httputil.NewSingleHostReverseProxy(...)
```

**Replace with:**
```go
package main

import (
    "encoding/binary"
    "fmt"
    "log"
    "net"
    "sync"
)

type Layer4LoadBalancer struct {
    conn            *net.UDPConn
    backends        []*Backend
    backendMap      map[uint16]*Backend
    fourTupleMap    map[string]*net.UDPAddr // client -> backend
    backendClientMap map[string]*net.UDPAddr // backend -> client
    mu              sync.RWMutex
}

func (lb *Layer4LoadBalancer) Start() error {
    addr := &net.UDPAddr{
        IP:   net.ParseIP("0.0.0.0"),
        Port: 9443,
    }
    
    conn, err := net.ListenUDP("udp", addr)
    if err != nil {
        return err
    }
    lb.conn = conn
    
    log.Printf("🚀 Layer 4 QUIC-LB started on UDP:9443")
    
    // Handle client -> backend packets
    go lb.handleClientPackets()
    
    // Handle backend -> client packets
    go lb.handleBackendPackets()
    
    return nil
}

func (lb *Layer4LoadBalancer) handleClientPackets() {
    buffer := make([]byte, 1500) // MTU size
    
    for {
        n, clientAddr, err := lb.conn.ReadFromUDP(buffer)
        if err != nil {
            log.Printf("Error reading: %v", err)
            continue
        }
        
        packet := make([]byte, n)
        copy(packet, buffer[:n])
        
        go lb.routePacket(packet, clientAddr)
    }
}

func (lb *Layer4LoadBalancer) routePacket(packet []byte, clientAddr *net.UDPAddr) {
    // Extract DCID from QUIC packet
    dcid := extractDCIDFromPacket(packet)
    if dcid == nil {
        log.Printf("❌ Failed to extract DCID")
        return
    }
    
    // Try to decode Server ID from DCID
    backend := lb.routeByConnectionID(dcid)
    if backend == nil {
        // Fallback: use 4-tuple routing
        backend = lb.route4Tuple(clientAddr)
    }
    
    // Forward packet to backend
    _, err := lb.conn.WriteToUDP(packet, backend.UDPAddr)
    if err != nil {
        log.Printf("❌ Failed to forward to backend: %v", err)
        return
    }
    
    // Track mapping for response
    lb.mu.Lock()
    clientKey := clientAddr.String()
    backendKey := backend.UDPAddr.String()
    lb.fourTupleMap[clientKey] = backend.UDPAddr
    lb.backendClientMap[backendKey] = clientAddr
    lb.mu.Unlock()
    
    log.Printf("📤 Client %s → Backend %s | %d bytes", 
        clientAddr, backend.Name, len(packet))
}

func (lb *Layer4LoadBalancer) handleBackendPackets() {
    buffer := make([]byte, 1500)
    
    for {
        n, backendAddr, err := lb.conn.ReadFromUDP(buffer)
        if err != nil {
            continue
        }
        
        packet := make([]byte, n)
        copy(packet, buffer[:n])
        
        // Find which client this response is for
        lb.mu.RLock()
        clientAddr := lb.backendClientMap[backendAddr.String()]
        lb.mu.RUnlock()
        
        if clientAddr == nil {
            log.Printf("⚠️  No client mapping for backend %s", backendAddr)
            continue
        }
        
        // Forward response to client
        _, err = lb.conn.WriteToUDP(packet, clientAddr)
        if err != nil {
            log.Printf("❌ Failed to forward to client: %v", err)
        }
        
        log.Printf("📥 Backend %s → Client %s | %d bytes",
            backendAddr, clientAddr, len(packet))
    }
}

func extractDCIDFromPacket(packet []byte) []byte {
    if len(packet) < 6 {
        return nil
    }
    
    // Check for Long Header (Initial, 0-RTT, Handshake, Retry)
    if packet[0]&0x80 != 0 {
        // Long Header format:
        // Byte 0: 1xxxxxxx (header form + type)
        // Bytes 1-4: Version
        // Byte 5: DCID Length
        dcidLen := int(packet[5])
        if len(packet) < 6+dcidLen {
            return nil
        }
        return packet[6 : 6+dcidLen]
    }
    
    // Short Header format (1-RTT packets)
    // Byte 0: 0xxxxxxx
    // Bytes 1-N: DCID (length from config)
    // Assuming 8-byte CID
    if len(packet) < 9 {
        return nil
    }
    return packet[1:9]
}

func (lb *Layer4LoadBalancer) routeByConnectionID(dcid []byte) *Backend {
    if len(dcid) < 3 {
        return nil
    }
    
    // Extract config rotation bits
    configBits := (dcid[0] >> 5) & 0x07
    
    // Check for unroutable CID (0b111)
    if configBits == 0x07 {
        return nil
    }
    
    // Extract Server ID (bytes 1-2 for 2-byte Server ID)
    if len(dcid) < 3 {
        return nil
    }
    
    serverID := binary.BigEndian.Uint16(dcid[1:3])
    
    lb.mu.RLock()
    backend := lb.backendMap[serverID]
    lb.mu.RUnlock()
    
    if backend != nil {
        log.Printf("✅ Stateless routing: CID Server ID=%d → %s", 
            serverID, backend.Name)
    }
    
    return backend
}

func (lb *Layer4LoadBalancer) route4Tuple(clientAddr *net.UDPAddr) *Backend {
    lb.mu.RLock()
    existing := lb.fourTupleMap[clientAddr.String()]
    lb.mu.RUnlock()
    
    if existing != nil {
        // Reuse existing mapping
        for _, backend := range lb.backends {
            if backend.UDPAddr.String() == existing.String() {
                return backend
            }
        }
    }
    
    // Round-robin selection
    if len(lb.backends) == 0 {
        return nil
    }
    
    backend := lb.backends[0] // Simple: first backend
    log.Printf("⚠️  4-tuple routing: %s → %s (random DCID)", 
        clientAddr, backend.Name)
    
    return backend
}
```

### 2. Backend Changes

**Backends must now:**
- Accept QUIC connections directly (not HTTP/3)
- Generate QUIC-LB formatted SCIDs
- Handle TLS handshakes
- Serve application

**Backend Layer 4 version:**
```go
package main

import (
    "context"
    "crypto/tls"
    "encoding/binary"
    "fmt"
    "log"
    "math/rand"
    
    "github.com/quic-go/quic-go"
)

type QUICLBConnectionIDGenerator struct {
    serverID uint16
}

func (g *QUICLBConnectionIDGenerator) GenerateConnectionID() (quic.ConnectionID, error) {
    cid := make([]byte, 8)
    
    // First byte: [Config: 001][Length: 01000] = 0x28
    cid[0] = (0x01 << 5) | 0x08
    
    // Bytes 1-2: Server ID
    binary.BigEndian.PutUint16(cid[1:3], g.serverID)
    
    // Bytes 3-7: Random nonce
    rand.Read(cid[3:])
    
    return quic.ConnectionID(cid), nil
}

func (g *QUICLBConnectionIDGenerator) ConnectionIDLen() int {
    return 8
}

func main() {
    serverID := uint16(4660) // Backend 1 = 0x1234
    
    tlsCert, _ := tls.LoadX509KeyPair("localhost+4.pem", "localhost+4-key.pem")
    
    quicConfig := &quic.Config{
        ConnectionIDGenerator: &QUICLBConnectionIDGenerator{
            serverID: serverID,
        },
    }
    
    listener, err := quic.ListenAddr(":8441", &tls.Config{
        Certificates: []tls.Certificate{tlsCert},
        NextProtos:   []string{"h3"},
    }, quicConfig)
    
    if err != nil {
        log.Fatal(err)
    }
    
    log.Printf("🚀 Backend with Server ID %d listening on :8441", serverID)
    
    for {
        conn, err := listener.Accept(context.Background())
        if err != nil {
            continue
        }
        
        log.Printf("✅ New connection: %s", conn.RemoteAddr())
        go handleConnection(conn)
    }
}

func handleConnection(conn quic.Connection) {
    stream, err := conn.AcceptStream(context.Background())
    if err != nil {
        return
    }
    defer stream.Close()
    
    // Read request
    buffer := make([]byte, 4096)
    n, _ := stream.Read(buffer)
    
    // Send response
    response := "HTTP/3 response from backend with QUIC-LB CID"
    stream.Write([]byte(response))
}
```

### 3. Custom Client Required

**Standard curl won't work. You need:**
```go
package main

import (
    "context"
    "crypto/tls"
    "encoding/binary"
    "fmt"
    "log"
    "math/rand"
    
    "github.com/quic-go/quic-go"
)

type QUICLBClientConnIDGenerator struct {
    targetServerID uint16
}

func (g *QUICLBClientConnIDGenerator) GenerateConnectionID() (quic.ConnectionID, error) {
    cid := make([]byte, 8)
    
    // First byte: Config + Length
    cid[0] = (0x01 << 5) | 0x08
    
    // Bytes 1-2: Server ID (which backend we want)
    binary.BigEndian.PutUint16(cid[1:3], g.targetServerID)
    
    // Bytes 3-7: Random nonce
    rand.Read(cid[3:])
    
    log.Printf("📝 Generated QUIC-LB DCID: %x (Server ID: %d)", cid, g.targetServerID)
    
    return quic.ConnectionID(cid), nil
}

func (g *QUICLBClientConnIDGenerator) ConnectionIDLen() int {
    return 8
}

func main() {
    // Connect to load balancer
    targetServerID := uint16(4660) // Want to reach backend 1
    
    quicConfig := &quic.Config{
        ConnectionIDGenerator: &QUICLBClientConnIDGenerator{
            targetServerID: targetServerID,
        },
    }
    
    conn, err := quic.DialAddr(context.Background(),
        "192.168.122.10:9443",
        &tls.Config{
            InsecureSkipVerify: true,
            NextProtos:         []string{"h3"},
        },
        quicConfig,
    )
    
    if err != nil {
        log.Fatal(err)
    }
    
    log.Printf("✅ Connected to load balancer")
    
    stream, _ := conn.OpenStreamSync(context.Background())
    
    // Send request
    stream.Write([]byte("GET / HTTP/1.1\r\n\r\n"))
    
    // Read response
    buffer := make([]byte, 4096)
    n, _ := stream.Read(buffer)
    
    fmt.Printf("Response: %s\n", buffer[:n])
}
```

---

## Why This Is Impractical

### 1. **No Standard Client Support**
- Chrome, Firefox, Safari, curl → All generate random DCIDs
- You need custom clients for every user

### 2. **No Application Access**
- Cannot browse Moodle in a web browser
- Cannot use standard HTTP/3 tools
- Cannot do health checks via HTTP

### 3. **Complex Backend Management**
- Each backend must implement QUIC server
- Each backend must generate QUIC-LB SCIDs
- Each backend must handle TLS

### 4. **Limited Observability**
- Cannot inspect HTTP requests
- Cannot see which URLs are accessed
- Cannot do content-based routing

---

## Recommendation

**Keep your current Layer 7 implementation because:**

1. ✅ Works with standard browsers (Chrome, Firefox)
2. ✅ Can serve Moodle to real users
3. ✅ Implements QUIC-LB Draft 20 CID format
4. ✅ Gets stateless routing benefits
5. ✅ Production deployable today

**For your thesis defense:**
- Explain Layer 4 is the theoretical ideal (IETF Draft 20)
- Show you understand it (reference this guide or quic-l4-full/)
- Justify Layer 7 as the pragmatic choice for real-world deployment
- Emphasize you implement all Draft 20 CID format innovations

---

## If You Still Want Layer 4 Demo

**Purpose:** Show understanding, not for production

**Use case:** 
- Create custom client + Layer 4 LB + backends
- Demo with your custom client only
- Explain "this proves I understand Layer 4, but can't serve Moodle"

**Repository:**
You already have this in `/home/rith/intern/1/quic-layer4-lb/` from earlier work.

---

## Summary Table

| Aspect | Layer 7 (Current) | Layer 4 (Pure) |
|--------|------------------|----------------|
| Client Support | ✅ Standard browsers | ❌ Custom clients only |
| Moodle Compatible | ✅ Yes | ❌ No |
| TLS Termination | ✅ Yes | ❌ No (end-to-end) |
| HTTP Inspection | ✅ Yes | ❌ No |
| QUIC-LB CID Format | ✅ Yes | ✅ Yes |
| Stateless Routing | ✅ Yes | ✅ Yes |
| Draft 20 Routing | ✅ Yes | ✅ Yes |
| Production Ready | ✅ Yes | ❌ No |
| Defense Value | ✅ Deployable solution | ⚠️ Proof of understanding |

**Your Layer 7 implementation is the RIGHT choice for your thesis.**
