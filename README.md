# ModdyLauncher — Sitio Web Oficial

Página oficial de presentación y descargas de **[ModdyLauncher](https://github.com/ModdyCraft/ModdyLauncher)** publicada en GitHub Pages.

## Estructura

- `index.html` — Landing page responsiva con Hero, vista previa interactiva, características, descargas y guía de Windows SmartScreen.
- `styles.css` — Sistema de diseño replicado de `L4DTheme.kt` (incluye los 5 temas integrados del launcher).
- `app.js` — Consulta dinámica a la API pública de GitHub Releases con respaldo estático y detección automática de sistema operativo.
- `assets/` — Logo e icono oficial de ModdyLauncher.
- `.github/workflows/deploy.yml` — Despliegue automático a GitHub Pages en cada push a `main`.

## Actualización de versiones

La página consulta automáticamente `https://api.github.com/repos/ModdyCraft/ModdyLauncher/releases?per_page=10` y muestra el último release publicado con assets.

Si deseas actualizar también el respaldo estático (usado solo si GitHub API falla o alcanza rate limit), edita el objeto `FALLBACK_RELEASE` en `app.js`.
