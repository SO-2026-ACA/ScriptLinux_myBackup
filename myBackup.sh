#!/bin/bash
set -euo pipefail

VERSION="1.0.0"

# Colores
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m'

# Valores por defecto 
ORIGEN="/"
DESTINO="/home"
NOMBRE=""
EXCLUSION=""
PERMISOS=""
PERMISOS_DEFAULT="550"
RETENCION="183"
FRECUENCIA=""
VERBOSE=false
NO_COMPRESS=false
DRY_RUN=false

# Uso 
usage() {
    cat <<EOF
${BOLD}Uso:${NC} $(basename "$0") [opciones]

${BOLD}Opciones:${NC}
  -o  ORIGEN      Directorio a respaldar          (default: /)
  -d  DESTINO     Directorio donde guardar backup  (default: /home)
  -p  NOMBRE      Nombre del archivo de backup     (default: myBackup_FECHA)
  -e  EXCLUSION   Ruta o patrón a excluir
  -r  PERMISOS    Permisos del archivo generado    (default: 550)
  -t  RETENCION   Días a conservar backups viejos  (default: 183)
  -f  FRECUENCIA  Frecuencia cron "* * * * *"
  -n              No comprimir (genera .tar en lugar de .tar.gz)
  -v              Verbose
  -D              Dry-run: muestra lo que haría sin ejecutar nada
  -V              Mostrar versión y salir

${BOLD}Ejemplo:${NC}
  ./myBackup.sh -o /etc -d /backups -t 30 -v
  ./myBackup.sh -o /home/user -d /mnt/nas -f "0 2 * * *" -t 90
EOF
}

# Parseo de argumentos 
while getopts "d:o:vnDVp:e:r:t:f:" opt; do
    case $opt in
        o) ORIGEN="$OPTARG"    ;;
        d) DESTINO="$OPTARG"   ;;
        v) VERBOSE=true        ;;
        n) NO_COMPRESS=true    ;;
        p) NOMBRE="$OPTARG"    ;;
        e) EXCLUSION="$OPTARG" ;;
        r) PERMISOS="$OPTARG"  ;;
        t) RETENCION="$OPTARG" ;;
        f) FRECUENCIA="$OPTARG";;
        D) DRY_RUN=true        ;;
        V) echo "myBackup v$VERSION"; exit 0 ;;
        *) usage; exit 1 ;;
    esac
done

# Logging 
LOG_FILE="$DESTINO/myBackup.log"

log() {
    local level="$1"
    local msg="$2"
    local ts
    ts=$(date +"%Y-%m-%d %H:%M:%S")
    local color=""
    case "$level" in
        INFO)  color="$GREEN"  ;;
        WARN)  color="$YELLOW" ;;
        ERROR) color="$RED"    ;;
        DRY)   color="$CYAN"   ;;
    esac
    # Siempre escribe en el log (se omite en dry-run para no crear el archivo)
    if [ "$DRY_RUN" = false ]; then
        echo "[$ts][$level] $msg" >> "$LOG_FILE"
    fi
    # Imprime en pantalla si verbose, o siempre para ERROR y DRY
    if [ "$VERBOSE" = true ] || [ "$level" = "ERROR" ] || [ "$level" = "DRY" ]; then
        echo -e "${color}[$ts][$level]${NC} $msg"
    fi
}

# Validación 
validate() {
    local ok=true

    if [ ! -e "$ORIGEN" ]; then
        echo -e "${RED}Error:${NC} el origen '$ORIGEN' no existe." >&2
        ok=false
    fi
    if [ ! -d "$DESTINO" ]; then
        echo -e "${RED}Error:${NC} el destino '$DESTINO' no es un directorio válido." >&2
        ok=false
    elif [ ! -w "$DESTINO" ]; then
        echo -e "${RED}Error:${NC} sin permisos de escritura en '$DESTINO'." >&2
        ok=false
    fi
    if [ -n "$PERMISOS" ] && ! [[ "$PERMISOS" =~ ^[0-7]{3,4}$ ]]; then
        echo -e "${RED}Error:${NC} permisos '$PERMISOS' no es un valor octal válido (ej: 640, 0750)." >&2
        ok=false
    fi
    if [ -n "$RETENCION" ] && ! [[ "$RETENCION" =~ ^[0-9]+$ ]]; then
        echo -e "${RED}Error:${NC} retención '$RETENCION' debe ser un número entero." >&2
        ok=false
    fi

    [ "$ok" = false ] && exit 1
}

validate

# Configuración inicial
DATE=$(date +"%Y-%m-%d_%H-%M-%S")
[ -z "$NOMBRE" ] && NOMBRE="myBackup_$DATE"

if [ "$NO_COMPRESS" = true ]; then
    EXT="tar"
else
    EXT="tar.gz"
fi

RUTA_BACKUP="$DESTINO/$NOMBRE.$EXT"
RUTA_CHECKSUM="${RUTA_BACKUP}.sha256"
SCRIPT_PATH=$(realpath "$0")

if [ "$DRY_RUN" = false ] && [ ! -e "$LOG_FILE" ]; then
    touch "$LOG_FILE"
fi

# Registro en cron 
if [ -n "$FRECUENCIA" ]; then
    CRON_JOB="$FRECUENCIA $SCRIPT_PATH"
    if [ "$DRY_RUN" = true ]; then
        log "DRY" "Cron que se registraría: $CRON_JOB"
    else
        (crontab -l 2>/dev/null | grep -vF "$SCRIPT_PATH"; echo "$CRON_JOB") | crontab -
        log "INFO" "Cron configurado: $CRON_JOB"
    fi
fi

# Resumen de parámetros
if [ "$VERBOSE" = true ] || [ "$DRY_RUN" = true ]; then
    log "INFO" "Origen:    $ORIGEN"
    log "INFO" "Destino:   $DESTINO"
    log "INFO" "Backup:    $RUTA_BACKUP"
    log "INFO" "Retención: ${RETENCION} días"
    [ "$DRY_RUN" = true ] && log "DRY" "Modo dry-run activo — no se modificará nada en disco"
fi

# Construcción del comando tar 
TAR_FLAGS="-c"
[ "$NO_COMPRESS" = false ] && TAR_FLAGS="${TAR_FLAGS}z"
[ "$VERBOSE" = true ]      && TAR_FLAGS="${TAR_FLAGS}v"
TAR_FLAGS="${TAR_FLAGS}f"

TAR_ARGS=("$TAR_FLAGS" "$RUTA_BACKUP")
[ -n "$EXCLUSION" ] && TAR_ARGS+=(--exclude="$EXCLUSION")
TAR_ARGS+=("$ORIGEN")

# Salida en modo dry-run 
if [ "$DRY_RUN" = true ]; then
    log "DRY" "Comando tar: tar ${TAR_ARGS[*]}"
    PERMISOS_APLICADOS="${PERMISOS:-$PERMISOS_DEFAULT}"
    log "DRY" "Permisos que se aplicarían: $PERMISOS_APLICADOS"
    log "DRY" "Checksum que se generaría:  $RUTA_CHECKSUM"
    [ -n "$RETENCION" ] && log "DRY" "Backups a eliminar: archivos *.tar{,.gz} en '$DESTINO' con más de $RETENCION días"
    exit 0
fi

# Creación del backup
if ! tar "${TAR_ARGS[@]}"; then
    log "ERROR" "Falló la creación del backup en $RUTA_BACKUP"
    exit 1
fi
log "INFO" "Backup creado: $RUTA_BACKUP"

# Checksum
sha256sum "$RUTA_BACKUP" > "$RUTA_CHECKSUM"
log "INFO" "Checksum generado: $RUTA_CHECKSUM"

# Permisos
PERMISOS_APLICADOS="${PERMISOS:-$PERMISOS_DEFAULT}"
chmod "$PERMISOS_APLICADOS" "$RUTA_BACKUP"
log "INFO" "Permisos aplicados: $PERMISOS_APLICADOS → $RUTA_BACKUP"

# Limpieza por retención
if [ -n "$RETENCION" ]; then
    mapfile -t OLD_FILES < <(find "$DESTINO" -maxdepth 1 -type f \( -name "*.tar.gz" -o -name "*.tar" \) -mtime +"$RETENCION")
    if [ "${#OLD_FILES[@]}" -gt 0 ]; then
        for f in "${OLD_FILES[@]}"; do
            rm -f "$f"
            log "WARN" "Backup eliminado por retención: $f"
        done
    fi
fi
