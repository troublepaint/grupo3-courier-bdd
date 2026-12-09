# Grupo 3 – Logística y Rastreo de Flota de Envíos Nacionales
Laboratorio de Bases de Datos Distribuidas · Microsoft SQL Server 2022 en Docker

## Descripción del proyecto
Sistema distribuido de logística y rastreo de envíos nacionales sobre tres nodos de SQL Server 2022, cada uno en su propio contenedor Docker: Quito (Hub Matriz), Guayaquil (Hub Costa Sur) y Manta (Terminal Portuaria).

Cada nodo guarda las guías de envío que se originan en su hub y los eventos de seguimiento de esas guías (fragmentación horizontal, con la tabla de eventos como fragmento derivado). Los nodos se conectan mediante servidores vinculados y exponen vistas globales (`vw_Guias_Global` y `vw_Eventos_Global`), de modo que desde cualquier nodo se puede consultar el recorrido completo de una guía con el procedimiento `dbo.sp_ConsultarTrazabilidad`.

### Funcionalidades
| N.º | Funcionalidad | Dónde se implementa |
|---|---|---|
| 1 | Enlaces remotos, fragmentos por hub y vistas globales | PARTE 1 y PARTE 2 de los tres scripts |
| 2 | Reservas de capacidad de camión (`Ruta_Camion`) y manejo de deadlock | PARTE 3 (sección 3.4) de los scripts de Quito y Guayaquil, y `deadlock.xdl` |
| 3 | Replicación transaccional de catálogos (`Tarifario` y `Clientes_Convenio`) desde Quito hacia Guayaquil y Manta, con escritura local bloqueada en los destinos | PARTE 2 y PARTE 3 |
| 4 | Trazabilidad global de una guía con `dbo.sp_ConsultarTrazabilidad` | PARTE 2 de los tres scripts |
| — | Tolerancia a fallos: detener un nodo, comprobar la autonomía local y el error controlado de la consulta global | PARTE 4 de `01_QUITO.sql` |

## Contenido del repositorio
| Archivo | Descripción |
|---|---|
| `docker-compose.yml` | Levanta los tres contenedores de SQL Server 2022 |
| `01_QUITO.sql`, `02_GUAYAQUIL.sql`, `03_MANTA.sql` | Scripts de cada nodo |
| `deadlock.xdl` | Gráfico de deadlock capturado durante la prueba |
| `LEEME.md` | Este documento |

## Rama `interfaz`
La rama **`interfaz`** contiene la interfaz web del proyecto en la carpeta `courier-frontend/`. La rama `main` conserva solo los scripts y la configuración del laboratorio.

La interfaz es una aplicación Node.js con Express que se conecta al nodo Quito (`localhost,14331`) y ejecuta el procedimiento real `dbo.sp_ConsultarTrazabilidad`; no usa datos simulados. Permite escribir un número de guía y ver su historial de seguimiento ordenado cronológicamente, con el nodo donde se registró cada evento.

### Cómo ejecutar la interfaz
Requisitos: Node.js 18 o superior, el laboratorio Docker levantado con los tres nodos activos y los scripts ejecutados al menos hasta la PARTE 2.

```
git checkout interfaz
cd courier-frontend
npm install
```

Crea en `courier-frontend` un archivo `.env` con estos datos (no lo subas a GitHub):

```
DB_SERVER=localhost
DB_PORT=14331
DB_USER=sa
DB_PASSWORD=<contraseña del laboratorio>
DB_NAME=CourierDB
PORT=3000
```

Luego:

```
npm start
```

Abre `http://localhost:3000`. Guías de prueba: `UIO-000001`, `GYE-000001` y `MAN-000001`.

## Capturas de la interfaz
Consulta de la guía `UIO-000001` (7 eventos, recorrido Quito → Guayaquil → Manta):

![Consulta UIO-000001](capturas/consulta-uio-000001.png)


Consulta de la guía `GYE-000001` (4 eventos):

![Consulta GYE-000001](capturas/consulta-gye-000001.png)

Consulta de la guía `MAN-000001` (3 eventos):

![Consulta MAN-000001](capturas/consulta-man-000001.png)

## Credenciales de conexión (solo laboratorio)

| Dato | Valor |
|---|---|
| Usuario | `sa` |
| Contraseña | `Courier2026*` |
| Autenticación | SQL Server Authentication |
| Base de datos | `CourierDB` |
| Opción obligatoria | Marcar **Trust server certificate** |

## Nodos

| Nodo | Contenedor | Servidor (SSMS / Azure Data Studio) | Hostname interno |
|---|---|---|---|
| Quito (Hub Matriz) | `courier_uio_matriz` | `localhost,14331` | `uio-matriz` |
| Guayaquil (Hub Costa Sur) | `courier_gye_hub` | `localhost,14332` | `gye-hub` |
| Manta (Terminal Portuaria) | `courier_manta_terminal` | `localhost,14333` | `manta-terminal` |

Nota: entre el nombre del servidor y el puerto va una **coma**, no dos puntos.

## Servidores vinculados (entre nodos)
`COURIER_UIO`, `COURIER_GYE` y `COURIER_MANTA`, creados con el mismo usuario `sa`.

## Cómo levantar el laboratorio
1. Colocar `docker-compose.yml` en una carpeta (por ejemplo `courier_lab`).
2. Abrir PowerShell en esa carpeta y ejecutar:
   ```
   docker compose up -d
   docker compose ps
   ```
3. Esperar unos 30 segundos antes de conectar.

## Orden de los scripts
`01_QUITO.sql`, `02_GUAYAQUIL.sql` y `03_MANTA.sql`: ejecutar la **PARTE 1** en los tres nodos, luego la **PARTE 2** en los tres, y después la **PARTE 3**.

## Seguridad
Estas credenciales son únicamente para el laboratorio académico. En un ambiente de producción se deben reemplazar por inicios de sesión con privilegios mínimos.
