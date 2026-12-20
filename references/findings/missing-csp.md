---
slug: missing-csp
title: Content-Security-Policy ausente
category: seguridad
severity_base: alta
confidence_default: alto
affects_stacks: [universal]
owasp: A05:2021
video: null
---

## Qué es
La respuesta no incluye header `Content-Security-Policy`. CSP le dice al navegador qué orígenes puede cargar como script/style/image/etc.

## Por qué importa
Sin CSP, un XSS exitoso puede cargar scripts de cualquier origen y filtrar datos del usuario. CSP convierte muchos XSS en errores silenciosos.

## Fix por stack
**Next.js** (`next.config.js`):
```js
async headers() {
  return [{
    source: "/:path*",
    headers: [{
      key: "Content-Security-Policy",
      value: "default-src 'self'; script-src 'self' 'unsafe-inline'; img-src 'self' data: https:; style-src 'self' 'unsafe-inline'; frame-ancestors 'none';"
    }]
  }];
}
```

**nginx:**
```nginx
add_header Content-Security-Policy "default-src 'self'; frame-ancestors 'none';" always;
```

**WordPress** (plugin "HTTP Headers" o functions.php con `send_headers`).

Empieza con una política permisiva + `Content-Security-Policy-Report-Only` y aprieta iterando.

## Falsos positivos
- Puede estar en `<meta>` HTML en vez de header; también vale, pero menos confiable.

## Verificar
```bash
curl -I https://tu-sitio.com | grep -i content-security-policy
```
Y navegar el sitio con DevTools abierto — los violations salen en consola.
