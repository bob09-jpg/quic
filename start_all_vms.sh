#!/bin/bash
# QUIC Load Balancer - 4 VM Startup Script
# This script starts all VMs and verifies the environment is ready

set -e

echo "╔══════════════════════════════════════════════════════════════════╗"
echo "║        Starting QUIC Load Balancer Environment (4 VMs)          ║"
echo "╚══════════════════════════════════════════════════════════════════╝"
echo ""

# Color codes
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# VM names (adjust these to match your actual VM names)
VM_LB="quic-lb"
VM_BACKEND1="quic-backend-1"
VM_BACKEND2="quic-backend-2"
VM_BACKEND3="quic-backend-3"

# IP addresses
IP_LB="192.168.122.10"
IP_BACKEND1="192.168.122.11"
IP_BACKEND2="192.168.122.12"
IP_BACKEND3="192.168.122.13"

# Ports
PORT_BACKEND1="8441"
PORT_BACKEND2="8442"
PORT_BACKEND3="8443"

echo "Step 1: Starting Virtual Machines..."
echo "────────────────────────────────────────────────────────────────────"

# Function to start a VM
start_vm() {
    local vm_name=$1
    echo -n "  Starting $vm_name... "
    
    # Check if VM exists
    if ! virsh list --all | grep -q "$vm_name"; then
        echo -e "${RED}NOT FOUND${NC}"
        echo "    VM '$vm_name' does not exist. Please create it first."
        return 1
    fi
    
    # Check if already running
    if virsh list --state-running | grep -q "$vm_name"; then
        echo -e "${YELLOW}ALREADY RUNNING${NC}"
        return 0
    fi
    
    # Start the VM
    if virsh start "$vm_name" > /dev/null 2>&1; then
        echo -e "${GREEN}STARTED${NC}"
        return 0
    else
        echo -e "${RED}FAILED${NC}"
        return 1
    fi
}

# Start all VMs
start_vm "$VM_LB"
start_vm "$VM_BACKEND1"
start_vm "$VM_BACKEND2"
start_vm "$VM_BACKEND3"

echo ""
echo "Step 2: Waiting for VMs to boot..."
echo "────────────────────────────────────────────────────────────────────"
echo "  Waiting 30 seconds for VMs to fully boot..."

for i in {30..1}; do
    echo -ne "  $i seconds remaining...\r"
    sleep 1
done
echo -e "  ${GREEN}Boot time complete!${NC}           "
echo ""

echo "Step 3: Checking Network Connectivity..."
echo "────────────────────────────────────────────────────────────────────"

# Function to check connectivity
check_ping() {
    local ip=$1
    local name=$2
    echo -n "  Checking $name ($ip)... "
    
    if ping -c 1 -W 3 "$ip" > /dev/null 2>&1; then
        echo -e "${GREEN}✓ REACHABLE${NC}"
        return 0
    else
        echo -e "${RED}✗ NOT REACHABLE${NC}"
        return 1
    fi
}

check_ping "$IP_LB" "Load Balancer"
check_ping "$IP_BACKEND1" "Backend 1"
check_ping "$IP_BACKEND2" "Backend 2"
check_ping "$IP_BACKEND3" "Backend 3"

echo ""
echo "Step 4: Checking Backend Services..."
echo "────────────────────────────────────────────────────────────────────"

# Function to check backend service
check_backend() {
    local ip=$1
    local port=$2
    local name=$3
    echo -n "  Checking $name (https://$ip:$port/)... "
    
    if timeout 5 curl -k -s -I "https://$ip:$port/" > /dev/null 2>&1; then
        echo -e "${GREEN}✓ RESPONDING${NC}"
        return 0
    else
        echo -e "${YELLOW}⚠ NOT RESPONDING${NC}"
        echo "    (Service might not be started yet - start it manually on the VM)"
        return 1
    fi
}

check_backend "$IP_BACKEND1" "$PORT_BACKEND1" "Backend 1"
check_backend "$IP_BACKEND2" "$PORT_BACKEND2" "Backend 2"
check_backend "$IP_BACKEND3" "$PORT_BACKEND3" "Backend 3"

echo ""
echo "Step 5: Environment Status Summary"
echo "────────────────────────────────────────────────────────────────────"

# Get VM list
echo "  Virtual Machines:"
virsh list --state-running | grep -E "(quic|backend)" || echo "    No QUIC VMs running"

echo ""
echo "  Network Configuration:"
echo "    Load Balancer:    $IP_LB"
echo "    Backend Server 1: $IP_BACKEND1:$PORT_BACKEND1"
echo "    Backend Server 2: $IP_BACKEND2:$PORT_BACKEND2"
echo "    Backend Server 3: $IP_BACKEND3:$PORT_BACKEND3"

echo ""
echo "╔══════════════════════════════════════════════════════════════════╗"
echo "║                    ENVIRONMENT READY                             ║"
echo "╚══════════════════════════════════════════════════════════════════╝"
echo ""
echo "Next Steps:"
echo "────────────────────────────────────────────────────────────────────"
echo ""
echo "1. If backend services are not responding, SSH to each backend"
echo "   and start the HTTP/3 server:"
echo ""
echo "   ssh user@$IP_BACKEND1"
echo "   ssh user@$IP_BACKEND2"
echo "   ssh user@$IP_BACKEND3"
echo ""
echo "2. Start the QUIC Load Balancer on your host machine:"
echo ""
echo "   cd /home/rith/intern/1/quic_"
echo "   go run main.go"
echo ""
echo "3. Open the dashboard:"
echo ""
echo "   google-chrome https://$IP_LB:9443"
echo ""
echo "4. Test the load balancer:"
echo ""
echo "   curl -k https://$IP_LB:9443/"
echo ""
echo "────────────────────────────────────────────────────────────────────"
echo ""
