const form = document.getElementById("tracking-form");
const input = document.getElementById("guide");
const button = document.getElementById("search-button");
const notice = document.getElementById("notice");
const results = document.getElementById("results");
const timeline = document.getElementById("timeline");

function showNotice(message, type = "info") {
  notice.textContent = message;
  notice.className = `notice ${type}`;
  notice.hidden = false;
}
function hideNotice() {
  notice.hidden = true;
  notice.textContent = "";
}
function formatDate(value) {
  if (!value) return "Fecha no disponible";
  const date = new Date(value);
  if (Number.isNaN(date.getTime())) return String(value);
  return new Intl.DateTimeFormat("es-EC", {
    dateStyle: "medium", timeStyle: "short"
  }).format(date);
}
function safeText(value, fallback = "—") {
  return value === null || value === undefined || value === "" ? fallback : String(value);
}
function renderEvents(data) {
  document.getElementById("result-title").textContent = `Historial de ${data.numeroGuia}`;
  document.getElementById("summary-guide").textContent = data.numeroGuia;
  document.getElementById("event-count").textContent =
    `${data.totalEventos} ${data.totalEventos === 1 ? "evento" : "eventos"}`;

  const events = data.eventos || [];
  if (!events.length) {
    document.getElementById("summary-status").textContent = "Sin movimientos";
    document.getElementById("summary-node").textContent = "—";
    timeline.innerHTML = '<p class="empty-events">La guía existe, pero todavía no tiene eventos de seguimiento registrados.</p>';
  } else {
    const latest = events[events.length - 1];
    document.getElementById("summary-status").textContent = safeText(latest.tipoEvento);
    document.getElementById("summary-node").textContent = safeText(latest.nodoFragmento);
    timeline.replaceChildren();

    events.forEach((event) => {
      const article = document.createElement("article");
      article.className = "event";
      const marker = document.createElement("span");
      marker.className = "event-marker";
      const content = document.createElement("div");
      const title = document.createElement("h4");
      title.textContent = safeText(event.tipoEvento, "Evento");
      const details = document.createElement("p");
      details.textContent = `${safeText(event.ubicacionEscaneo, "Ubicación no indicada")} · Nodo ${safeText(event.nodoFragmento)}`;
      if (event.observacion) details.textContent += ` · ${event.observacion}`;
      const time = document.createElement("time");
      time.textContent = formatDate(event.fechaHoraEvento);
      content.append(title, details);
      article.append(marker, content, time);
      timeline.append(article);
    });
  }
  results.hidden = false;
}
form.addEventListener("submit", async (event) => {
  event.preventDefault();
  const guide = input.value.trim().toUpperCase();
  if (!guide) return;
  hideNotice();
  results.hidden = true;
  button.disabled = true;
  button.querySelector("span").textContent = "Consultando...";
  try {
    const response = await fetch(`/api/rastreo/${encodeURIComponent(guide)}`);
    const data = await response.json();
    if (!response.ok || !data.ok) {
      showNotice(data.mensaje || "No fue posible completar la consulta.", "error");
      return;
    }
    renderEvents(data);
  } catch (_error) {
    showNotice("No se pudo contactar con el servidor web. Comprueba que la aplicación esté iniciada.", "error");
  } finally {
    button.disabled = false;
    button.querySelector("span").textContent = "Consultar envío";
  }
});
