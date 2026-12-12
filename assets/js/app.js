/* ==========================================================================
   app.js — one file for the whole site.
   Structure: a behaviour registry. Every page loads this same cached file;
   a page only executes the behaviours whose markup it actually contains.
   No dependencies. Animates transform/opacity only.
   ========================================================================== */

(() => {
  "use strict";

  const reduced = matchMedia("(prefers-reduced-motion: reduce)").matches;
  const canHover = matchMedia("(hover: hover) and (pointer: fine)").matches;
  const pad = (n) => String(n).padStart(2, "0");

  /* ------------------------------------------------------------------------
     1. Reveal engine — the only scroll-animation code on the site.
     Adds .is-in to any [data-reveal], then stops watching it. Variants and
     stagger live in CSS (attribute value + --i), so adding an animated
     element anywhere needs no JS and no new rule.
     ------------------------------------------------------------------------ */

  function reveals() {
    const els = document.querySelectorAll("[data-reveal]");
    if (!els.length) return;

    if (reduced || !("IntersectionObserver" in window)) {
      els.forEach((el) => el.classList.add("is-in"));
      return;
    }

    const io = new IntersectionObserver(
      (entries) => {
        for (const e of entries) {
          if (!e.isIntersecting) continue;
          e.target.classList.add("is-in");
          io.unobserve(e.target);
        }
      },
      // threshold 0: fire as soon as any part of the element is in range,
      // so a short or partly-clipped element can never get stuck hidden
      { rootMargin: "0px 0px -8% 0px", threshold: 0 }
    );

    els.forEach((el) => io.observe(el));
  }

  /* ------------------------------------------------------------------------
     2. The lightbox — built once, shared by every photography section.
     Returns open(group, index); the group is whichever section was clicked,
     so the arrows stay inside that division. This is the only place on the
     whole site that ever requests a full-resolution file.
     ------------------------------------------------------------------------ */

  let openLightbox;

  function lightbox() {
    if (openLightbox !== undefined) return openLightbox;

    const dlg = document.querySelector(".lb");
    if (!dlg || typeof dlg.showModal !== "function") {
      openLightbox = null;
      return null;
    }

    const media = dlg.querySelector(".lb__media");
    const cap = dlg.querySelector(".lb__cap");
    const count = dlg.querySelector(".lb__count");
    const creditEl = dlg.querySelector(".lb__credit");
    const prev = dlg.querySelector("[data-lb='-1']");
    const next = dlg.querySelector("[data-lb='1']");

    let group = [];
    let i = 0;

    const full = (tile) => {
      if (tile.dataset.full) {
        const img = new Image();
        img.src = tile.dataset.full;
        img.alt = tile.dataset.caption || "";
        img.decoding = "async";
        return img;
      }
      // no real photograph yet: show the placeholder plate
      const ph = tile.querySelector(".ph");
      return ph ? ph.cloneNode(true) : document.createTextNode("");
    };

    const show = (n) => {
      if (n < 0 || n >= group.length) return;
      i = n;
      const tile = group[i];
      media.replaceChildren(full(tile));
      cap.textContent = tile.dataset.caption || "";
      if (count) count.textContent = pad(i + 1) + " / " + pad(group.length);
      prev.disabled = i === 0;
      next.disabled = i === group.length - 1;
    };

    prev.addEventListener("click", () => show(i - 1));
    next.addEventListener("click", () => show(i + 1));
    dlg.querySelector(".lb__close").addEventListener("click", () => dlg.close());

    dlg.addEventListener("keydown", (e) => {
      if (e.key === "ArrowRight") show(i + 1);
      else if (e.key === "ArrowLeft") show(i - 1);
    });

    // clicking the dialog itself means the backdrop, not its contents
    dlg.addEventListener("click", (e) => {
      if (e.target === dlg) dlg.close();
    });

    // drop the decoded image rather than hold it in memory while closed
    dlg.addEventListener("close", () => media.replaceChildren());

    /* credit belongs to the whole set, not to one frame, so it is set once
       when the set opens rather than on every step through it */
    openLightbox = (tiles, index, credit) => {
      group = tiles;
      if (creditEl) {
        if (credit) {
          creditEl.textContent = credit.text;
          // an <a> with no href is not a link: that is the placeholder state,
          // before a real handle has been filled in
          if (credit.href) creditEl.href = credit.href;
          else creditEl.removeAttribute("href");
          creditEl.hidden = false;
        } else {
          creditEl.hidden = true;
          creditEl.removeAttribute("href");
        }
      }
      show(index);
      dlg.showModal();
    };
    return openLightbox;
  }

  /* ------------------------------------------------------------------------
     3. Behaviours
     ------------------------------------------------------------------------ */

  /* Give every tile its own aspect ratio, read off the image's width and
     height attributes so nothing has to be measured. The CSS does the rest. */
  function ratios(tiles) {
    for (const tile of tiles) {
      if (tile.style.getPropertyValue("--ar")) continue;      // set by hand
      const img = tile.querySelector("img");
      if (!img) continue;

      const w = Number(img.getAttribute("width"));
      const h = Number(img.getAttribute("height"));
      if (w && h) {
        tile.style.setProperty("--ar", (w / h).toFixed(4));
      } else {
        // no attributes on the markup: fall back to the decoded file
        const fromFile = () => {
          if (img.naturalWidth && img.naturalHeight) {
            tile.style.setProperty("--ar", (img.naturalWidth / img.naturalHeight).toFixed(4));
          }
        };
        img.complete ? fromFile() : img.addEventListener("load", fromFile, { once: true });
      }
    }
  }

  /* Who is in this set. Read off the element already visible in the album
     head, so the handle is written once, shows with JS off, and there is no
     second copy in a data attribute to fall out of step. Works whether that
     element is an <a> with a real handle or a <span> placeholder. */
  function creditOf(el) {
    const tag = el.closest(".album")?.querySelector(".credit");
    if (!tag) return null;
    const text = tag.textContent.trim();
    return text ? { text, href: tag.getAttribute("href") || "" } : null;
  }

  const closers = [];                       // every open menu's close function

  /* "make this element reachable": each fold and tab row adds a function that
     opens itself if the element is inside it. Linking to #rollers from another
     page has to select that tab and open the division around it, or the link
     lands on nothing. */
  const opened = [];

  const behaviors = {
    /* --- Nav dropdown ----------------------------------------------------
       On a mouse, CSS does all of it on :hover, and keyboard users get
       :focus-within — this function attaches nothing. On touch, where there
       is no hover, the first tap opens the menu and the second follows the
       link. */
    menu(root) {
      const link = root.querySelector(":scope > a");
      if (!link || !root.querySelector(".nav__menu")) return;

      link.setAttribute("aria-haspopup", "true");
      link.setAttribute("aria-expanded", "false");

      const set = (open) => {
        root.dataset.open = open ? "true" : "false";
        link.setAttribute("aria-expanded", open ? "true" : "false");
      };
      closers.push(() => set(false));

      if (canHover) return;

      link.addEventListener("click", (e) => {
        if (root.dataset.open === "true") return;   // second tap: navigate
        e.preventDefault();
        closers.forEach((c) => c());
        set(true);
      });
    },

    /* --- The split hero -------------------------------------------------
       One pointermove listener on the container, coalesced into a single
       rAF, writing one custom property per panel. Geometry is read from
       offsetLeft/offsetWidth (transform-independent) and cached, so a frame
       costs two property writes and no layout read.
       Never attached on touch devices or under reduced-motion — the CSS
       :hover fallback covers those. */
    split(root) {
      const panels = [...root.querySelectorAll("[data-panel]")];
      if (!panels.length || !canHover || reduced) return;

      // JS owns --p from here, so switch the CSS hover fallback off
      document.documentElement.classList.add("has-pointer-split");

      let geo = [];
      let x = null;
      let frame = 0;

      const measure = () => {
        const base = root.getBoundingClientRect().left;
        geo = panels.map((p) => ({
          c: base + p.offsetLeft + p.offsetWidth / 2,
          w: p.offsetWidth || 1,
        }));
      };

      const paint = () => {
        frame = 0;
        for (let i = 0; i < panels.length; i++) {
          let p = 0;
          if (x !== null) {
            // 1 at the panel's centre, 0 one panel-width away
            p = 1 - Math.abs(x - geo[i].c) / (geo[i].w * 0.95);
            p = p < 0 ? 0 : p > 1 ? 1 : p;
          }
          panels[i].style.setProperty("--p", p.toFixed(3));
        }
      };

      const schedule = () => {
        if (!frame) frame = requestAnimationFrame(paint);
      };

      root.addEventListener(
        "pointermove",
        (e) => {
          if (e.pointerType !== "mouse") return;
          x = e.clientX;
          schedule();
        },
        { passive: true }
      );

      root.addEventListener("pointerleave", () => {
        x = null;
        schedule();
      });

      panels.forEach((p) => {
        p.addEventListener("focus", () => {
          x = null;
          p.style.setProperty("--p", "1");
        });
        p.addEventListener("blur", () => p.style.setProperty("--p", "0"));
      });

      let rt;
      addEventListener(
        "resize",
        () => {
          clearTimeout(rt);
          rt = setTimeout(measure, 150);
        },
        { passive: true }
      );

      measure();
      paint();
    },

    /* --- A photography division: ratios + lightbox -----------------------
       One rule holds the whole thing together: EVERY .jgrid is one lightbox
       group. A division with a single grid (street, personal) is one group;
       a division made of albums (motorsports) is one group per album. So
       the arrows walk the set you opened and stop at its edge, which is
       what makes a set of eight feel like a set of eight.

       That means this runs over all the grids beneath it rather than just
       the first, and nothing has to change when an album is added.

       The layout itself is pure CSS; all this does is make sure every tile
       knows its own aspect ratio, reading it from the image's width and
       height attributes so nothing has to be measured or hand-assigned. */
    gallery(root) {
      const open = lightbox();

      for (const grid of root.querySelectorAll(".jgrid")) {
        const tiles = [...grid.querySelectorAll(".tile")];
        ratios(tiles);
        if (!open) continue;

        tiles.forEach((t, n) => t.addEventListener("click", () => open(tiles, n, creditOf(grid))));
      }
    },

    /* --- Section views ----------------------------------------------------
       A section opens over the reel instead of navigating to a second page.
       The hash is the state, which buys three things for nothing: the
       dropdown links from other pages still land in the right section, the
       browser's own Back button works, and a link to one section is
       shareable. Without JS the hiding never applies and every section is
       simply on the page. */
    views(root) {
      const views = [...root.querySelectorAll(".view")];
      if (!views.length) return;

      const show = (id) => {
        const target = views.find((v) => v.id === id);
        for (const v of views) v.classList.toggle("is-open", v === target);
        root.classList.toggle("has-view", !!target);
        if (target) {
          // a freshly opened section starts at its own top, not wherever
          // the hub happened to be scrolled to
          scrollTo({ top: 0, behavior: "auto" });
          const back = target.querySelector(".back");
          if (back) back.focus({ preventScroll: true });
        }
        return !!target;
      };

      const fromHash = () => show(decodeURIComponent(location.hash.slice(1)));
      fromHash();
      addEventListener("hashchange", fromHash);
    },

    /* --- Films ------------------------------------------------------------
       The tiles are posters; no film is fetched until one is clicked. The
       player is a single <dialog> shared by every tile, and its <source> is
       attached on open and removed on close - without the teardown, closing
       the player would leave the file quietly downloading. */
    films(root) {
      const dlg = document.querySelector(".vb");
      if (!dlg) return;
      const v = dlg.querySelector(".vb__v");
      const name = dlg.querySelector(".vb__name");
      const len = dlg.querySelector(".vb__len");

      const stop = () => {
        // The close event is delivered asynchronously, so a fast
        // close-then-open would otherwise tear down the film just opened.
        if (dlg.open) return;
        v.pause();
        v.removeAttribute("src");
        v.load();                        // actually cancels the transfer
      };
      dlg.addEventListener("close", stop);
      dlg.querySelector(".vb__close")?.addEventListener("click", () => dlg.close());
      // clicking the dark surround closes, but clicking the film does not
      dlg.addEventListener("click", (e) => { if (e.target === dlg) dlg.close(); });

      // No ratios() pass here, unlike the photo grids: film cards are a
      // uniform 16:9 by design, so their own aspect ratios are not wanted.
      for (const tile of root.querySelectorAll(".film")) {
        tile.addEventListener("click", () => {
          v.src = tile.dataset.film;
          v.poster = tile.dataset.poster || "";
          name.textContent = tile.dataset.name || "";
          len.textContent = tile.dataset.len || "";
          dlg.showModal();
          v.play().catch(() => {});      // refused autoplay just shows controls
        });
      }
    },

    /* --- Background reel --------------------------------------------------
       The <video> ships with no <source> at all, so the markup alone can
       never start a download. Sources are attached here, and only once the
       page has decided a moving background is actually wanted:

         - reduced motion: never. The poster is the page.
         - save-data, or a connection reporting 2g/3g: never.

       Being on a phone is NOT one of them - the reel plays there too, on a
       smaller file. In the cases above the poster photograph is what you
       see, so nothing is missing: it just does not move.

       MP4 only. VP9/WebM was built and measured against it here and lost:
       2% smaller at 1080p, 15% LARGER at 720p. Every current browser plays
       H.264, so a second format would be a file in the repo that no one is
       better off downloading. */
    reel(v) {
      if (reduced) return;

      const net = navigator.connection;
      if (net && (net.saveData || /2g|3g/.test(net.effectiveType || ""))) return;

      // A phone has no use for a 1080p file it will scale into a 375px
      // column, so it gets the lighter encode instead.
      const small = !matchMedia("(min-width: 48rem)").matches;
      const src = (small && v.dataset.mp4Sm) || v.dataset.mp4;
      if (!src) return;                  // no file supplied yet: keep the poster

      const s = document.createElement("source");
      s.type = "video/mp4";
      s.src = src;
      v.append(s);

      v.preload = "auto";
      v.load();
      // autoplay can still be refused; the poster stays, which is fine
      v.play().catch(() => {});

      // don't burn battery decoding frames nobody is looking at
      document.addEventListener("visibilitychange", () => {
        if (document.hidden) v.pause();
        else v.play().catch(() => {});
      });
    },

    /* --- Folding division ------------------------------------------------
       Open on a wide screen, collapsed on a narrow one so all three
       divisions fit on a screen at once. CSS owns which of those applies;
       this only tracks the state and keeps aria in step with it.

       The matchMedia listener matters for a phone turning sideways: the
       division should come back open rather than stay shut at a width
       where the toggle is no longer even rendered. */
    fold(root) {
      const btn = root.querySelector(".fold__btn");
      const body = root.querySelector(".fold__body");
      if (!btn || !body) return;

      const wide = matchMedia("(min-width: 64rem)");

      const set = (open) => {
        root.dataset.open = open ? "true" : "false";
        btn.setAttribute("aria-expanded", open ? "true" : "false");
      };

      set(wide.matches);
      wide.addEventListener("change", (e) => set(e.matches));
      btn.addEventListener("click", () => set(root.dataset.open !== "true"));

      opened.push((el) => {
        if (root.contains(el) || root === el) set(true);
      });
    },

    /* --- Horizontal album menu --------------------------------------------
       Stills / Rollers. One panel at a time, chosen from a row of tags.
       With JS off no panel is ever hidden, so both just stack. */
    tabs(root) {
      const tabList = [...root.querySelectorAll("[role='tab']")];
      if (tabList.length < 2) return;

      const panelOf = (t) => document.getElementById(t.getAttribute("aria-controls"));

      const select = (n, focus) => {
        tabList.forEach((t, k) => {
          const on = k === n;
          t.setAttribute("aria-selected", on ? "true" : "false");
          t.tabIndex = on ? 0 : -1;            // one stop for the whole row
          const p = panelOf(t);
          if (p) p.hidden = !on;
        });
        if (focus) tabList[n].focus();
      };

      tabList.forEach((t, n) => {
        t.addEventListener("click", () => select(n));
        t.addEventListener("keydown", (e) => {
          const k = { ArrowRight: n + 1, ArrowLeft: n - 1, Home: 0, End: tabList.length - 1 }[e.key];
          if (k === undefined) return;
          e.preventDefault();
          select((k + tabList.length) % tabList.length, true);
        });
      });

      const start = tabList.findIndex((t) => t.getAttribute("aria-selected") === "true");
      select(start < 0 ? 0 : start);

      opened.push((el) => {
        const n = tabList.findIndex((t) => {
          const p = panelOf(t);
          return p && (p === el || p.contains(el));
        });
        if (n >= 0) select(n);
      });
    },

    /* --- Section index ---------------------------------------------------
       Marks the section currently on screen. Same observer pattern again. */
    setindex(root) {
      const links = [...root.querySelectorAll("a[href^='#']")];
      if (!links.length || !("IntersectionObserver" in window)) return;

      const map = new Map();
      links.forEach((a) => {
        const el = document.getElementById(a.hash.slice(1));
        if (el) map.set(el, a);
      });

      const io = new IntersectionObserver(
        (entries) => {
          for (const e of entries) {
            if (!e.isIntersecting) continue;
            links.forEach((a) => a.removeAttribute("aria-current"));
            map.get(e.target)?.setAttribute("aria-current", "true");
          }
        },
        { rootMargin: "-25% 0px -60% 0px" }
      );

      map.forEach((_, el) => io.observe(el));
    },
  };

  /* ------------------------------------------------------------------------
     4. Boot — run only the behaviours this page declares
     ------------------------------------------------------------------------ */

  function boot() {
    // tells the inline <head> guard that we arrived; see any page's <head>
    document.documentElement.dataset.booted = "1";

    reveals();

    document.querySelectorAll("[data-behavior]").forEach((el) => {
      for (const name of el.dataset.behavior.trim().split(/\s+/)) {
        behaviors[name]?.(el);
      }
    });

    if (opened.length) {
      const revealHash = (smooth) => {
        const id = decodeURIComponent(location.hash.slice(1));
        if (!id) return;
        const el = document.getElementById(id);
        if (!el) return;
        opened.forEach((fn) => fn(el));
        // the browser already tried to scroll here while it was still closed
        el.scrollIntoView({ block: "start", behavior: smooth && !reduced ? "smooth" : "auto" });
      };
      revealHash(false);
      addEventListener("hashchange", () => revealHash(true));
    }

    if (closers.length) {
      const shut = (e) => {
        if (!e.target.closest || !e.target.closest(".nav__item")) {
          closers.forEach((c) => c());
        }
      };
      document.addEventListener("click", shut);
      document.addEventListener("keydown", (e) => {
        if (e.key === "Escape") closers.forEach((c) => c());
      });
    }

    const y = String(new Date().getFullYear());
    document.querySelectorAll("[data-year]").forEach((el) => {
      el.textContent = y;
    });
  }

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", boot, { once: true });
  } else {
    boot();
  }
})();
