---
slug: nextjs-middleware-as-auth
title: middleware.ts usado como única frontera de autenticación
category: seguridad
severity_base: alta
confidence_default: medio
affects_stacks: [nextjs]
owasp: A01:2021 (Broken Access Control)
video: null
---

## Qué es
El `middleware.ts` de Next revisa auth y hace `NextResponse.redirect` si no hay sesión. No hay re-chequeo dentro de las rutas protegidas.

## Por qué importa
En 2026 se publicaron CVEs de bypass de middleware de Next.js (el header `x-middleware-subrequest` permitía saltárselo hasta cierta versión). Si tu única frontera es el middleware, el bypass expone las rutas enteras. Aunque parches los CVE, es un patrón frágil.

## Cómo detecto
Reviso si existe `middleware.ts/js` en la raíz o `src/`, y si contiene palabras como `auth`, `session`, `jwt`, `redirect.*login`.

## Falsos positivos típicos
- Middleware que solo hace i18n, redirects o rewriting (no auth).
- Middleware que llama a `auth()` + dentro de cada handler también se valida.

## Fix (patrón recomendado)
Dentro de cada ruta/handler/server action, vuelve a comprobar la sesión:

```ts
// app/(protected)/dashboard/page.tsx
import { auth } from "@/lib/auth";
import { redirect } from "next/navigation";

export default async function Page() {
  const session = await auth();
  if (!session) redirect("/login");
  // ...
}
```

Deja el middleware para optimizar (saltar hidratación de rutas que seguro requieren login), pero no como única barrera.

## Cómo verificar el fix
- Request directo a una ruta protegida con `curl -H "x-middleware-subrequest: 1"` debe seguir devolviendo 401/redirect.
- Tests de integración que llamen al handler sin cookie → esperan 401.
