# Moodle + QUIC/HTTP3 Load Balancing Demo Script
## (After Slide Presentation)

## Setup Checklist (Before Demo - During Slide Presentation)
- [ ] All 4 VMs running
- [ ] Load balancer started on VM1
- [ ] 3 Moodle backends started on VM2, VM3, VM4
- [ ] Browser open to `https://192.168.122.10:9443` (login page ready)
- [ ] Terminal 1: Ready for curl round-robin test
- [ ] Terminal 2: Load balancer logs visible (`journalctl -u quic-lb -f`)
- [ ] Wireshark: Capturing on `udp.port == 9443` (already running)
- [ ] Code editor: main.go open at line 141 (CID generation function)

## Transition from Slides to Demo

**After your last slide, say**:

*"I've explained the theory and architecture in the slides. Now let me show you that this actually works with a real Moodle deployment."*

---

## Demo Flow (5-8 minutes)

### 1. Live Moodle Access - Proof It Works (1.5 min)

**Transition**: *"First, let me prove this isn't just theory - here's Moodle running through the QUIC load balancer."*

**Action**: Switch to browser (already at login page)

**Steps** (narrate while doing):
1. Login to Moodle
2. Navigate: Dashboard → Courses → Assignments
3. Open browser DevTools → Network tab
4. Show Connection ID in response headers:
   - `X-Quic-Connection-ID: 0x01234cbcdef4bcd`
   - `X-Backend-ID: 1`

**Say**: "Notice I'm accessing Moodle through the load balancer at port 9443. Session is maintained across page navigation because the Connection ID embeds the backend Server ID - no sticky sessions needed. This is what I explained in the slides about stateless routing."

**Point Out**:
- ✅ Session continuity across multiple pages
- ✅ Connection ID visible in headers (proving QUIC-LB is working)
- ✅ Fast page loads (QUIC/HTTP3 performance)

---

### 2. Round-Robin Distribution - Load Balancing in Action (1.5 min)

**Transition**: *"Now let me show the round-robin distribution I mentioned in the slides."*

**Action**: Switch to Terminal 1 (pre-typed command ready)
```bash
# Show round-robin distribution
for i in {1..12}; do 
    echo "Request $i:"
    curl -k --http3 https://192.168.122.10:9443/backend-info 2>/dev/null | grep -E "Backend|Server"
    sleep 0.5
done
```

**Expected Output**:
```
Request 1: Backend Server 1 (ID: 8441)
Request 2: Backend Server 2 (ID: 8442)
Request 3: Backend Server 3 (ID: 8443)
Request 4: Backend Server 1 (ID: 8441)
...
```

**Say**: "Each new connection gets assigned to the next backend in round-robin. You can see the load is distributed evenly - exactly as I showed in the architecture slide. Each connection gets a unique Connection ID with the backend Server ID embedded."

---

### 3. Connection ID Deep Dive - IETF Draft 20 Format (2 min)

**Transition**: *"Let me show you the Connection ID structure I explained in the slides."*

**Action**: Switch to Terminal 2 (load balancer logs already running)
```bash
# On VM1, show recent logs
journalctl -u quic-lb -n 50 --no-pager | grep "CID\|Connection"
```

**Show Connection ID Format**:
```
Connection ID: 0x01234cbcdef4bcd
               ││└──┴────┴─────┘
               ││      └─ Nonce (random, 5 bytes)
               │└─ Server ID (0x1234 = 4660 → Backend 1)
               └─ Config + Length (0x01)
```

**Explain Byte-by-Byte**:
- **Byte 0**: `[Config Rotation: 001][Length: 01000]` = `0x28`
- **Bytes 1-2**: Server ID = `0x1234` (Backend 1 at port 8441)
- **Bytes 3-7**: Random nonce for security

**Say**: "This is the IETF QUIC-LB Draft 20 format I showed in my slides. The load balancer extracts bytes 1-2 to get the Server ID, then routes directly to that backend. No state table needed - completely stateless routing."

**Optional** - Show in Wireshark (only if time permits):
- Point to capture window: "You can see the QUIC packets here"
- Highlight Destination Connection ID field
- "The Server ID is embedded right in the packet header"

---

### 4. Code Implementation - How It Works (1 min)

**Transition**: *"Let me quickly show you the implementation of what I explained in the technical slides."*

**Action**: Switch to code editor (main.go already open at line 141)

**CID Encoding** (main.go):
```go
func (e *QUICLBEncoder) EncodePlaintextCID(backendID uint16) {
    // First octet: [Config (3 bits)][Length (5 bits)]
    cid[0] = (e.config.ConfigRotationBits << 5) | lengthBits
    
    // Server ID embedding (Draft 20 Section 4.1)
    binary.BigEndian.PutUint16(cid[1:3], backendID)
    
    // Random nonce for privacy
    rand.Read(cid[3:])
}
```

**Stateless Routing**:
```go
func (qlb *QUICLBLoadBalancer) RouteByConnectionID(connectionID []byte) {
    // Extract config rotation bits
    configBits := (connectionID[0] >> 5) & 0x07
    
    // Decode Connection ID
    cidInfo := decoder.DecodeCID(connectionID)
    
    // Direct lookup - stateless!
    backend := backendMap[cidInfo.BackendID]
}
```

**Say**: "This implements everything I showed in the IETF compliance slide - the structured format, config rotation, stateless routing. All Draft 20 requirements are met."

**Key point**: *"The code is simple because the design is elegant - just extract 2 bytes and route. That's the power of the QUIC-LB approach."*

---

### 5. Scalability Test - Performance Validation (1 min)

**Transition**: *"Finally, let me demonstrate the scalability I mentioned."*

**Action**: Run concurrent load test (command pre-typed)
```bash
# Apache Bench with HTTP/3
h2load -n 1000 -c 50 -m 10 https://192.168.122.10:9443/
```

**Show**:
- Requests per second
- Distribution across backends (check logs)
- Zero failed requests
- Consistent response times

**Say**: "Stateless design means horizontal scalability - this is what I explained in the scalability slide. No session table bottleneck. The load balancer doesn't store connection state - just decodes the CID and routes. This can scale to thousands of backends."

---

### 6. Summary & Questions (30 sec)

**Transition**: *"That completes the demonstration. As you saw:"*

**Quick Recap**:
- ✅ Real Moodle working through QUIC/HTTP3 load balancer
- ✅ Round-robin distribution with even load spreading
- ✅ IETF Draft 20 Connection ID format in action
- ✅ Stateless routing - no session state needed
- ✅ Scalable performance with concurrent requests

**Closing**: *"I'm ready for questions."*

---

## Anticipated Questions After Demo

### Q1: "Why Layer 7 instead of pure Layer 4 as Draft 20 describes?"

**Answer** (reference your slides): 
"As I mentioned in the slides, I evaluated both approaches. I created a proof-of-concept Layer 4 implementation to understand the theoretical approach."

**Show** (if asked to elaborate): `quic-l4-full/custom-client.go`
```go
// Custom client that generates QUIC-LB formatted CIDs
func GenerateQUICLBConnectionID() {
    cid[0] = 0x07  // Config
    binary.BigEndian.PutUint16(cid[1:3], serverID)
    rand.Read(cid[3:])
}
```

**Explain**:
"Pure Layer 4 requires custom clients to generate QUIC-LB formatted Connection IDs. Standard browsers don't support this - they generate random CIDs."

**Reference your slide** (comparison table):
| Aspect | Pure Layer 4 | My Layer 7 Solution |
|--------|-------------|---------------------|
| Client Support | Custom only ❌ | Standard browsers ✅ |
| TLS Termination | No ❌ | Yes ✅ |
| Works with Moodle | No ❌ | Yes ✅ |
| QUIC-LB CID Format | Yes ✅ | Yes ✅ |
| Stateless Routing | Yes ✅ | Yes ✅ |
| Deployable Today | No ❌ | Yes ✅ |

**Say**: "I chose engineering practicality over theoretical purity - as I explained in my implementation slides. My Layer 7 approach works with real clients today while maintaining all the QUIC-LB CID format benefits."

---

### Q2: "What about the fallback algorithm for random CIDs?"
**A**: "As shown in the NTT Labs diagram in my slides, when clients send random Connection IDs initially, I use the `handleUnroutableCID()` function which implements round-robin selection. Once the backend responds with a QUIC-LB formatted CID, subsequent packets use stateless routing - exactly like the diagram showed."

### Q3: "How do you handle backend failures?"
**A**: "As I mentioned in the implementation slides, each backend has health checks. If a backend fails, unhealthy backends are excluded from routing, and the system falls back to another healthy backend. QUIC's connection migration features allow active connections to continue."

### Q4: "What's the performance impact compared to TCP?"
**A**: "As shown in my QUIC benefits slide, QUIC provides 0-RTT connection establishment for repeat visitors, better congestion control, and no head-of-line blocking. The CID-based routing adds minimal overhead - just extracting 2 bytes and a hash map lookup."

### Q5: "Can you support more than 3 backends?"
**A**: "Yes. As mentioned in the scalability slide, the Server ID field is 2 bytes (configurable 1-15 bytes per Draft 20), supporting up to 65,536 backends. I'm using 3 for demonstration, but it scales to thousands."

### Q6: "What about security? Isn't the Server ID exposed?"
**A**: "As shown in my security slide, I implemented all three Draft 20 algorithms:
- Plaintext (for demo/testing) ← what you just saw
- Stream-cipher (AES-128 encryption)
- Block-cipher (AES-ECB encryption)

For production deployment, encrypted modes protect the Server ID while maintaining stateless routing capability."

### Q7: "Did you test address migration?"

**A**: "Yes, the code includes migration detection (shown in the slides). The system detects port changes, network type switches (WiFi to cellular), and corporate network changes. QUIC's connection migration features ensure continuity during client mobility."

---

## If Demo Time is Limited (Compress to 3-5 minutes)

**Priority order**:
1. ✅ **MUST SHOW**: Live Moodle access (1 min) - proves it works
2. ✅ **MUST SHOW**: Round-robin distribution (1 min) - proves load balancing
3. ✅ **MUST SHOW**: Connection ID analysis (1.5 min) - proves IETF compliance
4. ⚠️ **IF TIME**: Code walkthrough (1 min)
5. ⚠️ **IF TIME**: Scalability test (30 sec)

**Minimum viable demo**: Items 1-3 = 3.5 minutes

---

## Technical Details (If Asked)

### Connection ID Structure
```
 0                   1                   2                   3
 0 1 2 3 4 5 6 7 8 9 0 1 2 3 4 5 6 7 8 9 0 1 2 3 4 5 6 7 8 9 0 1
+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+
|CR |  Length   |              Server ID (2 bytes)              |
+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+
|                        Nonce (5 bytes)                        |
+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+
|     Nonce     |
+-+-+-+-+-+-+-+-+

CR = Config Rotation (3 bits)
Length = CID Length encoding (5 bits)
Server ID = Backend identifier (2 bytes = 16 bits)
Nonce = Random value (5 bytes = 40 bits)
```

### Algorithm Comparison
| Algorithm | Security | Performance | Use Case |
|-----------|----------|-------------|----------|
| Plaintext | Low | Fastest | Development/Demo |
| Stream-cipher | High | Fast | Production (low latency) |
| Block-cipher | High | Medium | Production (high security) |

### Files to Reference
- `main.go` lines 141-179: CID generation
- `main.go` lines 638-670: Stateless routing
- `main.go` lines 1063-1090: Migration detection
- `quic-l4-full/`: Layer 4 proof-of-concept

---

## Demo Commands Reference

### Start Services
```bash
# VM1 - Load Balancer
sudo systemctl start quic-lb

# VM2-4 - Backends
sudo systemctl start moodle-backend
```

### Quick Tests
```bash
# Single request
curl -k --http3 https://192.168.122.10:9443/backend-info

# Round-robin test
for i in {1..9}; do curl -k --http3 https://192.168.122.10:9443/backend-info; done

# Load test
h2load -n 1000 -c 50 https://192.168.122.10:9443/
```

### Wireshark Filter
```
udp.port == 9443 && quic
```

### Log Monitoring
```bash
# Load balancer logs
journalctl -u quic-lb -f

# Backend logs
journalctl -u moodle-backend -f
```

---

## Demo Timing (After Slides)

### Full Demo (5-8 minutes)
- ⏱️ 1.5 min: Live Moodle access
- ⏱️ 1.5 min: Round-robin test  
- ⏱️ 2 min: Connection ID analysis
- ⏱️ 1 min: Code walkthrough
- ⏱️ 1 min: Scalability test
- ⏱️ 30 sec: Summary
**Total: ~7.5 minutes**

### Compressed Demo (3-4 minutes)
- ⏱️ 1 min: Live Moodle access
- ⏱️ 1 min: Round-robin test
- ⏱️ 1.5 min: Connection ID analysis
- ⏱️ 30 sec: Summary
**Total: ~4 minutes**

---

## Pre-Demo Preparation Checklist

**During your slide presentation** (while talking, have someone else or prepare beforehand):

✅ **Tab 1 - Browser**: 
   - Open to `https://192.168.122.10:9443`
   - Login credentials ready
   - DevTools Network tab open

✅ **Tab 2 - Terminal 1** (Round-robin test):
   ```bash
   # Pre-type this command (ready to press Enter)
   for i in {1..12}; do echo "Request $i:"; curl -k --http3 https://192.168.122.10:9443/backend-info 2>/dev/null | grep -E "Backend|Server"; sleep 0.5; done
   ```

✅ **Tab 3 - Terminal 2** (Load balancer logs):
   ```bash
   # Already running
   journalctl -u quic-lb -f | grep --color=auto "CID\|Backend\|Connection"
   ```

✅ **Tab 4 - VS Code**:
   - main.go open at line 141 (EncodePlaintextCID function)
   - Also have line 638 ready (RouteByConnectionID function)

✅ **Tab 5 - Wireshark** (optional):
   - Capturing on interface with filter: `udp.port == 9443 && quic`
   - At least a few packets captured

✅ **All VMs**:
   - Load balancer running and healthy
   - All 3 backends running and healthy
   - Test with one quick curl to verify everything works

---

## Slide-to-Demo Transition Script

**Your last slide should be**: "Implementation Summary" or "System Architecture"

**Then say**:

*"I've shown you the theory, the architecture, and the implementation approach in the slides. Now let me demonstrate that this actually works with a real Moodle deployment."*

**[Switch to browser window]**

*"Here is Moodle running through my QUIC/HTTP3 load balancer..."*

**[Begin Demo Section 1]**

---

## Post-Demo Transition to Q&A

**After showing scalability test, say**:

*"That completes my demonstration. As you just saw:*
- *✅ Real Moodle application working through the load balancer*
- *✅ Round-robin distribution spreading load evenly*  
- *✅ IETF Draft 20 Connection ID format in action*
- *✅ Stateless routing with no session state needed*
- *✅ Good performance under concurrent load*

*This validates what I presented in the slides - QUIC-LB can be practically implemented for real-world applications.*

*I'm ready for your questions."*

**[Wait for questions - use "Anticipated Questions" section above]**
