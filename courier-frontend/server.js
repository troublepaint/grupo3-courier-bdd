require("dotenv").config();

const express = require("express");
const sql = require("mssql");
const path = require("path");

const app = express();
const PORT = Number(process.env.PORT || 3000);

app.use(express.json());
app.use(express.static(path.join(__dirname, "public")));

const dbConfig = {
  server: process.env.DB_SERVER || "localhost",
  port: Number(process.env.DB_PORT || 14331),
  user: process.env.DB_USER || "sa",
  password: process.env.DB_PASSWORD || "",
  database: process.env.DB_NAME || "CourierDB",
  options: {
    encrypt: false,
    trustServerCertificate: true
  },
  pool: {
    max: 5,
    min: 0,
    idleTimeoutMillis: 30000
  },
  connectionTimeout: 15000,
  requestTimeout: 30000
};

let poolPromise;

function getPool() {
  if (!process.env.DB_PASSWORD) {
    throw new Error("Falta DB_PASSWORD. Configura el archivo .env.");
  }
  if (!poolPromise) {
    poolPromise = new sql.ConnectionPool(dbConfig)
      .connect()
      .catch((err) => {
        poolPromise = null;
        throw err;
      });
  }
  return poolPromise;
}

app.get("/api/health", async (_req, res) => {
  try {
    const pool = await getPool();
    await pool.request().query("SELECT 1 AS conectado");
    res.json({ ok: true, mensaje: "Conexión con SQL Server disponible." });
  } catch (error) {
    res.status(503).json({
      ok: false,
      mensaje: "No se pudo conectar con SQL Server.",
      detalle: error.message
    });
  }
});

app.get("/api/rastreo/:numeroGuia", async (req, res) => {
  const numeroGuia = String(req.params.numeroGuia || "").trim().toUpperCase();

  if (!/^[A-Z0-9-]{1,20}$/.test(numeroGuia)) {
    return res.status(400).json({
      ok: false,
      mensaje: "Ingresa un número de guía válido."
    });
  }

  try {
    const pool = await getPool();
    const result = await pool.request()
      .input("NumeroGuia", sql.VarChar(20), numeroGuia)
      .execute("dbo.sp_ConsultarTrazabilidad");

    const eventos = (result.recordset || []).map((row) => ({
      orden: row.Orden,
      numeroGuia: row.NumeroGuia,
      fechaHoraEvento: row.FechaHoraEvento,
      tipoEvento: row.TipoEvento,
      ubicacionEscaneo: row.UbicacionEscaneo,
      observacion: row.Observacion,
      nodoFragmento: row.NodoFragmento
    }));

    return res.json({
      ok: true,
      numeroGuia,
      totalEventos: eventos.length,
      eventos
    });
  } catch (error) {
    const message = error.message || "Error al consultar la trazabilidad.";
    const number = error.number || error.originalError?.info?.number;

    if (number === 50001 || message.includes("50001") ||
        message.toLowerCase().includes("guia no encontrada")) {
      return res.status(404).json({
        ok: false,
        mensaje: "No se encontró esa guía en los nodos."
      });
    }

    if (number === 50002 || message.includes("50002") ||
        message.toLowerCase().includes("consulta distribuida")) {
      return res.status(503).json({
        ok: false,
        mensaje: "La consulta global no está disponible. Verifica que Quito, Guayaquil y Manta estén activos.",
        detalle: message
      });
    }

    console.error("Error de trazabilidad:", error);
    return res.status(500).json({
      ok: false,
      mensaje: "Ocurrió un error al consultar la base de datos.",
      detalle: message
    });
  }
});

app.get("*", (_req, res) => {
  res.sendFile(path.join(__dirname, "public", "index.html"));
});

app.listen(PORT, () => {
  console.log(`Courier Tracking disponible en http://localhost:${PORT}`);
});
