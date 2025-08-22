# Port Scanner Script for Windows 11 Home
# Scan all active ports without external libraries

Write-Host "=== WINDOWS 11 PORT SCANNER ===" -ForegroundColor Cyan
Write-Host "Scanning all active ports on localhost..." -ForegroundColor Yellow
Write-Host ""

# Function to scan TCP ports
function Scan-TCPPorts {
    Write-Host "[TCP PORTS SCAN]" -ForegroundColor Green
    Write-Host "Port`tStatus`tProcess" -ForegroundColor White
    Write-Host "----`t------`t-------" -ForegroundColor White
    
    # Get all TCP connections
    $tcpConnections = Get-NetTCPConnection | Where-Object {$_.State -eq "Listen"} | Sort-Object LocalPort
    
    foreach ($connection in $tcpConnections) {
        $port = $connection.LocalPort
        $processId = $connection.OwningProcess
        $processName = "Unknown"
        
        # Get process name
        try {
            $process = Get-Process -Id $processId -ErrorAction SilentlyContinue
            if ($process) {
                $processName = $process.ProcessName
            }
        }
        catch {
            $processName = "System/Unknown"
        }
        
        Write-Host "$port`tLISTEN`t$processName ($processId)" -ForegroundColor White
    }
    Write-Host ""
}

# Function to scan UDP ports
function Scan-UDPPorts {
    Write-Host "[UDP PORTS SCAN]" -ForegroundColor Magenta
    Write-Host "Port`tStatus`tProcess" -ForegroundColor White
    Write-Host "----`t------`t-------" -ForegroundColor White
    
    # Get all UDP endpoints
    $udpEndpoints = Get-NetUDPEndpoint | Sort-Object LocalPort
    
    foreach ($endpoint in $udpEndpoints) {
        $port = $endpoint.LocalPort
        $processId = $endpoint.OwningProcess
        $processName = "Unknown"
        
        # Get process name
        try {
            $process = Get-Process -Id $processId -ErrorAction SilentlyContinue
            if ($process) {
                $processName = $process.ProcessName
            }
        }
        catch {
            $processName = "System/Unknown"
        }
        
        Write-Host "$port`tLISTEN`t$processName ($processId)" -ForegroundColor White
    }
    Write-Host ""
}

# Function to test specific port range
function Test-PortRange {
    param(
        [int]$StartPort = 1,
        [int]$EndPort = 1024,
        [string]$Target = "127.0.0.1"
    )
    
    Write-Host "[PORT RANGE TEST: $StartPort-$EndPort on $Target]" -ForegroundColor Yellow
    Write-Host "Port`tStatus" -ForegroundColor White
    Write-Host "----`t------" -ForegroundColor White
    
    for ($port = $StartPort; $port -le $EndPort; $port++) {
        $tcpClient = New-Object System.Net.Sockets.TcpClient
        $tcpClient.ReceiveTimeout = 100
        $tcpClient.SendTimeout = 100
        
        try {
            $result = $tcpClient.BeginConnect($Target, $port, $null, $null)
            $wait = $result.AsyncWaitHandle.WaitOne(100, $false)
            
            if ($wait) {
                $tcpClient.EndConnect($result)
                Write-Host "$port`tOPEN" -ForegroundColor Green
            }
        }
        catch {
            # Port closed or filtered - skip output to reduce noise
        }
        finally {
            $tcpClient.Close()
        }
        
        # Progress indicator
        if ($port % 100 -eq 0) {
            Write-Progress -Activity "Scanning Ports" -Status "Port $port of $EndPort" -PercentComplete (($port / $EndPort) * 100)
        }
    }
    Write-Progress -Activity "Scanning Ports" -Completed
    Write-Host ""
}

# Function to get detailed network info
function Get-NetworkInfo {
    Write-Host "[NETWORK INFORMATION]" -ForegroundColor Cyan
    
    # Get network adapters
    Write-Host "Active Network Adapters:" -ForegroundColor White
    Get-NetAdapter | Where-Object {$_.Status -eq "Up"} | Select-Object Name, InterfaceDescription, LinkSpeed | Format-Table -AutoSize
    
    # Get IP configuration
    Write-Host "IP Configuration:" -ForegroundColor White
    Get-NetIPAddress | Where-Object {$_.AddressFamily -eq "IPv4" -and $_.IPAddress -ne "127.0.0.1"} | Select-Object InterfaceAlias, IPAddress, PrefixLength | Format-Table -AutoSize
    
    # Get routing table
    Write-Host "Default Routes:" -ForegroundColor White
    Get-NetRoute | Where-Object {$_.DestinationPrefix -eq "0.0.0.0/0"} | Select-Object InterfaceAlias, NextHop, RouteMetric | Format-Table -AutoSize
    
    Write-Host ""
}

# Function to check firewall status
function Get-FirewallStatus {
    Write-Host "[WINDOWS FIREWALL STATUS]" -ForegroundColor Red
    
    $firewallProfiles = Get-NetFirewallProfile
    foreach ($profile in $firewallProfiles) {
        $status = if ($profile.Enabled) { "ENABLED" } else { "DISABLED" }
        $color = if ($profile.Enabled) { "Green" } else { "Red" }
        Write-Host "$($profile.Name) Profile: $status" -ForegroundColor $color
    }
    Write-Host ""
}

# Main execution
try {
    # Basic network info
    Get-NetworkInfo
    
    # Firewall status
    Get-FirewallStatus
    
    # Scan listening ports
    Scan-TCPPorts
    Scan-UDPPorts
    
    # Ask user for port range scan
    $userChoice = Read-Host "Do you want to scan a specific port range? (y/n)"
    if ($userChoice.ToLower() -eq "y" -or $userChoice.ToLower() -eq "yes") {
        $startPort = Read-Host "Enter start port (default: 1)"
        $endPort = Read-Host "Enter end port (default: 1024)"
        $target = Read-Host "Enter target IP (default: 127.0.0.1)"
        
        if ([string]::IsNullOrEmpty($startPort)) { $startPort = 1 }
        if ([string]::IsNullOrEmpty($endPort)) { $endPort = 1024 }
        if ([string]::IsNullOrEmpty($target)) { $target = "127.0.0.1" }
        
        Test-PortRange -StartPort ([int]$startPort) -EndPort ([int]$endPort) -Target $target
    }
    
    Write-Host "Port scan completed!" -ForegroundColor Green
    
    # Export results option
    $exportChoice = Read-Host "Export results to file? (y/n)"
    if ($exportChoice.ToLower() -eq "y") {
        $outputFile = "PortScan_$(Get-Date -Format 'yyyyMMdd_HHmmss').txt"
        
        # Redirect output to file
        "=== PORT SCAN RESULTS ===" | Out-File $outputFile
        "Scan Date: $(Get-Date)" | Out-File $outputFile -Append
        "" | Out-File $outputFile -Append
        
        "TCP Listening Ports:" | Out-File $outputFile -Append
        Get-NetTCPConnection | Where-Object {$_.State -eq "Listen"} | Sort-Object LocalPort | 
        ForEach-Object {
            $processName = (Get-Process -Id $_.OwningProcess -ErrorAction SilentlyContinue).ProcessName
            "$($_.LocalPort) - $processName"
        } | Out-File $outputFile -Append
        
        "" | Out-File $outputFile -Append
        "UDP Listening Ports:" | Out-File $outputFile -Append
        Get-NetUDPEndpoint | Sort-Object LocalPort | 
        ForEach-Object {
            $processName = (Get-Process -Id $_.OwningProcess -ErrorAction SilentlyContinue).ProcessName
            "$($_.LocalPort) - $processName"
        } | Out-File $outputFile -Append
        
        Write-Host "Results exported to: $outputFile" -ForegroundColor Yellow
    }
    
}
catch {
    Write-Host "Error occurred: $($_.Exception.Message)" -ForegroundColor Red
}

Write-Host "Press any key to exit..." -ForegroundColor Gray
$null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
