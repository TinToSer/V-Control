# V-Control IT Administrator Guide

## ⚠️ LEGAL DISCLAIMER AND TERMS OF USE

**READ THIS CAREFULLY BEFORE USING V-CONTROL**

This software is provided "AS IS" without warranty of any kind, express or implied. The developers and distributors of V-Control:

- **ACCEPT NO LIABILITY** for any damages, data loss, security breaches, or legal consequences resulting from the use or misuse of this software
- **ARE NOT RESPONSIBLE** for any malicious, unauthorized, or illegal use of this tool
- **DO NOT ENDORSE** the use of this software for any purpose that violates applicable laws, regulations, or organizational policies
- **DISCLAIM ALL WARRANTIES** including merchantability, fitness for a particular purpose, and non-infringement

### Authorized Use Only

V-Control is a powerful remote administration tool designed EXCLUSIVELY for:
- Legitimate IT administration within organizations where you have proper authorization
- Systems and networks you own or have explicit written permission to manage
- Compliance with all applicable laws, regulations, and organizational policies

### Prohibited Uses

You are **STRICTLY PROHIBITED** from using V-Control for:
- Unauthorized access to computer systems or networks
- Any activity that violates local, state, federal, or international law
- Deployment on systems without proper authorization
- Circumventing security controls or access restrictions
- Any malicious or harmful purposes

**BY USING THIS SOFTWARE, YOU ACKNOWLEDGE:**
1. You have proper authorization to deploy and operate this tool
2. You accept full legal responsibility for all uses of this software
3. You agree to use this tool only for lawful purposes
4. You will comply with all applicable laws and regulations
5. The developers bear no responsibility for your actions

---

## Overview

V-Control is a lightweight remote system administration tool designed for Windows environments. It enables IT administrators to execute commands and gather information from multiple computers simultaneously across a network.

### System Architecture

V-Control consists of two components:

1. **Master.exe** - Management server with web interface
2. **Probe.exe** - Client agent deployed to managed systems

### Key Features

- **Centralized Management**: Control multiple systems from a single web interface
- **Real-time Command Execution**: Execute commands and receive responses immediately
- **Broadcast Communication**: Send commands to multiple systems simultaneously
- **Lightweight Design**: Minimal resource footprint on managed systems
- **Web-Based Interface**: Access management console from any browser

---

## System Requirements

### Master Server
- **Operating System**: Windows 7/8/10/11 or Windows Server 2012+
- **Network**: UDP port 40301 must be available
- **HTTP Port**: Port 14710 (fixed)
- **Firewall**: Must allow UDP broadcast and HTTP traffic

### Managed Systems (Probe)
- **Operating System**: Windows 7/8/10/11 or Windows Server 2012+
- **Network**: UDP port 40302 must be available
- **Firewall**: Must allow incoming UDP traffic on port 40302
- **Permissions**: Probe must run with appropriate privileges for command execution

---

## Installation and Deployment

### Deploying the Master Server

1. **Copy Master.exe** to your management workstation or server
2. **Configure Firewall Rules**:
   ```
   Allow outbound UDP on port 40301
   Allow inbound UDP on port 40301
   Allow inbound TCP on port 14710 (web interface)
   ```
3. **Run Master.exe** with administrative privileges:
   - Right-click Master.exe → "Run as administrator"
   - The web interface will start on `http://localhost:14710`

### Deploying Probe Agents

**IMPORTANT**: Only deploy Probe.exe to systems you are authorized to manage.

#### Option 1: Manual Deployment
1. Copy Probe.exe to each managed system
2. Configure firewall to allow UDP port 40302
3. Run Probe.exe with administrative privileges

#### Option 2: Group Policy Deployment
1. Place Probe.exe in a network share accessible by target systems
2. Create a Group Policy Object (GPO) to:
   - Copy Probe.exe to target systems (e.g., C:\Windows\System32\)
   - Configure firewall rules
   - Create a scheduled task or service to run Probe.exe at startup

#### Option 3: Software Deployment Tools
Use your organization's software deployment system (SCCM, PDQ Deploy, etc.) to:
- Deploy Probe.exe to target systems
- Configure firewall rules
- Set up Probe.exe to run as a service or startup application

### Configuring Windows Firewall

**On Master Server:**
```powershell
New-NetFirewallRule -DisplayName "V-Control Master UDP" -Direction Inbound -Protocol UDP -LocalPort 40301 -Action Allow
New-NetFirewallRule -DisplayName "V-Control Master Web" -Direction Inbound -Protocol TCP -LocalPort 14710 -Action Allow
```

**On Managed Systems (Probe):**
```powershell
New-NetFirewallRule -DisplayName "V-Control Probe" -Direction Inbound -Protocol UDP -LocalPort 40302 -Action Allow
```

---

## Using V-Control

### Accessing the Web Interface

1. Open a web browser
2. Navigate to: `http://<master-server-ip>:14710`
3. The V-Control dashboard will load

### Web Interface Overview

The interface consists of:
- **Command Input Section**: Enter target IP and command
- **Results Display**: Shows responses from managed systems
- **Timestamp Information**: Displays when responses were received
- **System Status**: Shows which systems have responded

### Executing Commands

#### Basic Command Execution

1. **Enter Target IP/Subnet**:
   - Single IP: `192.168.1.100`
   - Subnet broadcast: `192.168.1.255`
   - Specific subnet: `192.168.1.0`

2. **Enter Command**: Type the command name or custom command

3. **Click Execute**: The command will be broadcast to target systems

4. **View Results**: Responses appear in the results section with timestamps

### Pre-configured Commands

V-Control includes several built-in commands for common tasks:

| Command | Description | Windows Command |
|---------|-------------|-----------------|
| `hostname` | Display computer name | `hostname` |
| `macaddress` | Show MAC addresses | `getmac` |
| `tasklist` | List running processes | `tasklist` |
| `netstat` | Display network connections | `netstat -an` |
| `ipconfig` | Show network configuration | `ipconfig /all` |
| `reboot` | Restart computer immediately | `shutdown /r /f /t 0` |
| `shutdown` | Shut down computer immediately | `shutdown /s /f /t 0` |
| `wpe-reboot` | Reboot (WinPE environment) | `wpeutil reboot` |
| `wpe-shutdown` | Shutdown (WinPE environment) | `wpeutil shutdown` |

### Custom Commands

You can execute any valid Windows command:

**Examples:**
- `whoami` - Display current user
- `systeminfo` - Display detailed system information
- `dir C:\` - List directory contents
- `net user` - List user accounts
- `wmic bios get serialnumber` - Get system serial number

**Note**: Commands execute with the privileges of the Probe.exe process.

---

## Network Configuration

### Understanding UDP Broadcast

V-Control uses UDP broadcast for efficient communication:

- **Broadcast Address**: Sending to `x.x.x.255` reaches all systems in that subnet
- **Unicast Address**: Sending to a specific IP reaches only that system
- **Network Segmentation**: Broadcasts don't cross router boundaries by default

### Multi-Subnet Environments

For managing systems across multiple subnets:

1. **Option 1**: Run a Master server in each subnet
2. **Option 2**: Configure routers to forward UDP broadcasts (directed broadcasts)
3. **Option 3**: Target specific IP addresses instead of broadcast addresses

### Port Configuration

**Default Ports:**
- Master listens on UDP 40301 (command responses)
- Master web interface on TCP 14710
- Probe listens on UDP 40302 (commands)

**Changing the Web Port:**
The web interface port (14710) is currently fixed in the application. Contact your system administrator if a different port is required.

---

## Security Considerations

### ⚠️ CRITICAL SECURITY WARNINGS

1. **Encryption**: V-Control uses basic XOR encryption for communication. This is **NOT SECURE** against determined attackers. Deploy only on trusted networks.

2. **Authentication**: There is **NO AUTHENTICATION** on the web interface. Anyone with network access can execute commands.

3. **Authorization**: Probe.exe executes commands with **NO VERIFICATION**. Any system that can reach the Probe can execute commands.

### Security Best Practices

#### Network Security
- **Deploy on isolated management networks only**
- Use network segmentation to separate management traffic
- Implement firewall rules to restrict access to Master and Probe ports
- Consider VPN or encrypted tunnels for sensitive environments

#### Access Control
- **Restrict access to the Master web interface**:
  - Use host-based firewall rules to limit IP addresses
  - Deploy behind a reverse proxy with authentication
  - Use network access control (NAC) solutions

- **Limit Probe deployment**:
  - Deploy only to systems requiring remote management
  - Run Probe with minimum necessary privileges (though admin is often required)
  - Monitor Probe processes for unauthorized instances

#### Monitoring and Auditing
- **Log all command executions** (implement at network or system level)
- Monitor for unusual patterns or unauthorized commands
- Implement intrusion detection systems (IDS) to detect abuse
- Maintain audit trails of who accessed the Master interface

#### Defense in Depth
- Use V-Control as part of a layered security approach
- Implement additional authentication mechanisms at network level
- Use application whitelisting to control Probe execution
- Regular security assessments of systems running V-Control

---

## Troubleshooting

### Master Server Issues

**Web interface not accessible:**
- Verify Master.exe is running
- Check firewall rules on Master server
- Confirm port 14710 is not in use by another application
- Try accessing from localhost first: `http://localhost:14710`

**Commands not reaching Probes:**
- Verify UDP port 40301 is open on Master
- Check network connectivity to target subnet
- Confirm broadcast address is correct for target network
- Verify routers allow UDP traffic between Master and Probes

### Probe Client Issues

**Probe not responding to commands:**
- Verify Probe.exe is running on target system
- Check firewall rules on target system (UDP 40302)
- Confirm target system is on the correct subnet
- Verify network connectivity between Master and Probe

**Commands failing to execute:**
- Check that Probe.exe has sufficient privileges
- Verify the command syntax is correct for Windows
- Ensure required executables are in the system PATH
- Review Windows Event Logs for execution errors

### Network Diagnostics

**Testing connectivity:**
1. Ping target systems to verify basic network connectivity
2. Use `nmap` or similar tools to verify UDP ports are open
3. Check routing tables if crossing subnet boundaries
4. Verify no network security devices are blocking UDP traffic

**Broadcast troubleshooting:**
- Broadcasts only work within a single subnet
- Routers block broadcasts by default
- Use specific IP addresses to bypass broadcast limitations
- Consider directed broadcasts for multi-subnet environments

---

## Use Cases

### Legitimate IT Administration Scenarios

1. **System Inventory and Auditing**
   - Collect hostname, MAC address, and IP configuration
   - Gather system information for asset management
   - Verify installed software and running processes

2. **Remote Troubleshooting**
   - Check network connectivity and status
   - Review running processes and services
   - Collect diagnostic information

3. **Mass System Management**
   - Execute maintenance commands across multiple systems
   - Coordinate shutdowns or reboots during maintenance windows
   - Deploy configuration changes

4. **Lab and Testing Environments**
   - Manage test systems and virtual machines
   - Coordinate test scenarios across multiple systems
   - Reset environments between tests

5. **Deployment and Provisioning**
   - Verify system readiness during deployment
   - Coordinate actions during OS deployment (WinPE)
   - Validate post-deployment configurations

---

## Maintenance and Operations

### Starting and Stopping V-Control

**Master Server:**
- Start: Run Master.exe as administrator
- Stop: Close Master.exe or use Task Manager
- Service: Consider creating a Windows Service for production use

**Probe Clients:**
- Start: Run Probe.exe as administrator
- Stop: Close Probe.exe or use Task Manager
- Automatic: Configure as Windows Service or Scheduled Task for persistent operation

### Monitoring V-Control

**Monitor Master:**
- Check that Master.exe process is running
- Verify web interface is accessible
- Monitor network traffic on UDP 40301

**Monitor Probes:**
- Verify Probe.exe process is running on managed systems
- Check resource usage (should be minimal)
- Monitor for unexpected Probe instances

### Updating V-Control

1. Stop all Master and Probe instances
2. Backup existing executables
3. Replace with new versions
4. Restart services
5. Verify functionality with test commands

---

## Limitations and Known Issues

### Current Limitations

1. **No Authentication**: Web interface and command execution have no built-in authentication
2. **Weak Encryption**: XOR-based encryption provides minimal protection
3. **Fixed Ports**: Ports are hardcoded in the application
4. **No Command History**: No built-in logging or audit trail
5. **Broadcast Limitations**: Limited to single subnet unless routers are configured
6. **No Response Verification**: No confirmation that commands executed successfully
7. **Timing Considerations**: Fast command execution may result in response loss

### Design Considerations

- V-Control is designed for **trusted network environments**
- Focus is on **simplicity and speed** rather than enterprise-grade security
- Best suited for **small to medium deployments** in controlled environments
- **Not recommended** for Internet-exposed or high-security environments

---

## Support and Resources

### Getting Help

For technical issues or questions:
1. Review this documentation thoroughly
2. Check the Troubleshooting section
3. Verify network and firewall configurations
4. Contact your organization's IT department or the person who provided V-Control

### Best Practices Summary

✅ **DO:**
- Use only on authorized systems and networks
- Deploy on isolated management networks
- Implement additional security controls
- Monitor and audit usage
- Maintain documentation of deployment
- Test thoroughly in non-production environments first
- Keep executables in secure locations
- Restrict access to Master web interface

❌ **DO NOT:**
- Deploy without proper authorization
- Use on untrusted networks
- Expose Master web interface to the Internet
- Use for any illegal or unauthorized purposes
- Assume communications are secure
- Deploy without firewall protection
- Share access credentials or access to unverified personnel

---

## Appendix: Technical Specifications

### Communication Protocol
- **Transport**: UDP (User Datagram Protocol)
- **Encryption**: XOR cipher with random key
- **Message Flow**: 
  1. Master sends encrypted command to Probe(s)
  2. Probe decrypts and executes command
  3. Probe encrypts output and sends to Master
  4. Master decrypts and displays result

### Port Reference
| Component | Port | Protocol | Direction | Purpose |
|-----------|------|----------|-----------|---------|
| Master | 40301 | UDP | Inbound/Outbound | Command/Response |
| Master | 14710 | TCP | Inbound | Web Interface |
| Probe | 40302 | UDP | Inbound | Command Reception |

### Process Requirements
- **Master.exe**: Administrative privileges recommended for full functionality
- **Probe.exe**: Administrative privileges required for most system commands

### Performance Characteristics
- **Latency**: Typically < 1 second for local network
- **Throughput**: Limited by network bandwidth and command execution time
- **Scalability**: Tested with up to 100 concurrent Probes
- **Resource Usage**: Minimal CPU and memory footprint

---

**Document Version**: 1.0  
**Last Updated**: August 2026  
**For V-Control IT Administration**

**REMEMBER: With great power comes great responsibility. Use V-Control ethically and legally.**
