---
slug: oversized-image
title: Imagen pesada sin optimización moderna
category: rendimiento
severity_base: baja
confidence_default: alto
affects_stacks: [universal]
owasp: null
video: null
---

## Qué es
Una imagen JPG/PNG/GIF > 500KB (o > 2MB) servida tal cual en `public/`, `static/`, `assets/` o `wp-content/uploads/`.

## Por qué importa
Imágenes grandes dominan el LCP en mobile. Mover una hero de 1.5MB JPG a 180KB WebP suele mejorar LCP > 1s.

## Fix
- **Next.js:** usa `<Image>` de `next/image`, sirve automáticamente AVIF/WebP y redimensiona.
- **WordPress:** plugin de optimización (ShortPixel, Imagify, EWWW) o convertir manual a WebP.
- **Genérico:** `cwebp input.jpg -o output.webp -q 80` + tag `<picture>` con fallback.

## Cómo verificar
- Imagen final < 200KB para hero / < 100KB para content.
- Lighthouse "Properly size images" verde.
