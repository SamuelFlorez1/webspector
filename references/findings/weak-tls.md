---
slug: weak-tls
title: TLS obsoleto habilitado
category: seguridad
severity_base: alta
confidence_default: alto
affects_stacks: [universal]
owasp: A02:2021
video: null
---

## Qué es
El servidor acepta TLS 1.0 o 1.1. Ambos están deprecated por el IETF desde 2021.

## Por qué importa
Son vulnerables a BEAST, POODLE, y débiles en ciphers. Navegadores modernos ya los rechazan; mantenerlos abiertos solo ayuda a atacantes.

## Fix por stack
**nginx:**
```nginx
ssl_protocols TLSv1.2 TLSv1.3;
ssl_ciphers HIGH:!aNULL:!MD5:!3DES;
ssl_prefer_server_ciphers on;
```

**apache:**
```apache
SSLProtocol -all +TLSv1.2 +TLSv1.3
```

**Vercel / Netlify / Cloudflare:** TLS se gestiona por ellos; revisa en dashboard "Minimum TLS Version" → 1.2.

## Verificar
```bash
openssl s_client -connect tu-sitio.com:443 -tls1_1
# debe fallar con "no protocols available"
```
O test online: ssllabs.com/ssltest
