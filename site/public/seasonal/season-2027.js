(() => {
  const root = document.documentElement;
  const key = "season.2027.preference";
  const allowed = new Set(["calendar", "off", "snow", "night"]);
  const systemLight = matchMedia("(prefers-color-scheme: light)");
  const selects = () => document.querySelectorAll("select[data-season-select]");
  let preference = "calendar";
  let midnight;

  function loadPreference() {
    try {
      const saved = localStorage.getItem(key);
      preference = allowed.has(saved) ? saved : "calendar";
    } catch {
      // Keep the current session choice when storage is unavailable.
    }
  }

  function refresh() {
    const now = new Date();
    const day = now.getFullYear() * 10000 + (now.getMonth() + 1) * 100 + now.getDate();
    const inCampaign = day >= 20261222 && day < 20270108;
    const base = root.dataset.themePreference ?? (root.dataset.appearance === "auto" ? "system" : root.dataset.appearance) ?? "system";
    const light = root.dataset.theme ? root.dataset.theme === "light" : systemLight.matches;
    const automaticTheme = inCampaign && base === "system" ? (light ? "snow" : "night") : "off";
    root.dataset.season = preference === "calendar" ? automaticTheme : preference;
    root.dataset.seasonCampaign = inCampaign ? "active" : "inactive";
    selects().forEach(select => {
      select.value = preference;
    });

    clearTimeout(midnight);
    // Schedule once, then recompute using the current local calendar after waking.
    const nextDay = new Date(now.getFullYear(), now.getMonth(), now.getDate() + 1);
    midnight = setTimeout(refresh, nextDay - now + 25);
  }

  loadPreference();
  refresh();
  document.addEventListener("DOMContentLoaded", refresh, { once: true });
  document.addEventListener("visibilitychange", () => {
    if (!document.hidden) refresh();
  });
  window.addEventListener("pageshow", refresh);
  window.addEventListener("focus", refresh);
  window.addEventListener("storage", event => {
    if (event.key === key || event.key === null) {
      loadPreference();
      refresh();
    }
  });
  systemLight.addEventListener("change", refresh);
  new MutationObserver(refresh).observe(root, { attributes: true, attributeFilter: ["data-theme", "data-theme-preference", "data-appearance"] });
  new MutationObserver(records => {
    for (const record of records) {
      for (const node of record.addedNodes) {
        if (!(node instanceof Element)) continue;
        if (node.matches("select[data-season-select]")) node.value = preference;
        node.querySelectorAll("select[data-season-select]").forEach(select => { select.value = preference; });
      }
    }
  }).observe(document, { childList: true, subtree: true });

  document.addEventListener("change", event => {
    const select = event.target;
    if (!(select instanceof HTMLSelectElement) || !select.matches("[data-season-select]") || !allowed.has(select.value)) return;
    preference = select.value;
    try { localStorage.setItem(key, preference); } catch { /* Session preference still works. */ }
    refresh();
  });
})();
