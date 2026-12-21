(() => {
  const REPO = "ModdyCraft/ModdyLauncher";
  const RELEASES_API = `https://api.github.com/repos/${REPO}/releases?per_page=10`;

  // Static fallback used when GitHub API is unreachable or rate-limited.
  const FALLBACK_RELEASE = {
    tag_name: "v1.1.0",
    name: "ModdyLauncher v1.1.0",
    prerelease: false,
    published_at: "2026-12-21T01:18:22Z",
    html_url: `https://github.com/${REPO}/releases/tag/v1.1.0`,
    assets: [
      {
        name: "ModdyLauncher-1.1.0.msi",
        size: 88712338,
        browser_download_url: `https://github.com/${REPO}/releases/download/v1.1.0/ModdyLauncher-1.1.0.msi`,
      },
      {
        name: "ModdyLauncher-windows-x64.zip",
        size: 88185243,
        browser_download_url: `https://github.com/${REPO}/releases/download/v1.1.0/ModdyLauncher-windows-x64.zip`,
      },
      {
        name: "moddylauncher_1.1.0_amd64.deb",
        size: 82150452,
        browser_download_url: `https://github.com/${REPO}/releases/download/v1.1.0/moddylauncher_1.1.0_amd64.deb`,
      },
      {
        name: "ModdyLauncher-Linux-x86_64.AppImage",
        size: 89819640,
        browser_download_url: `https://github.com/${REPO}/releases/download/v1.1.0/ModdyLauncher-Linux-x86_64.AppImage`,
      },
      {
        name: "ModdyLauncher-linux-x64.tar.gz",
        size: 92739461,
        browser_download_url: `https://github.com/${REPO}/releases/download/v1.1.0/ModdyLauncher-linux-x64.tar.gz`,
      },
    ],
  };

  function formatBytes(bytes) {
    if (!Number.isFinite(bytes) || bytes <= 0) return "";
    const mb = bytes / (1024 * 1024);
    return `${mb.toFixed(1)} MB`;
  }

  function formatDateEs(isoDate) {
    if (!isoDate) return "";
    const date = new Date(isoDate);
    if (Number.isNaN(date.getTime())) return "";
    return date.toLocaleDateString("es-ES", {
      day: "numeric",
      month: "short",
      year: "numeric",
    });
  }

  function detectOS() {
    const ua = (navigator.userAgent || "").toLowerCase();
    const platform = (navigator.platform || "").toLowerCase();
    if (ua.includes("linux") || platform.includes("linux")) return "linux";
    return "windows";
  }

  function classifyAsset(asset) {
    const lower = asset.name.toLowerCase();
    if (lower.endsWith(".msi")) {
      return { os: "windows", label: "Instalador Windows (.msi)", recommended: true, order: 1 };
    }
    if (lower.endsWith(".exe")) {
      return { os: "windows", label: "Instalador Windows (.exe)", recommended: true, order: 1 };
    }
    if (lower.includes("win") && lower.endsWith(".zip")) {
      return { os: "windows", label: "Portable Windows (.zip)", recommended: false, order: 2 };
    }
    if (lower.endsWith(".deb")) {
      return { os: "linux", label: "Paquete Debian / Ubuntu (.deb)", recommended: true, order: 1 };
    }
    if (lower.endsWith(".appimage")) {
      return { os: "linux", label: "Linux AppImage (.AppImage)", recommended: false, order: 2 };
    }
    if (lower.includes("linux") && (lower.endsWith(".tar.gz") || lower.endsWith(".tgz"))) {
      return { os: "linux", label: "Portable Linux (.tar.gz)", recommended: false, order: 3 };
    }
    return null;
  }

  function createAssetRow(asset, meta, versionTag) {
    const row = document.createElement("div");
    row.className = `asset-row${meta.recommended ? " recommended" : ""}`;

    const info = document.createElement("div");
    info.className = "asset-info";

    const labelRow = document.createElement("div");
    labelRow.className = "asset-label-row";

    const label = document.createElement("span");
    label.className = "asset-label";
    label.textContent = meta.label;
    labelRow.appendChild(label);

    if (meta.recommended) {
      const badge = document.createElement("span");
      badge.className = "badge badge-accent";
      badge.textContent = "Recomendado";
      labelRow.appendChild(badge);
    }

    const fileMeta = document.createElement("div");
    fileMeta.className = "asset-filename";
    const sizeText = formatBytes(asset.size);
    fileMeta.textContent = [asset.name, sizeText, versionTag].filter(Boolean).join(" · ");

    info.appendChild(labelRow);
    info.appendChild(fileMeta);

    const btn = document.createElement("a");
    btn.className = `btn ${meta.recommended ? "btn-primary" : "btn-outline"} btn-sm`;
    btn.href = asset.browser_download_url;
    btn.rel = "noopener noreferrer";
    btn.textContent = "Descargar";

    row.appendChild(info);
    row.appendChild(btn);
    return row;
  }

  function renderRelease(release, fromLiveApi) {
    const tag = release.tag_name || "v1.1.0";
    const dateStr = formatDateEs(release.published_at);

    const heroBadge = document.getElementById("hero-version-badge");
    const releaseTag = document.getElementById("release-tag");
    const releaseType = document.getElementById("release-type");
    const releaseDate = document.getElementById("release-date");
    const syncStatus = document.getElementById("release-sync-status");

    if (heroBadge) heroBadge.textContent = tag;
    if (releaseTag) releaseTag.textContent = tag;
    if (releaseType) {
      releaseType.textContent = release.prerelease ? "PRE-RELEASE" : "ESTABLE";
      releaseType.className = `badge ${release.prerelease ? "badge-neutral" : "badge-ready"}`;
    }
    if (releaseDate && dateStr) releaseDate.textContent = `Publicado: ${dateStr}`;
    if (syncStatus) {
      syncStatus.innerHTML = `<span class="status-dot"></span>${
        fromLiveApi ? "Sincronizado con GitHub Releases" : "Mostrando versión de respaldo"
      }`;
    }

    const categorized = (release.assets || [])
      .map((asset) => {
        const meta = classifyAsset(asset);
        return meta ? { asset, meta } : null;
      })
      .filter(Boolean)
      .sort((a, b) => a.meta.order - b.meta.order);

    const winAssets = categorized.filter((item) => item.meta.os === "windows");
    const linuxAssets = categorized.filter((item) => item.meta.os === "linux");

    const winContainer = document.getElementById("windows-assets");
    const linuxContainer = document.getElementById("linux-assets");

    if (winContainer) {
      winContainer.innerHTML = "";
      winAssets.forEach(({ asset, meta }) => {
        winContainer.appendChild(createAssetRow(asset, meta, tag));
      });
    }

    if (linuxContainer) {
      linuxContainer.innerHTML = "";
      linuxAssets.forEach(({ asset, meta }) => {
        linuxContainer.appendChild(createAssetRow(asset, meta, tag));
      });
    }

    // Update Hero primary download CTA based on detected OS
    const detectedOs = detectOS();
    const primaryItem =
      detectedOs === "linux"
        ? linuxAssets[0] || winAssets[0]
        : winAssets[0] || linuxAssets[0];

    const heroBtn = document.getElementById("hero-primary-dl");
    const heroBtnLabel = document.getElementById("hero-primary-dl-label");
    const heroFileMeta = document.getElementById("hero-file-meta");

    if (primaryItem && heroBtn && heroBtnLabel) {
      heroBtn.href = primaryItem.asset.browser_download_url;
      heroBtnLabel.textContent =
        primaryItem.meta.os === "linux"
          ? "Descargar para Linux (.deb)"
          : "Descargar para Windows (.msi)";
      if (heroFileMeta) {
        const sizeText = formatBytes(primaryItem.asset.size);
        heroFileMeta.textContent = `${primaryItem.asset.name} · ${sizeText} · ${tag}`;
      }
    }
  }

  async function loadLatestRelease() {
    renderRelease(FALLBACK_RELEASE, false);

    try {
      const res = await fetch(RELEASES_API, {
        headers: { Accept: "application/vnd.github+json" },
      });
      if (!res.ok) return;
      const releases = await res.json();
      if (!Array.isArray(releases) || releases.length === 0) return;

      const latest = releases.find((r) => !r.draft && Array.isArray(r.assets) && r.assets.length > 0);
      if (latest) {
        renderRelease(latest, true);
      }
    } catch {
      // Keep static fallback silently
    }
  }

  function initPersonalization() {
    const accentButtons = document.querySelectorAll("[data-accent-btn]");
    const oledBtn = document.getElementById("oled-toggle");

    function applyAccent(accent) {
      document.documentElement.setAttribute("data-accent", accent);
      accentButtons.forEach((btn) => {
        btn.classList.toggle("active", btn.getAttribute("data-accent-btn") === accent);
      });
      try {
        localStorage.setItem("moddy-accent", accent);
      } catch {
        // Ignore storage errors
      }
    }

    function applyOled(enabled) {
      document.documentElement.setAttribute("data-oled", enabled ? "true" : "false");
      if (oledBtn) oledBtn.setAttribute("aria-pressed", enabled ? "true" : "false");
      try {
        localStorage.setItem("moddy-oled", enabled ? "true" : "false");
      } catch {
        // Ignore storage errors
      }
    }

    try {
      const savedAccent = localStorage.getItem("moddy-accent");
      if (savedAccent) applyAccent(savedAccent);
      const savedOled = localStorage.getItem("moddy-oled");
      if (savedOled === "true") applyOled(true);
    } catch {
      // Ignore storage errors
    }

    accentButtons.forEach((btn) => {
      btn.addEventListener("click", () => {
        const accent = btn.getAttribute("data-accent-btn");
        if (accent) applyAccent(accent);
      });
    });

    if (oledBtn) {
      oledBtn.addEventListener("click", () => {
        const isOn = document.documentElement.getAttribute("data-oled") === "true";
        applyOled(!isOn);
      });
    }
  }

  initPersonalization();
  loadLatestRelease();
})();
