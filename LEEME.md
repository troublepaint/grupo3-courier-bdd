# Grupo 3 – Logística y Rastreo de Flota de Envíos Nacionales
Laboratorio de Bases de Datos Distribuidas · Microsoft SQL Server 2022 en Docker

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
