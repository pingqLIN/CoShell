<#
.SYNOPSIS
    Co-Shell PowerShell Module - AI-powered terminal assistant
.DESCRIPTION
    Provides functions to communicate with the Co-Shell Sidecar server
    and enable AI-assisted terminal interactions.
#>

# Module Configuration
$script:DefaultHost = if ($env:COSHELL_HOST) { $env:COSHELL_HOST } else { '127.0.0.1' }
$script:DefaultPort = if ($env:COSHELL_PORT) { [int]$env:COSHELL_PORT } else { 31871 }
$script:DefaultServerUrl = if ($env:COSHELL_SERVER_URL) {
    $env:COSHELL_SERVER_URL.TrimEnd('/')
}
else {
    "http://{0}:{1}" -f $script:DefaultHost, $script:DefaultPort
}

$script:CoShellConfig = @{
    ServerUrl      = $script:DefaultServerUrl
    TranscriptPath = Join-Path $env:TEMP 'coshell_session.log'
    Connected      = $false
    QueryCount     = 0
}

function Test-CoShellConnection {
    <#
    .SYNOPSIS
        Tests connection to the Co-Shell Sidecar server.
    .OUTPUTS
        Boolean indicating connection status.
    #>
    [CmdletBinding()]
    param()
    
    try {
        $response = Invoke-RestMethod -Uri "$($script:CoShellConfig.ServerUrl)/health" `
            -Method Get -TimeoutSec 2 -ErrorAction Stop
        
        if ($response.status -eq 'ok') {
            $script:CoShellConfig.Connected = $true
            return $true
        }
    }
    catch {
        $script:CoShellConfig.Connected = $false
        Write-Verbose "Connection failed: $_"
    }
    
    return $false
}

function Invoke-CoShellQuery {
    <#
    .SYNOPSIS
        Send a query to the Co-Shell AI assistant.
    .PARAMETER Query
        The question or request to send to the AI.
    .PARAMETER Context
        Optional additional context to include.
    .EXAMPLE
        Invoke-CoShellQuery -Query "Explain this error"
        ?? "How do I list files?"
    #>
    [CmdletBinding()]
    [Alias('??')]
    param(
        [Parameter(Position = 0, ValueFromRemainingArguments)]
        [string[]]$Query,
        
        [Parameter()]
        [string]$Context = ''
    )
    
    # Join array into single string (handles "?? multiple words" without quotes)
    $queryText = $Query -join ' '
    
    # Check if query is empty
    if ([string]::IsNullOrWhiteSpace($queryText)) {
        Write-Host ""
        Write-Host "💡 " -ForegroundColor Cyan -NoNewline
        Write-Host "用法：" -ForegroundColor White
        Write-Host "   ?? 你的問題" -ForegroundColor Gray
        Write-Host "   ?? 如何列出檔案" -ForegroundColor Gray
        Write-Host "   ?? 解釋這個錯誤訊息" -ForegroundColor Gray
        Write-Host ""
        return
    }
    
    if (-not $script:CoShellConfig.Connected) {
        if (-not (Test-CoShellConnection)) {
            Write-Host "⚠️  " -ForegroundColor Yellow -NoNewline
            Write-Host "Co-Shell Sidecar 未運行" -ForegroundColor Red
            Write-Host "   請執行: " -NoNewline -ForegroundColor DarkGray
            Write-Host "python src\sidecar\server.py" -ForegroundColor Cyan
            return
        }
    }
    
    # Show thinking indicator
    Write-Host ""
    
    # Increment query counter
    $script:CoShellConfig.QueryCount++
    
    # Easter egg: After 10+ queries, 50% chance to show a snarky message
    if ($script:CoShellConfig.QueryCount -gt 10 -and (Get-Random -Minimum 0 -Maximum 2) -eq 1) {
        Write-Host "🤔🤔🤔" -ForegroundColor Cyan -NoNewline
        Write-Host "[你問題也太多了吧... ]" -ForegroundColor DarkGray
        Start-Sleep -Milliseconds 1000
        # Clear the line (move cursor up and clear)
        Write-Host "`r" -NoNewline
        Write-Host (" " * 80) -NoNewline
        Write-Host "`r" -NoNewline
    }
    
    Write-Host "🤔 " -ForegroundColor Cyan -NoNewline
    Write-Host "思考中..." -ForegroundColor DarkGray
    
    $body = @{
        query   = $queryText
        context = $Context
    } | ConvertTo-Json -Compress
    
    try {
        $response = Invoke-RestMethod -Uri "$($script:CoShellConfig.ServerUrl)/api/chat" `
            -Method Post -Body $body -ContentType 'application/json; charset=utf-8' `
            -ErrorAction Stop
        
        if ($response.success) {
            Write-Host ""
            Write-Host "🤖 " -ForegroundColor Cyan -NoNewline
            Write-Host "Co-Shell AI" -ForegroundColor White
            Write-Host ("─" * 60) -ForegroundColor DarkGray
            
            # Parse and render markdown-like content
            $lines = $response.response -split "`n"
            $inCodeBlock = $false
            
            foreach ($line in $lines) {
                # Skip empty lines to compress output
                if ($line.Trim() -eq '' -and -not $inCodeBlock) {
                    continue
                }
                
                # Code block detection
                if ($line -match '^```') {
                    if ($inCodeBlock) {
                        # End code block
                        $inCodeBlock = $false
                    }
                    else {
                        # Start code block
                        $inCodeBlock = $true
                    }
                    continue
                }
                
                if ($inCodeBlock) {
                    # Code content - PowerShell syntax highlighting
                    Write-Host "  > " -ForegroundColor DarkGray -NoNewline
                    
                    # Parse PowerShell syntax
                    if ($line -match '^(\s*)(Get-\w+|Set-\w+|New-\w+|Remove-\w+|Start-\w+|Stop-\w+|Test-\w+|Invoke-\w+|Add-\w+|Clear-\w+|Copy-\w+|Move-\w+|Select-\w+|Where-\w+|ForEach-\w+|Import-\w+|Export-\w+|Out-\w+|Write-\w+|Read-\w+|gci|ls|dir|cd|pwd|cat|echo|cls)(.*)$') {
                        # Cmdlet found
                        $indent = $matches[1]
                        $cmdlet = $matches[2]
                        $rest = $matches[3]
                        
                        Write-Host $indent -NoNewline
                        Write-Host $cmdlet -ForegroundColor Yellow -NoNewline
                        
                        # Highlight parameters (starting with -)
                        if ($rest -match '(-\w+)') {
                            $parts = $rest -split '(-\w+)'
                            foreach ($part in $parts) {
                                if ($part -match '^-\w+$') {
                                    Write-Host $part -ForegroundColor Cyan -NoNewline
                                }
                                else {
                                    Write-Host $part -ForegroundColor DarkYellow -NoNewline
                                }
                            }
                        }
                        else {
                            Write-Host $rest -ForegroundColor DarkYellow -NoNewline
                        }
                        Write-Host ""
                    }
                    else {
                        # No cmdlet, just show in yellow
                        Write-Host $line -ForegroundColor Yellow
                    }
                }
                elseif ($line -match '^#{1,3}\s+(.+)$') {
                    # Headers - compressed, no extra spacing
                    Write-Host "▸ $($matches[1])" -ForegroundColor Cyan
                }
                elseif ($line -match '^[-*]\s+(.+)$') {
                    # List items - compressed
                    Write-Host "  • $($matches[1])" -ForegroundColor Gray
                }
                elseif ($line -match '`([^`]+)`') {
                    # Inline code - highlight in yellow
                    Write-Host "  " -NoNewline
                    
                    # Split by backticks and alternate colors
                    $parts = $line -split '`'
                    for ($i = 0; $i -lt $parts.Count; $i++) {
                        if ($i % 2 -eq 0) {
                            Write-Host $parts[$i] -ForegroundColor Gray -NoNewline
                        }
                        else {
                            Write-Host $parts[$i] -ForegroundColor Yellow -NoNewline
                        }
                    }
                    Write-Host ""
                }
                elseif ($line -match '\*\*(.+?)\*\*') {
                    # Bold text
                    $rendered = $line -replace '\*\*(.+?)\*\*', '$1'
                    Write-Host "  $rendered" -ForegroundColor White
                }
                else {
                    # Normal text - compressed
                    Write-Host "  $line" -ForegroundColor Gray
                }
            }
            
            Write-Host ("─" * 60) -ForegroundColor DarkGray
            Write-Host ""
        }
        else {
            Write-Host "❌ 錯誤: $($response.error)" -ForegroundColor Red
        }
    }
    catch {
        Write-Host "❌ " -ForegroundColor Red -NoNewline
        Write-Host "無法連接到 Co-Shell: $_" -ForegroundColor Red
        $script:CoShellConfig.Connected = $false
    }
}

function Start-CoShell {
    <#
    .SYNOPSIS
        Initialize Co-Shell session with transcript logging.
    .DESCRIPTION
        Starts the Sidecar server (if not running), enables transcript logging,
        and configures the session for AI assistance.
    #>
    [CmdletBinding()]
    param(
        [Parameter()]
        [switch]$NoTranscript
    )
    
    Write-Host "🚀 Initializing Co-Shell..." -ForegroundColor Cyan
    
    # Test connection
    if (Test-CoShellConnection) {
        Write-Host "✅ Connected to Sidecar server" -ForegroundColor Green
    }
    else {
        Write-Warning "⚠️ Sidecar server not detected. Please start it in another terminal:"
        Write-Host "   python src/sidecar/server.py" -ForegroundColor Yellow
        return
    }
    
    # Start transcript for context capture
    if (-not $NoTranscript) {
        try {
            # Ensure UTF-8 encoding
            [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
            
            $transcriptPath = $script:CoShellConfig.TranscriptPath
            Start-Transcript -Path $transcriptPath -Append -UseMinimalHeader | Out-Null
            Write-Host "📝 Transcript logging to: $transcriptPath" -ForegroundColor DarkGray
        }
        catch {
            Write-Warning "Could not start transcript: $_"
        }
    }
    
    # Set alias for convenience
    if (-not (Get-Alias -Name '??' -ErrorAction SilentlyContinue)) {
        Set-Alias -Name '??' -Value Invoke-CoShellQuery -Scope Global
    }
    
    Write-Host ""
    Write-Host "💡 Quick start:" -ForegroundColor Cyan
    Write-Host '   ?? "your question"   - Ask the AI assistant' -ForegroundColor White
    Write-Host ""
}

function Stop-CoShell {
    <#
    .SYNOPSIS
        Clean up Co-Shell session.
    #>
    [CmdletBinding()]
    param()
    
    try {
        Stop-Transcript -ErrorAction SilentlyContinue | Out-Null
    }
    catch { }
    
    # Clean up transcript file
    if (Test-Path $script:CoShellConfig.TranscriptPath) {
        Remove-Item $script:CoShellConfig.TranscriptPath -Force -ErrorAction SilentlyContinue
    }
    
    $script:CoShellConfig.Connected = $false
    Write-Host "👋 Co-Shell session ended" -ForegroundColor Cyan
}

# Export functions
Export-ModuleMember -Function @(
    'Test-CoShellConnection',
    'Invoke-CoShellQuery',
    'Start-CoShell',
    'Stop-CoShell'
) -Alias '??'

