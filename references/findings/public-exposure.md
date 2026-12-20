---
slug: public-exposure
title: Archivo sensible accesible públicamente
category: seguridad
severity_base: alta
confidence_default: alto
affects_stacks: [universal]
owasp: A05:2021 (Security Misconfiguration)
video: null
---

## Qué es
Una URL como `/.env`, `/.git/config`, `/backup.zip`, `/wp-config.php.bak` devuelve HTTP 200. Lo que contiene puede clonarse o leerse desde cualquier navegador.

## Por qué importa
`.git/config` → pueden clonar todo el repo con `git-dumper`. `.env` → ya no es secreto. Un `.zip` de backup → todo el sitio en sus manos.

## Cómo detecto
Pruebo HEAD/GET de rutas conocidas. Solo reporto cuando el status es 200.

## Falsos positivos típicos
- 403 significa que existe pero está bloqueado. No lo reporto, aunque podrías querer que devolviera 404.
- `.well-known/security.txt` es intencional y bueno.

## Fix por stack
- **nginx:** `location ~ /\. { deny all; return 404; }` y bloquear `.sql`, `.bak`, `.zip`, `.log`.
- **apache:** `.htaccess` con `<FilesMatch "^\.|\.(bak|sql|zip|log)$">Require all denied</FilesMatch>`.
- **Next.js on Vercel:** mover archivos fuera de `public/` y usar `headers()` en `next.config` para bloquear.
- **WordPress:** denegar wp-config.* en nginx/apache.

## Cómo verificar el fix
```bash
curl -I https://tu-sitio.com/.env
# debe ser 404 (o 403 como mínimo)
```
