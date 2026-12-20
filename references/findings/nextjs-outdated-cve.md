---
slug: nextjs-outdated-cve
title: Versión de Next.js con CVE conocida
category: seguridad
severity_base: alta
confidence_default: medio
affects_stacks: [nextjs]
owasp: A06:2021 (Vulnerable and Outdated Components)
video: null
---

## Qué es
La versión de `next` en `package.json` está por debajo del parche que corrige CVEs públicas (bypass de middleware, SSRF en image optimizer, RCE por SVG en image API).

## Por qué importa
Son CVEs con PoC público. Un escaneo externo encuentra la versión por `/_next/static/` fingerprinting y prueba el exploit.

## Cómo detecto
Leo `package.json` y comparo con umbrales conservadores (Next 14 < 14.2, Next 15 < 15.2).

## Fix
```bash
# npm
npm install next@latest
# pnpm
pnpm up next@latest
```

Revisar los release notes del salto mayor y testear con `next build`.

## Cómo verificar el fix
- `cat package.json | jq '.dependencies.next'` muestra la versión parcheada.
- Build pasa.
- `npm audit` no reporta CVE.
