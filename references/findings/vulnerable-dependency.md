---
slug: vulnerable-dependency
title: Dependencia con vulnerabilidad conocida
category: seguridad
severity_base: alta
confidence_default: alto
affects_stacks: [universal]
owasp: A06:2021 (Vulnerable and Outdated Components)
video: null
---

## Qué es
Un paquete en tus dependencias tiene una CVE pública. El auditor nativo (npm/pnpm/composer/pip-audit/etc) la reporta.

## Por qué importa
Es el vector más explotado: los atacantes escanean dependencias conocidas, no tu código. "Me van a hackear por una dep" ≫ "me van a hackear por una lógica original".

## Cómo detecto
Corro el auditor del ecosystem que detecto (npm audit, pnpm audit, composer audit, pip-audit, bundle audit, govulncheck).

## Falsos positivos típicos
- Vulnerabilidad en una transitive dep no alcanzable desde tu código.
- Advisory marcado como "dev only" en una dep de build.

## Fix por stack
- **npm/pnpm/yarn:** `npm audit fix` (o `pnpm audit fix`). Si rompe, actualiza manualmente la raíz de la dep afectada.
- **composer:** `composer update <paquete>` o cambiar constraint en `composer.json`.
- **pip:** fija la versión segura en `requirements.txt`.
- **bundle:** `bundle update <gema>`.

## Cómo verificar el fix
- Re-correr el auditor: 0 findings en esa dep.
- `npm run test` / `composer test` / etc.
- Si la vulnerabilidad es en una API específica, revisar que sigues usando esa API igual.
