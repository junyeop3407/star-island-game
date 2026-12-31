param(
    [string]$Godot = $env:GODOT_BIN,
    [string]$Out = (Join-Path $PSScriptRoot '..\export\demo')
)
$ErrorActionPreference = 'Stop'
if (!$Godot) { $Godot = 'C:\Godot\4.8\Godot_v4.8-stable_win64_console.exe' }
$app = (Get-Item -LiteralPath "$PSScriptRoot\..").FullName
$repo = (Get-Item -LiteralPath "$app\..\..").FullName
$Godot = (Get-Command $Godot -CommandType Application -ErrorAction Stop).Source
$data = Join-Path $env:APPDATA 'Godot'
$bin = Split-Path -Parent $Godot
if ((Test-Path -LiteralPath "$bin\_sc_") -or (Test-Path -LiteralPath "$bin\._sc_")) {
    $data = Join-Path $bin 'editor_data'
}
$template = Join-Path $data 'export_templates\4.8.stable\windows_release_x86_64.exe'
if (!(Test-Path -LiteralPath $template -PathType Leaf)) {
    throw "Godot 4.8 stable Windows Release 템플릿을 설치하세요. 찾지 못한 파일 $template"
}

function Assert-NoLink($item) {
    if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) {
        throw "연결된 경로는 지울 수 없습니다. $($item.FullName)"
    }
}
function Assert-SafeTree($folder) {
    foreach ($item in Get-ChildItem -LiteralPath $folder -Force) {
        Assert-NoLink $item
        if ($item.PSIsContainer) { Assert-SafeTree $item.FullName }
    }
}

if ([string]::IsNullOrWhiteSpace($Out)) { throw '출력 경로가 비었습니다.' }
$Out = [IO.Path]::GetFullPath($ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Out))
$root = [IO.Path]::GetPathRoot($Out)
$Out = $Out.TrimEnd('\')
$licenses = Join-Path $app 'licenses'
if ($Out -eq $root.TrimEnd('\') -or $Out -eq $repo -or $Out -eq $app -or
    $Out -eq $licenses -or $Out.StartsWith("$licenses\", [StringComparison]::OrdinalIgnoreCase) -or
    $app.StartsWith("$Out\", [StringComparison]::OrdinalIgnoreCase)) {
    throw "보호된 출력 경로입니다. $Out"
}
for ($dir = [IO.DirectoryInfo]$Out; $null -ne $dir; $dir = $dir.Parent) {
    if ($dir.Exists) { Assert-NoLink $dir }
}
$marker = Join-Path $Out '.star-island-demo'
$stamp = "StarIsland Windows Demo v1|$Out"
if (Test-Path -LiteralPath $Out) {
    if (!(Test-Path -LiteralPath $marker -PathType Leaf) -or
        [IO.File]::ReadAllText($marker) -cne $stamp) {
        throw "이 스크립트가 만든 빌드 폴더가 아닙니다. $Out"
    }
    Assert-SafeTree $Out
    Get-ChildItem -LiteralPath $Out -Force | Where-Object FullName -ne $marker |
        Remove-Item -Force -Recurse
} else {
    [IO.Directory]::CreateDirectory($Out) | Out-Null
    [IO.File]::WriteAllText($marker, $stamp)
}

function Invoke-GodotStep([string[]]$Options) {
    # Windows PowerShell 5.1은 stderr를 ErrorRecord로 전달한다.
    $ErrorActionPreference = 'Continue'
    $failed = $false
    & $Godot --headless --path $app @Options 2>&1 | ForEach-Object {
        $line = $_.ToString()
        Write-Host $line
        if ($line -match '\bERROR\b') { $failed = $true }
    }
    if ($failed -or $LASTEXITCODE -ne 0) {
        throw "Godot 실패 ($LASTEXITCODE) $Options"
    }
}

$exe = Join-Path $Out 'StarIsland.exe'
Invoke-GodotStep @('--import')
Invoke-GodotStep @('--export-release', 'Windows Demo', $exe)
if (!(Get-ChildItem -LiteralPath $licenses -File -Recurse -Force)) {
    throw 'licenses 폴더에 라이선스 파일이 없습니다.'
}
Copy-Item -LiteralPath $licenses -Destination "$Out\licenses" -Recurse -Force
foreach ($file in $exe, "$Out\StarIsland.pck") {
    if (!(Test-Path -LiteralPath $file -PathType Leaf) -or (Get-Item -LiteralPath $file).Length -eq 0) {
        throw "빌드 파일이 없거나 비었습니다. $file"
    }
}
if (!(Get-ChildItem -LiteralPath "$Out\licenses" -File -Recurse -Force)) { throw '라이선스 복사 실패' }
$files = Get-ChildItem -LiteralPath $Out -File -Recurse -Force
foreach ($file in $files) {
    if ($file.Name -match '\.(console\.exe|pdb|dbg|ilk|map|dSYM|debug)$|[._-]debug[._-]') {
        throw "콘솔 또는 디버그 파일 발견 $file"
    }
}
foreach ($file in $files) {
    $hash = (Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash
    '{0}  {1} bytes  SHA256 {2}' -f $file.FullName.Substring($Out.Length + 1), $file.Length, $hash
}
