# QUIC Load Balancer with IETF Draft 20 Implementation

**Author:** Rith  
**Project:** Moodle + QUIC/HTTP3 with Load Balancing  
**Standard:** IETF QUIC-LB Draft 20 Compliant

---

## 📁 Project Structure

```
quic_/
├── main.go                      # Main QUIC-LB load balancer (Layer 7)
├── backend_server_quic.go       # HTTP/3 backend server
├── backend_server_moodle.go     # Moodle-specific backend server
├── go.mod                       # Go module dependencies
├── go.sum                       # Dependency checksums
│
├── localhost+4.pem              # TLS certificate
├── localhost+4-key.pem          # TLS private key
├── rootCA.pem                   # Root CA certificate
│
├── 4vm_startup.md               # Complete VM startup guide
├── DEMO_SCRIPT.md               # Thesis demo script (after slides)
├── README.md                    # This file
│
├── start_all_vms.sh             # Start all 4 VMs
├── start_backends.sh            # Start backend servers
├── start_lb_http3.sh            # Start load balancer
├── test_h3.sh                   # HTTP/3 verification test
├── test_roundrobin.sh           # Round-robin distribution test
├── run_implementation_tests.sh  # Complete implementation tests
│
├── static/                      # Static web content
│   └── index.html
├── ws/                          # Wireshark captures
│   ├── quic-handshake-wireshark.pcapng
│   ├── tcp-handshake-clean.pcapng
│   └── *.png                    # Packet capture screenshots
├── thesis/                      # LaTeX thesis files
│   ├── THESIS.tex
│   └── main/                    # Thesis chapters
└── moodle_config.php            # Moodle configuration
```

---

## 🎯 Key Components

### **Main Load Balancer** (`main.go`)
- **Type:** Layer 7 HTTP/3 Load Balancer
- **IETF Compliance:** QUIC-LB Draft 20 Connection ID encoding
- **Features:**
  - Stateless routing via embedded Server ID
  - 3 encoding algorithms (plaintext, stream-cipher, block-cipher)
  - Config rotation support (3-bit field)
  - Length self-encoding (FirstOctetEncodesCIDLen)
  - Address migration detection
  - Health checks for backends
  - Round-robin load distribution

### **Backend Servers**
- `backend_server_quic.go` - Generic HTTP/3 backend
- `backend_server_moodle.go` - Moodle application backend

### **Test Scripts**
- `test_h3.sh` - Verify HTTP/3 protocol usage
- `test_roundrobin.sh` - Verify round-robin distribution (1→2→3 pattern)
- `run_implementation_tests.sh` - Complete system tests

---

## 🚀 Quick Start

### **1. Start All VMs**
```bash
./start_all_vms.sh
```

### **2. Start Backend Servers**
```bash
# Terminal 1: Backend 1
ssh ubuntu@192.168.122.11
cd quic_
go run backend_server_moodle.go 1

# Terminal 2: Backend 2
ssh ubuntu@192.168.122.12
cd quic_
go run backend_server_moodle.go 2

# Terminal 3: Backend 3
ssh ubuntu@192.168.122.13
cd quic_
go run backend_server_moodle.go 3
```

### **3. Start Load Balancer**
```bash
# Terminal 4: Load Balancer
ssh ubuntu@192.168.122.10
cd quic_
./start_lb_http3.sh
```

### **4. Test**
```bash
# Round-robin test
./test_roundrobin.sh

# HTTP/3 verification
./test_h3.sh
```

For complete instructions, see **4vm_startup.md**

---

## 📊 System Architecture

| Component | VM | IP | Port | Role |
|-----------|----|----|------|------|
| Load Balancer | quic-lb | 192.168.122.10 | 9443 | QUIC-LB Layer 7 |
| Backend 1 | backend1 | 192.168.122.11 | 8441 | HTTP/3 Server |
| Backend 2 | backend2 | 192.168.122.12 | 8442 | HTTP/3 Server |
| Backend 3 | backend3 | 192.168.122.13 | 8443 | HTTP/3 Server |

---

## 🎓 Thesis Demo

See **DEMO_SCRIPT.md** for complete demonstration guide (designed to follow slide presentation).

**Key Demo Points:**
1. Live Moodle access through QUIC-LB
2. Round-robin distribution (1→2→3→1 pattern)
3. Connection ID analysis (IETF Draft 20 format)
4. Code implementation walkthrough
5. Scalability test

---

## 🔬 IETF QUIC-LB Draft 20 Compliance

**Connection ID Format:**
```
 0                   1                   2                   3
 0 1 2 3 4 5 6 7 8 9 0 1 2 3 4 5 6 7 8 9 0 1 2 3 4 5 6 7 8 9 0 1
+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+
|CR |  Length   |              Server ID (2 bytes)              |
+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+
|                        Nonce (5 bytes)                        |
+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+
```

**Compliance Checklist:**
- ✅ Structured CID format (Section 3)
- ✅ Config rotation (3-bit field)
- ✅ Length self-encoding (FirstOctetEncodesCIDLen)
- ✅ Server ID embedding (1-15 bytes configurable)
- ✅ Three algorithms (plaintext, stream-cipher, block-cipher)
- ✅ Address migration detection
- ✅ Stateless routing
- ✅ Fallback for unroutable CIDs

---

## 📝 Important Files for Thesis

### **Code Implementation:**
- `main.go` lines 141-179: CID generation (EncodePlaintextCID)
- `main.go` lines 638-670: Stateless routing (RouteByConnectionID)
- `main.go` lines 1063-1090: Address migration detection

### **Documentation:**
- `DEMO_SCRIPT.md` - Complete demo walkthrough
- `4vm_startup.md` - System setup and troubleshooting
- `ws/` - Wireshark captures for analysis

### **Test Results:**
- `test_roundrobin.sh` - Shows 1→2→3 distribution pattern
- `test_h3.sh` - Proves HTTP/3 end-to-end

---

## 🛠️ Development Commands

```bash
# Build load balancer
go build -o main main.go

# Run load balancer locally (requires backends)
./main

# Run tests
go test -v

# Format code
go fmt ./...

# Check for errors
go vet ./...
```

---

## 📚 References

- **IETF QUIC-LB Draft 20:** https://datatracker.ietf.org/doc/draft-ietf-quic-load-balancers/
- **NTT Labs Article:** https://medium.com/nttlabs/quic-load-balancer-design-82c5fbae8305
- **QUIC-Go Library:** https://github.com/quic-go/quic-go

---

## ⚠️ Layer 7 vs Layer 4 Note

**This project implements Layer 7 (HTTP/3) load balancing with QUIC-LB Draft 20 Connection ID encoding.**

**Why Layer 7?**
- Works with standard browsers (no custom client needed)
- TLS termination support (required for Moodle)
- Deployable in production today
- Maintains QUIC-LB CID format benefits (stateless routing)

**Draft 20 describes pure Layer 4**, but requires custom clients to generate QUIC-LB formatted Connection IDs. This hybrid approach provides practical deployment while maintaining all CID format innovations.

---

**Project Status:** ✅ Production Ready  
**Last Updated:** November 13, 2025
