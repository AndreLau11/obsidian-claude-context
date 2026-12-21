# Contexto-Obsidian.ps1
# Genera una nota de contexto en el vault de Obsidian (pendientes, urgentes, vencimientos,
# notas recientes y planes) y la imprime por stdout para que el hook SessionStart de
# Claude Code la cargue como contexto al iniciar cada sesion.
# Solo lectura del vault salvo la nota generada. Sin literales no-ASCII (PS 5.1 lee sin BOM como ANSI).
# Configuracion: config.json junto al script (ver config.example.json).

$ErrorActionPreference = 'SilentlyContinue'
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$utf8 = New-Object Text.UTF8Encoding($false)

# Configuracion
$cfgPath = Join-Path $PSScriptRoot 'config.json'
if (-not (Test-Path $cfgPath)) { $cfgPath = Join-Path $PSScriptRoot 'config.example.json' }
$cfg = [IO.File]::ReadAllText($cfgPath, $utf8) | ConvertFrom-Json

$vault = [Environment]::ExpandEnvironmentVariables($cfg.vault)
$nota  = Join-Path $vault $cfg.notaSalida
$rojo  = [char]::ConvertFromUtf32(0x1F534)
$cal   = [char]::ConvertFromUtf32(0x1F4C5)

if (-not (Test-Path $vault)) { "[Contexto Obsidian] Vault no encontrado en $vault"; exit 0 }

function Corta([string]$s, [int]$n) { $s = $s.Trim(); if ($s.Length -gt $n) { $s.Substring(0, $n) + '...' } else { $s } }

$md = foreach ($d in $cfg.carpetas) {
    Get-ChildItem (Join-Path $vault $d) -Recurse -File -Filter *.md | Where-Object { -not $cfg.excluir -or $_.FullName -notmatch $cfg.excluir }
}

# Hoy
$diario  = if ($cfg.diario) { Get-ChildItem (Join-Path $vault $cfg.diario) -File -Filter *.md | Sort-Object Name -Descending | Select-Object -First 1 }
$reporte = if ($cfg.reportes) { Get-ChildItem (Join-Path $vault $cfg.reportes.carpeta) -File -Filter $cfg.reportes.patron | Sort-Object Name -Descending | Select-Object -First 1 }

# Pendientes abiertos y urgentes (tareas "- [ ]" con emoji rojo o la palabra URGENTE)
$abiertas = 0; $urgentes = @()
foreach ($f in $md) {
    foreach ($l in [IO.File]::ReadAllLines($f.FullName, $utf8)) {
        if ($l -match '^\s*[-*]\s\[ \]\s*(.+)$') {
            $abiertas++
            $t = $Matches[1]
            if ($t.Contains($rojo) -or $t.ToUpper().Contains('URGENTE')) { $urgentes += "- $(Corta $t 140) ($($f.BaseName))" }
        }
    }
}

# Vence pronto: fechas dd/MM/yyyy marcadas con el emoji de calendario en una tabla de vencimientos
$vence = @()
$evid = if ($cfg.notaVencimientos) { Join-Path $vault $cfg.notaVencimientos }
if ($evid -and (Test-Path $evid)) {
    $hoy = (Get-Date).Date; $lim = $hoy.AddDays([int]$cfg.diasVencimiento)
    foreach ($l in [IO.File]::ReadAllLines($evid, $utf8)) {
        if (-not $l.Trim().StartsWith('|')) { continue }
        foreach ($m in [regex]::Matches($l, [regex]::Escape($cal) + '[^|\d]*(\d{2})/(\d{2})/(\d{4})')) {
            $fecha = Get-Date -Year $m.Groups[3].Value -Month $m.Groups[2].Value -Day $m.Groups[1].Value
            $fecha = $fecha.Date
            if ($fecha -le $lim) {
                $estado = if ($fecha -lt $hoy) { 'VENCIDA' } else { 'proxima' }
                $control = ($l.Split('|')[1]).Trim()
                $vence += [pscustomobject]@{ F = $fecha; T = "- $estado $($fecha.ToString('dd/MM/yyyy')): $(Corta $control 90)" }
            }
        }
    }
}

# Modificadas en 7 dias
$recientes = $md | Where-Object { $_.LastWriteTime -ge (Get-Date).AddDays(-7) } |
    Sort-Object LastWriteTime -Descending | Select-Object -First 12 |
    ForEach-Object { "- $($_.LastWriteTime.ToString('dd/MM HH:mm')) $($_.BaseName)" }

# Planes y decisiones (enlaces de la seccion "## Planes y decisiones" de la nota indice)
$planes = @()
$inicio = if ($cfg.notaIndice) { Join-Path $vault $cfg.notaIndice }
if ($inicio -and (Test-Path $inicio)) {
    $txt = [IO.File]::ReadAllText($inicio, $utf8)
    $sec = [regex]::Match($txt, '(?s)## Planes y decisiones(.*?)(\r?\n## |\z)').Groups[1].Value
    $planes = [regex]::Matches($sec, '\[\[([^\]|]+)') | ForEach-Object { $_.Groups[1].Value }
}

# Conservar la seccion manual "Ultimo estado" de la nota anterior
$ultimo = ''
if (Test-Path $nota) {
    $prev = [IO.File]::ReadAllText($nota, $utf8)
    $ultimo = [regex]::Match($prev, '(?s)\r?\n(## [U\u00DA]ltimo estado.*)\z').Groups[1].Value.Trim()
}
if (-not $ultimo) { $ultimo = "## $([char]0xDA)ltimo estado`n`n(Claude agrega aqu$([char]0xED) una l$([char]0xED)nea al cerrar tareas importantes; el script la conserva.)" }

$titulo = [IO.Path]::GetFileNameWithoutExtension($cfg.notaSalida)
$o = New-Object Text.StringBuilder
[void]$o.AppendLine('---')
[void]$o.AppendLine('tags: [contexto, claude]')
[void]$o.AppendLine('---')
[void]$o.AppendLine("# $titulo")
[void]$o.AppendLine('')
[void]$o.AppendLine("> Generado $(Get-Date -Format 'yyyy-MM-dd HH:mm') por Contexto-Obsidian.ps1 (no editar salvo la secci$([char]0xF3)n final).")
[void]$o.AppendLine('')
[void]$o.AppendLine('## Hoy')
[void]$o.AppendLine("- Diario m$([char]0xE1)s reciente: $(if ($diario) { $diario.BaseName } else { '(ninguno)' })")
[void]$o.AppendLine("- $([char]0xDA)ltimo reporte: $(if ($reporte) { $reporte.BaseName } else { '(ninguno)' })")
[void]$o.AppendLine('')
[void]$o.AppendLine("## Pendientes: $abiertas abiertos en $($cfg.carpetas -join ' + '); urgentes ($($urgentes.Count))")
if ($urgentes) { $urgentes | Select-Object -First 15 | ForEach-Object { [void]$o.AppendLine($_) } } else { [void]$o.AppendLine('- (ninguno)') }
[void]$o.AppendLine('')
[void]$o.AppendLine("## Vence pronto ($($cfg.diasVencimiento) d$([char]0xED)as)")
if ($vence) { $vence | Sort-Object F | Select-Object -First 10 | ForEach-Object { [void]$o.AppendLine($_.T) } } else { [void]$o.AppendLine('- (nada)') }
[void]$o.AppendLine('')
[void]$o.AppendLine("## Modificadas en 7 d$([char]0xED)as")
if ($recientes) { $recientes | ForEach-Object { [void]$o.AppendLine($_) } } else { [void]$o.AppendLine('- (ninguna)') }
[void]$o.AppendLine('')
[void]$o.AppendLine('## Planes y decisiones')
[void]$o.AppendLine(($planes -join ' | '))
[void]$o.AppendLine('')
[void]$o.Append($ultimo)
$cuerpo = $o.ToString()

[IO.File]::WriteAllText($nota, $cuerpo + "`n", $utf8)

"[Contexto Obsidian - estado del trabajo, generado al iniciar el chat]"
$cuerpo
exit 0
