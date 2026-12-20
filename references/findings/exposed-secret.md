---
slug: exposed-secret
title: Secreto expuesto en el código
category: seguridad
severity_base: alta
confidence_default: medio
affects_stacks: [universal]
owasp: A07:2021 (Identification and Authentication Failures)
video: null
---

## Qué es
Una API key, token, contraseña o llave privada está hardcodeada en un archivo del repo. Puede terminar en git, en el bundle del frontend, o publicada.

## Por qué importa
Un secreto filtrado es tomado por bots en minutos. Rotar es caro y a veces imposible sin downtime.

## Cómo detecto
Grep de patrones conocidos (AWS, Stripe, GitHub, OpenAI, Google, Slack, JWT, PEM). Como siempre hay falsos positivos (ejemplos, fixtures), el detector marca `needs_user_confirmation: true` y pregunta si es real o ejemplo.

## Falsos positivos típicos
- Valor en `.env.example`, `.sample`, `fixtures/`, tests.
- Clave de ejemplo en docs (`AKIAIOSFODNN7EXAMPLE`).
- Stripe test key (`sk_test_...`) usada a propósito.

## Fix por stack
Universal:
1. Rota la clave en el proveedor **ya** (no después del fix del código).
2. Mueve el valor a `.env` y añade `.env` a `.gitignore`.
3. Si ya está en el historial de git: `git filter-repo` o BFG, luego force-push (coordinar con el equipo).
4. En el código, léela por env var.

## Cómo verificar el fix
- `grep -R "AKIA\|sk_live\|ghp_" .` no matchea fuera de `.env`.
- `git log -p -- <file>` no la devuelve.
- La app arranca y usa la variable de env correctamente.
