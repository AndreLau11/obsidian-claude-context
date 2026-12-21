# obsidian-claude-context

Hook de **Claude Code** que, al iniciar cada sesión, lee un vault de **Obsidian** y le entrega a Claude un resumen del estado del trabajo: pendientes abiertos, urgentes, vencimientos próximos, notas tocadas en la semana y planes en curso.

> *English: A Claude Code `SessionStart` hook that scans an Obsidian vault and injects a compact work-status summary (open/urgent tasks, upcoming deadlines, recently edited notes, active plans) as context for every new session. PowerShell 5.1, no dependencies.*

## Problema que resuelve

Cada sesión nueva de Claude Code arranca sin memoria del trabajo en curso. Con cientos de notas y más de mil tareas repartidas en el vault, explicar el contexto a mano al inicio de cada sesión llevaba varios minutos y se olvidaban cosas urgentes.

Con este hook, Claude empieza cada sesión sabiendo:

- cuántos pendientes hay abiertos y cuáles son urgentes (🔴 o `URGENTE`);
- qué controles o entregables vencen en los próximos N días o ya vencieron;
- qué notas se modificaron en los últimos 7 días;
- cuáles son los planes y decisiones vigentes;
- qué dejó anotado la sesión anterior (sección manual **Último estado**, que el script conserva entre corridas).

## Cómo funciona

```
Inicio de sesión de Claude Code
        │  hook SessionStart
        ▼
Contexto-Obsidian.ps1 ──lee──► vault de Obsidian (solo lectura)
        │
        ├─► escribe "00 Contexto Claude.md" en el vault (visible también desde Obsidian)
        └─► imprime el mismo texto por stdout ──► Claude lo recibe como contexto
```

- **Solo lectura**: la única escritura es la nota generada.
- **Sin dependencias**: PowerShell 5.1 nativo de Windows.
- **Código solo ASCII**: los emojis y acentos se construyen por código, porque PowerShell 5.1 lee como ANSI los scripts sin BOM.

## Instalación

1. Copia `Contexto-Obsidian.ps1` y `config.example.json` a, por ejemplo, `~/.claude/hooks/`.
2. Copia `config.example.json` a `config.json` y ajústalo a tu vault (ver abajo).
3. Registra el hook en `~/.claude/settings.json`:

```json
{
  "hooks": {
    "SessionStart": [
      {
        "hooks": [
          {
            "type": "command",
            "command": "powershell -NoProfile -ExecutionPolicy Bypass -File \"C:\\Users\\<usuario>\\.claude\\hooks\\Contexto-Obsidian.ps1\""
          }
        ]
      }
    ]
  }
}
```

## Configuración (`config.json`)

| Clave | Qué es |
|---|---|
| `vault` | Ruta del vault. Acepta variables de entorno (`%USERPROFILE%`). |
| `notaSalida` | Nombre de la nota generada. |
| `carpetas` | Carpetas del vault donde se cuentan los pendientes (`- [ ]`). |
| `excluir` | Regex de rutas a ignorar (logs, borradores…). |
| `diario` | Carpeta de notas diarias; se muestra la más reciente. |
| `reportes` | Carpeta y patrón del último reporte a mostrar. |
| `notaVencimientos` | Nota con una tabla donde las fechas van como `📅 dd/MM/yyyy`. |
| `diasVencimiento` | Ventana de "vence pronto" (días). |
| `notaIndice` | Nota cuyos enlaces bajo `## Planes y decisiones` se listan. |

Si no existe `config.json`, el script usa `config.example.json`.

## Ejemplo de salida (datos de ejemplo)

```markdown
# 00 Contexto Claude

## Hoy
- Diario más reciente: 2026-12-20
- Último reporte: Reporte Matutino 2026-12-21

## Pendientes: 3 abiertos en Infra + Cumplimiento; urgentes (2)
- 🔴 Renovar certificado del balanceador de pruebas (Pendientes)
- URGENTE: revisar alarma de disco en servidor demo (Pendientes)

## Vence pronto (30 días)
- VENCIDA 18/12/2026: Revision de accesos
- proxima 31/12/2026: Prueba de restauracion

## Modificadas en 7 días
- 21/12 09:22 Vencimientos
- 21/12 09:22 Pendientes

## Planes y decisiones
Plan de respaldos | Migracion a contenedores

## Último estado
- 21/12 Cerrado el cambio de respaldos; falta validar restauración.
```

## Resultados en uso real

- Corre automáticamente en cada sesión, `/clear` y compactación, sin intervención.
- Elimina el arranque "en frío": Claude conoce los urgentes y vencimientos desde el primer mensaje.
- La sección **Último estado** funciona como bitácora de traspaso entre sesiones.

## Autor

Hector Lau, automatización de infraestructura y cumplimiento (ISO 27001) con Claude Code.
