--GRUPO 3 - MANTA (courier_manta_terminal) - localhost,14333


   --PARTE 1 - Enlaces remotos y fragmentos (Funcionalidad 1)

-- 1.1 Servidores vinculados
USE master;
GO
DECLARE @self sysname = LOWER(CAST(SERVERPROPERTY('MachineName') AS sysname));
DECLARE @srv sysname, @host sysname;
DECLARE c CURSOR LOCAL FAST_FORWARD FOR
  SELECT srv, host
  FROM (VALUES ('COURIER_UIO','uio-matriz'),
               ('COURIER_GYE','gye-hub'),
               ('COURIER_MANTA','manta-terminal')) n(srv, host)
  WHERE host <> @self;
OPEN c; FETCH NEXT FROM c INTO @srv, @host;
WHILE @@FETCH_STATUS = 0
BEGIN
  IF EXISTS (SELECT 1 FROM sys.servers WHERE name = @srv)
      EXEC sp_dropserver @srv, 'droplogins';
  EXEC sp_addlinkedserver @server=@srv, @srvproduct=N'',
       @provider=N'MSOLEDBSQL', @datasrc=@host,
       @provstr=N'TrustServerCertificate=yes;';
  EXEC sp_addlinkedsrvlogin @rmtsrvname=@srv, @useself=N'FALSE',
       @locallogin=NULL, @rmtuser=N'sa', @rmtpassword=N'Courier2026*';
  EXEC sp_serveroption @srv, 'rpc', 'true';
  EXEC sp_serveroption @srv, 'rpc out', 'true';
  EXEC sp_serveroption @srv, 'data access', 'true';
  FETCH NEXT FROM c INTO @srv, @host;
END
CLOSE c; DEALLOCATE c;
GO

-- 1.2 Base, tablas y datos
CREATE DATABASE CourierDB;
GO
USE CourierDB;
GO

CREATE TABLE dbo.Guias_Envio (
  GuiaID       INT NOT NULL CONSTRAINT PK_Guias PRIMARY KEY
               CONSTRAINT CK_Guias_Rango CHECK (GuiaID BETWEEN 2000000 AND 2999999),
  NumeroGuia   VARCHAR(20) NOT NULL CONSTRAINT UQ_Guias_Numero UNIQUE
               CONSTRAINT CK_Guias_Prefijo CHECK (NumeroGuia LIKE 'MAN-%'),
  HubOrigenID  TINYINT NOT NULL CONSTRAINT CK_Guias_Hub CHECK (HubOrigenID = 3),
  Remitente    VARCHAR(60) NOT NULL,
  Destinatario VARCHAR(60) NOT NULL,
  CiudadDestino VARCHAR(30) NOT NULL,
  PesoKg       DECIMAL(10,2) NOT NULL,
  FechaRegistro DATETIME2(3) NOT NULL DEFAULT SYSUTCDATETIME()
);

CREATE TABLE dbo.Eventos_Tracking (          -- fragmento DERIVADO (sin columna de hub)
  EventoID BIGINT IDENTITY(200000000,1) NOT NULL CONSTRAINT PK_Eventos PRIMARY KEY,
  GuiaID   INT NOT NULL CONSTRAINT FK_Eventos_Guias
           FOREIGN KEY REFERENCES dbo.Guias_Envio(GuiaID),
  TipoEvento       VARCHAR(30) NOT NULL,
  UbicacionEscaneo VARCHAR(40) NOT NULL,
  FechaHoraEvento  DATETIME2(3) NOT NULL,
  Observacion      VARCHAR(100) NULL
);

CREATE INDEX IX_Eventos_Guia ON dbo.Eventos_Tracking(GuiaID, FechaHoraEvento);
GO
INSERT dbo.Guias_Envio (GuiaID,NumeroGuia,HubOrigenID,Remitente,Destinatario,CiudadDestino,PesoKg) VALUES
(2000001,'MAN-000001',3,'Atunera Pacifico','Distribuidora Quito','Quito',300.00),
(2000002,'MAN-000002',3,'Exportadora Marina','Hub Guayaquil','Guayaquil',75.00);
INSERT dbo.Eventos_Tracking (GuiaID,TipoEvento,UbicacionEscaneo,FechaHoraEvento,Observacion) VALUES
(2000001,'RECIBIDO','Terminal Manta','2026-12-01 06:00',NULL),
(2000001,'EN TRANSITO','Ruta Manta-Guayaquil','2026-12-01 12:00',NULL),
(2000001,'ARRIBO HUB','Hub Guayaquil','2026-12-01 20:10',NULL),
(2000002,'RECIBIDO','Terminal Manta','2026-12-02 07:20',NULL),
(2000002,'CLASIFICADO','Terminal Manta','2026-12-02 08:05',NULL);
GO

-- Conteo 
USE CourierDB;
GO
SELECT @@SERVERNAME AS nodo,
       (SELECT COUNT(*) FROM dbo.Guias_Envio) AS guias,
       (SELECT COUNT(*) FROM dbo.Eventos_Tracking) AS eventos;
GO

   --PARTE 2 - Vistas globales y procedimiento (Funcionalidades 1 y 4)
   --Ejecutar SOLO cuando la PARTE 1 ya se ejecuto en los 3 nodos

USE CourierDB;
GO
DECLARE @self sysname = LOWER(CAST(SERVERPROPERTY('MachineName') AS sysname));
DECLARE @g NVARCHAR(MAX), @e NVARCHAR(MAX);
DECLARE @n TABLE (ord INT, srv sysname, host sysname, cod VARCHAR(5));
INSERT @n VALUES (1,'COURIER_UIO','uio-matriz','UIO'),
                 (2,'COURIER_GYE','gye-hub','GYE'),
                 (3,'COURIER_MANTA','manta-terminal','MANTA');

SELECT
 @g = STRING_AGG(CAST(
   N'SELECT GuiaID,NumeroGuia,HubOrigenID,Remitente,Destinatario,CiudadDestino,PesoKg,FechaRegistro FROM '
   + CASE WHEN host=@self THEN N'dbo.Guias_Envio'
          ELSE QUOTENAME(srv)+N'.CourierDB.dbo.Guias_Envio' END AS NVARCHAR(MAX)), N' UNION ALL ')
   WITHIN GROUP (ORDER BY ord),
 @e = STRING_AGG(CAST(
   N'SELECT EventoID,GuiaID,TipoEvento,UbicacionEscaneo,FechaHoraEvento,Observacion,'''+cod+N''' AS NodoFragmento FROM '
   + CASE WHEN host=@self THEN N'dbo.Eventos_Tracking'
          ELSE QUOTENAME(srv)+N'.CourierDB.dbo.Eventos_Tracking' END AS NVARCHAR(MAX)), N' UNION ALL ')
   WITHIN GROUP (ORDER BY ord)
FROM @n;

EXEC (N'CREATE OR ALTER VIEW dbo.vw_Guias_Global AS '   + @g);
EXEC (N'CREATE OR ALTER VIEW dbo.vw_Eventos_Global AS ' + @e);
GO

USE CourierDB;
GO
CREATE OR ALTER PROCEDURE dbo.sp_ConsultarTrazabilidad
  @NumeroGuia VARCHAR(20)
AS
BEGIN
  SET NOCOUNT ON;
  BEGIN TRY
    DECLARE @GuiaID INT;
    SELECT @GuiaID = GuiaID FROM dbo.vw_Guias_Global WHERE NumeroGuia = @NumeroGuia;

    IF @GuiaID IS NULL
      THROW 50001, N'Guia no encontrada en ningun nodo.', 1;

    SELECT ROW_NUMBER() OVER (ORDER BY e.FechaHoraEvento, e.EventoID) AS Orden,
           @NumeroGuia AS NumeroGuia,
           e.FechaHoraEvento, e.TipoEvento, e.UbicacionEscaneo, e.Observacion,
           e.NodoFragmento
    FROM dbo.vw_Eventos_Global e
    WHERE e.GuiaID = @GuiaID
    ORDER BY e.FechaHoraEvento, e.EventoID;
  END TRY
  BEGIN CATCH
    IF ERROR_NUMBER() = 50001 THROW;
    DECLARE @m NVARCHAR(400) = N'Consulta distribuida no disponible: ' + ERROR_MESSAGE();
    THROW 50002, @m, 1;
  END CATCH
END
GO

   --PARTE 3 - Solo lectura de catalogos y pruebas (Funcionalidad 3)
   --Ejecutar DESPUES de que Quito configure la replicacion y las tablas Tarifario / Clientes_Convenio ya existan aqui

-- Verifica que llego la replica:
SELECT * FROM CourierDB.dbo.Tarifario;

-- 3.1 Bloqueo de escritura local
USE CourierDB;
GO
CREATE OR ALTER TRIGGER dbo.trg_Tarifario_SoloLectura ON dbo.Tarifario
AFTER INSERT, UPDATE, DELETE NOT FOR REPLICATION
AS BEGIN
  THROW 50010, N'Tarifario es de solo lectura en este nodo: se modifica unicamente en Quito.', 1;
END
GO
CREATE OR ALTER TRIGGER dbo.trg_Convenio_SoloLectura ON dbo.Clientes_Convenio
AFTER INSERT, UPDATE, DELETE NOT FOR REPLICATION
AS BEGIN
  THROW 50010, N'Clientes_Convenio es de solo lectura en este nodo: se modifica unicamente en Quito.', 1;
END
GO

-- 3.2 Pruebas (Manta)
USE CourierDB;
SELECT * FROM dbo.Tarifario ORDER BY TarifaID;      -- debe mostrar lo publicado en Quito
-- Bloqueo de escritura local en el suscriptor MANTA 
UPDATE dbo.Tarifario SET PrecioKg = 0 WHERE TarifaID = 1;
INSERT dbo.Tarifario VALUES (99,'X',0,1,1,1,'2026-12-05');

-- 3.3 Trazabilidad desde este nodo MANTA
EXEC dbo.sp_ConsultarTrazabilidad 'UIO-000001';
EXEC dbo.sp_ConsultarTrazabilidad 'GYE-000001';
EXEC dbo.sp_ConsultarTrazabilidad 'MAN-000001';
