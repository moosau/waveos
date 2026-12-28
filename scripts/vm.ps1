# Working against the WaveOS VirtualBox VM: the repo lives on the host, the VM builds and runs it.
#   scripts\vm.ps1 sync            copy the repo into the VM
#   scripts\vm.ps1 shot            screenshot the VM display
#   scripts\vm.ps1 run <cmd>       run a command in the VM over SSH
#   scripts\vm.ps1 click <x>x<y>   click at a position on the VM display, in its pixels
#   scripts\vm.ps1 type <text>     type text into whatever has focus in the VM
#   scripts\vm.ps1 keys <combo>    press a key combination (ctrl+alt+shift+esc, ctrl+alt+q, enter):
#                                  its keys go down in the order given and up in reverse
param(
    [ValidateSet('sync', 'shot', 'run', 'click', 'move', 'type', 'keys')]
    [string]$Command = 'sync',
    [string]$Script = '',
    [string]$Vm = '',
    [int]$Port = 0,
    [string]$User = '',
    [string]$Key = '',
    [string]$KnownHosts = '',
    [string]$Shot = "$env:TEMP\waveos-shot.png"
)

$ErrorActionPreference = 'Stop'
# Where the VM is and how to reach it: arguments first, then the environment, then these
# defaults. Set WAVEOS_VM_NAME, WAVEOS_VM_PORT, WAVEOS_VM_USER, WAVEOS_SSH_KEY and
# WAVEOS_SSH_KNOWN_HOSTS for your own machine.
if (-not $Vm) { $Vm = if ($env:WAVEOS_VM_NAME) { $env:WAVEOS_VM_NAME } else { 'WaveOS-Dev' } }
if (-not $Port) { $Port = if ($env:WAVEOS_VM_PORT) { [int]$env:WAVEOS_VM_PORT } else { 2222 } }
if (-not $User) { $User = if ($env:WAVEOS_VM_USER) { $env:WAVEOS_VM_USER } else { 'waveos' } }
if (-not $Key) { $Key = if ($env:WAVEOS_SSH_KEY) { $env:WAVEOS_SSH_KEY } else { "$env:USERPROFILE\.ssh\waveos_vm" } }
if (-not $KnownHosts) { $KnownHosts = if ($env:WAVEOS_SSH_KNOWN_HOSTS) { $env:WAVEOS_SSH_KNOWN_HOSTS } else { "$env:USERPROFILE\.ssh\known_hosts_waveos" } }
$repo = Split-Path $PSScriptRoot -Parent
$vbox = "$env:ProgramFiles\Oracle\VirtualBox\VBoxManage.exe"
$sshOpts = @('-i', $Key, '-o', "UserKnownHostsFile=$KnownHosts", '-o', 'BatchMode=yes')
$target = "$User@127.0.0.1"
function Invoke-Vm([string]$Script) {
    ssh @sshOpts -p $Port $target $Script
    if ($LASTEXITCODE -ne 0) { throw "VM command failed with exit code $LASTEXITCODE" }
}

function Sync-Source {
    # Everything in the repo that the VM builds from.
    # Every folder that has files of the repo's, those not added to Git yet among them, and none
    # that Git is told to ignore: a list written out by hand left each new app out of the VM, and
    # so out of the release built there, and every folder there is put scratch pictures in it.
    $synced = @(git -C $repo ls-files --cached --others --exclude-standard | Where-Object { $_ -match '/' } |
        ForEach-Object { ($_ -split '/')[0].Trim('"') } | Sort-Object -Unique | Where-Object { Test-Path (Join-Path $repo $_) })
    # And the top-level procedures.
    $syncedFiles = @('VERSION', 'CMakeLists.txt', 'CMakePresets.json', 'install.sh', 'apply.sh', 'README.md')
    # All of the copy there goes first, so that a folder taken out of the repo goes too.
    Invoke-Vm "rm -rf ~/waveos-desktop && mkdir -p ~/waveos-desktop"
    $items = ($synced + $syncedFiles) | ForEach-Object { Join-Path $repo $_ }
    scp @sshOpts -P $Port -q -r @items "${target}:waveos-desktop/"
    if ($LASTEXITCODE -ne 0) { throw 'scp failed' }
}

# VBoxManage has no mouse command; the VirtualBox COM interface does.
function Send-Click([string]$Position, [int[]]$Presses = @(0, 1, 0)) {
    $x, $y = $Position -split 'x' | ForEach-Object { [int]$_ }
    $session = New-Object -ComObject VirtualBox.Session
    (New-Object -ComObject VirtualBox.VirtualBox).FindMachine($Vm).LockMachine($session, 1)
    try {
        $mouse = $session.Console.Mouse
        foreach ($buttons in $Presses) {
            $mouse.PutMouseEventAbsolute($x, $y, 0, 0, $buttons)
            Start-Sleep -Milliseconds 150
        }
    } finally {
        $session.UnlockMachine()
    }
}

# The keyboard's own codes (scan code set 1) for the keys a combination can name; the
# ones after e0 are the extended keys. A key goes up with the same code plus 0x80.
$scanCodes = @{
    ctrl = '1d'; alt = '38'; shift = '2a'; super = 'e0 5b'; esc = '01'; enter = '1c'; tab = '0f'
    space = '39'; backspace = '0e'; up = 'e0 48'; down = 'e0 50'; left = 'e0 4b'; right = 'e0 4d'
    '1' = '02'; '2' = '03'; '3' = '04'; '4' = '05'; '5' = '06'; '6' = '07'; '7' = '08'; '8' = '09'; '9' = '0a'; '0' = '0b'
    '=' = '0d'; '-' = '0c'
    a = '1e'; b = '30'; c = '2e'; d = '20'; e = '12'; f = '21'; g = '22'; h = '23'; i = '17'; j = '24'
    k = '25'; l = '26'; m = '32'; n = '31'; o = '18'; p = '19'; q = '10'; r = '13'; s = '1f'; t = '14'
    u = '16'; v = '2f'; w = '11'; x = '2d'; y = '15'; z = '2c'
    f1 = '3b'; f2 = '3c'; f3 = '3d'; f4 = '3e'; f5 = '3f'; f6 = '40'; f7 = '41'; f8 = '42'; f9 = '43'; f10 = '44'; f11 = '57'; f12 = '58'
}
function Send-Keys([string]$Combo) {
    $down = @(); $up = @()
    foreach ($name in $Combo.ToLower() -split '\+') {
        $code = $scanCodes[$name]
        if (-not $code) { throw "No scan code for key '$name'" }
        $bytes = $code -split ' '
        $down += $bytes
        $last = '{0:x2}' -f ([Convert]::ToInt32($bytes[-1], 16) -bor 0x80)
        # An extended key's e0 goes before its code going up too; kept as a list of bytes
        # (an if's one-item answer comes back as a string, and e0 + db made "e0db").
        $prefix = @(if ($bytes.Count -gt 1) { $bytes[0] })
        $up = $prefix + @($last) + $up
    }
    & $vbox controlvm $Vm keyboardputscancode @($down + $up)
}

switch ($Command) {
    'sync' { Sync-Source }
    'shot' { & $vbox controlvm $Vm screenshotpng $Shot; $Shot }
    'run' { Invoke-Vm $Script }
    'click' { Send-Click $Script }
    'move' { Send-Click $Script @(0, 0) }
    'type' { & $vbox controlvm $Vm keyboardputstring $Script }
    'keys' { Send-Keys $Script }
}
