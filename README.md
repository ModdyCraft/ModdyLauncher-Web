# ModdyLauncher — Sitio Web Oficial

Página oficial de presentación y descargas de **[ModdyLauncher v1.1.0](https://github.com/ModdyCraft/ModdyLauncher)** publicada en GitHub Pages.

## Estructura

- `index.html` — Landing page responsiva con Hero, vista previa estilo Epic Games Launcher, características de v1.1.0, descargas (`.msi`, `.zip`, `.deb`, `.AppImage`, `.tar.gz`), guía de Windows SmartScreen y enlaces a Discord/GitHub.
- `styles.css` — Sistema de diseño replicado de `ModernPalette` (`L4DTheme.kt`) con selector de color de acento y modo Pure Black (OLED).
- `app.js` — Consulta dinámica a la API pública de GitHub Releases con respaldo estático (`v1.1.0`), detección de SO y personalización persistente.
- `assets/` — Logo e icono oficial de ModdyLauncher.
- `.github/workflows/deploy.yml` — Despliegue automático a GitHub Pages en cada push a `main`.

## Actualización de versiones

La página consulta automáticamente `https://api.github.com/repos/ModdyCraft/ModdyLauncher/releases?per_page=10` y muestra el último release publicado con assets.

Para actualizar también el respaldo estático (usado solo si GitHub API falla o alcanza rate limit), edita `FALLBACK_RELEASE` en `app.js`.
