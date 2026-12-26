/**
 * ModdyLauncher-Web Configuration
 * Edit this file if repository name, Discord invite, or release asset naming changes.
 */
window.MODDY_CONFIG = {
  repo: "ModdyCraft/ModdyLauncher",
  webRepo: "ModdyCraft/ModdyLauncher-Web",
  siteUrl: "https://moddycraft.github.io/ModdyLauncher-Web",
  discordUrl: "https://discord.gg/7as4nD5aU6",
  cacheKey: "moddylauncher_github_cache_v2",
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
    { os: "macos", test: (n) => n.includes("arm64") && n.endsWith(".dmg"), label: "macOS Apple Silicon (.dmg)", arch: "arm64", primary: true, order: 1 },
    { os: "macos", test: (n) => (n.includes("x64") || n.includes("intel")) && n.endsWith(".dmg"), label: "macOS Intel (.dmg)", arch: "x64", primary: false, order: 2 },
    { os: "macos", test: (n) => n.endsWith(".dmg"), label: "Instalador macOS (.dmg)", arch: "universal", primary: true, order: 1 },
    { os: "macos", test: (n) => n.includes("macos") && n.includes("arm64") && n.endsWith(".tar.gz"), label: "Portable macOS Apple Silicon (.tar.gz)", arch: "arm64", primary: false, order: 3 },
    { os: "macos", test: (n) => n.includes("macos") && n.includes("x64") && n.endsWith(".tar.gz"), label: "Portable macOS Intel (.tar.gz)", arch: "x64", primary: false, order: 4 },
  ],

  // Static fallback when GitHub API is unreachable or rate-limited
  fallbackRelease: {
    tag_name: "v1.2.0",
    name: "ModdyLauncher v1.2.0",
    prerelease: false,
    published_at: "2026-12-26T03:26:16Z",
    html_url: "https://github.com/ModdyCraft/ModdyLauncher/releases/tag/v1.2.0",
    body: "### Novedades de ModdyLauncher v1.2.0\n\n- Soporte oficial para **Windows**, **Linux** y **macOS** (Apple Silicon y Intel).\n- Interfaz oscura moderna, personalización OLED y gestión multi-loader (Vanilla, Fabric, Forge, NeoForge, Quilt).\n- Buscador integrado de **Modrinth** y **CurseForge**, importación `.mrpack`, visor/editor de skins 3D y consola embebida.",
    assets: [
      { name: "ModdyLauncher-1.2.0-windows-x64.msi", size: 87525009, download_count: 0, browser_download_url: "https://github.com/ModdyCraft/ModdyLauncher/releases/download/v1.2.0/ModdyLauncher-1.2.0-windows-x64.msi" },
      { name: "ModdyLauncher-1.2.0-windows-x64.zip", size: 86159656, download_count: 0, browser_download_url: "https://github.com/ModdyCraft/ModdyLauncher/releases/download/v1.2.0/ModdyLauncher-1.2.0-windows-x64.zip" },
      { name: "ModdyLauncher-1.2.0-linux-x64.deb", size: 80964342, download_count: 0, browser_download_url: "https://github.com/ModdyCraft/ModdyLauncher/releases/download/v1.2.0/ModdyLauncher-1.2.0-linux-x64.deb" },
      { name: "ModdyLauncher-1.2.0-linux-x64.tar.gz", size: 91556704, download_count: 0, browser_download_url: "https://github.com/ModdyCraft/ModdyLauncher/releases/download/v1.2.0/ModdyLauncher-1.2.0-linux-x64.tar.gz" },
      { name: "ModdyLauncher-1.2.0-macos-arm64.dmg", size: 97812804, download_count: 0, browser_download_url: "https://github.com/ModdyCraft/ModdyLauncher/releases/download/v1.2.0/ModdyLauncher-1.2.0-macos-arm64.dmg" },
      { name: "ModdyLauncher-1.2.0-macos-x64.dmg", size: 99286049, download_count: 0, browser_download_url: "https://github.com/ModdyCraft/ModdyLauncher/releases/download/v1.2.0/ModdyLauncher-1.2.0-macos-x64.dmg" },
      { name: "ModdyLauncher-1.2.0-macos-arm64.tar.gz", size: 92881497, download_count: 0, browser_download_url: "https://github.com/ModdyCraft/ModdyLauncher/releases/download/v1.2.0/ModdyLauncher-1.2.0-macos-arm64.tar.gz" },
      { name: "ModdyLauncher-1.2.0-macos-x64.tar.gz", size: 93837524, download_count: 0, browser_download_url: "https://github.com/ModdyCraft/ModdyLauncher/releases/download/v1.2.0/ModdyLauncher-1.2.0-macos-x64.tar.gz" },
    ],
  },
};
