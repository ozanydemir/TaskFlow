# OZI kalite kapısı (quality gate). Ekiplerin çalıştığı her projenin köküne kopyalanır; ozi-gate.cmd başlatır.
# Önce aşağıdaki proje kontrollerini (lint, tip denetimi, test, build), sonra güvenlik adımlarını çalıştırır:
#   gizli anahtar (gitleaks), bağımlılık zafiyeti (osv-scanner, pip-audit), kod kalıbı (bandit, semgrep),
#   isteğe bağlı olarak hadolint, actionlint, zizmor, supabase db advisors.
# Karşılaştırma tabanı: uzak deponun varsayılan dalının HEAD ile ortak atası (origin/HEAD, yoksa origin/main,
# origin/master, main, master). -Base ile değiştirilebilir. Çıkış kodu 0 yalnızca her şey geçtiyse.
# Kaynak şablon: OZI Brain, .agent-config\agentsroom\gate\ (README orada).
param([string]$Base)

# ============================ PROJE BLOĞU (başla) ============================
# Projeye alınırken doldurulur. Sırayla çalışan proje kontrolleri: ad + komut satırı.
# Komut deponun kökünde cmd.exe içinde çalışır; çıkış kodu 0 ise geçer. Örnek:
#   @{ Name = 'lint';       Command = 'ruff check .' }
#   @{ Name = 'type check'; Command = 'npx tsc --noEmit' }
#   @{ Name = 'tests';      Command = 'python -m pytest -q' }
#   @{ Name = 'build';      Command = 'npm run build' }
# Liste boş kalırsa kapı GEÇMEZ: hiçbir şeyi denetlemeyen kapı geçmemeli.
$ProjectChecks = @(
    # Linter, tip denetimi ve gate içi EXE derlemesi yok; EXE'ler build_*.py ile ayrıca derlenir.
    @{ Name = 'compile'; Command = '.venv\Scripts\python.exe -m compileall -q -f -l .' }
    # APPDATA geçici klasöre alınır: testler gerçek görev deposuna hiçbir durumda ulaşamaz.
    @{ Name = 'tests'; Command = 'set "QT_QPA_PLATFORM=offscreen"&& set "APPDATA=%TEMP%\taskflow-gate-appdata"&& .venv\Scripts\python.exe -m unittest test_app test_agent_bridge test_taskflow_skill test_task_history test_task_sync test_supabase_sync test_cloud_sync' }
)
# Zorunlu güvenlik araçları. 'auto' = gitleaks, osv-scanner, semgrep; depoda Python varsa ek olarak pip-audit, bandit.
# Elle vermek için: @('gitleaks', 'osv-scanner', 'semgrep')
$RequiredTools = 'auto'
# Semgrep kural seti: kayıt defteri (registry) adı ya da depodaki yerel kural dosyası (ör. '.semgrep/rules.yml').
$SemgrepConfig = 'p/default'
# Tek bir adımın en uzun süresi (dakika). Aşılırsa süreç ağacı kapatılır ve adım FAIL olur.
$StepTimeoutMinutes = 20
# Karşılaştırma tabanı. Boş = otomatik seçim; doluysa değişikliğin karşılaştırılacağı dal ya da ref (ör. 'develop').
$BaseRef = ''
# ============================= PROJE BLOĞU (bitti) ===========================

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [Text.UTF8Encoding]::new($false) } catch {}
$OutputEncoding = [Text.UTF8Encoding]::new($false)
$env:PYTHONUTF8 = '1'
$env:PYTHONIOENCODING = 'utf-8'
$env:GIT_TERMINAL_PROMPT = '0'
$utf8 = [Text.UTF8Encoding]::new($false)
$inv = [Globalization.CultureInfo]::InvariantCulture
$installHint = 'Install hint: see ".agent-config\README.md", section "Güvenlik tarayıcıları", in the OZI Brain repository (pinned winget / uv commands).'

function Write-Line([string]$s) { [Console]::Out.WriteLine($s); [Console]::Out.Flush() }

# Windows komut satırı kuralına göre tırnaklar. PowerShell 5.1'in boş argümanı düşürmesi ve
# stderr'i hata kaydına çevirmesi yüzünden yerel programlar her yerde System.Diagnostics.Process ile başlatılır.
function ConvertTo-ArgString([string[]]$list) {
    $parts = foreach ($a in $list) {
        if ($a.Length -gt 0 -and $a -notmatch '[\s"]') { $a }
        else { '"' + (($a -replace '(\\*)"', '$1$1\"') -replace '(\\+)$', '$1$1') + '"' }
    }
    return ($parts -join ' ')
}

function New-StartInfo([string]$exe, [string]$argString) {
    $psi = New-Object Diagnostics.ProcessStartInfo
    $psi.FileName = $exe
    $psi.Arguments = $argString
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    $psi.RedirectStandardInput = $true
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.StandardOutputEncoding = $utf8
    $psi.StandardErrorEncoding = $utf8
    $psi.WorkingDirectory = (Get-Location).ProviderPath
    return $psi
}

# Kısa komutlar (git): çıktıyı toplayıp döndürür.
function Invoke-Native([string]$exe, [string[]]$argList) {
    $p = [Diagnostics.Process]::Start((New-StartInfo $exe (ConvertTo-ArgString $argList)))
    $p.StandardInput.Close()
    $errTask = $p.StandardError.ReadToEndAsync()
    $out = $p.StandardOutput.ReadToEnd()
    $p.WaitForExit()
    return [pscustomobject]@{ Code = $p.ExitCode; Out = $out; Err = $errTask.Result }
}

# Uzun komutlar (araçlar, proje kontrolleri): çıktıyı satır satır aktarır, 30 sn sessizlikte
# "still running" yazar, süre aşımında süreç ağacını kapatır. Yalnızca çıkış kodunu döndürür.
function Invoke-Streamed([string]$exe, [string]$argString, [string]$label) {
    $p = [Diagnostics.Process]::Start((New-StartInfo $exe $argString))
    $p.StandardInput.Close()
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $readers = @($p.StandardOutput, $p.StandardError)
    $tasks = @($readers[0].ReadLineAsync(), $readers[1].ReadLineAsync())
    $done = @($false, $false)
    $lastOutput = 0.0
    while (-not ($done[0] -and $done[1])) {
        $idx = @(0, 1) | Where-Object { -not $done[$_] }
        $pending = [Threading.Tasks.Task[]]@($idx | ForEach-Object { $tasks[$_] })
        $hit = [Threading.Tasks.Task]::WaitAny($pending, 1000)
        if ($hit -ge 0) {
            $k = @($idx)[$hit]
            $line = $tasks[$k].Result
            if ($null -eq $line) { $done[$k] = $true }
            else { Write-Line ('    ' + $line); $tasks[$k] = $readers[$k].ReadLineAsync() }
            $lastOutput = $sw.Elapsed.TotalSeconds
        }
        $quiet = $sw.Elapsed.TotalSeconds - $lastOutput
        if ($p.HasExited -and $quiet -ge 5) { break }   # torun süreç boruyu açık tutuyorsa
        if ($quiet -ge 30) {
            Write-Line ('    ... {0} still running ({1}s)' -f $label, [int]$sw.Elapsed.TotalSeconds)
            $lastOutput = $sw.Elapsed.TotalSeconds
        }
        if ($sw.Elapsed.TotalMinutes -ge $StepTimeoutMinutes) {
            Write-Line ('    {0} exceeded {1} minutes; stopping it' -f $label, $StepTimeoutMinutes)
            [void](Invoke-Native 'taskkill.exe' @('/T', '/F', '/PID', [string]$p.Id))
            return 124
        }
    }
    [void]$p.WaitForExit(10000)
    return $p.ExitCode
}

function Invoke-Tool([string]$exe, [string[]]$argList, [string]$label) {
    return (Invoke-Streamed $exe (ConvertTo-ArgString $argList) $label)
}

function Resolve-Tool([string]$name) {
    $c = Get-Command $name -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($c) { return $c.Source }
    # winget ve uv araçları PATH'e ancak yeni açılan terminalde girer; bilinen yerlere de bak.
    foreach ($p in @("$env:LOCALAPPDATA\Microsoft\WinGet\Links\$name.exe", "$env:USERPROFILE\.local\bin\$name.exe")) {
        if (Test-Path -LiteralPath $p) { return $p }
    }
    $pk = Get-ChildItem -Path "$env:LOCALAPPDATA\Microsoft\WinGet\Packages" -Filter "$name.exe" -Recurse -Depth 2 -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($pk) { return $pk.FullName }
    return $null
}

# Çok uzun komut satırını önlemek için dosya listesini parçalar.
function Split-Chunks([string[]]$files) {
    $chunks = New-Object Collections.Generic.List[object]
    $cur = @(); $len = 0
    foreach ($f in $files) {
        if ($cur.Count -gt 0 -and $len + $f.Length + 3 -gt 20000) { $chunks.Add($cur); $cur = @(); $len = 0 }
        $cur += $f; $len += $f.Length + 3
    }
    if ($cur.Count -gt 0) { $chunks.Add($cur) }
    return , $chunks.ToArray()
}

$results = New-Object Collections.Generic.List[object]
function Result([string]$status, [string]$note = '') { [pscustomobject]@{ Status = $status; Note = $note } }
function Invoke-Step([string]$__name, [scriptblock]$__body) {
    Write-Line ''
    Write-Line ('[ozi-gate] START {0}' -f $__name)
    $__sw = [Diagnostics.Stopwatch]::StartNew()
    try {
        $__r = @(& $__body)[-1]
        $__status = $__r.Status; $__note = $__r.Note
    } catch {
        $__status = 'FAIL'; $__note = 'error: ' + $_.Exception.Message
    }
    $__sec = $__sw.Elapsed.TotalSeconds
    $__tail = if ($__note) { ' - ' + $__note } else { '' }
    Write-Line ('[ozi-gate] END   {0}: {1} ({2}s){3}' -f $__name, $__status, $__sec.ToString('0.0', $inv), $__tail)
    $results.Add([pscustomobject]@{ Step = $__name; Result = $__status; Seconds = $__sec; Note = $__note })
}

function Write-Summary {
    Write-Line ''
    Write-Line '[ozi-gate] SUMMARY'
    Write-Line ('  {0,-42} {1,-6} {2,8}' -f 'Step', 'Result', 'Seconds')
    Write-Line ('  {0,-42} {1,-6} {2,8}' -f ('-' * 42), ('-' * 6), ('-' * 8))
    foreach ($r in $results) { Write-Line ('  {0,-42} {1,-6} {2,8}' -f $r.Step, $r.Result, $r.Seconds.ToString('0.0', $inv)) }
    $failed = @($results | Where-Object { $_.Result -eq 'FAIL' })
    $total = $script:gateClock.Elapsed.TotalSeconds.ToString('0.0', $inv)
    if ($failed.Count -gt 0) {
        Write-Line ('[ozi-gate] RESULT: FAIL ({0} step(s) failed: {1}) in {2}s' -f $failed.Count, (($failed | ForEach-Object { $_.Step }) -join ', '), $total)
        exit 1
    }
    Write-Line ('[ozi-gate] RESULT: PASS in {0}s' -f $total)
    exit 0
}

function Split-Z([string]$s) { return @($s -split "`0" | Where-Object { $_ }) }

$script:gateClock = [Diagnostics.Stopwatch]::StartNew()
try {
    $gitCmd = Get-Command git -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $gitCmd) { Write-Line '[ozi-gate] git not found on PATH'; exit 1 }
    $gitExe = $gitCmd.Source
    function Git([string[]]$a) { return (Invoke-Native $gitExe (@('-c', 'core.quotepath=off') + $a)) }

    $top = Git @('-C', $PSScriptRoot, 'rev-parse', '--show-toplevel')
    if ($top.Code -ne 0) { Write-Line "[ozi-gate] $PSScriptRoot is not inside a git repository"; exit 1 }
    $repo = $top.Out.Trim() -replace '/', '\'
    Set-Location -LiteralPath $repo
    $branch = (Git @('rev-parse', '--abbrev-ref', 'HEAD')).Out.Trim()
    Write-Line '[ozi-gate] OZI quality gate'
    Write-Line "[ozi-gate] repository: $repo (branch $branch)"

    # ----- proje kontrolleri boşsa hemen başarısız -----
    if (@($ProjectChecks).Count -eq 0) {
        Invoke-Step 'project checks' { Result 'FAIL' 'no project check is configured: fill the PROJECT BLOCK (PROJE BLOĞU) at the top of ozi-gate.ps1 with lint, type check, tests and build commands' }
        Write-Summary
    }

    # ----- taban -----
    $candidates = @()
    if ($Base) { $candidates = @($Base) }
    elseif ($BaseRef) { $candidates = @($BaseRef, "origin/$BaseRef") }
    else {
        $sym = Git @('symbolic-ref', '-q', 'refs/remotes/origin/HEAD')
        if ($sym.Code -eq 0 -and $sym.Out.Trim()) { $candidates += $sym.Out.Trim() }
        $candidates += @('refs/remotes/origin/main', 'refs/remotes/origin/master', 'refs/heads/main', 'refs/heads/master')
    }
    $baseUsed = $null; $mb = $null
    foreach ($c in $candidates) {
        if ((Git @('rev-parse', '--verify', '--quiet', "$c^{commit}")).Code -ne 0) { continue }
        $m = Git @('merge-base', $c, 'HEAD')
        if ($m.Code -eq 0 -and $m.Out.Trim()) { $baseUsed = $c; $mb = $m.Out.Trim(); break }
    }
    if (-not $mb) {
        if (-not $Base -and $BaseRef) {
            Invoke-Step 'base' { Result 'FAIL' ('$BaseRef in the PROJECT BLOCK does not resolve (tried: {0}); fix $BaseRef or pass -Base <branch or commit>' -f ($candidates -join ', ')) }
        } else {
            Invoke-Step 'base' { Result 'FAIL' ('no base found (tried: {0}); pass -Base <branch or commit>' -f ($candidates -join ', ')) }
        }
        Write-Summary
    }
    $baseShort = $baseUsed -replace '^refs/(remotes|heads)/', ''
    Write-Line ('[ozi-gate] base: {0} (merge-base {1})' -f $baseShort, $mb.Substring(0, [Math]::Min(10, $mb.Length)))

    # ----- değişen dosyalar: tabandan bu yana commit + staged + unstaged + gitignore dışı izlenmeyen -----
    $diffAll = Split-Z (Git @('diff', '--name-only', '-z', '--no-renames', $mb)).Out
    $untracked = @(Split-Z (Git @('ls-files', '--others', '--exclude-standard', '-z')).Out | Where-Object { -not $_.EndsWith('/') })
    $changed = @(@($diffAll) + $untracked | Select-Object -Unique)
    $changedExisting = @($changed | Where-Object { Test-Path -LiteralPath (Join-Path $repo $_) -PathType Leaf })
    $allFiles = @(@(Split-Z (Git @('ls-files', '-z')).Out) + $untracked | Select-Object -Unique)
    Write-Line ('[ozi-gate] changed files against the base: {0} ({1} untracked)' -f $changed.Count, $untracked.Count)

    $hasPython = @($allFiles | Where-Object { $_ -match '(\.py$|(^|/)pyproject\.toml$|(^|/)requirements[^/]*\.txt$)' }).Count -gt 0
    if ($RequiredTools -is [string] -and $RequiredTools -eq 'auto') {
        $required = @('gitleaks', 'osv-scanner', 'semgrep')
        if ($hasPython) { $required += @('pip-audit', 'bandit') }
    } else { $required = @($RequiredTools) }
    $tools = @{}
    foreach ($t in @('gitleaks', 'osv-scanner', 'semgrep', 'pip-audit', 'bandit', 'hadolint', 'actionlint', 'zizmor', 'supabase')) { $tools[$t] = Resolve-Tool $t }

    # ----- araçlar -----
    Invoke-Step 'required tools' {
        $missing = @()
        foreach ($t in $required) {
            if ($tools[$t]) { Write-Line ('    {0}: {1}' -f $t, $tools[$t]) } else { $missing += $t; Write-Line ('    {0}: MISSING' -f $t) }
        }
        if ($missing.Count -gt 0) { Write-Line ('    ' + $installHint); return (Result 'FAIL' ('missing required tool(s): ' + ($missing -join ', '))) }
        Result 'PASS'
    }

    # ----- proje kontrolleri -----
    foreach ($check in $ProjectChecks) {
        Invoke-Step ('project: ' + $check.Name) {
            Write-Line ('    > ' + $check.Command)
            $comspec = if ($env:ComSpec) { $env:ComSpec } else { 'cmd.exe' }
            $code = Invoke-Streamed $comspec ('/d /s /c "' + $check.Command + '"') $check.Name
            if ($code -eq 0) { Result 'PASS' } else { Result 'FAIL' "exit code $code" }
        }
    }

    # ----- a. gizli anahtar -----
    Invoke-Step 'secrets (gitleaks)' {
        $gl = $tools['gitleaks']
        if (-not $gl) { return (Result 'SKIP' 'gitleaks not installed') }
        $common = @('--redact', '--no-banner', '--no-color', '--verbose', '--exit-code', '1')
        $cfg = Join-Path $repo '.gitleaks.toml'
        $cfgArgs = if (Test-Path -LiteralPath $cfg) { @('--config', $cfg) } else { @() }
        $failedParts = @()

        $count = [int]((Git @('rev-list', '--count', "$mb..HEAD")).Out.Trim())
        if ($count -gt 0) {
            Write-Line "    commits on the branch: $count"
            if ((Invoke-Tool $gl (@('git', '--log-opts', "$mb..HEAD") + $common + @($repo)) 'gitleaks') -ne 0) { $failedParts += 'commits' }
        } else { Write-Line '    commits on the branch: none' }

        Write-Line '    staged changes'
        if ((Invoke-Tool $gl (@('git', '--staged') + $common + @($repo)) 'gitleaks') -ne 0) { $failedParts += 'staged changes' }
        Write-Line '    unstaged changes to tracked files'
        if ((Invoke-Tool $gl (@('git', '--pre-commit') + $common + @($repo)) 'gitleaks') -ne 0) { $failedParts += 'unstaged changes' }

        $untrackedFiles = @($untracked | Where-Object { Test-Path -LiteralPath (Join-Path $repo $_) -PathType Leaf })
        if ($untrackedFiles.Count -gt 0) {
            # gitignore'daki dosyalar listede yok, hiç taranmaz. Kopyalar geçici klasöre gider; bulgulardaki yolun
            # geçici klasörden sonraki kısmı depodaki yoldur.
            $tmp = Join-Path ([IO.Path]::GetTempPath()) ('ozi-gate-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
            try {
                foreach ($f in $untrackedFiles) {
                    $dst = Join-Path $tmp ($f -replace '/', '\')
                    [void](New-Item -ItemType Directory -Force -Path (Split-Path -Parent $dst))
                    Copy-Item -LiteralPath (Join-Path $repo $f) -Destination $dst
                }
                Write-Line ('    untracked files (not gitignored): {0}, scanned as copies under {1}' -f $untrackedFiles.Count, $tmp)
                if ((Invoke-Tool $gl (@('dir') + $common + $cfgArgs + @($tmp)) 'gitleaks') -ne 0) { $failedParts += 'untracked files' }
            } finally {
                Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
            }
        } else { Write-Line '    untracked files (not gitignored): none' }

        if ($failedParts.Count -gt 0) { return (Result 'FAIL' ('secret found (or gitleaks error) in: ' + ($failedParts -join ', '))) }
        Result 'PASS'
    }

    # ----- b. bağımlılıklar -----
    Invoke-Step 'dependencies (osv-scanner, pip-audit)' {
        $manifestRx = '(^|/)(requirements[^/]*\.txt|pyproject\.toml|uv\.lock|poetry\.lock|package\.json|package-lock\.json|pnpm-lock\.yaml|yarn\.lock)$'
        $touched = @($changed | Where-Object { $_ -match $manifestRx })
        if ($touched.Count -eq 0) { return (Result 'SKIP' 'no dependency manifest or lockfile changed against the base') }
        Write-Line ('    changed manifests: ' + ($touched -join ', '))
        $problems = @()

        $osv = $tools['osv-scanner']
        if ($osv) {
            $code = Invoke-Tool $osv @('scan', 'source', '--recursive', '--allow-no-lockfiles', '--format', 'table', $repo) 'osv-scanner'
            if ($code -eq 1) { $problems += 'osv-scanner reported vulnerabilities' }
            elseif ($code -ne 0) { $problems += "osv-scanner could not run (exit $code; network?)" }
        } else { Write-Line '    osv-scanner not installed: skipped' }

        $reqFiles = @($allFiles | Where-Object { $_ -match '(^|/)requirements[^/]*\.txt$' -and (Test-Path -LiteralPath (Join-Path $repo $_) -PathType Leaf) })
        if ($reqFiles.Count -gt 0) {
            $pa = $tools['pip-audit']
            if ($pa) {
                foreach ($rf in $reqFiles) {
                    # --no-deps --disable-pip: paket kurulmaz, paket kodu çalışmaz; her satır == ile sabitlenmiş olmalı.
                    Write-Line "    pip-audit -r $rf"
                    $code = Invoke-Tool $pa @('--requirement', $rf, '--no-deps', '--disable-pip', '--progress-spinner', 'off') 'pip-audit'
                    if ($code -ne 0) { $problems += "pip-audit failed on $rf (vulnerability, unpinned requirement or network error; exit $code)" }
                }
            } else { Write-Line '    pip-audit not installed: skipped' }
        } else { Write-Line '    no requirements*.txt: pip-audit not needed (osv-scanner reads uv.lock and poetry.lock)' }

        if ($problems.Count -gt 0) { return (Result 'FAIL' ($problems -join '; ')) }
        Result 'PASS'
    }

    # ----- c. kod kalıpları (yalnızca tabana göre değişen dosyalar) -----
    Invoke-Step 'code patterns: bandit' {
        $py = @($changedExisting | Where-Object { $_ -match '\.pyw?$' })
        if ($py.Count -eq 0) { return (Result 'SKIP' 'no changed Python files') }
        if (-not $tools['bandit']) { return (Result 'SKIP' 'bandit not installed') }
        Write-Line ('    {0} Python file(s); failing on high severity' -f $py.Count)
        $bad = $false
        foreach ($chunk in (Split-Chunks $py)) {
            $code = Invoke-Tool $tools['bandit'] (@('--quiet', '--severity-level', 'high', '--format', 'txt') + $chunk) 'bandit'
            if ($code -ne 0) { $bad = $true }
        }
        if ($bad) { return (Result 'FAIL' 'bandit reported high-severity issues (or failed)') }
        Result 'PASS'
    }

    Invoke-Step 'code patterns: semgrep' {
        $src = @($changedExisting | Where-Object { $_ -match '\.(py|pyw|js|jsx|mjs|cjs|ts|tsx|mts|cts)$' })
        if ($src.Count -eq 0) { return (Result 'SKIP' 'no changed Python, TypeScript or JavaScript files') }
        if (-not $tools['semgrep']) { return (Result 'SKIP' 'semgrep not installed') }
        Write-Line ('    {0} file(s); ruleset {1}; metrics off; failing on ERROR severity' -f $src.Count, $SemgrepConfig)
        $findings = $false; $broken = @()
        foreach ($chunk in (Split-Chunks $src)) {
            $code = Invoke-Tool $tools['semgrep'] (@('scan', '--config', $SemgrepConfig, '--metrics', 'off', '--severity', 'ERROR', '--error', '--quiet', '--disable-version-check') + $chunk) 'semgrep'
            if ($code -eq 1) { $findings = $true } elseif ($code -ne 0) { $broken += $code }
        }
        if ($broken.Count -gt 0) { return (Result 'FAIL' ('semgrep could not run (exit {0}); the rule registry may be unreachable. Fix the network or set $SemgrepConfig to a local rules file' -f ($broken -join ','))) }
        if ($findings) { return (Result 'FAIL' 'semgrep reported error-severity findings') }
        Result 'PASS'
    }

    # ----- d. isteğe bağlı: yalnızca ilgili dosya değiştiyse ve araç kuruluysa -----
    $optional = @(
        @{ Name = 'hadolint'; Tool = 'hadolint'; Files = @($changedExisting | Where-Object { ($_ -split '/')[-1] -match '^(Dockerfile(\..+)?|.+\.Dockerfile)$' }); Args = { param($f) $f } },
        @{ Name = 'actionlint'; Tool = 'actionlint'; Files = @($changedExisting | Where-Object { $_ -match '^\.github/workflows/[^/]+\.ya?ml$' }); Args = { param($f) $f } },
        @{ Name = 'zizmor'; Tool = 'zizmor'; Files = @($changedExisting | Where-Object { $_ -match '^\.github/workflows/[^/]+\.ya?ml$' }); Args = { param($f) $f } },
        @{ Name = 'supabase db advisors'; Tool = 'supabase'; Files = @($changed | Where-Object { $_ -match '(^|/)supabase/migrations/' }); Args = { param($f) @('db', 'advisors') } }
    )
    foreach ($o in $optional) {
        if ($o.Files.Count -eq 0) { continue }
        Invoke-Step ('optional: ' + $o.Name) {
            $exe = $tools[$o.Tool]
            if (-not $exe) { return (Result 'SKIP' ($o.Tool + ' not installed')) }
            $code = Invoke-Tool $exe @(& $o.Args $o.Files) $o.Name
            if ($code -eq 0) { Result 'PASS' } else { Result 'FAIL' "exit code $code" }
        }
    }

    Write-Summary
} catch {
    Write-Line ('[ozi-gate] gate error: ' + $_.Exception.Message)
    exit 1
}
