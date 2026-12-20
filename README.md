# webspector

Skill de Claude Code para auditar **seguridad** y **rendimiento** de sitios web desde dentro de la carpeta del proyecto.

Es **read-only**: audita, explica, prioriza, y entrega un paquete de prompts para que otras sesiones apliquen los arreglos.

## Qué revisa

**Universales (8):** secretos en código, dependencias vulnerables, headers de seguridad, exposiciones públicas (`.env`, `.git/config`, backups), modo debug, TLS, Core Web Vitals (LCP/CLS/INP), imágenes pesadas.

**Next.js (4):** headers declarados vs servidos, middleware como única frontera de auth, versión con CVE conocida, `NEXT_PUBLIC_*` sensibles.

**WordPress (4):** core/plugins desactualizados, `wp-config.php` expuesto en backups, `/xmlrpc.php` abierto, `WP_DEBUG` activo.

## Instalación

Clona dentro de tu carpeta de skills de Claude Code:

```bash
cd ~/.claude/skills
git clone https://github.com/<tu-usuario>/webspector.git
```

O descarga el zip y descomprime en `~/.claude/skills/webspector/`.

## Uso

Desde cualquier carpeta de proyecto, en Claude Code:

```
/webspector
```

O di: "audita este sitio con webspector, la URL es https://…"

La skill:
1. Pregunta 3 cosas: URL, entorno (prod/staging/dev), si maneja datos sensibles.
2. Detecta el stack.
3. Corre los chequeos.
4. Te muestra un resumen en pantalla.
5. Deja dos archivos en la raíz del proyecto:
   - `webspector-report.html` — reporte compartible.
   - `webspector-fixes.md` — prompts listos para copiar a otra sesión de Claude Code que aplique cada fix.

## Herramientas necesarias

Básicas (deben estar): `curl`, `jq`, `openssl`, `grep`, `find`, `bash`.

Opcionales (mejoran la auditoría si están):
- `lighthouse` (npm) o variable `PSI_API_KEY` exportada.
- `npm` / `pnpm` / `composer` / `pip-audit` / `bundle` / `govulncheck` según tu stack.

Si falta algo, webspector lo dice y sigue con lo que hay — nunca inventa números.

## Qué NO hace

- No modifica archivos del proyecto auditado.
- No hace DAST completo, fuzzing ni pentesting activo.
- No testea auth ni autorización.
- No escanea sin tu permiso explícito si la URL es producción.
- No pega contenido de `.env` ni de archivos sensibles en los reportes.

## Licencia

MIT.
