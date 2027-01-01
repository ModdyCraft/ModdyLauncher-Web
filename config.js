/**
 * ModdyLauncher-Web Configuration
 * Edit this file if repository name, Discord invite, or release asset naming changes.
 */
window.MODDY_CONFIG = {
  repo: "ModdyCraft/ModdyLauncher",
  webRepo: "ModdyCraft/ModdyLauncher-Web",
  siteUrl: "https://moddycraft.github.io/ModdyLauncher-Web",
  discordUrl: "https://discord.gg/7as4nD5aU6",
  cacheKey: "moddylauncher_github_cache_v4",
  cacheTtlMs: 5 * 60 * 1000, // 5 minutes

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
    tag_name: "v1.3.8",
    name: "ModdyLauncher v1.3.8",
    prerelease: false,
    published_at: "2027-01-01T02:51:48Z",
    html_url: "https://github.com/ModdyCraft/ModdyLauncher/releases/tag/v1.3.8",
    body: "## ModdyLauncher v1.3.8",
    assets: [
      { name: "ModdyLauncher-1.3.8-windows-x64.msi", size: 75301925, download_count: 0, browser_download_url: "https://github.com/ModdyCraft/ModdyLauncher/releases/download/v1.3.8/ModdyLauncher-1.3.8-windows-x64.msi" },
      { name: "ModdyLauncher-1.3.8-windows-x64.zip", size: 73947716, download_count: 0, browser_download_url: "https://github.com/ModdyCraft/ModdyLauncher/releases/download/v1.3.8/ModdyLauncher-1.3.8-windows-x64.zip" },
      { name: "ModdyLauncher-1.3.8-linux-x64.deb", size: 68752016, download_count: 0, browser_download_url: "https://github.com/ModdyCraft/ModdyLauncher/releases/download/v1.3.8/ModdyLauncher-1.3.8-linux-x64.deb" },
      { name: "ModdyLauncher-1.3.8-linux-x64.tar.gz", size: 79346757, download_count: 0, browser_download_url: "https://github.com/ModdyCraft/ModdyLauncher/releases/download/v1.3.8/ModdyLauncher-1.3.8-linux-x64.tar.gz" },
      { name: "ModdyLauncher-1.3.8-macos-arm64.dmg", size: 85555149, download_count: 0, browser_download_url: "https://github.com/ModdyCraft/ModdyLauncher/releases/download/v1.3.8/ModdyLauncher-1.3.8-macos-arm64.dmg" },
      { name: "ModdyLauncher-1.3.8-macos-x64.dmg", size: 87065049, download_count: 0, browser_download_url: "https://github.com/ModdyCraft/ModdyLauncher/releases/download/v1.3.8/ModdyLauncher-1.3.8-macos-x64.dmg" },
      { name: "ModdyLauncher-1.3.8-macos-arm64.tar.gz", size: 80688656, download_count: 0, browser_download_url: "https://github.com/ModdyCraft/ModdyLauncher/releases/download/v1.3.8/ModdyLauncher-1.3.8-macos-arm64.tar.gz" },
      { name: "ModdyLauncher-1.3.8-macos-x64.tar.gz", size: 81652803, download_count: 0, browser_download_url: "https://github.com/ModdyCraft/ModdyLauncher/releases/download/v1.3.8/ModdyLauncher-1.3.8-macos-x64.tar.gz" },
    ],
  },
};
