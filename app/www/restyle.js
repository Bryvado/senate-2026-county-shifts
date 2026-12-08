// Restyle county polygons in place instead of redrawing ~2,900 shapes on every
// input change. app.R sends {id, fill, op, label}; ids are the layerIds given
// to addPolygons(). A fill of "url(#rwb-hatch)" uses the hatch pattern added
// below for counties whose 2026 results are not in yet.
(function () {
  var map = null, pending = null;
  var SVGNS = "http://www.w3.org/2000/svg";

  function addHatch(m) {
    var svg = m.getPanes().overlayPane.querySelector("svg");
    if (!svg || svg.querySelector("#rwb-hatch")) return;
    var defs = document.createElementNS(SVGNS, "defs");
    var pat = document.createElementNS(SVGNS, "pattern");
    pat.setAttribute("id", "rwb-hatch");
    pat.setAttribute("width", "6"); pat.setAttribute("height", "6");
    pat.setAttribute("patternUnits", "userSpaceOnUse");
    pat.setAttribute("patternTransform", "rotate(45)");
    var bg = document.createElementNS(SVGNS, "rect");
    bg.setAttribute("width", "6"); bg.setAttribute("height", "6"); bg.setAttribute("fill", "#E9E5DC");
    var ln = document.createElementNS(SVGNS, "line");
    ln.setAttribute("x1", "0"); ln.setAttribute("y1", "0"); ln.setAttribute("x2", "0"); ln.setAttribute("y2", "6");
    ln.setAttribute("stroke", "#8A857B"); ln.setAttribute("stroke-width", "1.6");
    pat.appendChild(bg); pat.appendChild(ln); defs.appendChild(pat);
    svg.insertBefore(defs, svg.firstChild);
  }

  function apply(m) {
    var lm = map.layerManager;
    if (!lm) { pending = m; setTimeout(function () { if (pending) { var p = pending; pending = null; apply(p); } }, 200); return; }
    addHatch(map);
    for (var i = 0; i < m.id.length; i++) {
      var l = lm.getLayer("shape", m.id[i]);
      if (!l) continue;
      l.setStyle({ fillColor: m.fill[i], fillOpacity: m.op[i] });
      if (l.getTooltip()) l.setTooltipContent(m.label[i]);
      else l.bindTooltip(m.label[i], { sticky: true, className: "rwb-tip", opacity: 1 });
    }
    arrowData = m.arrows || null;
    drawArrows();
  }

  // --- NYT-style shift arrows -----------------------------------------------
  // Each county gets an arrow from its centroid. Length is the size of the
  // shift (in screen pixels, so arrows stay readable at every zoom), leaning
  // up and left in blue toward the challenger, up and right in red toward the
  // Republican. Drawn on one canvas layer and rebuilt on zoom.
  var arrowLayer = null, arrowData = null, arrowRenderer = null;
  var ANGLE = 40 * Math.PI / 180, HEAD = 26 * Math.PI / 180;

  function maxPx(zoom) { return Math.min(70, 16 * Math.pow(1.6, Math.max(0, zoom - 4))); }

  function drawArrows() {
    if (!map) return;
    if (arrowLayer) { arrowLayer.remove(); arrowLayer = null; }
    var a = arrowData;
    if (!a || !a.v || !a.v.length) return;
    if (!arrowRenderer) {
      if (!map.getPane("rwbArrows")) {
        map.createPane("rwbArrows");
        map.getPane("rwbArrows").style.zIndex = 440;          // above counties, below labels
        map.getPane("rwbArrows").style.pointerEvents = "none";
      }
      arrowRenderer = L.canvas({ padding: 0.5, pane: "rwbArrows" });
    }
    var z = map.getZoom(), L0 = maxPx(z), lines = { pos: [], neg: [] };
    for (var i = 0; i < a.v.length; i++) {
      var v = a.v[i]; if (v === null || isNaN(v) || v === 0) continue;
      var len = L0 * Math.min(Math.abs(v), a.max * 1.25) / a.max;
      if (len < 1.5) continue;
      var dir = v > 0 ? -1 : 1;               // challenger leans left, Republican right
      var p0 = map.latLngToLayerPoint([a.lat[i], a.lng[i]]);
      var p1 = L.point(p0.x + dir * len * Math.cos(ANGLE), p0.y - len * Math.sin(ANGLE));
      var hl = Math.min(7, Math.max(3, len * 0.3));
      var back = Math.atan2(p0.y - p1.y, p0.x - p1.x);
      var h1 = L.point(p1.x + hl * Math.cos(back + HEAD), p1.y + hl * Math.sin(back + HEAD));
      var h2 = L.point(p1.x + hl * Math.cos(back - HEAD), p1.y + hl * Math.sin(back - HEAD));
      var ll = function (p) { return map.layerPointToLatLng(p); };
      (v > 0 ? lines.pos : lines.neg).push([ll(p0), ll(p1)], [ll(h1), ll(p1), ll(h2)]);
    }
    var opts = { renderer: arrowRenderer, pane: "rwbArrows", weight: 1.3, opacity: 0.85, interactive: false, lineCap: "round", lineJoin: "round" };
    arrowLayer = L.layerGroup([
      L.polyline(lines.neg, Object.assign({ color: a.col_neg }, opts)),
      L.polyline(lines.pos, Object.assign({ color: a.col_pos }, opts))
    ]).addTo(map);
  }

  window.rwbMapReady = function (m) {
    map = m;
    map.on("zoomend", drawArrows);
    var el = m.getContainer();
    el.setAttribute("role", "region");
    el.setAttribute("aria-label", "County map of the selected measure. The Biggest movers tab lists the same values as a table.");
    if (pending) { apply(pending); pending = null; }
  };
  $(document).on("shiny:connected", function () {
    Shiny.addCustomMessageHandler("rwb-restyle", function (m) {
      if (map) apply(m); else pending = m;
    });
  });
})();

// A plotly chart redrawn while its tab was hidden keeps a tiny size: resize on show
$(document).on("shown.bs.tab shiny:value", function() {
  setTimeout(function() {
    document.querySelectorAll(".tab-pane.active .js-plotly-plot").forEach(function(el) {
      if (window.Plotly && el.offsetWidth) window.Plotly.Plots.resize(el);
    });
  }, 60);
});
