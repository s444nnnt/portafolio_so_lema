# Taller 1 · Semana 7 · Integrante 2 (Windows). Sin administrador, en Windows PowerShell:
#   powershell -ExecutionPolicy Bypass -File .\planificacion.ps1 | Tee-Object salida_windows.txt

"===== W1 ====="
Get-CimInstance Win32_Processor | Select-Object NumberOfCores, NumberOfLogicalProcessors | Format-Table -AutoSize | Out-String
"NUMBER_OF_PROCESSORS = $env:NUMBER_OF_PROCESSORS"

"===== W2 · cola de listos, cambios/s, hilos ====="
1..5 | ForEach-Object {
    Get-CimInstance Win32_PerfFormattedData_PerfOS_System |
        Select-Object ProcessorQueueLength, ContextSwitchesPersec, Threads
    Start-Sleep 1
} | Format-Table -AutoSize | Out-String

"===== W3 · un bucle que no suelta el cocinero ====="
$b = Start-Process powershell -ArgumentList '-NoProfile','-Command','while($true){}' -WindowStyle Minimized -PassThru
Start-Sleep 3
Get-CimInstance Win32_PerfFormattedData_PerfProc_Thread -Filter "IDProcess=$($b.Id)" |
    Sort-Object PercentProcessorTime -Descending |
    Select-Object -First 3 Name, PercentProcessorTime, ContextSwitchesPersec, ThreadState |
    Format-Table -AutoSize | Out-String

"===== W4 · dos bucles en el procesador 0 ====="
$c = Start-Process powershell -ArgumentList '-NoProfile','-Command','while($true){}' -WindowStyle Minimized -PassThru
$b.ProcessorAffinity = 1; $c.ProcessorAffinity = 1
Start-Sleep 5
Get-CimInstance Win32_PerfFormattedData_PerfProc_Process |
    Where-Object { $_.IDProcess -in $b.Id, $c.Id } |
    Select-Object Name, IDProcess, PercentProcessorTime | Format-Table -AutoSize | Out-String

"===== W5 · BelowNormal, RealTime y spoolsv ====="
$c.PriorityClass = 'BelowNormal'; Start-Sleep 5
"b = Normal (Id $($b.Id)), c = BelowNormal (Id $($c.Id))"
Get-CimInstance Win32_PerfFormattedData_PerfProc_Process |
    Where-Object { $_.IDProcess -in $b.Id, $c.Id } |
    Select-Object Name, IDProcess, PercentProcessorTime | Format-Table -AutoSize | Out-String
$c.PriorityClass = 'RealTime'; $c.Refresh()
"Clase tras pedir RealTime: $($c.PriorityClass)"
try { (Get-Process -Name spoolsv -ErrorAction Stop).PriorityClass = 'High'; "spoolsv: cambiado (inesperado)" }
catch { "Mensaje de spoolsv: $($_.Exception.Message)" }

$b, $c | Stop-Process -Force
"===== FIN ====="
