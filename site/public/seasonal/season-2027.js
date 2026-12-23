(() => {
  const SITE = {"name":"Crabrix","price":"7.99","was":"9.99","store":"https://apps.apple.com/app/id6809502653"};
  const root = document.documentElement;
  const key = "season.2027.preference";
  const allowed = new Set(["calendar", "off", "snow", "night"]);
  const systemLight = matchMedia("(prefers-color-scheme: light)");
  const calm = matchMedia("(prefers-reduced-motion: reduce)");
  const quiet = /\/(playground|terminal|rooms?|account|login|study|labs?|learn\/[^/]+)(\/|$)/.test(location.pathname);
  let preference = "calendar";
  let midnight;
  let layer;

  function loadPreference() {
    try {
      const saved = localStorage.getItem(key);
      preference = allowed.has(saved) ? saved : "calendar";
    } catch { /* Keep the session choice when storage is unavailable. */ }
  }
  function choose(value) {
    preference = value;
    try { localStorage.setItem(key, value); } catch { /* Session choice still works. */ }
    refresh();
  }

  function refresh() {
    const now = new Date();
    const day = now.getFullYear() * 10000 + (now.getMonth() + 1) * 100 + now.getDate();
    const active = day >= 20261222 && day < 20270108;
    const base = root.dataset.themePreference ?? (root.dataset.appearance === "auto" ? "system" : root.dataset.appearance) ?? "system";
    const theme = root.dataset.theme ?? (base === "system" ? undefined : base);
    const light = SITE.scheme ? SITE.scheme === "light" : theme ? theme === "light" : systemLight.matches;
    // The holiday look follows whichever light or dark theme the visitor already uses.
    root.dataset.season = preference === "calendar" ? (active ? (light ? "snow" : "night") : "off") : preference;
    root.dataset.seasonCampaign = active ? "active" : "inactive";
    root.dataset.seasonSale = active && SITE.price && !quiet ? "on" : "off";
    document.querySelectorAll("select[data-season-select]").forEach(select => { select.value = preference; });
    clearTimeout(midnight);
    midnight = setTimeout(refresh, new Date(now.getFullYear(), now.getMonth(), now.getDate() + 1) - now + 25);
    if (layer) layer.sync();
  }

  function snowfall(canvas) {
    const pen = canvas.getContext("2d");
    let width, height, flakes = [], frame = 0, last = 0;
    const flake = top => {
      const depth = Math.random();
      return { x: Math.random() * width, y: top ? -12 : Math.random() * height, depth,
        size: 1.4 + depth * 3.6, speed: 18 + depth * 42, sway: 8 + Math.random() * 20,
        phase: Math.random() * 6.28, turn: Math.random() * 6.28, spin: (Math.random() - .5) * .8,
        crystal: depth > .7 };
    };
    function resize() {
      const ratio = Math.min(devicePixelRatio || 1, 2);
      width = innerWidth; height = innerHeight;
      canvas.width = width * ratio; canvas.height = height * ratio;
      pen.setTransform(ratio, 0, 0, ratio, 0, 0);
      flakes = Array.from({ length: Math.round(Math.min(95, Math.max(32, width / 15))) }, () => flake(false));
    }
    function draw(time) {
      frame = requestAnimationFrame(draw);
      const step = Math.min(.05, (time - last) / 1000 || 0);
      last = time;
      pen.clearRect(0, 0, width, height);
      const tint = root.dataset.season === "snow" ? "111,158,204" : "255,255,255";
      flakes.forEach((f, i) => {
        f.y += f.speed * step; f.phase += step * .8; f.turn += f.spin * step;
        if (f.y > height + 12) flakes[i] = flake(true);
        const x = f.x + Math.sin(f.phase) * f.sway;
        const alpha = .28 + f.depth * .5;
        if (f.crystal) {
          pen.strokeStyle = `rgba(${tint},${alpha})`; pen.lineWidth = 1.1; pen.lineCap = "round";
          pen.save(); pen.translate(x, f.y); pen.rotate(f.turn); pen.beginPath();
          const r = f.size * 1.7;
          for (let arm = 0; arm < 6; arm++) {
            pen.rotate(Math.PI / 3);
            pen.moveTo(0, 0); pen.lineTo(0, r);
            pen.moveTo(-r * .3, r * .9); pen.lineTo(0, r * .58); pen.lineTo(r * .3, r * .9);
          }
          pen.stroke(); pen.restore();
        } else {
          pen.fillStyle = `rgba(${tint},${alpha})`;
          pen.beginPath(); pen.arc(x, f.y, f.size * .72, 0, 6.29); pen.fill();
        }
      });
    }
    const stop = () => { cancelAnimationFrame(frame); frame = 0; pen.clearRect(0, 0, width, height); };
    addEventListener("resize", () => { if (frame) resize(); });
    return { run(on) {
      if (on && !frame) { resize(); last = performance.now(); frame = requestAnimationFrame(draw); }
      if (!on && frame) stop();
    } };
  }

  // The garland under the header: the wire rocks, the bulbs swing and every few seconds they blink.
  function garland(canvas) {
    const pen = canvas.getContext("2d");
    const colours = ["255,75,62", "255,201,60", "47,209,122", "58,168,255", "255,123,208"];
    let width = 0, frame = 0, last = 0;
    function resize() {
      const ratio = Math.min(devicePixelRatio || 1, 2);
      width = canvas.clientWidth;
      canvas.width = width * ratio; canvas.height = 72 * ratio;
      pen.setTransform(ratio, 0, 0, ratio, 0, 0);
    }
    function brightness(index, time) {
      const moment = time % 14;
      if (moment >= 4 && moment < 8) {
        const side = index % 2 ? -1 : 1;
        return .5 + .5 * Math.max(-1, Math.min(1, 2.2 * side * Math.cos((moment - 4) * 2 * Math.PI)));
      }
      if (moment >= 11) return Math.max(.08, 1 - .45 * ((moment * 6 - index % 5 + 5) % 5));
      return .72 + .28 * Math.sin(time * 1.9 + index * 2.4);
    }
    function draw(stamp) {
      frame = requestAnimationFrame(draw);
      if (stamp - last < 30) return;
      last = stamp;
      if (canvas.clientWidth !== width) resize();
      const time = stamp / 1000, swags = Math.max(2, Math.round(width / 220)), span = width / swags;
      const wire = x => {
        const swag = Math.min(swags - 1, Math.floor(x / span)), part = x / span - swag, beat = time * 1.7 + swag * 2.1;
        return 5 + (19 + 7 * Math.sin(beat)) * 4 * part * (1 - part) * (1 + .35 * Math.sin(beat * .6) * (2 * part - 1));
      };
      pen.clearRect(0, 0, width, 72);
      pen.strokeStyle = "#2f6b4c"; pen.lineWidth = 2.2; pen.lineJoin = "round";
      pen.beginPath(); pen.moveTo(0, wire(0));
      for (let x = 4; x < width + 4; x += 4) pen.lineTo(Math.min(x, width), wire(Math.min(x, width)));
      pen.stroke();
      const count = swags * 5;
      for (let index = 0; index < count; index++) {
        const x = (index + .5) * width / count, colour = colours[index % 5], light = brightness(index, time);
        pen.save(); pen.translate(x, wire(x)); pen.rotate(.26 * Math.sin(time * 2.1 + index * .7));
        const halo = pen.createRadialGradient(0, 13, 1, 0, 13, 19);
        halo.addColorStop(0, `rgba(${colour},${.75 * light})`); halo.addColorStop(1, `rgba(${colour},0)`);
        pen.fillStyle = halo; pen.fillRect(-19, -6, 38, 38);
        pen.fillStyle = "#2c4a3b"; pen.fillRect(-3, -1, 6, 6);
        pen.beginPath(); pen.moveTo(-4.4, 5); pen.lineTo(4.4, 5);
        pen.quadraticCurveTo(9.2, 13, 0, 20.5); pen.quadraticCurveTo(-9.2, 13, -4.4, 5);
        pen.fillStyle = `rgb(${colour})`; pen.fill();
        pen.fillStyle = `rgba(0,0,0,${.5 * (1 - light)})`; pen.fill();
        pen.fillStyle = `rgba(255,255,255,${.3 * light})`; pen.fill();
        pen.fillStyle = "rgba(255,255,255,.75)"; pen.fillRect(-3, 8, 1.9, 5);
        pen.restore();
      }
    }
    return { run(on) {
      canvas.hidden = !on;
      canvas.parentElement.classList.toggle("season-live", on);
      if (on && !frame) { resize(); frame = requestAnimationFrame(draw); }
      if (!on && frame) { cancelAnimationFrame(frame); frame = 0; }
    } };
  }

  // Runs after load, so nothing is inserted while the page framework is still attaching.
  function decorate() {
    const russian = root.lang.startsWith("ru");
    const canvas = document.createElement("canvas");
    canvas.className = "season-snowfall"; canvas.setAttribute("aria-hidden", "true");
    const button = document.createElement("button");
    button.type = "button"; button.className = "season-toggle"; button.textContent = "❄";
    button.addEventListener("click", () => {
      const on = root.dataset.season !== "off";
      choose(on ? "off" : root.dataset.seasonCampaign === "active" ? "calendar" : "night");
    });
    document.body.append(canvas, button);
    if (SITE.price && !quiet) {
      const sale = document.createElement("a");
      sale.className = "season-sale"; sale.href = SITE.store;
      sale.innerHTML = russian
        ? `<b>Новогодняя цена</b><span>${SITE.name} за <strong>$${SITE.price}</strong> <s>$${SITE.was}</s></span><i>до 7 января</i>`
        : `<b>New Year price</b><span>${SITE.name} for <strong>$${SITE.price}</strong> <s>$${SITE.was}</s></span><i>until January 7</i>`;
      sale.title = russian ? "Цена для США. В других странах своя цена." : "US price. Local prices vary.";
      document.body.append(sale);
      document.querySelectorAll(".season-during").forEach(slot => {
        const target = slot.querySelector("a") ?? slot;
        target.innerHTML = russian
          ? `<strong>$${SITE.price}</strong> <s>$${SITE.was}</s> · новогодняя цена до 7 января`
          : `<strong>$${SITE.price}</strong> <s>$${SITE.was}</s> · New Year price until January 7`;
        if (target !== slot) target.classList.add("season-price");
      });
    }
    const snow = snowfall(canvas);
    const lights = [...document.querySelectorAll(".season-header")].map(header => {
      const wire = document.createElement("canvas");
      wire.className = "season-garland"; wire.setAttribute("aria-hidden", "true"); wire.hidden = true;
      header.append(wire);
      return garland(wire);
    });
    layer = { sync() {
      const on = root.dataset.season !== "off";
      button.setAttribute("aria-pressed", String(on));
      button.setAttribute("aria-label", russian ? "Праздничное оформление" : "Holiday decorations");
      snow.run(on && !quiet && !calm.matches && !document.hidden);
      lights.forEach(item => item.run(on && !calm.matches));
    } };
    layer.sync();
    calm.addEventListener("change", layer.sync);
  }

  loadPreference();
  refresh();
  document.addEventListener("DOMContentLoaded", refresh, { once: true });
  addEventListener("load", () => setTimeout(decorate, 350), { once: true });
  document.addEventListener("visibilitychange", refresh);
  addEventListener("pageshow", refresh);
  addEventListener("storage", event => { if (event.key === key || event.key === null) { loadPreference(); refresh(); } });
  systemLight.addEventListener("change", refresh);
  new MutationObserver(refresh).observe(root, { attributes: true, attributeFilter: ["data-theme", "data-theme-preference", "data-appearance"] });
  document.addEventListener("change", event => {
    if (event.target instanceof HTMLSelectElement && event.target.matches("[data-season-select]") && allowed.has(event.target.value)) choose(event.target.value);
  });
})();
