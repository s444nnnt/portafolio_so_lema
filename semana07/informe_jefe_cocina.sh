#!/usr/bin/env bash
# =============================================================================
#  Deber 7 · Informe del jefe de cocina (Linux)            
#  Sistemas Operativos · EPN · Semana 7
# -----------------------------------------------------------------------------
#  Autores:   Santiago Lema (trabajo individual)
#  Fecha:     2026-12-18
#  Uso de IA: Sí. Claude (Anthropic) ayudó a completar las secciones a partir de las pistas;
#             el autor revisó y probó el script con la muestra y en su equipo.
# -----------------------------------------------------------------------------
#  Qué debe hacer: revisar cómo reparte el jefe de cocina (planificador) los
#  cocineros (cores) entre las líneas de pasos (hilos) del equipo y dar un veredicto.
#    1 · Cores y SMT           cores físicos, CPU lógicas y si hay SMT
#    2 · Carga                 carga promedio frente a CPU lógicas
#    3 · Procesos con más hilos  los 5 procesos con más hilos y el total de hilos
#    4 · Cambios involuntarios   los 5 con más cambios de contexto involuntarios
#    5 · Prioridades           procesos con nice distinto de 0 o en tiempo real
#    6 · Veredicto             ALERTA/OK por sección; código 0 (todo OK) o 1
#    Secciones 1 y 3       → en el Taller 2 (parte D).
#    Secciones 2, 4, 5 y 6 → en casa.
#  Uso:       chmod +x informe_jefe_cocina.sh
#             ./informe_jefe_cocina.sh                              (equipo real)
#             ./informe_jefe_cocina.sh -m muestras_jefe_linux.txt; echo $?
#             ./informe_jefe_cocina.sh -m muestras_jefe_linux.txt -u 1.5; echo $?
#             No necesita sudo.
#  Regla:     ALERTA en 2 si la carga de 1 minuto supera CPU_lógicas × UMBRAL
#             (UMBRAL 1.0 por defecto). Las demás secciones son informativas (OK).
#  Entrega:   semana07/informe_jefe_cocina.sh en el repositorio de la pareja.
#
#  Cómo completar: reemplaza cada «echo "PENDIENTE ..."» por los comandos que
#  piden las pistas y marca la sección con «marca N OK» o «marca N ALERTA».
#  Los datos ya están listos: usa dato_lscpu, dato_loadavg, dato_ps y dato_ctxt
#  (leen el equipo real o, con -m, la muestra).
# =============================================================================

set -u
export LC_ALL=C

UMBRAL=1.0               # carga por CPU lógica a partir de la cual hay ALERTA
MUESTRA=""
declare -A ESTADO

while getopts "u:m:h" op; do
    case "$op" in
        u) UMBRAL="$OPTARG" ;;
        m) MUESTRA="$OPTARG" ;;
        *) echo "Uso: $0 [-u UMBRAL_POR_CPU] [-m ARCHIVO_MUESTRA]"; exit 2 ;;
    esac
done
if [ -n "$MUESTRA" ] && [ ! -r "$MUESTRA" ]; then
    echo "No puedo leer la muestra: $MUESTRA"; exit 2
fi

EQUIPO="$(hostname -s 2>/dev/null || echo equipo)"
SALIDA="jefe_cocina_${EQUIPO}_$(date +%Y%m%d_%H%M).txt"
titulo() { printf '\n=== %s ===\n' "$1"; }
marca()  { ESTADO[$1]="$2"; printf '→ Sección %s: %s\n' "$1" "$2"; }

# --- Datos (YA ESTÁ HECHO) ----------------------------------------------------
# Cada función da los datos del equipo real o, con -m, la parte de la muestra.
seccion_muestra() { awk -v s="### $1" '$0==s{f=1;next} /^### /{f=0} f && NF' "$MUESTRA"; }
dato_lscpu()   { if [ -n "$MUESTRA" ]; then seccion_muestra lscpu;   else lscpu; fi; }
dato_loadavg() { if [ -n "$MUESTRA" ]; then seccion_muestra loadavg; else cat /proc/loadavg; fi; }
# ps: PID NLWP NI CLS NOMBRE   (NLWP = número de hilos; CLS = clase: TS normal, FF/RR tiempo real)
dato_ps()      { if [ -n "$MUESTRA" ]; then seccion_muestra ps;      else ps -eo pid=,nlwp=,ni=,cls=,comm=; fi; }
# ctxt: PID NOMBRE VOLUNTARIOS INVOLUNTARIOS   (de /proc/<PID>/status)
dato_ctxt() {
    if [ -n "$MUESTRA" ]; then seccion_muestra ctxt; return; fi
    for f in /proc/[0-9]*/status; do
        awk '/^Name:/{n=$2} /^Pid:/{p=$2} /^voluntary_ctxt_switches:/{v=$2}
             /^nonvoluntary_ctxt_switches:/{i=$2} END{if(p!="") print p, n, v, i}' "$f" 2>/dev/null
    done
}

LOGICAS=1   # CPU lógicas: lo llena la sección 1 y lo usa la sección 2

# --- 1 · Cores y SMT ------------------------------------------ (Taller 2) ---
seccion1() {
    titulo "1 · Cores y SMT (CPU lógicas)"
    # Pista: dato_lscpu | awk -F: '/^CPU\(s\):/{gsub(/ /,"",$2); print $2}'   → CPU lógicas
    #        Haz lo mismo con «Thread(s) per core», «Core(s) per socket» y «Socket(s)».
    # Pista: cores físicos = Core(s) per socket × Socket(s)     → $(( a * b ))
    # Pista: SMT = sí si Thread(s) per core es mayor que 1 (el cocinero con dos atriles).
    # Importante: guarda las CPU lógicas en la variable LOGICAS (la usa la sección 2).
    # Regla: informativa → marca 1 OK
    local logicas hilos_core cores_socket sockets fisicos smt
    logicas=$(dato_lscpu | awk -F: '/^CPU\(s\):/{gsub(/ /,"",$2); print $2}')
    hilos_core=$(dato_lscpu | awk -F: '/^Thread\(s\) per core:/{gsub(/ /,"",$2); print $2}')
    cores_socket=$(dato_lscpu | awk -F: '/^Core\(s\) per socket:/{gsub(/ /,"",$2); print $2}')
    sockets=$(dato_lscpu | awk -F: '/^Socket\(s\):/{gsub(/ /,"",$2); print $2}')
    : "${logicas:=1}" "${hilos_core:=1}" "${cores_socket:=1}" "${sockets:=1}"
    fisicos=$(( cores_socket * sockets ))
    if [ "$hilos_core" -gt 1 ]; then smt="sí ($hilos_core hilos de hardware por core)"; else smt="no"; fi
    LOGICAS=$logicas                       # la usa la sección 2
    echo "CPU lógicas: $logicas"
    echo "Cores físicos: $fisicos ($cores_socket por socket × $sockets socket)"
    echo "SMT: $smt"
    marca 1 OK
}

# --- 2 · Carga frente a cocineros --------------------------------- (casa) ----
seccion2() {
    titulo "2 · Carga frente a CPU lógicas (umbral: $UMBRAL por CPU)"
    # Pista: read -r l1 l5 l15 tareas _ < <(dato_loadavg)   → carga de 1, 5 y 15 min
    #        «tareas» es  en_ejecución/total  (líneas de pasos listas o cocinando / todas)
    # Pista: Bash no hace decimales: usa awk para dividir l1 entre LOGICAS.
    #        awk -v l="$l1" -v c="$LOGICAS" -v u="$UMBRAL" 'BEGIN{exit !(l > c*u)}'  → éxito si se pasa
    # Regla: ALERTA si la carga de 1 min supera LOGICAS × UMBRAL; si no, OK.
    local l1 l5 l15 tareas
    read -r l1 l5 l15 tareas _ < <(dato_loadavg)
    echo "Carga 1 / 5 / 15 min: $l1 / $l5 / $l15 · tareas en ejecución/total: $tareas"
    echo "CPU lógicas: $LOGICAS · límite: $(awk -v c="$LOGICAS" -v u="$UMBRAL" 'BEGIN{printf "%.2f", c*u}')"
    echo "Carga por CPU lógica (1 min): $(awk -v l="$l1" -v c="$LOGICAS" 'BEGIN{printf "%.2f", l/c}')"
    # awk termina con éxito (0) si la carga de 1 min supera LOGICAS × UMBRAL
    if awk -v l="$l1" -v c="$LOGICAS" -v u="$UMBRAL" 'BEGIN{exit !(l > c*u)}'; then
        echo "Hay fila: más líneas de pasos listas que cocineros."
        marca 2 ALERTA
    else
        echo "La carga cabe en los cocineros disponibles."
        marca 2 OK
    fi
}

# --- 3 · Más líneas de pasos ---------------------------------- (Taller 2) ---
seccion3() {
    titulo "3 · Los 5 procesos con más hilos"
    # dato_ps da una línea por proceso:  PID NLWP NI CLS NOMBRE   (NLWP = número de hilos)
    # Pista: dato_ps | sort -k2,2 -rn | head -n 5          → los 5 con más hilos
    # Pista: dato_ps | awk '{p++; h+=$2} END{print p, h}'  → procesos y hilos en total
    # Muestra PID, hilos y nombre con  awk '{printf ...}'.
    # Regla: informativa → marca 3 OK
    printf '%-8s %6s  %s\n' PID HILOS NOMBRE
    dato_ps | sort -k2,2 -rn | head -n 5 | awk '{n=$5; for (i=6; i<=NF; i++) n=n" "$i; printf "%-8s %6s  %s\n", $1, $2, n}'
    dato_ps | awk '{p++; h+=$2} END{printf "Total: %d procesos y %d hilos\n", p, h}'
    marca 3 OK
}

# --- 4 · A quiénes les quitan el cocinero -------------------------- (casa) ----
seccion4() {
    titulo "4 · Los 5 con más cambios de contexto involuntarios"
    # dato_ctxt da una línea por proceso:  PID NOMBRE VOLUNTARIOS INVOLUNTARIOS
    #   voluntario   = el plato cedió el cocinero (horno, reloj, espera)
    #   involuntario = el jefe de cocina se lo quitó (se acabó su turno)
    #   (/proc/PID/status cuenta los de la línea principal de cada proceso)
    # Pista: dato_ctxt | sort -k4,4 -rn | head -n 5
    # Extra: si INVOLUNTARIOS > VOLUNTARIOS, escribe «cálculo»; si no, «E/S o espera».
    # Regla: informativa → marca 4 OK
    printf '%-8s %-18s %12s %14s  %s\n' PID NOMBRE VOLUNTARIOS INVOLUNTARIOS TIPO
    # INVOLUNTARIOS > VOLUNTARIOS → el planificador se lo quita: plato de cálculo
    dato_ctxt | sort -k4,4 -rn | head -n 5 |
        awk '{t = ($4 > $3) ? "cálculo" : "E/S o espera";
              printf "%-8s %-18s %12s %14s  %s\n", $1, $2, $3, $4, t}'
    marca 4 OK
}

# --- 5 · Prioridades ---------------------------------------------- (casa) ----
seccion5() {
    titulo "5 · Procesos con prioridad distinta de la normal"
    # Pista: dato_ps | awk '$3 != "0"'          → nice distinto de 0 («-» = no aplica)
    # Pista: la clase normal es TS; FF y RR son de tiempo real:  awk '$4=="FF" || $4=="RR"'
    # Cuenta cuántos tienen nice < 0 (más urgentes), nice > 0 (sin apuro) y tiempo real.
    # Regla: informativa → marca 5 OK
    printf '%-8s %4s %4s  %s\n' PID NI CLS NOMBRE
    # nice distinto de 0 («-» = no aplica, tiempo real) o clase de tiempo real FF/RR
    dato_ps | awk '$3 != "0" || $4 == "FF" || $4 == "RR" {n=$5; for (i=6; i<=NF; i++) n=n" "$i; printf "%-8s %4s %4s  %s\n", $1, $3, $4, n}'
    dato_ps | awk '$3 ~ /^-[0-9]/ {neg++} $3 ~ /^[1-9]/ {pos++} $4=="FF" || $4=="RR" {rt++}
                   END{printf "nice < 0 (más urgentes): %d · nice > 0 (sin apuro): %d · tiempo real: %d\n", neg, pos, rt}'
    marca 5 OK
}

# --- 6 · Veredicto ------------------------------------------------ (casa) ----
seccion6() {
    titulo "6 · Veredicto"
    # Pista: recorre  for n in 1 2 3 4 5  y muestra ${ESTADO[$n]}.
    #        Cuenta las ALERTA y termina con «return 0» si no hay ninguna o «return 1» si hay alguna.
    local n alertas=0
    for n in 1 2 3 4 5; do
        printf 'Sección %s: %s\n' "$n" "${ESTADO[$n]:-SIN DATO}"
        [ "${ESTADO[$n]:-}" = "ALERTA" ] && alertas=$((alertas + 1))
    done
    if [ "$alertas" -eq 0 ]; then
        echo "Veredicto: OK (código 0)"; return 0
    else
        echo "Veredicto: $alertas ALERTA (código 1)"; return 1
    fi
}

principal() {
    echo "Informe del jefe de cocina · $EQUIPO · $(date '+%Y-%m-%d %H:%M')${MUESTRA:+ · muestra: $MUESTRA}"
    seccion1; seccion2; seccion3; seccion4; seccion5; seccion6
}

exec > >(tee "$SALIDA")
principal
codigo=$?
echo
echo "Informe guardado en: $SALIDA"
exit "$codigo"

# -----------------------------------------------------------------------------
#  Subir al portafolio (GitHub), desde la carpeta del repositorio de la pareja:
#    git pull
#    git add semana07/informe_jefe_cocina.sh semana07/jefe_cocina_*.txt
#    git commit -m "Semana 7: informe del jefe de cocina (Linux), secciones 1 y 3"
#    git push
#  Haz un commit al terminar el taller y otro al terminar en casa.
#  Cada integrante hace al menos un commit con su parte (criterio B4 de la rúbrica).
# -----------------------------------------------------------------------------
