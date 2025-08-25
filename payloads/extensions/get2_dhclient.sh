#!/bin/bash
# -----------------------------------------------------------------------------
# get2_dhclient.sh - Bash Bunny DHCP Client Extension (Cross-Platform, Auto-Detect Interface)
# Author: raf <raf@raf.org>
# Updated by: Taylor Christian Newsome
# Purpose:
#   - Switch from DHCP server mode to DHCP client mode.
#   - Auto-detect USB/Ethernet interface.
#   - Replace GET so TARGET_IP, TARGET_HOSTNAME, HOST_IP work.
#   - Works on Linux (Debian/Ubuntu) and macOS/OSX.
# License: GPLv2+
# -----------------------------------------------------------------------------

function DHCLIENT() {

    # Do nothing if GET isn't defined (get.sh hasn't been sourced yet)
    if ! declare -f GET >/dev/null; then
        echo "GET function not found. Source get.sh first."
        return
    fi

    # Do nothing if we've already patched GET
    if declare -f orig_GET >/dev/null; then
        return
    fi

    # Detect OS
    OS_TYPE=$(uname -s)

    # Auto-detect network interface
    case "$OS_TYPE" in
        Linux)
            IFACE=$(ip link show | awk -F: '/^[0-9]+: / && $2 !~ "lo|docker|veth|br-|tun|vmnet|virbr" {gsub(/ /,"",$2); print $2}' | head -n1)
            LEASE_PATH="/var/lib/dhcp/dhclient.leases"
            # Stop DHCP server if running
            if command -v systemctl >/dev/null; then
                sudo systemctl stop isc-dhcp-server 2>/dev/null
            fi
            # Bring interface down and up as DHCP client
            sudo ifdown "$IFACE" 2>/dev/null
            sudo dhclient "$IFACE" 2>/dev/null
            ;;
        Darwin)
            IFACE=$(networksetup -listallhardwareports | awk '/Device/ {print $2}' | grep -E 'en[0-9]+' | head -n1)
            LEASE_PATH="/var/db/dhcpclient/leases/*"
            # Stop built-in DHCP server (bootpd)
            if [ -x /usr/sbin/bootpd ]; then
                sudo launchctl unload /System/Library/LaunchDaemons/bootps.plist 2>/dev/null
            fi
            # Bring interface down and up as DHCP client
            sudo ifconfig "$IFACE" down 2>/dev/null
            sudo ipconfig set "$IFACE" DHCP 2>/dev/null
            ;;
        *)
            echo "Unsupported OS: $OS_TYPE"
            return
            ;;
    esac

    # Backup original GET function
    eval "$(declare -f GET | sed '1s/GET/orig_GET/')"
    export -f orig_GET

    # Replace GET so that TARGET_IP, TARGET_HOSTNAME, HOST_IP work
    function GET() {
        case "$1" in
            "TARGET_IP")
                export TARGET_IP=$(awk '/option routers/ { tip = substr($3,1,length($3)-1) } END { print tip }' $LEASE_PATH 2>/dev/null)
                ;;
            "TARGET_HOSTNAME")
                export TARGET_HOSTNAME=$(awk '/server-name/ { thn = substr($2,2,length($2)-3) } END { print thn }' $LEASE_PATH 2>/dev/null)
                ;;
            "HOST_IP")
                export HOST_IP=$(awk '/fixed-address/ { hip = substr($2,1,length($2)-1) } END { print hip }' $LEASE_PATH 2>/dev/null)
                ;;
            *)
                orig_GET "$1"
                ;;
        esac
    }
    export -f GET

    echo "DHCLIENT: Switched $IFACE to DHCP mode."
}

export -f DHCLIENT

# --------------------- USAGE ---------------------
# source get.sh
# source get2_dhclient.sh
# DHCLIENT
# -----------------------------------------------------------------------------
# Hak5-grade Bash Bunny Extension | Updated by Taylor Christian Newsome
# -----------------------------------------------------------------------------
