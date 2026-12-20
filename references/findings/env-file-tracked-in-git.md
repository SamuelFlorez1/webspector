---
slug: env-file-tracked-in-git
title: .env en el repositorio git
category: seguridad
severity_base: alta
confidence_default: alto
affects_stacks: [universal]
owasp: A07:2021
video: null
---

## Qué es
`.env` está trackeado por git (aparece en `git ls-files`), aun si `.gitignore` lo lista: alguien hizo `git add -f` o se añadió antes del ignore.

## Por qué importa
Aunque el repo sea privado hoy, el historial expone secretos a cualquiera con acceso ahora o en el futuro. Si alguna vez se publica, los valores filtran para siempre.

## Fix
```bash
# 1. Rota los secretos que estaban en el archivo (antes de nada)
# 2. Quítalo del tracking sin borrarlo
git rm --cached .env
# 3. Añade a .gitignore
echo ".env" >> .gitignore
# 4. Commit
git commit -m "chore: untrack .env"
# 5. Limpiar historial (coordinar con equipo — es destructivo)
# BFG:   bfg --delete-files .env
# git-filter-repo: git filter-repo --path .env --invert-paths
```

## Verificar
- `git ls-files | grep .env` → vacío.
- `git log --all --diff-filter=D --name-only | grep .env` muestra la eliminación.
