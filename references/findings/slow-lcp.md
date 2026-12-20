---
slug: slow-lcp
title: LCP (Largest Contentful Paint) alto
category: rendimiento
severity_base: media
confidence_default: alto
affects_stacks: [universal]
owasp: null
video: null
---

## Qué es
El elemento más grande "above the fold" tarda más de 2.5s en aparecer (alta si > 4s).

## Por qué importa
LCP es la métrica de Core Web Vitals que más afecta percepción y SEO. Google lo usa como señal de ranking.

## Causas comunes
- Hero image sin optimizar (WebP/AVIF) y sin `priority` / `fetchpriority="high"`.
- CSS que bloquea el render (fuente custom sin `font-display: swap`).
- Lazy-loading agresivo en imagen above-the-fold.
- Server TTFB alto (hosting barato, DB sin índices).

## Fix por stack
**Next.js:**
```tsx
<Image src="/hero.webp" priority alt="..." width={1600} height={900} />
```

**WordPress:** plugin de optimización de imágenes + preload del hero.

**Genérico:**
```html
<link rel="preload" as="image" href="/hero.webp" fetchpriority="high">
```

## Verificar
Lighthouse / PageSpeed Insights → LCP < 2500ms en mobile.
