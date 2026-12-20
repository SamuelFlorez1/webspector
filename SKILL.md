---
name: webspector
description: Audita seguridad y rendimiento de un sitio web desde dentro de la carpeta del proyecto (modo white-box). Es read-only — nunca modifica archivos. Al terminar genera un reporte HTML y un paquete de prompts de handoff listos para que otras sesiones apliquen los arreglos. Úsala cuando el usuario diga "audita esta web", "revisa seguridad", "mira el rendimiento", "pásale webspector", o invoque la skill por nombre. Cubre 8 chequeos universales (secretos, dependencias vulnerables, headers, exposiciones públicas, modo debug, TLS, performance, imágenes) y chequeos específicos para proyectos Next.js y WordPress.
---

# webspector

Auditor read-only de seguridad y rendimiento para sitios web, pensado para correr **dentro de la carpeta del proyecto** (acceso al código + URL pública).

## Qué hace y qué NO hace

**Hace:**
- Lee archivos del proyecto (código, configs, lockfiles).
- Hace requests HTTP a la URL pública que te den.
- Corre openssl/curl/jq para chequeos pasivos.
- Genera dos archivos en la raíz del proyecto: `webspector-report.html` y `webspector-fixes.md`.

**NO hace:**
- No modifica ningún archivo del proyecto auditado.
- No hace fuzzing, DAST completo, brute-force ni pentesting activo.
- No testea autenticación ni autorización.
- No escanea sin permiso explícito: si el usuario dice que la URL es producción, pregunta antes del primer request.
- No pega contenido de `.env` ni de archivos sensibles en el reporte — solo "secret pattern X encontrado en file:line".
- No inventa resultados: si falta una herramienta, lo dice y sigue con las que hay.

## Flujo

1. **Confirma contexto.** Verifica que el cwd parece una raíz de proyecto (busca `package.json`, `composer.json`, `wp-config.php`, `.git/`, `index.php`, `index.html`, `requirements.txt`, `go.mod`, `Gemfile`). Si no, dilo y pide al usuario que te mueva a la carpeta correcta.

2. **Pregunta las 3 cosas al inicio** en un solo mensaje, si no están claras:
   - URL de producción a auditar.
   - ¿Es producción real, staging o dev local?
   - ¿Maneja auth, pagos o datos sensibles?

   Si declara **producción real**, pide permiso explícito antes del primer request.

3. **Detecta el stack:** `scripts/detect-stack.sh <url>`. Lee archivos locales + headers HTTP.

4. **Anuncia en una línea** qué va a correr (ej.: "voy a correr 8 chequeos universales + 4 específicos de Next.js — tarda ~30s").

5. **Corre detectores**. Todos devuelven JSON con la misma forma. Léelos y agrégalos.

   Universales:
   - `scripts/scan-secrets.sh` (cwd)
   - `scripts/scan-deps.sh` (cwd)
   - `scripts/scan-headers.sh <url>`
   - `scripts/scan-exposures.sh <url>`
   - `scripts/scan-debug-mode.sh <url> <cwd>`
   - `scripts/scan-tls.sh <url>`
   - `scripts/scan-perf.sh <url>`
   - `scripts/scan-images.sh <cwd>`

   Específicos (según stack detectado):
   - `scripts/stacks/nextjs.sh <url> <cwd>`
   - `scripts/stacks/wordpress.sh <url> <cwd>`

6. **Pregunta solo donde haya ambigüedad** que el usuario pueda resolver:
   - "`AKIA...` en `src/config.ts:12` — ¿es key real o ejemplo?"
   - "Vi auth-logic en `middleware.ts` — ¿es tu frontera de auth real?"

   Si un finding trae `needs_user_confirmation: true`, pregunta antes de dejarlo como "alta".

7. **Prioriza findings** por `severidad × confianza × explotabilidad`. Si el entorno es "producción + maneja datos sensibles", sube un escalón las de categoría seguridad.

8. **Genera dos archivos en la raíz del proyecto auditado:**
   - `webspector-report.html` — usar `templates/report.html` como plantilla.
   - `webspector-fixes.md` — un prompt de handoff por cada finding accionable, usando `templates/handoff-prompt.md`.

9. **Resume en pantalla en ≤5 líneas:**
   - Grado general (A/B/C/D/F según cuántas altas/medias haya).
   - Top 3 problemas con su file:line o URL.
   - Ruta a los dos archivos generados.

## Reglas duras

- **Read-only sobre el proyecto auditado.** Solo escribes `webspector-report.html` y `webspector-fixes.md` en su raíz. Nada más.
- **Nunca pegues contenido de `.env`, `wp-config.php`, llaves privadas, tokens** en el reporte ni en el handoff. Solo "pattern X detectado en file:line".
- **Permiso explícito antes del primer request a producción.**
- **Confianza explícita en cada finding.** Si un detector no está seguro, marca `confidence: bajo` y añade "falsos positivos típicos".
- **Si una herramienta falta** (jq, openssl, lighthouse, PSI key, composer, pip, etc.): reporta que ese chequeo quedó fuera, no inventes números, no "estimes".
- **No modifiques archivos del proyecto** aunque el usuario lo pida en medio. Si pide arreglar algo, dile que copie el prompt de `webspector-fixes.md` a una sesión nueva — eso es exactamente para lo que está.
- **Respeta falsos positivos declarados.** Si el proyecto ya tiene `eslint-plugin-security` o `next/security` configurados y encuentran el mismo problema, bájale la severidad y dilo.

## Esquema JSON común de los detectores

Cada script devuelve a stdout:

```json
{
  "detector": "scan-secrets",
  "ran_at": "ISO-8601",
  "findings": [
    {
      "slug": "exposed-secret",
      "severity": "alta",
      "confidence": "alto",
      "evidence": "match AWS AKIA pattern in src/config.ts:12",
      "file": "src/config.ts",
      "line": 12,
      "url": null,
      "needs_user_confirmation": true,
      "question": "¿'AKIA...' es key real o ejemplo?"
    }
  ],
  "errors": [],
  "skipped": []
}
```

Si un detector no puede correr (falta herramienta, timeout, URL bloqueada), devuelve `findings: []` + explica en `errors` o `skipped`.

## Formato del handoff prompt

Un prompt por finding accionable, apilados en `webspector-fixes.md`. Usa `templates/handoff-prompt.md` como plantilla y reemplaza los placeholders.

El prompt debe poder copiarse tal cual a otra sesión de Claude Code y que la sesión aplique el fix sin más preguntas.

## Sobre el entorno

- Herramientas asumidas: `curl`, `jq`, `openssl`, `grep`, `find`. Si algo falta, reporta y sigue.
- Opcionales: `lighthouse` (CLI local), `PSI_API_KEY` (export en env), `npm`/`yarn`/`pnpm`, `composer`, `pip-audit`, `bundle`, `go`.
- La skill nunca instala nada.
