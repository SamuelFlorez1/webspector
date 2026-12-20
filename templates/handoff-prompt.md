<!--
Plantilla para cada prompt en webspector-fixes.md.
Reemplaza {{PLACEHOLDERS}}. Cada prompt debe poder copiarse tal cual a otra sesión de Claude Code.
-->

## Fix {{N}} — {{TITLE}}

**Severidad:** {{SEVERITY}} · **Confianza:** {{CONFIDENCE}} · **Esfuerzo estimado:** {{EFFORT}}

### Contexto del proyecto
- Stack: {{STACK}}
- URL de producción: {{URL}}
- Entorno: {{ENV_TYPE}}

### Qué hay que hacer
{{WHAT_TO_DO}}

### Archivos a tocar
{{FILES_LIST}}

### Diff sugerido
```{{LANG}}
{{DIFF}}
```

### Cómo verificar
{{VERIFY_STEPS}}

### Cuidado con
{{CAVEATS}}

### Recurso
{{RESOURCE_LINK}}

---
