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
    addHatch(map);
    var lm = map.layerManager;
    for (var i = 0; i < m.id.length; i++) {
      var l = lm.getLayer("shape", m.id[i]);
      if (!l) continue;
      l.setStyle({ fillColor: m.fill[i], fillOpacity: m.op[i] });
      if (l.getTooltip()) l.setTooltipContent(m.label[i]);
      else l.bindTooltip(m.label[i], { sticky: true, className: "rwb-tip", opacity: 1 });
    }
  }

  window.rwbMapReady = function (m) {
    map = m;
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
