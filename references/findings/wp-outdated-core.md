---
slug: wp-outdated-core
title: WordPress core desactualizado
category: seguridad
severity_base: alta
confidence_default: alto
affects_stacks: [wordpress]
owasp: A06:2021 (Vulnerable and Outdated Components)
video: null
---

## Qué es
La versión de WP core que corre está por debajo del release mayor con soporte.

## Por qué importa
Cada release cierra CVEs. Versiones viejas tienen exploits públicos y automatizados.

## Cómo detecto
Leo `wp-includes/version.php` si lo tengo local, o parseo `/readme.html` si está accesible.

## Fix
- Backup DB + archivos.
- Admin → Dashboard → Updates → "Update WordPress".
- O WP-CLI: `wp core update`.
- Revisa plugins con el core nuevo.

## Cómo verificar
- `wp core version` muestra la nueva.
- Site funciona, login funciona.
- `/readme.html` idealmente devuelve 404 (bloquéalo igual).
