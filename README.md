<div align="center">

# 🧠 obsidian-claude-context

**Claude Code arranca cada sesión sabiendo en qué estás trabajando.**

Un hook `SessionStart` que lee tu vault de Obsidian y le entrega a Claude un resumen vivo de tus pendientes, urgencias, vencimientos y planes, antes de que escribas el primer mensaje.

![PowerShell](https://img.shields.io/badge/PowerShell-5.1%2B-5391FE?logo=powershell&logoColor=white)
![Claude Code](https://img.shields.io/badge/Claude%20Code-SessionStart%20hook-D97757?logo=anthropic&logoColor=white)
![Obsidian](https://img.shields.io/badge/Obsidian-vault-7C3AED?logo=obsidian&logoColor=white)
![Dependencias](https://img.shields.io/badge/dependencias-0-success)
![Plataforma](https://img.shields.io/badge/plataforma-Windows-0078D6?logo=windows&logoColor=white)

[Qué hace](#-qué-hace) · [Inicio rápido](#-inicio-rápido) · [Configuración](#%EF%B8%8F-configuración) · [Cómo funciona](#-cómo-funciona) · [Decisiones de diseño](#-decisiones-de-diseño) · [FAQ](#-faq)

</div>

---

> 🇬🇧 **TL;DR (English):** A zero-dependency PowerShell hook for **Claude Code** that scans an **Obsidian** vault on every session start and injects a compact status briefing (open and urgent tasks, upcoming or overdue deadlines, notes edited this week, active plans, and a hand-off log from the previous session). No more cold starts: Claude knows what's on fire from message one.

## 😩 El problema

Cada sesión nueva de un asistente de IA empieza **en frío**. Si tu trabajo vive en un vault con cientos de notas y más de mil tareas, tienes dos opciones malas:

- explicar el contexto a mano cada vez (minutos perdidos y cosas urgentes que se olvidan), o
- pegar notas enteras y llenar el contexto de ruido.

## ✨ Qué hace

Al abrir Claude Code (y también en `/clear` y al compactar), el hook genera **una sola nota compacta** y se la pasa a Claude:

| Sección | Qué contiene |
|---|---|
| 📅 **Hoy** | Último diario y último reporte. |
| 🔥 **Pendientes** | Total de `- [ ]` abiertos y los **urgentes** (🔴 o `URGENTE`), con la nota de origen. |
| ⏰ **Vence pronto** | Fechas `📅 dd/MM/yyyy` vencidas o dentro de la ventana configurada, ordenadas. |
| ✏️ **Modificadas en 7 días** | Las 12 notas tocadas más recientemente. |
| 🧭 **Planes y decisiones** | Enlaces vigentes de tu nota índice. |
| 📝 **Último estado** | Bitácora manual de traspaso entre sesiones; **el script la conserva** al regenerar. |

La misma nota queda en el vault, así que **tú también la ves en Obsidian**.

## 🚀 Inicio rápido

```powershell
# 1. Clonar dentro de la carpeta de hooks de Claude Code
git clone https://github.com/AndreLau11/obsidian-claude-context "$env:USERPROFILE\.claude\hooks\obsidian-claude-context"
cd "$env:USERPROFILE\.claude\hooks\obsidian-claude-context"

# 2. Crear tu configuración
Copy-Item config.example.json config.json
notepad config.json   # apunta "vault" a tu vault

# 3. Probarlo a mano
powershell -NoProfile -ExecutionPolicy Bypass -File .\Contexto-Obsidian.ps1
```

Registra el hook en `~/.claude/settings.json`:

```json
{
  "hooks": {
    "SessionStart": [
      {
        "hooks": [
          {
            "type": "command",
            "command": "powershell -NoProfile -ExecutionPolicy Bypass -File \"%USERPROFILE%\\.claude\\hooks\\obsidian-claude-context\\Contexto-Obsidian.ps1\""
          }
        ]
      }
    ]
  }
}
```

Listo: la próxima sesión de Claude Code arranca con tu contexto.

## ⚙️ Configuración

`config.json` (si no existe, se usa `config.example.json`):

```json
{
  "vault": "%USERPROFILE%\\Documents\\Obsidian Vault",
  "notaSalida": "00 Contexto Claude.md",
  "carpetas": ["Infra", "Cumplimiento"],
  "excluir": "\\\\(logs|progreso)\\\\",
  "diario": "Infra\\Diario",
  "reportes": { "carpeta": "Infra\\Reportes", "patron": "Reporte Matutino*.md" },
  "notaVencimientos": "Cumplimiento\\Vencimientos.md",
  "diasVencimiento": 30,
  "notaIndice": "00 Inicio.md"
}
```

| Clave | Para qué sirve | Opcional |
|---|---|:---:|
| `vault` | Ruta del vault; acepta variables de entorno (`%USERPROFILE%`). | |
| `notaSalida` | Nombre de la nota generada. | |
| `carpetas` | Carpetas donde se cuentan los pendientes `- [ ]`. | |
| `excluir` | Regex de rutas a ignorar (logs, borradores, plantillas…). | ✅ |
| `diario` | Carpeta de notas diarias (se muestra la más reciente). | ✅ |
| `reportes` | Carpeta y patrón del último reporte a mostrar. | ✅ |
| `notaVencimientos` | Nota con una tabla donde las fechas van como `📅 dd/MM/yyyy`. | ✅ |
| `diasVencimiento` | Ventana de "vence pronto", en días. | |
| `notaIndice` | Nota cuyos `[[enlaces]]` bajo `## Planes y decisiones` se listan. | ✅ |

### Convenciones que reconoce en tus notas

```markdown
- [ ] Tarea normal                          → cuenta como pendiente
- [ ] 🔴 Algo que arde                       → pendiente URGENTE
- [ ] URGENTE: otra cosa que arde           → pendiente URGENTE

| Control               | Fecha          |
|-----------------------|----------------|
| Revisión de accesos   | 📅 18/12/2026  |  → VENCIDA / próxima

## Planes y decisiones
[[Plan de respaldos]] | [[Migración a contenedores]]
```

## 🔍 Cómo funciona

```mermaid
flowchart LR
    A([Claude Code<br/>inicia sesión]) -->|hook SessionStart| B[Contexto-Obsidian.ps1]
    C[(Vault de Obsidian)] -->|solo lectura| B
    B -->|escribe| D[📄 00 Contexto Claude.md]
    B -->|stdout| E([Claude recibe<br/>el contexto])
    D -.->|conserva 'Último estado'| B
```

1. Recorre las carpetas configuradas y cuenta los `- [ ]`, separando los urgentes.
2. Busca fechas con 📅 en la tabla de vencimientos y las clasifica en vencidas o próximas.
3. Lista las notas modificadas en la última semana y los planes de la nota índice.
4. Recupera la sección **Último estado** de la corrida anterior.
5. Escribe la nota y la imprime por stdout; Claude Code inyecta esa salida como contexto.

## 📸 Ejemplo de salida

<details open>
<summary><b>00 Contexto Claude.md</b> (datos de ejemplo)</summary>

```markdown
# 00 Contexto Claude

> Generado 2026-12-21 09:22 por Contexto-Obsidian.ps1 (no editar salvo la sección final).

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

</details>

## 🧩 Decisiones de diseño

| Decisión | Por qué |
|---|---|
| **Cero dependencias** | PowerShell 5.1 viene con Windows: nada que instalar ni mantener. |
| **Solo lectura del vault** | La única escritura es la nota generada; tus notas nunca se modifican. |
| **Código 100 % ASCII** | PowerShell 5.1 lee como ANSI los `.ps1` sin BOM; los emojis y acentos se construyen con `[char]` y `\uXXXX` para que funcione en cualquier codificación. |
| **Salida acotada** | Máximo 15 urgentes, 10 vencimientos y 12 recientes: contexto útil sin inflar el costo en tokens de cada sesión. |
| **Bitácora persistente** | "Último estado" sobrevive a cada regeneración y funciona como traspaso entre sesiones. |
| **Falla silenciosa** | Si el vault no existe, avisa en una línea y sale con código 0: nunca bloquea el arranque de Claude Code. |

## ❓ FAQ

<details>
<summary><b>¿Funciona en macOS o Linux?</b></summary>

El script usa solo .NET y cmdlets estándar, así que debería correr con PowerShell 7 (`pwsh`) cambiando `powershell` por `pwsh` en el comando del hook y usando rutas con `/`. Está probado en Windows con PowerShell 5.1.
</details>

<details>
<summary><b>¿Cuánto contexto consume?</b></summary>

Normalmente entre 1 y 3 KB de texto: la salida está acotada a propósito.
</details>

<details>
<summary><b>¿Cómo escribe Claude en "Último estado"?</b></summary>

Basta una instrucción en tu `CLAUDE.md`, por ejemplo: *"al cerrar una tarea importante, agrega una línea en la sección Último estado de `00 Contexto Claude.md`"*. El script conserva esa sección en cada regeneración.
</details>

<details>
<summary><b>¿Mis tareas usan otro formato?</b></summary>

Las expresiones regulares están al inicio de cada sección del script (`- [ ]`, 🔴/`URGENTE`, `📅 dd/MM/yyyy`) y se ajustan en una línea.
</details>

## 📈 En uso real

Nació para gestionar día a día operaciones de infraestructura en la nube y un SGSI ISO 27001 desde un mismo vault (más de 1 000 tareas abiertas en cientos de notas):

- ✅ Corre solo en cada sesión, `/clear` y compactación.
- ✅ Claude conoce los urgentes y vencimientos desde el primer mensaje.
- ✅ "Último estado" se volvió la bitácora de traspaso entre sesiones.

---

<div align="center">

Hecho por **Hector Lau** · automatización de infraestructura y cumplimiento con Claude Code

</div>
