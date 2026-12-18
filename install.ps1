<#
Installs the Gemlib agent skill for Claude Code and Codex on Windows
(install.sh is the macOS and Linux one).

  .\install.ps1                 link the skill into ~\.claude\skills and ~\.codex\skills
  .\install.ps1 -Claude         Claude Code only      .\install.ps1 -Codex   Codex only
  .\install.ps1 -Mcp            also register the `gemlib` MCP server (user scope) in each
  .\install.ps1 -Uninstall      remove the links (and, with -Mcp, the MCP servers)

The skill is linked (a directory junction, which needs no administrator
rights or Developer Mode), not copied: it follows this repository. The MCP
server is registered as gemlib.exe itself with the environment the desktop
gives it, so no shell stands between the agent and the server. Nothing outside
the two skill folders (and, with -Mcp, each tool's MCP configuration) is changed.
Run it with: powershell -ExecutionPolicy Bypass -File install.ps1 [-Mcp]
#>
param([switch]$Claude, [switch]$Codex, [switch]$Mcp, [switch]$Uninstall)
$ErrorActionPreference = "Stop"

$sourceDir = Join-Path $PSScriptRoot "gemlib"
$codeDir = Split-Path $PSScriptRoot -Parent
if (-not $Claude -and -not $Codex) { $Claude = $true; $Codex = $true }

# The same binary scripts\gemlib finds: $GEMLIB_BIN, else the newest build in
# this repository, else the installed app.
function Find-GemlibBinary {
  if ($env:GEMLIB_BIN) { return $env:GEMLIB_BIN }
  # The Wails builds: code\dist\windows-<arch>\bin\gemlib.exe.
  $repository = @(Get-ChildItem -Path (Join-Path $codeDir "dist") -Filter gemlib.exe -Recurse -Depth 2 -ErrorAction SilentlyContinue |
    Where-Object { $_.FullName -like "*\dist\windows-*\bin\gemlib.exe" })
  $dev = Join-Path $codeDir "bin\gemlib.exe"
  if (Test-Path $dev) { $repository += Get-Item $dev }
  $newest = $repository | Sort-Object LastWriteTime -Descending | Select-Object -First 1
  if ($newest) { return $newest.FullName }
  # Where the per-user installer put Gemlib (setup.exe /D= may have chosen
  # another folder), else its default folder.
  $installed = (Get-ItemProperty "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\com.gemlib.desktop" -ErrorAction SilentlyContinue).InstallLocation
  foreach ($root in @($installed, "$env:LOCALAPPDATA\Programs\Gemlib")) {
    if (-not $root) { continue }
    $candidate = Join-Path $root "bin\gemlib.exe"
    if (Test-Path $candidate) { return $candidate }
  }
  return $null
}

$userData = if ($env:GEMLIB_USER_DATA_DIR) { $env:GEMLIB_USER_DATA_DIR } else { Join-Path $env:APPDATA "gemlib" }
$serverEnvironment = [ordered]@{
  GEMLIB_USER_DATA_DIR = $userData
  GEMLIB_TYPE_CONFIG_DIR = Join-Path $userData "type_config"
  GEMLIB_COMPACT_OUTPUT = "1"
}

function Link-Skill([string]$skillsDir) {
  $target = Join-Path $skillsDir "gemlib"
  New-Item -ItemType Directory -Force -Path $skillsDir | Out-Null
  $existing = Get-Item -LiteralPath $target -Force -ErrorAction SilentlyContinue
  if ($existing -and $existing.LinkType) {
    [IO.Directory]::Delete($target)
  } elseif ($existing) {
    $backup = "$target.backup-$(Get-Date -Format yyyyMMddHHmmss)"
    Move-Item -LiteralPath $target -Destination $backup
    "  an existing $target was moved to $backup"
  }
  New-Item -ItemType Junction -Path $target -Target $sourceDir | Out-Null
  "  linked $target -> $sourceDir"
}

function Unlink-Skill([string]$skillsDir) {
  $target = Join-Path $skillsDir "gemlib"
  $existing = Get-Item -LiteralPath $target -Force -ErrorAction SilentlyContinue
  if ($existing -and $existing.LinkType) { [IO.Directory]::Delete($target); "  removed $target" }
}

# Windows PowerShell turns a native program's stderr into an error record,
# which "Stop" would make fatal: "no such server" from a remove is expected.
function Invoke-Quiet([string]$program, [string[]]$arguments) {
  $ErrorActionPreference = "Continue"
  & $program @arguments 2>&1 | Out-Null
  return $LASTEXITCODE -eq 0
}

$binary = Find-GemlibBinary

if ($Claude) {
  "Claude Code"
  $skills = Join-Path $env:USERPROFILE ".claude\skills"
  $tool = Get-Command claude -ErrorAction SilentlyContinue
  if ($Uninstall) {
    Unlink-Skill $skills
    if ($Mcp -and $tool -and (Invoke-Quiet $tool.Source @("mcp", "remove", "--scope", "user", "gemlib"))) { "  removed MCP server gemlib" }
  } else {
    Link-Skill $skills
    if ($Mcp) {
      if (-not $tool) { "  claude not found on PATH: MCP server not registered" }
      elseif (-not $binary) { "  gemlib.exe not found: MCP server not registered" }
      else {
        Invoke-Quiet $tool.Source @("mcp", "remove", "--scope", "user", "gemlib") | Out-Null
        # The name before -e: claude's -e takes every value up to "--".
        $arguments = @("mcp", "add", "--scope", "user", "gemlib")
        foreach ($entry in $serverEnvironment.GetEnumerator()) { $arguments += @("-e", "$($entry.Key)=$($entry.Value)") }
        $arguments += @("--", $binary, "mcp")
        if (Invoke-Quiet $tool.Source $arguments) { "  registered MCP server gemlib ($binary mcp)" } else { "  claude mcp add failed" }
      }
    }
  }
}

if ($Codex) {
  "Codex"
  $codexHome = if ($env:CODEX_HOME) { $env:CODEX_HOME } else { Join-Path $env:USERPROFILE ".codex" }
  $skills = Join-Path $codexHome "skills"
  $tool = Get-Command codex -ErrorAction SilentlyContinue
  if ($Uninstall) {
    Unlink-Skill $skills
    if ($Mcp -and $tool -and (Invoke-Quiet $tool.Source @("mcp", "remove", "gemlib"))) { "  removed MCP server gemlib" }
  } else {
    Link-Skill $skills
    if ($Mcp) {
      if (-not $tool) { "  codex not found on PATH: MCP server not registered" }
      elseif (-not $binary) { "  gemlib.exe not found: MCP server not registered" }
      else {
        Invoke-Quiet $tool.Source @("mcp", "remove", "gemlib") | Out-Null
        $arguments = @("mcp", "add", "gemlib")
        foreach ($entry in $serverEnvironment.GetEnumerator()) { $arguments += @("--env", "$($entry.Key)=$($entry.Value)") }
        $arguments += @("--", $binary, "mcp")
        if (Invoke-Quiet $tool.Source $arguments) { "  registered MCP server gemlib ($binary mcp)" } else { "  codex mcp add failed" }
      }
    }
  }
}

if (-not $Uninstall) {
  ""
  if ($binary) { "Binary: $binary" } else { "Binary: not found (install Gemlib, or set GEMLIB_BIN)" }
  "Restart Claude Code / Codex so they load the skill. The skill's CLI wrapper (scripts\gemlib) runs in Git Bash, which Claude Code uses on Windows."
}
