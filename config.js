/**
 * ModdyLauncher-Web Configuration
 * Edit this file if repository name, Discord invite, or release asset naming changes.
 */
window.MODDY_CONFIG = {
  repo: "ModdyCraft/ModdyLauncher",
  webRepo: "ModdyCraft/ModdyLauncher-Web",
  siteUrl: "https://moddycraft.github.io/ModdyLauncher-Web",
  discordUrl: "https://discord.gg/7as4nD5aU6",
  cacheKey: "moddylauncher_github_cache_v3",
  cacheTtlMs: 15 * 60 * 1000, // 15 minutes

  // Ordered asset classification rules (matched against lowercase asset filename)
  assetRules: [
    // Windows
    { os: "windows", test: (n) => n.endsWith(".msi"), label: "Instalador Windows (.msi)", arch: "x64", primary: true, order: 1 },
    { os: "windows", test: (n) => n.endsWith(".exe"), label: "Instalador Windows (.exe)", arch: "x64", primary: true, order: 1 },
    { os: "windows", test: (n) => n.includes("win") && n.endsWith(".zip"), label: "Portable Windows (.zip)", arch: "x64", primary: false, order: 2 },

    // Linux
    { os: "linux", test: (n) => n.endsWith(".appimage"), label: "Linux AppImage (.AppImage)", arch: "x64", primary: true, order: 1 },
    { os: "linux", test: (n) => n.endsWith(".deb"), label: "Paquete Debian / Ubuntu (.deb)", arch: "x64", primary: true, order: 2 },
    { os: "linux", test: (n) => n.includes("linux") && (n.endsWith(".tar.gz") || n.endsWith(".tgz")), label: "Portable Linux (.tar.gz)", arch: "x64", primary: false, order: 3 },

    // macOS
    { os: "macos", test: (n) => (n.includes("arm64") || n.includes("aarch64")) && n.endsWith(".dmg"), label: "macOS Apple Silicon (.dmg)", arch: "arm64", primary: true, order: 1 },
    { os: "macos", test: (n) => (n.includes("x64") || n.includes("intel") || n.includes("amd64")) && n.endsWith(".dmg"), label: "macOS Intel (.dmg)", arch: "x64", primary: false, order: 2 },
    { os: "macos", test: (n) => n.endsWith(".dmg"), label: "Instalador macOS (.dmg)", arch: "universal", primary: true, order: 1 },
    { os: "macos", test: (n) => (n.includes("macos") || n.includes("darwin") || n.includes("osx")) && (n.includes("arm64") || n.includes("aarch64")) && n.endsWith(".tar.gz"), label: "Portable macOS Apple Silicon (.tar.gz)", arch: "arm64", primary: false, order: 3 },
    { os: "macos", test: (n) => (n.includes("macos") || n.includes("darwin") || n.includes("osx")) && (n.includes("x64") || n.includes("intel") || n.includes("amd64")) && n.endsWith(".tar.gz"), label: "Portable macOS Intel (.tar.gz)", arch: "x64", primary: false, order: 4 },
  ],

  // Static fallback when GitHub API is unreachable or rate-limited
  fallbackRelease: {
    tag_name: "v1.3.0",
    name: "ModdyLauncher v1.3.0",
    prerelease: false,
    published_at: "2026-12-30T18:17:53Z",
    html_url: "https://github.com/ModdyCraft/ModdyLauncher/releases/tag/v1.3.0",
    body: "### Novedades de ModdyLauncher v1.3.0\n\n- **Auto-Updater obligatorio en dos pasos:** descarga y verifica actualizaciones automáticas con SHA-256 sin tocar tus mundos ni configuraciones.\n- **Almacenamiento autónomo sin SQLite:** elimina `db.db`, reduce >10 MB el paquete y gestiona instancias directamente con `instance.json`.\n- **Integración nativa de `.moddyinst`:** doble clic para importar modpacks e instancias en 1 clic en Windows, Linux y macOS.\n- **Rediseño visual y temas `System` / `Light` / `Dark`:** arranque ultrarrápido, tope seguro de RAM, Discord Rich Presence, diagnóstico de crashes y backups.",
    assets: [
      { name: "ModdyLauncher-1.3.0-windows-x64.msi", size: 75269156, download_count: 0, browser_download_url: "https://github.com/ModdyCraft/ModdyLauncher/releases/download/v1.3.0/ModdyLauncher-1.3.0-windows-x64.msi" },
      { name: "ModdyLauncher-1.3.0-windows-x64.zip", size: 73914717, download_count: 0, browser_download_url: "https://github.com/ModdyCraft/ModdyLauncher/releases/download/v1.3.0/ModdyLauncher-1.3.0-windows-x64.zip" },
      { name: "ModdyLauncher-1.3.0-linux-x64.deb", size: 68717572, download_count: 0, browser_download_url: "https://github.com/ModdyCraft/ModdyLauncher/releases/download/v1.3.0/ModdyLauncher-1.3.0-linux-x64.deb" },
      { name: "ModdyLauncher-1.3.0-linux-x64.tar.gz", size: 79316135, download_count: 0, browser_download_url: "https://github.com/ModdyCraft/ModdyLauncher/releases/download/v1.3.0/ModdyLauncher-1.3.0-linux-x64.tar.gz" },
      { name: "ModdyLauncher-1.3.0-macos-arm64.dmg", size: 85515639, download_count: 0, browser_download_url: "https://github.com/ModdyCraft/ModdyLauncher/releases/download/v1.3.0/ModdyLauncher-1.3.0-macos-arm64.dmg" },
      { name: "ModdyLauncher-1.3.0-macos-x64.dmg", size: 87054310, download_count: 0, browser_download_url: "https://github.com/ModdyCraft/ModdyLauncher/releases/download/v1.3.0/ModdyLauncher-1.3.0-macos-x64.dmg" },
      { name: "ModdyLauncher-1.3.0-macos-arm64.tar.gz", size: 80655012, download_count: 0, browser_download_url: "https://github.com/ModdyCraft/ModdyLauncher/releases/download/v1.3.0/ModdyLauncher-1.3.0-macos-arm64.tar.gz" },
      { name: "ModdyLauncher-1.3.0-macos-x64.tar.gz", size: 81620124, download_count: 0, browser_download_url: "https://github.com/ModdyCraft/ModdyLauncher/releases/download/v1.3.0/ModdyLauncher-1.3.0-macos-x64.tar.gz" },
    ],
  },
};
