# Semana 07 · Planificación de la CPU, hilos y varios cores

**Taller 1 · El jefe de cocina en acción** y **Deber 7 · Informe del jefe de cocina**.

| Archivo | Descripción |
|---------|-------------|
| [comandos.md](comandos.md) | Ayuda memoria de comandos Windows / Linux (Talleres 1 y 2) |
| [planificacion.sh](planificacion.sh) | Script de la semana (Linux, Bash): núcleos, carga, cambios de contexto, afinidad |
| [planificacion.ps1](planificacion.ps1) | Script de la semana (Windows, PowerShell) |
| [salida_linux.txt](salida_linux.txt) | Captura de salida de `planificacion.sh` |
| [salida_windows.txt](salida_windows.txt) | Captura de salida de `planificacion.ps1` |
| [informe_jefe_cocina.sh](informe_jefe_cocina.sh) | Deber 7 · informe del planificador (Linux) |
| [informe_jefe_cocina.ps1](informe_jefe_cocina.ps1) | Deber 7 · informe del planificador (Windows) |
| `jefe_cocina_*.txt` | Informes generados por los scripts del Deber 7 |

Sin `sudo` ni administrador.

```bash
bash planificacion.sh | tee salida_linux.txt
./informe_jefe_cocina.sh -m muestras_jefe_linux.txt; echo $?      # 1 (con -u 1.5: 0)
```
```powershell
powershell -ExecutionPolicy Bypass -File .\planificacion.ps1 | Tee-Object salida_windows.txt
.\informe_jefe_cocina.ps1 -Muestra .\muestras_jefe_windows.json; $LASTEXITCODE   # 1 (con -Umbral 3: 0)
```
