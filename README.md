# myBackup

Script de Bash para crear, programar y gestionar backups del sistema de archivos usando `tar`.

![ShellCheck](https://github.com/SO-2026-ACA/ScriptLinux_myBackup/actions/workflows/shellcheck.yml/badge.svg)
![License](https://img.shields.io/badge/licencia-MIT-blue.svg)

## Autores

Trabajo práctico desarrollado en equipo en el marco de la materia **Sistemas Operativos** dictada por el Ing. Angel Caffa en la **Universidad Católica del Uruguay "Dámaso Antonio Larrañaga" (UCU)**.

| Nombre            | GitHub                                             |
|--------           |--------                                            |
| Agustín Ferreira  | [@AgusFerreira4](https://github.com/AgusFerreira4) |
| Conrado Veiga     | [@conradoveiga](https://github.com/conradoveiga)   |
| Agustín Montaña   | [@agusmont616](https://github.com/agusmont616)     |

## Características

- Backups comprimidos (`.tar.gz`) o sin comprimir (`.tar`)
- Registro automático en **cron** para ejecuciones programadas
- **Política de retención** configurable — elimina backups más viejos que N días
- **Checksum SHA-256** generado junto a cada backup para verificar integridad
- **Modo dry-run** (`-D`) — previsualiza todas las acciones sin tocar el disco
- Log con timestamps, niveles `INFO / WARN / ERROR` y salida con colores
- Manejo estricto de errores (`set -euo pipefail`) con códigos de salida claros
- Validación de inputs: existencia del origen, permisos de escritura y formato octal

## Requisitos

- Bash 4.0+
- `tar`, `sha256sum`, `crontab` (disponibles por defecto en la mayoría de distribuciones Linux)

## Uso

```bash
./myBackup.sh [opciones]
```

### Opciones

| Flag | Argumento | Descripción | Default |
|------|-----------|-------------|---------|
| `-o` | `ORIGEN` | Directorio a respaldar | `/` |
| `-d` | `DESTINO` | Directorio donde guardar el backup | `/home` |
| `-p` | `NOMBRE` | Nombre del archivo (sin extensión) | `myBackup_<timestamp>` |
| `-e` | `EXCLUSION` | Ruta o patrón a excluir | — |
| `-r` | `PERMISOS` | Permisos octales del archivo generado | `550` |
| `-t` | `RETENCION` | Días a conservar backups viejos | `183` |
| `-f` | `FRECUENCIA` | Expresión cron para ejecuciones futuras | — |
| `-n` | `NO_COMPRESS` | Sin compresión (genera `.tar`) | off |
| `-v` | `VERBOSE` | Salida detallada (verbose) | off |
| `-D` | `DRY_RUN` | Dry-run: muestra acciones sin ejecutar | off |
| `-V` | `VERSION` | Muestra la versión y sale | — |

## Ejemplos

**Respaldar `/etc` en `/backups`, retener 30 días, con verbose:**
```bash
./myBackup.sh -o /etc -d /backups -t 30 -v
```

**Programar un backup nocturno a las 02:00:**
```bash
./myBackup.sh -o /home/user -d /mnt/nas -f "0 2 * * *" -t 90
```

**Dry-run para previsualizar lo que haría:**
```bash
./myBackup.sh -o /var/www -d /backups -t 7 -D
```

**Backup sin comprimir, excluyendo un directorio:**
```bash
./myBackup.sh -o /srv -d /backups -n -e /srv/cache
```

## Archivos generados

Cada ejecución produce:

```
/backups/
├── myBackup_2025-06-04_02-00-00.tar.gz        # archivo de backup
├── myBackup_2025-06-04_02-00-00.tar.gz.sha256 # checksum SHA-256
└── myBackup.log                                # log con timestamps
```

**Formato del log:**
```
[2025-06-04 02:00:01][INFO] Backup creado: /backups/myBackup_2025-06-04_02-00-00.tar.gz
[2025-06-04 02:00:01][INFO] Checksum generado: /backups/myBackup_2025-06-04_02-00-00.tar.gz.sha256
[2025-06-04 02:00:01][INFO] Permisos aplicados: 550 → /backups/myBackup_2025-06-04_02-00-00.tar.gz
```

**Verificar un backup:**
```bash
sha256sum -c myBackup_2025-06-04_02-00-00.tar.gz.sha256
```

## Licencia

MIT — ver [LICENSE](LICENSE).
