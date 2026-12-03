// Restyle county polygons in place instead of redrawing ~2,900 shapes on every
// input change. app.R sends {id, fill, op, label}; ids are the layerIds given
// to addPolygons().
(function () {
  var map = null, pending = null;
  function apply(m) {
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
    if (pending) { apply(pending); pending = null; }
  };
  $(document).on("shiny:connected", function () {
    Shiny.addCustomMessageHandler("rwb-restyle", function (m) {
      if (map) apply(m); else pending = m;
    });
  });
})();
