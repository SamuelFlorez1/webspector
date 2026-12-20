---
slug: debug-mode-enabled
title: Modo debug activo
category: seguridad
severity_base: alta
confidence_default: medio
affects_stacks: [universal]
owasp: A05:2021 (Security Misconfiguration)
video: null
---

## Qué es
Una flag de debug (`APP_DEBUG=true`, `DEBUG=True`, `WP_DEBUG`, `display_errors=On`) está activa, o una URL inexistente devuelve una stack trace completa.

## Por qué importa
Las trazas revelan paths del servidor, nombres de funciones, versiones de librerías y a veces valores de variables. Es el mapa del tesoro para un atacante.

## Cómo detecto
Grep en archivos de config + request a una URL probablemente inexistente y buscar patrones de traza en la respuesta.

## Falsos positivos típicos
- Flag en `.env.example` o en código de dev local.
- Una página de error bonita que no revela nada.

## Fix por stack
- **Laravel:** `APP_DEBUG=false` en `.env` de producción.
- **Django:** `DEBUG = False` + `ALLOWED_HOSTS` configurado.
- **WordPress:** `define('WP_DEBUG', false)` en wp-config.php.
- **PHP genérico:** `display_errors=Off` en php.ini; log a archivo en `/var/log/` no servido.
- **Node/Next:** quitar logs crudos de error en handlers; usar un handler global que devuelva 500 sin detalles.

## Cómo verificar el fix
- Visitar una URL inexistente: debe ser una página 404 limpia.
- Provocar un error controlado en staging: debe loggearse en servidor, nunca en el HTML respondido.
