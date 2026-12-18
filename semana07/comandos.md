# Ayuda memoria · Planificación de la CPU (Semana 7)

| Tarea | Linux | Windows (PowerShell) |
|-------|-------|----------------------|
| Contar núcleos (cocineros) | `nproc` · `lscpu` | `Get-CimInstance Win32_Processor \| Select-Object NumberOfCores, NumberOfLogicalProcessors` · `$env:NUMBER_OF_PROCESSORS` |
| Carga / cola de listos | `cat /proc/loadavg` · `vmstat 1 5` (columna `r`) | `Get-CimInstance Win32_PerfFormattedData_PerfOS_System` (`ProcessorQueueLength`) |
| Cambios de contexto por segundo | `vmstat 1 5` (columnas `cs` e `in`) | `Get-CimInstance Win32_PerfFormattedData_PerfOS_System` (`ContextSwitchesPersec`) |
| Cambios de un proceso | `grep ctxt /proc/<PID>/status` | `Get-CimInstance Win32_PerfFormattedData_PerfProc_Thread -Filter "IDProcess=<PID>"` |
| Proceso que solo calcula | `yes > /dev/null &` | `Start-Process powershell -ArgumentList '-NoProfile','-Command','while($true){}' -WindowStyle Minimized -PassThru` |
| Fijar a un núcleo (afinidad) | `taskset -c 0 <comando>` | `$p.ProcessorAffinity = 1` (máscara de bits) |
| Ver en qué núcleo está | `ps -o pid,psr,pcpu,comm -C yes` | `$p.ProcessorAffinity` |
| % de CPU por proceso | `top -b -n 2 -d 3 \| grep -w yes` | `Get-CimInstance Win32_PerfFormattedData_PerfProc_Process` (`PercentProcessorTime`) |
| Bajar la prioridad | `nice -n 10 <comando>` · `renice -n 10 -p <PID>` | `$p.PriorityClass = 'BelowNormal'` |
| Terminar los procesos de prueba | `pkill -x yes` · `kill <PID>` | `Stop-Process -Id <PID>` |

**Voluntario:** el proceso cede la CPU (espera E/S, `sleep`). **Involuntario:** el planificador se la quita (fin del turno o llega uno más urgente).  
**Turno ≈** fracción de CPU que recibe el proceso / involuntarios por segundo. **Eficiencia del turno:** η = q / (q + s).  
**Linux (EEVDF)** reparte por pesos (nice); **Windows** usa prioridad estricta con rescate anti-inanición.

## Hilos y varios cores (Taller 2)

| Tarea | Linux | Windows (PowerShell) |
|-------|-------|----------------------|
| Hilos de un proceso | `ps -o pid,nlwp,comm -p <PID>` | `(Get-Process -Id <PID>).Threads.Count` |
| Número de cada hilo (TID) | `ps -L -o pid,tid,psr,stat,comm -p <PID>` · `ls /proc/<PID>/task` | `(Get-Process -Id <PID>).Threads \| Select-Object Id, ThreadState, PriorityLevel` |
| Procesos con más hilos | `ps -eo nlwp,pid,comm --sort=-nlwp \| head -6` | `Get-Process \| Sort-Object { $_.Threads.Count } -Descending \| Select-Object -First 5` |
| Hilos ejecutándose | `top -H -b -n 1 -p <PID>` | — |
| Compilar con hilos | `gcc -O2 -pthread -o cocina_hilos cocina_hilos.c` | — |
| Repartir trabajo | `./cocina_hilos -n 4` (hilos) | `1..2 \| ForEach-Object { Start-Job $t }` (procesos) |
| Medir el tiempo | `./cocina_hilos -n 4 \| grep TOTAL` | `(Measure-Command { ... }).TotalSeconds` |
| Máscara de afinidad | `taskset -p $$` · `taskset -cp $$` | `[Convert]::ToString([int64]$p.ProcessorAffinity, 2)` |
| Atar a un core | `taskset -c 0 ./cocina_hilos -n 4` | `$p.ProcessorAffinity = 1` |
| Core de cada hilo | `ps -L -o tid,psr,pcpu -p <PID>` | — |

**Hilo principal:** en Linux TID = PID; en Windows los Id de hilos y procesos van aparte.  
**Aceleración:** S = T₁ / Tₙ · **Amdahl:** S = 1 / (f + (1 − f)/P) · **parte serial efectiva:** f = (P/S − 1)/(P − 1).
