# =============================================================================
#  Deber 7 · Informe del jefe de cocina (Windows)
#  Sistemas Operativos · EPN · Semana 7
# -----------------------------------------------------------------------------
#  Autores:   Santiago Lema (trabajo individual)
#  Fecha:     2026-12-18
#  Uso de IA: Sí. Claude (Anthropic) ayudó a escribir las secciones; el autor
#             revisó y probó el script en su equipo.
# -----------------------------------------------------------------------------
#  Qué hace: revisa cómo reparte el planificador los cores entre los hilos del
#  equipo y da un veredicto con su código de salida.
#    1 · Cores y SMT              cores físicos, procesadores lógicos y SMT
#    2 · Carga                    cola de listos frente a procesadores lógicos
#    3 · Procesos con más hilos   los 5 procesos con más hilos y el total
#    4 · Cambios de contexto      los 5 procesos con más cambios por segundo
#    5 · Prioridades              procesos con prioridad base distinta de 8
#    6 · Veredicto                ALERTA/OK por sección; código 0 (todo OK) o 1
#  Uso:       .\informe_jefe_cocina.ps1                                   (equipo real)
#             .\informe_jefe_cocina.ps1 -Muestra .\muestras_jefe_windows.json; $LASTEXITCODE
#             .\informe_jefe_cocina.ps1 -Muestra .\muestras_jefe_windows.json -Umbral 3
#             No necesita administrador.
#  Regla:     ALERTA en 2 si la cola de listos supera lógicos × Umbral (2 por defecto).
# =============================================================================

param(
    [double]$Umbral = 2,
    [string]$Muestra = ""
)

$ErrorActionPreference = 'Stop'
$ESTADO = @{}
$M = $null
if ($Muestra) {
    if (-not (Test-Path $Muestra)) { Write-Output "No puedo leer la muestra: $Muestra"; exit 2 }
    $M = Get-Content -Raw -Path $Muestra | ConvertFrom-Json
}

$EQUIPO = $env:COMPUTERNAME
$SALIDA = "jefe_cocina_{0}_{1}.txt" -f $EQUIPO, (Get-Date -Format 'yyyyMMdd_HHmm')
$script:LINEAS = New-Object System.Collections.Generic.List[string]
function Out-Linea([string]$t) { Write-Output $t; $script:LINEAS.Add($t) }
function Titulo([string]$t) { Out-Linea ""; Out-Linea "=== $t ===" }
function Marca($n, $e) { $ESTADO[$n] = $e; Out-Linea "→ Sección ${n}: $e" }

# Lee una propiedad probando varios nombres (la muestra puede usar español o inglés)
function Prop($obj, [string[]]$nombres) {
    foreach ($n in $nombres) {
        if ($null -ne $obj -and $obj.PSObject.Properties.Name -contains $n) { return $obj.$n }
    }
    return $null
}

# --- Datos: equipo real o muestra ---------------------------------------------
function Dato-Procesador {
    if ($M) {
        $p = Prop $M @('procesador','Procesador','processor','Processor','cpu','Win32_Processor')
        return [pscustomobject]@{
            Cores   = [int](Prop $p @('NumberOfCores','cores','Cores'))
            Logicos = [int](Prop $p @('NumberOfLogicalProcessors','logicos','Logicos','logicas'))
        }
    }
    $c = Get-CimInstance Win32_Processor
    [pscustomobject]@{
        Cores   = [int]($c | Measure-Object NumberOfCores -Sum).Sum
        Logicos = [int]($c | Measure-Object NumberOfLogicalProcessors -Sum).Sum
    }
}
function Dato-Cola {
    if ($M) {
        $s = Prop $M @('sistema','Sistema','system','System')
        $v = Prop $s @('ProcessorQueueLength','cola')
        if ($null -eq $v) { $v = Prop $M @('ProcessorQueueLength','cola') }
        return [int]$v
    }
    [int](Get-CimInstance Win32_PerfFormattedData_PerfOS_System).ProcessorQueueLength
}
# Una fila por proceso: Nombre, Id, Hilos, Cambios (por segundo), Prioridad (base)
function Dato-Procesos {
    if ($M) {
        $lista = Prop $M @('procesos','Procesos','processes','Processes')
        return $lista | ForEach-Object {
            [pscustomobject]@{
                Nombre    = [string](Prop $_ @('Name','Nombre','nombre'))
                Id        = [int](Prop $_ @('Id','IDProcess','PID','pid'))
                Hilos     = [int](Prop $_ @('Hilos','hilos','Threads','ThreadCount'))
                Cambios   = [double](Prop $_ @('ContextSwitchesPersec','Cambios','cambios'))
                Prioridad = [int](Prop $_ @('BasePriority','Prioridad','prioridad','Priority'))
            }
        }
    }
    $cambios = @{}
    Get-CimInstance Win32_PerfFormattedData_PerfProc_Thread |
        Group-Object IDProcess | ForEach-Object {
            $cambios[[int]$_.Name] = ($_.Group | Measure-Object ContextSwitchesPersec -Sum).Sum
        }
    Get-CimInstance Win32_Process | ForEach-Object {
        [pscustomobject]@{
            Nombre    = $_.Name
            Id        = [int]$_.ProcessId
            Hilos     = [int]$_.ThreadCount
            Cambios   = [double]($cambios[[int]$_.ProcessId])
            Prioridad = [int]$_.Priority
        }
    }
}

$script:LOGICOS = 1

# --- 1 · Cores y SMT ----------------------------------------------------------
function Seccion1 {
    Titulo "1 · Cores y SMT (procesadores lógicos)"
    $p = Dato-Procesador
    $script:LOGICOS = [math]::Max(1, $p.Logicos)          # la usa la sección 2
    $smt = if ($p.Logicos -gt $p.Cores) { "sí ($([math]::Round($p.Logicos / $p.Cores)) hilos de hardware por core)" } else { "no" }
    Out-Linea "Procesadores lógicos: $($p.Logicos)"
    Out-Linea "Cores físicos: $($p.Cores)"
    Out-Linea "SMT: $smt"
    Marca 1 OK
}

# --- 2 · Carga: cola de listos ------------------------------------------------
function Seccion2 {
    Titulo "2 · Cola de listos frente a procesadores lógicos (umbral: $Umbral por lógico)"
    $cola = Dato-Cola
    $limite = $script:LOGICOS * $Umbral
    Out-Linea "Cola de listos (ProcessorQueueLength): $cola · límite: $limite"
    if ($cola -gt $limite) { Out-Linea "Hay fila: faltan procesadores."; Marca 2 ALERTA }
    else                   { Out-Linea "La cola cabe en los procesadores."; Marca 2 OK }
}

# --- 3 · Procesos con más hilos -----------------------------------------------
function Seccion3 {
    Titulo "3 · Los 5 procesos con más hilos"
    $procs = @(Dato-Procesos)
    $procs | Sort-Object Hilos -Descending | Select-Object -First 5 |
        ForEach-Object { Out-Linea ("{0,-8} {1,6}  {2}" -f $_.Id, $_.Hilos, $_.Nombre) }
    $total = ($procs | Measure-Object Hilos -Sum).Sum
    Out-Linea "Total: $($procs.Count) procesos y $total hilos"
    Marca 3 OK
}

# --- 4 · Cambios de contexto por segundo ---------------------------------------
function Seccion4 {
    Titulo "4 · Los 5 procesos con más cambios de contexto por segundo"
    Dato-Procesos | Sort-Object Cambios -Descending | Select-Object -First 5 |
        ForEach-Object { Out-Linea ("{0,-8} {1,10}  {2}" -f $_.Id, $_.Cambios, $_.Nombre) }
    Marca 4 OK
}

# --- 5 · Prioridades ----------------------------------------------------------
function Seccion5 {
    Titulo "5 · Procesos con prioridad base distinta de 8 (Normal)"
    $otros = @(Dato-Procesos | Where-Object { $_.Prioridad -ne 8 })
    $otros | Sort-Object Prioridad -Descending |
        ForEach-Object { Out-Linea ("{0,-8} {1,4}  {2}" -f $_.Id, $_.Prioridad, $_.Nombre) }
    $altos = @($otros | Where-Object { $_.Prioridad -gt 8 }).Count
    $bajos = @($otros | Where-Object { $_.Prioridad -lt 8 }).Count
    $rt    = @($otros | Where-Object { $_.Prioridad -ge 16 }).Count
    Out-Linea "Más urgentes (> 8): $altos · sin apuro (< 8): $bajos · tiempo real (≥ 16): $rt"
    Marca 5 OK
}

# --- 6 · Veredicto ------------------------------------------------------------
function Seccion6 {
    Titulo "6 · Veredicto"
    $alertas = 0
    foreach ($n in 1..5) {
        $e = if ($ESTADO.ContainsKey($n)) { $ESTADO[$n] } else { "SIN DATO" }
        Out-Linea "Sección ${n}: $e"
        if ($e -eq 'ALERTA') { $alertas++ }
    }
    if ($alertas -eq 0) { Out-Linea "Veredicto: OK (código 0)"; $script:CODIGO = 0 }
    else { Out-Linea "Veredicto: $alertas ALERTA (código 1)"; $script:CODIGO = 1 }
}

Out-Linea ("Informe del jefe de cocina · $EQUIPO · $(Get-Date -Format 'yyyy-MM-dd HH:mm')" + $(if ($Muestra) { " · muestra: $Muestra" } else { "" }))
Seccion1; Seccion2; Seccion3; Seccion4; Seccion5
Seccion6
$script:LINEAS | Set-Content -Path $SALIDA -Encoding UTF8
Write-Output ""
Write-Output "Informe guardado en: $SALIDA"
exit $script:CODIGO
