Set-StrictMode -Version Latest

function Get-RMVCapitalConfig {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$ConfigPath
    )

    if (-not (Test-Path -LiteralPath $ConfigPath)) {
        throw "No se encontró el archivo de configuración: $ConfigPath"
    }

    $rawConfig = Get-Content -LiteralPath $ConfigPath -Raw
    return $rawConfig | ConvertFrom-Json
}

function Resolve-RMVPath {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$PathValue,

        [Parameter(Mandatory = $true)]
        [string]$RootPath
    )

    if ([System.IO.Path]::IsPathRooted($PathValue)) {
        return $PathValue
    }

    return [System.IO.Path]::GetFullPath((Join-Path -Path $RootPath -ChildPath $PathValue))
}

function Get-RMVSha256Hex {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [AllowEmptyString()]
        [string]$Text
    )

    $bytes = [System.Text.Encoding]::UTF8.GetBytes($Text)
    $hash = [System.Security.Cryptography.SHA256]::Create().ComputeHash($bytes)
    return [System.BitConverter]::ToString($hash).Replace('-', '').ToLowerInvariant()
}

function Initialize-RMVCapitalWorkspace {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [pscustomobject]$Config,

        [Parameter(Mandatory = $true)]
        [string]$RootPath
    )

    $buildPath = Resolve-RMVPath -PathValue $Config.buildPath -RootPath $RootPath
    if (-not (Test-Path -LiteralPath $buildPath)) {
        New-Item -ItemType Directory -Path $buildPath -Force | Out-Null
    }

    foreach ($pathValue in $Config.persistencePaths) {
        $resolvedPath = Resolve-RMVPath -PathValue $pathValue -RootPath $RootPath
        $directory = Split-Path -Path $resolvedPath -Parent
        if (-not (Test-Path -LiteralPath $directory)) {
            New-Item -ItemType Directory -Path $directory -Force | Out-Null
        }
        if (-not (Test-Path -LiteralPath $resolvedPath)) {
            New-Item -ItemType File -Path $resolvedPath -Force | Out-Null
        }
    }

    return [pscustomobject]@{
        BuildPath = $buildPath
        PersistencePaths = @($Config.persistencePaths | ForEach-Object { Resolve-RMVPath -PathValue $_ -RootPath $RootPath })
    }
}

function Test-RMVLicense {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [pscustomobject]$Config,

        [Parameter(Mandatory = $true)]
        [string]$RootPath
    )

    $licensePath = Resolve-RMVPath -PathValue $Config.licensePath -RootPath $RootPath
    if (-not (Test-Path -LiteralPath $licensePath)) {
        return [pscustomobject]@{
            IsValid = $false
            Path = $licensePath
            Message = "LICENSE.RMV no existe. Cree el archivo con el contenido exacto configurado."
        }
    }

    $licenseContent = (Get-Content -LiteralPath $licensePath -Raw).Trim()
    $expected = [string]$Config.authString
    return [pscustomobject]@{
        IsValid = ($licenseContent -eq $expected)
        Path = $licensePath
        Message = if ($licenseContent -eq $expected) { 'Licencia válida.' } else { 'Licencia inválida.' }
    }
}

function Test-RMVLocalNode {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$Uri
    )

    try {
        $body = @{ model = 'test'; prompt = 'test'; stream = $false } | ConvertTo-Json
        Invoke-RestMethod -Uri $Uri -Method Post -Body $body -ContentType 'application/json' -TimeoutSec 3 | Out-Null
        return [pscustomobject]@{ IsAvailable = $true; Status = 'ACTIVO_Y_RESPONDIENDO' }
    }
    catch {
        return [pscustomobject]@{ IsAvailable = $false; Status = 'NO_DETECTADO'; Error = $_.Exception.Message }
    }
}

function New-RMVSignature {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$Payload,

        [Parameter(Mandatory = $true)]
        [pscustomobject]$Config
    )

    try {
        $signaturePayload = @{
            model = $Config.signingModel
            prompt = "FIRMA SOBERANA RMV: $Payload"
            stream = $false
        } | ConvertTo-Json

        $response = Invoke-RestMethod -Uri $Config.localNodeUri -Method Post -Body $signaturePayload -ContentType 'application/json' -TimeoutSec 10
        $signatureRaw = [string]$response.response
        if ($signatureRaw -match '^[0-9a-fA-F]{64}$') {
            return [pscustomobject]@{ Signature = $signatureRaw.ToLowerInvariant(); Method = 'LOCAL_NODE' }
        }

        return [pscustomobject]@{ Signature = Get-RMVSha256Hex -Text $signatureRaw; Method = 'LOCAL_NODE_HASHED_RESPONSE' }
    }
    catch {
        return [pscustomobject]@{ Signature = Get-RMVSha256Hex -Text $Payload; Method = 'DIRECT_SHA256_FALLBACK'; Error = $_.Exception.Message }
    }
}

function New-RMVTransferRecord {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [pscustomobject]$Config,

        [Parameter(Mandatory = $true)]
        [string]$Payload,

        [Parameter(Mandatory = $true)]
        [string]$Signature,

        [Parameter(Mandatory = $true)]
        [string]$SignatureMethod
    )

    return [ordered]@{
        timestamp = (Get-Date).ToUniversalTime().ToString('o')
        from = $Config.authString
        to = $Config.destinationAccount
        amount = [decimal]$Config.transferAmount
        currency = $Config.currency
        payloadHash = Get-RMVSha256Hex -Text $Payload
        signature = $Signature
        signatureMethod = $SignatureMethod
        status = 'SIMULATED_READY_FOR_VALIDATION'
        mode = $Config.mode
        transferId = "TRX_{0}" -f ([guid]::NewGuid().ToString('N').Substring(0, 12).ToUpperInvariant())
        disclaimer = 'Registro local de auditoría: este script no transfiere dinero ni interactúa con bancos.'
    }
}

function Write-RMVTransferRecord {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [System.Collections.IDictionary]$Record,

        [Parameter(Mandatory = $true)]
        [string[]]$PersistencePaths
    )

    $jsonLine = $Record | ConvertTo-Json -Depth 6 -Compress
    $results = foreach ($path in $PersistencePaths) {
        try {
            $directory = Split-Path -Path $path -Parent
            if (-not (Test-Path -LiteralPath $directory)) {
                New-Item -ItemType Directory -Path $directory -Force | Out-Null
            }
            Add-Content -LiteralPath $path -Value $jsonLine -Encoding UTF8
            [pscustomobject]@{ Path = $path; Success = $true; Message = 'Registro escrito.' }
        }
        catch {
            [pscustomobject]@{ Path = $path; Success = $false; Message = $_.Exception.Message }
        }
    }

    return @($results)
}

function Invoke-RMVCapitalTransfer {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$ConfigPath,

        [Parameter(Mandatory = $true)]
        [string]$RootPath
    )

    $config = Get-RMVCapitalConfig -ConfigPath $ConfigPath
    $workspace = Initialize-RMVCapitalWorkspace -Config $config -RootPath $RootPath
    $license = Test-RMVLicense -Config $config -RootPath $RootPath
    $node = Test-RMVLocalNode -Uri $config.localNodeUri

    if (-not $license.IsValid) {
        throw $license.Message
    }

    $userName = if ($env:USERNAME) { $env:USERNAME } elseif ($env:USER) { $env:USER } else { 'unknown-user' }
    $payload = '{0}-{1}-{2}-{3}' -f $config.authString, $config.transferAmount, $config.destinationAccount, $userName
    $signature = New-RMVSignature -Payload $payload -Config $config
    $record = New-RMVTransferRecord -Config $config -Payload $payload -Signature $signature.Signature -SignatureMethod $signature.Method
    $writes = Write-RMVTransferRecord -Record $record -PersistencePaths $workspace.PersistencePaths

    return [pscustomobject]@{
        License = $license
        LocalNode = $node
        Payload = $payload
        Record = $record
        Writes = $writes
    }
}

Export-ModuleMember -Function Get-RMVCapitalConfig, Resolve-RMVPath, Get-RMVSha256Hex, Initialize-RMVCapitalWorkspace, Test-RMVLicense, Test-RMVLocalNode, New-RMVSignature, New-RMVTransferRecord, Write-RMVTransferRecord, Invoke-RMVCapitalTransfer
