$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot

# 1. Find gguf files
$ggufs = Get-ChildItem -Filter *.gguf
$mmproj = $ggufs | Where-Object { $_.Name -match 'mmproj' } | Select-Object -First 1
$models = @($ggufs | Where-Object { $_.Name -notmatch 'mmproj' })
if ($models.Count -eq 0) {
    Write-Host "No model gguf found in this folder."
    Write-Host "Put this script next to your .gguf file and run again."
    Read-Host "Press Enter to exit"
    exit 1
}
if ($models.Count -eq 1) {
    $model = $models[0]
} else {
    Write-Host "=== Model files found ==="
    for ($i = 0; $i -lt $models.Count; $i++) { Write-Host "$($i+1). $($models[$i].Name)" }
    $pick = Read-Host "Enter number"
    $model = $models[[int]$pick - 1]
}

# 2. Model name: lowercase, valid chars only
$name = [IO.Path]::GetFileNameWithoutExtension($model.Name).ToLower() -replace '[^a-z0-9._-]', ''
Write-Host "Model name: $name"

# 3. Sizes
$modelMiB = [math]::Floor($model.Length / 1MB)
$mmprojMiB = 0
Write-Host "Model size: $modelMiB MiB"
if ($mmproj) {
    $mmprojMiB = [math]::Floor($mmproj.Length / 1MB)
    Write-Host "Vision projector: $($mmproj.Name) ($mmprojMiB MiB)"
}

# 4. VRAM and context tier
$vram = 0
try {
    $out = & nvidia-smi --query-gpu=memory.total --format=csv,nounits 2>$null
    foreach ($line in $out) { if ($line -match '^\s*(\d+)') { $vram = [int]$Matches[1]; break } }
} catch { }
if ($vram -eq 0) {
    Write-Host "Could not detect GPU VRAM, using default context 32768."
    $ctx = 32768
} else {
    Write-Host "Detected VRAM: $vram MiB"
    $free = $vram - $modelMiB - $mmprojMiB - 1500
    $ctx = 4096
    if ($free -ge 800)   { $ctx = 8192 }
    if ($free -ge 1600)  { $ctx = 16384 }
    if ($free -ge 3200)  { $ctx = 32768 }
    if ($free -ge 6400)  { $ctx = 65536 }
    if ($free -ge 12800) { $ctx = 131072 }
    if ($free -ge 25600) { $ctx = 262144 }
}
Write-Host "Chosen context: $ctx"

# 5. Write Modelfile
$lines = @("FROM ./$($model.Name)")
if ($mmproj) { $lines += "FROM ./$($mmproj.Name)" }
$lines += ""
$lines += "PARAMETER num_ctx $ctx"
$lines += "PARAMETER num_predict -1"
$lines | Set-Content -Path Modelfile -Encoding ascii

# 6. Create
Write-Host "Creating model $name ..."
ollama create $name -f Modelfile
if ($LASTEXITCODE -ne 0) {
    Write-Host "Create failed. Make sure Ollama is installed and running."
    Read-Host "Press Enter to exit"
    exit 1
}
Write-Host ""
Write-Host "Created with context $ctx. Model info:"
ollama show $name
Write-Host ""
Write-Host "Run with: ollama run $name"
Read-Host "Press Enter to exit"
