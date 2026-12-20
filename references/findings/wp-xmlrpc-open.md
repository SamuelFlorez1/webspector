---
slug: wp-xmlrpc-open
title: /xmlrpc.php accesible
category: seguridad
severity_base: media
confidence_default: alto
affects_stacks: [wordpress]
owasp: A05:2021 (Security Misconfiguration)
video: null
---

## Qué es
`/xmlrpc.php` responde (200 o 405). Es la API legacy de WP; casi ningún sitio moderno la necesita, y expone vectores de bruteforce y amplificación DDoS.

## Por qué importa
- `system.multicall` permite probar muchas passwords por request.
- `pingback.ping` se puede usar para DDoS por reflexión.

## Fix
**nginx:**
```nginx
location = /xmlrpc.php { deny all; return 404; }
```

**apache (.htaccess):**
```apache
<Files xmlrpc.php>
  Require all denied
</Files>
```

**Plugin:** "Disable XML-RPC" o filtrar `remove_filter('wp_xmlrpc_server', ...)`.

## Falsos positivos
- Si usas Jetpack u otra app que lo necesita, no lo bloquees enteramente — limita por IP.

## Cómo verificar
```bash
curl -I https://tu-sitio.com/xmlrpc.php
# debe ser 403 o 404
```
