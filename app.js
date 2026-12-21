(() => {
  const REPO = "ModdyCraft/ModdyLauncher";
  const RELEASES_API = `https://api.github.com/repos/${REPO}/releases?per_page=10`;

  const FALLBACK_RELEASE = {
    tag_name: "v1.1.0",
    name: "ModdyLauncher v1.1.0",
    prerelease: false,
    published_at: "2026-12-21T01:18:22Z",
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

  let currentTag = FALLBACK_RELEASE.tag_name;

  const SLIDES = [
    {
      kicker: () => `DISPONIBLE AHORA · ${currentTag}`,
      title: "ModdyLauncher",
      desc: "El launcher open source para Minecraft diseñado con la claridad de Epic Games Store. Gestiona instancias Fabric, Forge, NeoForge y Quilt, explora Modrinth y CurseForge, y juega con lanzamientos en Sandbox.",
    },
    {
      kicker: () => "MODRINTH · CURSEFORGE · .MRPACK",
      title: "Modpacks y Loaders",
      desc: "Soporte completo para Vanilla, Fabric, Forge, NeoForge (incluyendo 1.20+ y 26.1+ con Java 25) y Quilt. Elige la versión exacta de cada modpack o usa el buscador contextual por instancia.",
    },
    {
      kicker: () => "INTERACTIVO · CLASSIC 4PX Y SLIM 3PX",
      title: "Visor y Editor 3D",
      desc: "Previsualiza tu skin en 3D con seguimiento de cursor, órbita 360°, animación de caminata, carga directa desde tu cuenta oficial de Microsoft, presets e importación/exportación PNG.",
    },
    {
      kicker: () => "AISLAMIENTO OPCIONAL POR SISTEMA",
      title: "Modo Sandbox",
      desc: "Ejecuta instancias y modpacks compartidos con mayor seguridad usando Bubblewrap (bwrap) o Firejail en Linux, Win32 Job Object en Windows y sandbox-exec en macOS.",
    },
  ];

  function formatBytes(bytes) {
    if (!Number.isFinite(bytes) || bytes <= 0) return "";
    return `${(bytes / (1024 * 1024)).toFixed(1)} MB`;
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
    return ua.includes("linux") || platform.includes("linux") ? "linux" : "windows";
  }

  function classifyAsset(asset) {
    const lower = asset.name.toLowerCase();
    if (lower.endsWith(".msi")) return { os: "windows", label: "Instalador Windows (.msi)", recommended: true, order: 1 };
    if (lower.endsWith(".exe")) return { os: "windows", label: "Instalador Windows (.exe)", recommended: true, order: 1 };
    if (lower.includes("win") && lower.endsWith(".zip")) return { os: "windows", label: "Portable Windows (.zip)", recommended: false, order: 2 };
    if (lower.endsWith(".deb")) return { os: "linux", label: "Paquete Debian / Ubuntu (.deb)", recommended: true, order: 1 };
    if (lower.endsWith(".appimage")) return { os: "linux", label: "Linux AppImage (.AppImage)", recommended: false, order: 2 };
    if (lower.includes("linux") && (lower.endsWith(".tar.gz") || lower.endsWith(".tgz"))) {
      return { os: "linux", label: "Portable Linux (.tar.gz)", recommended: false, order: 3 };
    }
    return null;
  }

  function createAssetRow(asset, meta, tag) {
    const row = document.createElement("div");
    row.className = "asset-row";

    const info = document.createElement("div");
    info.className = "asset-info";

    const labelRow = document.createElement("div");
    labelRow.className = "asset-label-row";

    const label = document.createElement("span");
    label.className = "asset-label";
    label.textContent = meta.label;
    labelRow.appendChild(label);

    if (meta.recommended) {
      const pill = document.createElement("span");
      pill.className = "asset-pill";
      pill.textContent = "Recomendado";
      labelRow.appendChild(pill);
    }

    const filename = document.createElement("div");
    filename.className = "asset-filename";
    filename.textContent = [asset.name, formatBytes(asset.size), tag].filter(Boolean).join(" · ");

    info.appendChild(labelRow);
    info.appendChild(filename);

    const btn = document.createElement("a");
    btn.className = `btn ${meta.recommended ? "btn-primary" : "btn-secondary"} btn-sm`;
    btn.href = asset.browser_download_url;
    btn.rel = "noopener noreferrer";
    btn.textContent = "Descargar";

    row.appendChild(info);
    row.appendChild(btn);
    return row;
  }

  function renderRelease(release, fromLiveApi) {
    currentTag = release.tag_name || "v1.1.0";
    const dateStr = formatDateEs(release.published_at);
    const typeLabel = release.prerelease ? "Pre-release" : "Estable";

    const summaryEl = document.getElementById("release-summary");
    const syncEl = document.getElementById("release-sync-status");
    if (summaryEl) {
      summaryEl.textContent = [currentTag, typeLabel, dateStr ? `Publicado el ${dateStr}` : ""].filter(Boolean).join(" · ");
    }
    if (syncEl) {
      syncEl.textContent = fromLiveApi ? "Sincronizado con GitHub Releases" : "Mostrando versión de respaldo";
    }

    const categorized = (release.assets || [])
      .map((asset) => {
        const meta = classifyAsset(asset);
        return meta ? { asset, meta } : null;
      })
      .filter(Boolean)
      .sort((a, b) => a.meta.order - b.meta.order);

    const winAssets = categorized.filter((i) => i.meta.os === "windows");
    const linuxAssets = categorized.filter((i) => i.meta.os === "linux");

    const winContainer = document.getElementById("windows-assets");
    const linuxContainer = document.getElementById("linux-assets");

    if (winContainer) {
      winContainer.innerHTML = "";
      winAssets.forEach(({ asset, meta }) => winContainer.appendChild(createAssetRow(asset, meta, currentTag)));
    }
    if (linuxContainer) {
      linuxContainer.innerHTML = "";
      linuxAssets.forEach(({ asset, meta }) => linuxContainer.appendChild(createAssetRow(asset, meta, currentTag)));
    }

    const detected = detectOS();
    const primary = detected === "linux" ? linuxAssets[0] || winAssets[0] : winAssets[0] || linuxAssets[0];
    const heroBtn = document.getElementById("hero-primary-dl");
    const heroLabel = document.getElementById("hero-primary-dl-label");
    const heroMeta = document.getElementById("hero-file-meta");

    if (primary && heroBtn && heroLabel) {
      heroBtn.href = primary.asset.browser_download_url;
      heroLabel.textContent =
        primary.meta.os === "linux" ? "Descargar para Linux (.deb)" : "Descargar para Windows (.msi)";
      if (heroMeta) {
        heroMeta.textContent = `${primary.asset.name} · ${formatBytes(primary.asset.size)} · Gratis y Open Source`;
      }
    }
  }

  async function loadLatestRelease() {
    renderRelease(FALLBACK_RELEASE, false);
    try {
      const res = await fetch(RELEASES_API, { headers: { Accept: "application/vnd.github+json" } });
      if (!res.ok) return;
      const releases = await res.json();
      if (!Array.isArray(releases)) return;
      const latest = releases.find((r) => !r.draft && Array.isArray(r.assets) && r.assets.length > 0);
      if (latest) renderRelease(latest, true);
    } catch {
      // Keep fallback silently
    }
  }

  function initCarousel() {
    const items = Array.from(document.querySelectorAll(".rail-item"));
    const kickerEl = document.getElementById("stage-kicker");
    const titleEl = document.getElementById("stage-title");
    const descEl = document.getElementById("stage-desc");
    const stageEl = document.getElementById("carousel-stage");
    if (!items.length || !kickerEl || !titleEl || !descEl) return;

    let activeIdx = 0;
    let timer = null;

    function showSlide(idx) {
      activeIdx = idx;
      const slide = SLIDES[idx] || SLIDES[0];
      kickerEl.textContent = slide.kicker();
      titleEl.textContent = slide.title;
      descEl.textContent = slide.desc;

      items.forEach((btn, i) => {
        btn.classList.remove("active");
        if (i === idx) {
          void btn.offsetWidth; // restart progress animation
          btn.classList.add("active");
        }
      });
    }

    function startAuto() {
      stopAuto();
      timer = setInterval(() => showSlide((activeIdx + 1) % SLIDES.length), 7000);
    }

    function stopAuto() {
      if (timer) clearInterval(timer);
      timer = null;
    }

    items.forEach((btn, i) => {
      btn.addEventListener("click", () => {
        showSlide(i);
        startAuto();
      });
    });

    if (stageEl) {
      stageEl.addEventListener("mouseenter", stopAuto);
      stageEl.addEventListener("mouseleave", startAuto);
    }

    startAuto();
  }

  function initOsTabs() {
    const tabs = document.querySelectorAll(".os-tab");
    const cards = document.querySelectorAll(".platform-card");
    const layout = document.getElementById("downloads-layout");

    tabs.forEach((tab) => {
      tab.addEventListener("click", () => {
        const filter = tab.getAttribute("data-os-filter");
        tabs.forEach((t) => {
          const isActive = t === tab;
          t.classList.toggle("active", isActive);
          t.setAttribute("aria-selected", isActive ? "true" : "false");
        });

        cards.forEach((card) => {
          const platform = card.getAttribute("data-platform");
          card.classList.toggle("hidden", filter !== "all" && platform !== filter);
        });

        if (layout) {
          layout.classList.toggle("single-col", filter !== "all");
        }
      });
    });
  }

  function initOledToggle() {
    const btn = document.getElementById("oled-toggle");
    if (!btn) return;

    function apply(on) {
      document.documentElement.setAttribute("data-oled", on ? "true" : "false");
      btn.setAttribute("aria-pressed", on ? "true" : "false");
      try {
        localStorage.setItem("moddy-oled", on ? "true" : "false");
      } catch {
        // ignore
      }
    }

    try {
      if (localStorage.getItem("moddy-oled") === "true") apply(true);
    } catch {
      // ignore
    }

    btn.addEventListener("click", () => {
      apply(document.documentElement.getAttribute("data-oled") !== "true");
    });
  }

  initOledToggle();
  initCarousel();
  initOsTabs();
  loadLatestRelease();
})();
