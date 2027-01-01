(() => {
  const cfg = window.MODDY_CONFIG;
  const REPO_URL = `https://github.com/${cfg.repo}`;
  const RELEASES_URL = `${REPO_URL}/releases`;
  const API_BASE = `https://api.github.com/repos/${cfg.repo}`;

  // Apply configurable links (Discord / GitHub)
  function applyConfigLinks() {
    ["nav-discord", "community-discord", "footer-discord"].forEach((id) => {
      const el = document.getElementById(id);
      if (el) el.href = cfg.discordUrl;
    });
    ["nav-github", "community-github", "footer-repo"].forEach((id) => {
      const el = document.getElementById(id);
      if (el) el.href = REPO_URL;
    });
    ["changelog-history-link", "footer-releases"].forEach((id) => {
      const el = document.getElementById(id);
      if (el) el.href = RELEASES_URL;
    });
    const issuesEl = document.getElementById("footer-issues");
    if (issuesEl) issuesEl.href = `${REPO_URL}/issues`;
  }

  // Smart OS Detection (navigator.userAgentData -> navigator.userAgent / platform)
  function detectClientOS() {
    const uaData = navigator.userAgentData;
    const rawPlatform = (uaData && uaData.platform) || navigator.platform || "";
    const ua = navigator.userAgent || "";
    const p = rawPlatform.toLowerCase();
    const u = ua.toLowerCase();

    const isMobile =
      (uaData && uaData.mobile === true) ||
      /android|iphone|ipad|ipod|mobile/i.test(u);

    if (isMobile) return { os: "mobile", label: "Móvil" };
    if (p.includes("win") || u.includes("windows")) return { os: "windows", label: "Windows" };
    if (p.includes("mac") || u.includes("mac os") || u.includes("macintosh")) return { os: "macos", label: "macOS" };
    if (p.includes("linux") || u.includes("linux")) return { os: "linux", label: "Linux" };
    return { os: "other", label: "Otro" };
  }

  function formatBytes(bytes) {
    if (!Number.isFinite(bytes) || bytes <= 0) return "";
    return `${(bytes / (1024 * 1024)).toFixed(1)} MB`;
  }

  function formatNumber(n) {
    if (!Number.isFinite(n)) return "0";
    return new Intl.NumberFormat("es-ES").format(n);
  }

  function formatDateEs(iso) {
    if (!iso) return "";
    const d = new Date(iso);
    if (Number.isNaN(d.getTime())) return "";
    return d.toLocaleDateString("es-ES", { day: "numeric", month: "short", year: "numeric" });
  }

  // Safe lightweight Markdown renderer for GitHub release notes
  function escapeHtml(str) {
    return str
      .replace(/&/g, "&amp;")
      .replace(/</g, "&lt;")
      .replace(/>/g, "&gt;")
      .replace(/"/g, "&quot;");
  }

  function renderInlineMarkdown(text) {
    let out = escapeHtml(text);
    out = out.replace(/`([^`]+)`/g, "<code>$1</code>");
    out = out.replace(/\*\*([^*]+)\*\*/g, "<strong>$1</strong>");
    out = out.replace(/\*([^*]+)\*/g, "<em>$1</em>");
    out = out.replace(/\[([^\]]+)\]\((https?:\/\/[^\s)]+)\)/g, '<a href="$2" target="_blank" rel="noopener noreferrer">$1</a>');
    return out;
  }

  function renderMarkdown(md) {
    if (!md || !md.trim()) {
      return '<p class="muted">Sin notas detalladas para esta versión. Consulta el historial en GitHub.</p>';
    }
    const lines = md.replace(/\r\n/g, "\n").split("\n");
    let html = "";
    let inList = false;

    for (const rawLine of lines) {
      const line = rawLine.trim();
      if (!line) {
        if (inList) {
          html += "</ul>";
          inList = false;
        }
        continue;
      }
      if (/^#{1,4}\s+/.test(line)) {
        if (inList) { html += "</ul>"; inList = false; }
        const content = line.replace(/^#{1,4}\s+/, "");
        html += `<h3>${renderInlineMarkdown(content)}</h3>`;
      } else if (/^[-*]\s+/.test(line)) {
        if (!inList) { html += "<ul>"; inList = true; }
        html += `<li>${renderInlineMarkdown(line.replace(/^[-*]\s+/, ""))}</li>`;
      } else {
        if (inList) { html += "</ul>"; inList = false; }
        html += `<p>${renderInlineMarkdown(line)}</p>`;
      }
    }
    if (inList) html += "</ul>";
    return html;
  }

  // Classify assets using config.js rules
  function classifyAssets(assets) {
    const grouped = { windows: [], linux: [], macos: [] };
    for (const asset of assets || []) {
      const lower = (asset.name || "").toLowerCase();
      const rule = cfg.assetRules.find((r) => r.test(lower));
      if (rule) {
        grouped[rule.os].push({ asset, rule });
      }
    }
    Object.keys(grouped).forEach((os) => {
      grouped[os].sort((a, b) => a.rule.order - b.rule.order);
    });
    return grouped;
  }

  function renderPlatformAssets(containerId, items, osName) {
    const el = document.getElementById(containerId);
    if (!el) return;
    el.innerHTML = "";

    if (!items.length) {
      el.innerHTML = `<p class="empty-os">Próximamente para ${osName}. <a href="${RELEASES_URL}" target="_blank" rel="noopener noreferrer">Ver en GitHub</a></p>`;
      return;
    }

    items.forEach(({ asset, rule }) => {
      const card = document.createElement("div");
      card.className = "asset-item";

      const top = document.createElement("div");
      top.className = "asset-item-top";

      const name = document.createElement("span");
      name.className = "asset-name";
      name.textContent = rule.label;

      const btn = document.createElement("a");
      btn.className = `btn ${rule.primary ? "btn-primary" : "btn-secondary"} btn-sm`;
      btn.href = asset.browser_download_url;
      btn.rel = "noopener noreferrer";
      btn.textContent = "Descargar";

      top.appendChild(name);
      top.appendChild(btn);

      const meta = document.createElement("div");
      meta.className = "asset-meta";
      meta.textContent = [asset.name, formatBytes(asset.size)].filter(Boolean).join(" · ");

      card.appendChild(top);
      card.appendChild(meta);
      el.appendChild(card);
    });
  }

  function renderOtherOsDrawer(grouped) {
    const container = document.getElementById("drawer-links");
    if (!container) return;
    container.innerHTML = "";

    const all = [...grouped.windows, ...grouped.linux, ...grouped.macos];
    if (!all.length) {
      const a = document.createElement("a");
      a.className = "drawer-link";
      a.href = RELEASES_URL;
      a.target = "_blank";
      a.rel = "noopener noreferrer";
      a.textContent = "Ver releases en GitHub";
      container.appendChild(a);
      return;
    }

    all.forEach(({ asset, rule }) => {
      const a = document.createElement("a");
      a.className = "drawer-link";
      a.href = asset.browser_download_url;
      a.rel = "noopener noreferrer";
      a.textContent = `${rule.label} (${formatBytes(asset.size)})`;
      container.appendChild(a);
    });
  }

  function updateHeroForOS(client, grouped, tag) {
    const btn = document.getElementById("hero-primary-btn");
    const label = document.getElementById("hero-primary-label");
    const meta = document.getElementById("hero-file-meta");
    if (!btn || !label || !meta) return;

    if (client.os === "windows" && grouped.windows.length) {
      const best = grouped.windows[0];
      btn.href = best.asset.browser_download_url;
      btn.removeAttribute("target");
      btn.removeAttribute("aria-disabled");
      label.textContent = "Descargar para Windows";
      meta.textContent = `${best.asset.name} · ${formatBytes(best.asset.size)} · ${tag}`;
      return;
    }

    if (client.os === "linux" && grouped.linux.length) {
      const best = grouped.linux[0];
      btn.href = best.asset.browser_download_url;
      btn.removeAttribute("target");
      btn.removeAttribute("aria-disabled");
      label.textContent = "Descargar para Linux";
      meta.textContent = `${best.asset.name} · ${formatBytes(best.asset.size)} · ${tag}`;
      return;
    }

    if (client.os === "macos") {
      if (grouped.macos.length) {
        const best = grouped.macos[0];
        btn.href = best.asset.browser_download_url;
        btn.removeAttribute("target");
        btn.removeAttribute("aria-disabled");
        label.textContent = "Descargar para macOS";
        meta.textContent = `${best.asset.name} · ${formatBytes(best.asset.size)} · ${tag}`;
      } else {
        btn.href = RELEASES_URL;
        btn.target = "_blank";
        btn.rel = "noopener noreferrer";
        label.textContent = "macOS (Próximamente)";
        meta.textContent = `Aún no hay instalador .dmg en ${tag} · Ver releases en GitHub`;
      }
      return;
    }

    // Mobile or unsupported OS
    btn.href = RELEASES_URL;
    btn.target = "_blank";
    btn.rel = "noopener noreferrer";
    label.textContent = "Ver descargas en GitHub";
    meta.textContent = `${tag} · Disponible para Windows, Linux y macOS`;
  }

  function updateInstallCommands(grouped) {
    const deb = grouped.linux.find((i) => i.asset.name.toLowerCase().endsWith(".deb"));
    const debEl = document.getElementById("cmd-linux-deb");
    if (deb && debEl) debEl.textContent = `sudo apt install ./${deb.asset.name}`;

    const appImg = grouped.linux.find((i) => i.asset.name.toLowerCase().endsWith(".appimage"));
    const appImgEl = document.getElementById("cmd-linux-appimage");
    if (appImg && appImgEl) appImgEl.textContent = `chmod +x ${appImg.asset.name} && ./${appImg.asset.name}`;

    const tar = grouped.linux.find((i) => {
      const lower = i.asset.name.toLowerCase();
      return lower.endsWith(".tar.gz") || lower.endsWith(".tgz");
    });
    const tarEl = document.getElementById("cmd-linux-tar");
    if (tar && tarEl) tarEl.textContent = `tar -xzf ${tar.asset.name}`;
  }

  function hasClassifiedAssets(release) {
    if (!release || !Array.isArray(release.assets) || !release.assets.length) return false;
    const grouped = classifyAssets(release.assets);
    return grouped.windows.length > 0 || grouped.linux.length > 0 || grouped.macos.length > 0;
  }

  function renderAll(data, sourceLabel) {
    const release = hasClassifiedAssets(data.release) ? data.release : cfg.fallbackRelease;
    const tag = release.tag_name || cfg.fallbackRelease.tag_name;
    const dateStr = formatDateEs(release.published_at);
    const grouped = classifyAssets(release.assets);
    const client = detectClientOS();

    // Badges
    const verEl = document.getElementById("badge-version");
    const previewVer = document.getElementById("preview-ver");
    if (verEl) verEl.textContent = tag;
    if (previewVer) previewVer.textContent = tag;

    const starsEl = document.getElementById("badge-stars");
    if (starsEl && Number.isFinite(data.stars) && data.stars > 0) {
      starsEl.textContent = `★ ${formatNumber(data.stars)}`;
      starsEl.hidden = false;
    }

    const dlEl = document.getElementById("badge-downloads");
    if (dlEl && Number.isFinite(data.totalDownloads) && data.totalDownloads > 0) {
      dlEl.textContent = `↓ ${formatNumber(data.totalDownloads)} descargas`;
      dlEl.hidden = false;
    }

    // Hero & Drawer
    updateHeroForOS(client, grouped, tag);
    renderOtherOsDrawer(grouped);

    // Changelog
    const changelogMeta = document.getElementById("changelog-meta");
    const changelogBody = document.getElementById("changelog-body");
    if (changelogMeta) {
      changelogMeta.textContent = `${release.name || tag}${dateStr ? ` · Publicado el ${dateStr}` : ""}`;
    }
    if (changelogBody) {
      changelogBody.innerHTML = renderMarkdown(release.body);
    }

    // Downloads Matrix
    const dlMeta = document.getElementById("downloads-meta");
    const syncEl = document.getElementById("sync-status");
    if (dlMeta) dlMeta.textContent = `${tag}${dateStr ? ` · ${dateStr}` : ""}`;
    if (syncEl) syncEl.textContent = sourceLabel;

    renderPlatformAssets("assets-windows", grouped.windows, "Windows");
    renderPlatformAssets("assets-linux", grouped.linux, "Linux");
    renderPlatformAssets("assets-macos", grouped.macos, "macOS");
    updateInstallCommands(grouped);
  }

  // Cache helpers (stale-while-revalidate with ETag support)
  function isReleaseOlderThanFallback(release) {
    const relTime = Date.parse(release && release.published_at);
    const fbTime = Date.parse(cfg.fallbackRelease && cfg.fallbackRelease.published_at);
    return Number.isFinite(relTime) && Number.isFinite(fbTime) && relTime < fbTime;
  }

  function readCache() {
    try {
      const raw = localStorage.getItem(cfg.cacheKey);
      if (!raw) return null;
      const parsed = JSON.parse(raw);
      if (!parsed || !parsed.payload || !hasClassifiedAssets(parsed.payload.release)) {
        return null;
      }
      if (isReleaseOlderThanFallback(parsed.payload.release)) {
        return null;
      }
      return {
        timestamp: parsed.timestamp || 0,
        payload: parsed.payload,
        etags: parsed.etags || {},
      };
    } catch {
      return null;
    }
  }

  function writeCache(payload, etags) {
    try {
      localStorage.setItem(
        cfg.cacheKey,
        JSON.stringify({ timestamp: Date.now(), payload, etags: etags || {} })
      );
    } catch {
      // Ignore quota / privacy mode errors
    }
  }

  async function fetchWithEtag(url, etag) {
    const headers = { Accept: "application/vnd.github+json" };
    if (etag) headers["If-None-Match"] = etag;
    return fetch(url, { headers, cache: "no-cache" });
  }

  async function fetchGitHubData() {
    const cached = readCache();
    const fallbackPayload = { release: cfg.fallbackRelease, stars: 0, totalDownloads: 0 };

    // Immediate paint from cache or static fallback so page is never empty
    if (cached) {
      renderAll(cached.payload, "Verificando actualizaciones...");
    } else {
      renderAll(fallbackPayload, "Cargando desde GitHub...");
    }

    const prevEtags = (cached && cached.etags) || {};

    try {
      const [latestRes, repoRes, listRes] = await Promise.all([
        fetchWithEtag(`${API_BASE}/releases/latest`, prevEtags.latest),
        fetchWithEtag(API_BASE, prevEtags.repo),
        fetchWithEtag(`${API_BASE}/releases?per_page=30`, prevEtags.list),
      ]);

      const nextEtags = {
        latest: latestRes.headers.get("etag") || prevEtags.latest || null,
        repo: repoRes.headers.get("etag") || prevEtags.repo || null,
        list: listRes.headers.get("etag") || prevEtags.list || null,
      };

      let release = null;
      if (latestRes.status === 304 && cached) {
        release = cached.payload.release;
      } else if (latestRes.ok) {
        const candidate = await latestRes.json();
        if (hasClassifiedAssets(candidate)) {
          release = candidate;
        }
      }

      let releases = null;
      let totalDownloads = cached ? cached.payload.totalDownloads : 0;
      if (listRes.status !== 304 && listRes.ok) {
        const parsedList = await listRes.json();
        if (Array.isArray(parsedList)) {
          releases = parsedList;
          if (!release) {
            release = releases.find((r) => !r.draft && hasClassifiedAssets(r)) || null;
          }
          totalDownloads = 0;
          for (const rel of releases) {
            for (const a of rel.assets || []) {
              totalDownloads += a.download_count || 0;
            }
          }
        }
      }

      if (!release) {
        if (cached) {
          renderAll(cached.payload, "Datos en caché (GitHub API)");
        } else {
          renderAll(fallbackPayload, "Modo respaldo local");
        }
        return;
      }

      let stars = cached ? cached.payload.stars : 0;
      if (repoRes.status !== 304 && repoRes.ok) {
        const repoJson = await repoRes.json();
        stars = repoJson.stargazers_count || 0;
      }

      const payload = { release, stars, totalDownloads };
      writeCache(payload, nextEtags);
      renderAll(payload, "Sincronizado con GitHub API");
    } catch {
      if (cached) {
        renderAll(cached.payload, "Datos en caché (sin conexión)");
      } else {
        renderAll(fallbackPayload, "Modo respaldo (sin conexión)");
      }
    }
  }

  // Interactive UI controls
  function initInteractions() {
    // Other platforms drawer toggle
    const toggleBtn = document.getElementById("toggle-other-os");
    const drawer = document.getElementById("other-os-drawer");
    if (toggleBtn && drawer) {
      toggleBtn.addEventListener("click", () => {
        const open = drawer.hidden;
        drawer.hidden = !open;
        toggleBtn.setAttribute("aria-expanded", open ? "true" : "false");
      });
    }

    // Contextual install tabs (auto-select detected OS)
    const tabs = document.querySelectorAll("[data-install-os]");
    const panels = document.querySelectorAll("[data-install-panel]");

    function selectInstallOs(os) {
      const target = ["windows", "linux", "macos"].includes(os) ? os : "windows";
      tabs.forEach((t) => {
        const active = t.getAttribute("data-install-os") === target;
        t.classList.toggle("active", active);
        t.setAttribute("aria-selected", active ? "true" : "false");
      });
      panels.forEach((p) => {
        p.hidden = p.getAttribute("data-install-panel") !== target;
      });
    }

    const client = detectClientOS();
    selectInstallOs(client.os);
    const installSub = document.getElementById("install-subtitle");
    if (installSub && ["windows", "linux", "macos"].includes(client.os)) {
      installSub.textContent = `Detectamos ${client.label}. Sigue estos pasos para instalar ModdyLauncher.`;
    }

    tabs.forEach((tab) => {
      tab.addEventListener("click", () => selectInstallOs(tab.getAttribute("data-install-os")));
    });

    // Auto-detected native terminal installer switcher (Windows PowerShell vs Linux/macOS)
    const siteUrl = cfg.siteUrl || "https://moddycraft.github.io/ModdyLauncher-Web";
    const webRepo = cfg.webRepo || "ModdyCraft/ModdyLauncher-Web";
    const univTabs = document.querySelectorAll("[data-universal-os]");
    const univCmd = document.getElementById("cmd-universal");
    const univNote = document.getElementById("universal-note");
    const univSrcLink = document.getElementById("universal-source-link");
    const univGhLink = document.getElementById("universal-github-link");
    const univSub = document.getElementById("universal-subtitle");

    const nativeInstallers = {
      windows: {
        cmd: `irm ${siteUrl}/install.ps1 | iex`,
        note: "Ejecuta este comando en <strong>PowerShell</strong>. Instala o actualiza la versión portable sin requerir administrador por defecto.",
        file: "install.ps1",
      },
      unix: {
        cmd: `curl -fsSL ${siteUrl}/install.sh | bash`,
        note: "Ejecuta este comando en <strong>Terminal</strong> (Linux o macOS). Detecta tu sistema y arquitectura automáticamente.",
        file: "install.sh",
      },
    };

    function selectUniversalOs(target) {
      const key = target === "unix" ? "unix" : "windows";
      const spec = nativeInstallers[key];
      univTabs.forEach((t) => {
        const active = t.getAttribute("data-universal-os") === key;
        t.classList.toggle("active", active);
        t.setAttribute("aria-selected", active ? "true" : "false");
      });
      if (univCmd) univCmd.textContent = spec.cmd;
      if (univNote) univNote.innerHTML = spec.note;
      if (univSrcLink) {
        univSrcLink.href = `./${spec.file}`;
        univSrcLink.textContent = `Ver código del script (${spec.file})`;
      }
      if (univGhLink) {
        univGhLink.href = `https://github.com/${webRepo}/blob/main/${spec.file}`;
      }
    }

    selectUniversalOs(client.os === "linux" || client.os === "macos" ? "unix" : "windows");
    if (univSub && ["windows", "linux", "macos"].includes(client.os)) {
      univSub.textContent = `Detectamos ${client.label}. Usa este comando nativo para instalar o actualizar ModdyLauncher.`;
    }

    univTabs.forEach((tab) => {
      tab.addEventListener("click", () => selectUniversalOs(tab.getAttribute("data-universal-os")));
    });

    // 1-click copy buttons
    document.querySelectorAll("[data-copy-target]").forEach((btn) => {
      btn.addEventListener("click", async () => {
        const targetEl = document.getElementById(btn.getAttribute("data-copy-target"));
        if (!targetEl) return;
        try {
          await navigator.clipboard.writeText(targetEl.textContent.trim());
          const prev = btn.textContent;
          btn.textContent = "Copiado";
          setTimeout(() => { btn.textContent = prev; }, 1600);
        } catch {
          // Clipboard fallback ignored
        }
      });
    });
  }

  applyConfigLinks();
  initInteractions();
  fetchGitHubData();
})();
