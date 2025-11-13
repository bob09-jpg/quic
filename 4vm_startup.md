# 🚀 QUIC Load Balancer - 4 VM Complete Startup Guide

**Last Updated:** November 7, 2025

This comprehensive guide explains how to start, configure, and test the complete QUIC Load Balancer system with 4 virtual machines.

---

## 📋 **System Overview**

| Component | VM Name | IP Address | Role | Port |
|-----------|---------|------------|------|------|
| Load Balancer | `quic-lb` | 192.168.122.10 | QUIC-LB Layer 4 | 9443 (HTTPS/HTTP3) |
| Backend 1 | `backend1` | 192.168.122.11 | HTTP/3 Server | 8441 (HTTPS/HTTP3) |
| Backend 2 | `backend2` | 192.168.122.12 | HTTP/3 Server | 8442 (HTTPS/HTTP3) |
| Backend 3 | `backend3` | 192.168.122.13 | HTTP/3 Server | 8443 (HTTPS/HTTP3) |

**Username for all VMs:** `ubuntu`

---

## 🌐 **Test HTTP/3 in Chrome**

To force Chrome to use HTTP/3 for ALL requests (not just the first one):

```bash
# Close any existing Chrome instances first
pkill chrome

# Start Chrome with HTTP/3 forced and fresh profile
google-chrome --enable-quic \
  --quic-version=h3-29 \
  --origin-to-force-quic-on=192.168.122.10:9443 \
  --user-data-dir=/tmp/chrome-h3-test \
  https://192.168.122.10:9443/
```

**Verify in Chrome DevTools:**
1. Press F12 → Network tab
2. Right-click column headers → Enable "Protocol" column
3. Reload page (Ctrl+R)
4. All requests should show **h3** in Protocol column

---

## 🎯 **Quick Start (Complete System)**

### **Step 1: Start All VMs**

```bash
# Start all 4 VMs
virsh start quic-lb
virsh start backend1
virsh start backend2
virsh start backend3

# Verify all are running
virsh list --all
```

**Expected Output:**
```
 Id   Name       State
---------------------------
 1    quic-lb    running
 2    backend1   running
 3    backend2   running
 4    backend3   running
```

### **Step 2: Start Backend Servers**

Open **3 separate terminals** and run each backend:

**Terminal 1 - Backend 1:**
```bash
ssh ubuntu@192.168.122.11
cd quic_
go run backend_server_moodle.go 1
```

**Terminal 2 - Backend 2:**
```bash
ssh ubuntu@192.168.122.12
cd quic_
go run backend_server_moodle.go 2
```

**Terminal 3 - Backend 3:**
```bash
ssh ubuntu@192.168.122.13
cd quic_
go run backend_server_moodle.go 3
```

**Expected Output (each backend):**
```
🚀 Backend X: HTTP/3 Server Starting
🌐 Backend X: Listening on :844X
✅ Backend X: Ready to serve requests
```

### **Step 3: Copy Updated main.go to Load Balancer**

From your host machine:
```bash
cd /home/rith/intern/1/quic_
scp main.go ubuntu@192.168.122.10:/home/ubuntu/quic_/
```

### **Step 4: Start Load Balancer**

**Terminal 4 - Load Balancer:**
```bash
ssh ubuntu@192.168.122.10
cd /home/ubuntu/quic_

# Kill any existing load balancer
pkill quic_lb

# Set TLS certificates
export TLS_CERT_FILE="$PWD/localhost+4.pem"
export TLS_KEY_FILE="$PWD/localhost+4-key.pem"

# Set backend URLs (HTTPS/HTTP3 backends)
export BACKEND_1_URL="https://192.168.122.11:8441"
export BACKEND_2_URL="https://192.168.122.12:8442"
export BACKEND_3_URL="https://192.168.122.13:8443"

# Build and run
go build -o quic_lb main.go
./quic_lb
```

**Expected Output:**
```
✅ QUIC-LB Draft 20 compliant load balancer initialized
✅ Added backend 1: https://192.168.122.11:8441
✅ Added backend 2: https://192.168.122.12:8442
✅ Added backend 3: https://192.168.122.13:8443
🚀 Enhanced HTTP/3 server starting...
🌐 Server is running - HTTP/2 on TCP:9443, HTTP/3 on UDP:9443
🏥 Enhanced Backend #1 ✅ UP
🏥 Enhanced Backend #2 ✅ UP
🏥 Enhanced Backend #3 ✅ UP
```

### **Step 5: Test Round-Robin Load Balancing**

From your **host machine**:
```bash
# Send 9 requests to test round-robin
for i in {1..9}; do
  echo -n "Request $i: "
  curl -k --http3 https://192.168.122.10:9443 2>/dev/null | grep -o "Backend Server [0-9]"
  sleep 0.5
done
```

**Expected Output:**
```
Request 1: Backend Server 1
Request 2: Backend Server 2
Request 3: Backend Server 3
Request 4: Backend Server 1
Request 5: Backend Server 2
Request 6: Backend Server 3
Request 7: Backend Server 1
Request 8: Backend Server 2
Request 9: Backend Server 3
```

**Check Load Balancer Logs** (in Terminal 4):
```
🔄 Round-robin selected backend 1 (https://192.168.122.11:8441) - index 0 of 3 healthy backends
🔄 Round-robin selected backend 2 (https://192.168.122.12:8442) - index 1 of 3 healthy backends
🔄 Round-robin selected backend 3 (https://192.168.122.13:8443) - index 2 of 3 healthy backends
```

---

## 📝 **Detailed Step-by-Step Procedures**

### **Procedure A: VM Management**

#### **A.1 Starting VMs Individually**

```bash
# Start load balancer first
virsh start quic-lb
# Start backends
virsh start backend1
virsh start backend2
virsh start backend3
```

#### **A.2 Checking VM Status**

```bash
# List all VMs
virsh list --all

# Check specific VM status
virsh domstate quic-lb
virsh domstate backend1
```

#### **A.3 Stopping VMs**

```bash
# Graceful shutdown (recommended)
virsh shutdown backend3
virsh shutdown backend2
virsh shutdown backend1
virsh shutdown quic-lb

# Force shutdown (if needed)
virsh destroy backend3
virsh destroy backend2
virsh destroy backend1
virsh destroy quic-lb
```

---

### **Procedure B: Certificates Setup**

#### **B.1 Copy Certificates to Load Balancer**

```bash
cd /home/rith/intern/1/quic_
scp localhost+4.pem localhost+4-key.pem ubuntu@192.168.122.10:/home/ubuntu/quic_/
```

#### **B.2 Copy Certificates to All Backends**

```bash
cd /home/rith/intern/1/quic_
scp localhost+4.pem localhost+4-key.pem ubuntu@192.168.122.11:/home/ubuntu/quic_/
scp localhost+4.pem localhost+4-key.pem ubuntu@192.168.122.12:/home/ubuntu/quic_/
scp localhost+4.pem localhost+4-key.pem ubuntu@192.168.122.13:/home/ubuntu/quic_/
```

#### **B.3 Verify Certificates on VMs**

```bash
# On each VM
ssh ubuntu@192.168.122.10
ls -la ~/quic_/localhost+4*
```

Expected:
```
-rw------- 1 ubuntu ubuntu 1704 localhost+4-key.pem
-rw-r--r-- 1 ubuntu ubuntu 1509 localhost+4.pem
```

---

### **Procedure C: Backend Server Configuration**

#### **C.1 Copy Backend Code to VMs**

```bash
cd /home/rith/intern/1/quic_
scp backend_server_quic.go ubuntu@192.168.122.11:/home/ubuntu/quic_/
scp backend_server_quic.go ubuntu@192.168.122.12:/home/ubuntu/quic_/
scp backend_server_quic.go ubuntu@192.168.122.13:/home/ubuntu/quic_/
```

#### **C.2 Start Backend Services**

**On Backend 1 (192.168.122.11):**
```bash
ssh ubuntu@192.168.122.11
cd quic_
pkill backend_server || true
go run backend_server_quic.go 1
```

**On Backend 2 (192.168.122.12):**
```bash
ssh ubuntu@192.168.122.12
cd quic_
pkill backend_server || true
go run backend_server_quic.go 2
```

**On Backend 3 (192.168.122.13):**
```bash
ssh ubuntu@192.168.122.13
cd quic_
pkill backend_server || true
go run backend_server_quic.go 3
```

#### **C.3 Verify Backends Are Running**

```bash
# Test from host machine
curl -k https://192.168.122.11:8441/health
curl -k https://192.168.122.12:8442/health
curl -k https://192.168.122.13:8443/health
```

Expected: Each should return `OK - Moodle Backend X`

---

### **Procedure D: Load Balancer Configuration**

#### **D.1 Set Environment Variables**

```bash
# SSH to load balancer
ssh ubuntu@192.168.122.10
cd /home/ubuntu/quic_

# Set TLS certificate paths
export TLS_CERT_FILE="$PWD/localhost+4.pem"
export TLS_KEY_FILE="$PWD/localhost+4-key.pem"

# Set backend URLs
export BACKEND_1_URL="https://192.168.122.11:8441"
export BACKEND_2_URL="https://192.168.122.12:8442"
export BACKEND_3_URL="https://192.168.122.13:8443"

# Verify
echo "TLS_CERT_FILE=$TLS_CERT_FILE"
echo "TLS_KEY_FILE=$TLS_KEY_FILE"
echo "BACKEND_1_URL=$BACKEND_1_URL"
echo "BACKEND_2_URL=$BACKEND_2_URL"
echo "BACKEND_3_URL=$BACKEND_3_URL"
```

#### **D.2 Build and Start Load Balancer**

```bash
# Stop any existing process
pkill quic_lb

# Build
go build -o quic_lb main.go

# Run
./quic_lb
```

#### **D.3 Verify Load Balancer Health**

Look for these log messages:
- ✅ `QUIC-LB Draft 20 compliant load balancer initialized`
- ✅ `Enhanced Backend #1 ✅ UP (HTTP/3)`
- ✅ `Enhanced Backend #2 ✅ UP (HTTP/3)`
- ✅ `Enhanced Backend #3 ✅ UP (HTTP/3)`

If you see `❌ DOWN` for any backend, check that backend's logs.

---

## 🧪 **Testing Procedures**

### **Test 1: Basic Connectivity**

```bash
# From host machine
ping -c 2 192.168.122.10
ping -c 2 192.168.122.11
ping -c 2 192.168.122.12
ping -c 2 192.168.122.13
```

### **Test 2: Backend Health Checks**

```bash
curl -k https://192.168.122.11:8441/health
curl -k https://192.168.122.12:8442/health
curl -k https://192.168.122.13:8443/health
```

### **Test 3: Load Balancer Access**

```bash
curl -k https://192.168.122.10:9443/
```

### **Test 4: Round-Robin Distribution**

```bash
for i in {1..9}; do
  echo "Request $i:"
  curl -k --http3 https://192.168.122.10:9443 2>/dev/null | grep "Backend Server"
  sleep 0.5
done
```

### **Test 5: HTTP/3 Protocol Verification**

```bash
# Check Alt-Svc header
curl -k -v https://192.168.122.10:9443/ 2>&1 | grep -i "alt-svc\|h3"
```

Expected: `alt-svc: h3=":9443"`

---

## 🔧 **Troubleshooting Guide**

### **Problem 1: VMs Won't Start**

```bash
# Check VM state
virsh domstate quic-lb

# Check for errors
virsh dominfo quic-lb

# Force stop and restart
virsh destroy quic-lb
sleep 2
virsh start quic-lb
```

### **Problem 2: Cannot SSH to VMs**

```bash
# Check if VMs have IPs
virsh net-dhcp-leases default

# Try console access
virsh console quic-lb
# Login and check: ip addr show
```

### **Problem 3: Backends Show ❌ DOWN**

**Check backend is running:**
```bash
ssh ubuntu@192.168.122.11
ps aux | grep backend_server
```

**Check backend is listening:**
```bash
ssh ubuntu@192.168.122.11
ss -tlnp | grep 8441
```

**Check backend logs:**
```bash
# Look at the terminal where you started backend_server_quic.go
```

**Restart backend:**
```bash
ssh ubuntu@192.168.122.11
cd quic_
pkill backend_server
go run backend_server_quic.go 1
```

### **Problem 4: Load Balancer Can't Reach Backends**

**Check environment variables:**
```bash
ssh ubuntu@192.168.122.10
env | grep BACKEND
```

**Test backend connectivity from load balancer:**
```bash
ssh ubuntu@192.168.122.10
curl -k https://192.168.122.11:8441/health
```

**Check certificates:**
```bash
ssh ubuntu@192.168.122.10
ls -la ~/quic_/localhost+4*
```

### **Problem 5: Round-Robin Not Working**

**Check load balancer logs:**
Look for lines like:
```
🔄 Round-robin selected backend 1...
🔄 Round-robin selected backend 2...
🔄 Round-robin selected backend 3...
```

If all requests go to same backend:
1. You may be reusing the same connection (browser caching)
2. Use `curl` with `--no-keepalive` flag
3. Clear browser cache between requests

---

## 📊 **System Monitoring**

### **Check VM Resource Usage**

```bash
# CPU and memory for all VMs
virsh domstats quic-lb
virsh domstats backend1
virsh domstats backend2
virsh domstats backend3

# Interactive monitoring
virt-top
```

### **Monitor Network Traffic**

```bash
# On load balancer VM
ssh ubuntu@192.168.122.10
sudo tcpdump -i any port 9443 -n
```

### **Check Backend Logs**

```bash
# Real-time logs on each backend terminal
# Look for: "GET / HTTP/3.0" entries
```

---

## 🛑 **Shutdown Procedures**

### **Graceful Shutdown (Recommended)**

```bash
# 1. Stop load balancer (Ctrl+C in Terminal 4)

# 2. Stop backends (Ctrl+C in Terminals 1, 2, 3)

# 3. Shutdown VMs
virsh shutdown backend3
virsh shutdown backend2
virsh shutdown backend1
virsh shutdown quic-lb

# 4. Wait for shutdown
sleep 15

# 5. Verify all stopped
virsh list --all
```

### **Force Shutdown (Emergency)**

```bash
virsh destroy backend3
virsh destroy backend2
virsh destroy backend1
virsh destroy quic-lb
```

---

## 💾 **Backup and Snapshots**

### **Create VM Snapshots**

```bash
# Create snapshots before making changes
virsh snapshot-create-as quic-lb "before-round-robin-fix"
virsh snapshot-create-as backend1 "working-state"
virsh snapshot-create-as backend2 "working-state"
virsh snapshot-create-as backend3 "working-state"

# List snapshots
virsh snapshot-list quic-lb

# Restore snapshot if needed
virsh snapshot-revert quic-lb "before-round-robin-fix"
```

---

## 📋 **Quick Reference Commands**

| Task | Command |
|------|---------|
| Start all VMs | `for vm in quic-lb backend1 backend2 backend3; do virsh start $vm; done` |
| Stop all VMs | `for vm in backend3 backend2 backend1 quic-lb; do virsh shutdown $vm; done` |
| List VMs | `virsh list --all` |
| SSH to LB | `ssh ubuntu@192.168.122.10` |
| SSH to Backend 1 | `ssh ubuntu@192.168.122.11` |
| Test round-robin | `for i in {1..9}; do curl -k --http3 https://192.168.122.10:9443 2>/dev/null \| grep "Backend Server"; sleep 0.5; done` |
| Check health | `curl -k https://192.168.122.10:9443/` |
| View LB logs | Check Terminal 4 where `./quic_lb` is running |

---

## ✅ **Pre-Demo Checklist**

Before your thesis presentation or demo:

- [ ] All 4 VMs are running (`virsh list`)
- [ ] All 3 backends respond to health checks
- [ ] Load balancer shows all backends ✅ UP
- [ ] Round-robin test shows 1→2→3→1→2→3 pattern
- [ ] Load balancer logs show round-robin selection messages
- [ ] HTTP/3 is working (check for `alt-svc: h3` header)
- [ ] Screenshots ready (round-robin logs, Wireshark captures)
- [ ] Backup plan: VM snapshots created

---

## 🎓 **For Your Thesis**

**Screenshots to Capture:**

1. Load balancer terminal showing round-robin logs
2. Round-robin test output showing 1→2→3 pattern
3. All backends showing ✅ UP status
4. Wireshark capture showing Connection ID encoding
5. Browser DevTools showing h3 protocol

**Key Points to Demonstrate:**

- ✅ Different clients go to different backends (not one client to 3 servers)
- ✅ Perfect round-robin rotation: 1→2→3→1→2→3
- ✅ End-to-end HTTP/3 encryption preserved
- ✅ Stateless routing via Connection ID
- ✅ All backends healthy and load distributed evenly

---

**System is ready for testing and demonstration! 🚀**
