-- GRUPO 3 - QUITO (courier_uio_matriz) - localhost,14331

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

-- Prueba de conectividad:
 EXEC ('SELECT @@SERVERNAME AS nodo') AT COURIER_GYE;
 EXEC ('SELECT @@SERVERNAME AS nodo') AT COURIER_MANTA;

-- 1.2 Base, tablas y datos
CREATE DATABASE CourierDB;
GO
USE CourierDB;
GO
CREATE TABLE dbo.Guias_Envio (
  GuiaID       INT NOT NULL CONSTRAINT PK_Guias PRIMARY KEY
               CONSTRAINT CK_Guias_Rango CHECK (GuiaID BETWEEN 1 AND 999999),
  NumeroGuia   VARCHAR(20) NOT NULL CONSTRAINT UQ_Guias_Numero UNIQUE
               CONSTRAINT CK_Guias_Prefijo CHECK (NumeroGuia LIKE 'UIO-%'),
  HubOrigenID  TINYINT NOT NULL CONSTRAINT CK_Guias_Hub CHECK (HubOrigenID = 1),
  Remitente    VARCHAR(60) NOT NULL,
  Destinatario VARCHAR(60) NOT NULL,
  CiudadDestino VARCHAR(30) NOT NULL,
  PesoKg       DECIMAL(10,2) NOT NULL,
  FechaRegistro DATETIME2(3) NOT NULL DEFAULT SYSUTCDATETIME()
);

CREATE TABLE dbo.Eventos_Tracking (          -- fragmento DERIVADO (sin columna de hub)
  EventoID BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Eventos PRIMARY KEY,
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
(1,'UIO-000001',1,'Comercial Andina','Mariscos del Pacifico','Manta',12.50),
(2,'UIO-000002',1,'Tecno Quito','Ferreteria Costa','Guayaquil',3.20),
(3,'UIO-000003',1,'Floricola Cotopaxi','Hotel Malecon','Manta',8.00);

-- (el ENTREGADO va primero a proposito: demuestra que el SP ordena cronologicamente)
INSERT dbo.Eventos_Tracking (GuiaID,TipoEvento,UbicacionEscaneo,FechaHoraEvento,Observacion) VALUES
(1,'ENTREGADO','Terminal Manta','2026-12-02 15:30','Recibe: M. Zambrano'),
(1,'RECIBIDO','Hub Quito','2026-12-01 08:10',NULL),
(1,'CLASIFICADO','Hub Quito','2026-12-01 09:00',NULL),
(1,'EN TRANSITO','Ruta Quito-Guayaquil','2026-12-01 14:20',NULL),
(1,'ARRIBO HUB','Hub Guayaquil','2026-12-01 22:45',NULL),
(1,'EN TRANSITO','Ruta Guayaquil-Manta','2026-12-02 07:15',NULL),
(1,'EN REPARTO','Terminal Manta','2026-12-02 11:00',NULL),
(2,'RECIBIDO','Hub Quito','2026-12-01 10:00',NULL),
(2,'CLASIFICADO','Hub Quito','2026-12-01 11:30',NULL),
(2,'ENTREGADO','Hub Guayaquil','2026-12-02 09:00','Recibe: J. Pinargote'),
(3,'RECIBIDO','Hub Quito','2026-12-02 08:00',NULL);
GO

-- 1.3 Solo en Quito: tabla de reservas (Funcionalidad 2) y catalogos a replicar (Funcionalidad 3)
USE CourierDB;
GO
CREATE TABLE dbo.Ruta_Camion (
  TramoID CHAR(1) NOT NULL PRIMARY KEY,
  Descripcion VARCHAR(40) NOT NULL,
  CapacidadKg INT NOT NULL,
  ReservadoKg INT NOT NULL
);

INSERT dbo.Ruta_Camion VALUES ('A','Tramo Quito',5000,0),('B','Tramo Guayaquil',5000,0);
GO
CREATE TABLE dbo.Tarifario (
  TarifaID INT NOT NULL PRIMARY KEY,
  TipoServicio VARCHAR(30) NOT NULL,
  PesoMinKg DECIMAL(8,2) NOT NULL,
  PesoMaxKg DECIMAL(8,2) NOT NULL,
  FactorVolumetrico DECIMAL(6,2) NOT NULL,
  PrecioKg DECIMAL(8,2) NOT NULL,
  VigenteDesde DATE NOT NULL
);

CREATE TABLE dbo.Clientes_Convenio (
  ClienteID INT NOT NULL PRIMARY KEY,
  RazonSocial VARCHAR(80) NOT NULL,
  Ruc VARCHAR(13) NOT NULL,
  DescuentoPct DECIMAL(5,2) NOT NULL,
  VigenteHasta DATE NOT NULL
);

INSERT dbo.Tarifario VALUES
(1,'ESTANDAR',0,10,167,1.20,'2026-01-01'),
(2,'ESTANDAR',10,50,167,0.95,'2026-01-01'),
(3,'EXPRESS',0,10,200,2.40,'2026-01-01');
INSERT dbo.Clientes_Convenio VALUES
(1,'Comercial Andina S.A.','1790000000001',10.00,'2027-12-31'),
(2,'Atunera Pacifico S.A.','1390000000001',15.00,'2027-12-31');
GO

-- Conteo 
USE CourierDB;
GO
SELECT @@SERVERNAME AS nodo,
       (SELECT COUNT(*) FROM dbo.Guias_Envio) AS guias,
       (SELECT COUNT(*) FROM dbo.Eventos_Tracking) AS eventos;
GO


   --PARTE 2 - Vistas globales, procedimiento y replicacion
   --Ejecutar SOLO cuando la PARTE 1 ya se ejecuto en los 3 nodos

-- 2.1 Vistas globales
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

-- 2.2 Procedimiento de trazabilidad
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

-- 2.3 Replicacion transaccional (Funcionalidad 3)
-- ANTES, en tu terminal (una sola vez):
--   docker exec -u root courier_uio_matriz bash -c "mkdir -p /var/opt/mssql/ReplData && chown mssql:root /var/opt/mssql/ReplData && chmod 775 /var/opt/mssql/ReplData"
USE master;
EXEC sp_adddistributor @distributor=N'uio-matriz', @password=N'Courier2026*';
EXEC sp_adddistributiondb @database=N'distribution',
     @data_folder=N'/var/opt/mssql/data', @log_folder=N'/var/opt/mssql/data',
     @log_file_size=2, @min_distretention=0, @max_distretention=72,
     @history_retention=48, @security_mode=0, @login=N'sa', @password=N'Courier2026*';
EXEC sp_adddistpublisher @publisher=N'uio-matriz', @distribution_db=N'distribution',
     @security_mode=0, @login=N'sa', @password=N'Courier2026*',
     @working_directory=N'/var/opt/mssql/ReplData', @trusted=N'false',
     @thirdparty_flag=0, @publisher_type=N'MSSQLSERVER';
GO

USE CourierDB;
EXEC sp_replicationdboption @dbname=N'CourierDB', @optname=N'publish', @value=N'true';
EXEC sp_addlogreader_agent @job_login=NULL, @job_password=NULL,
     @publisher_security_mode=0, @publisher_login=N'sa', @publisher_password=N'Courier2026*';
EXEC sp_addpublication @publication=N'pub_catalogos_tarifas',
     @description=N'Tarifario y convenios desde Quito', @sync_method=N'concurrent',
     @retention=0, @allow_push=N'true', @allow_pull=N'true', @allow_anonymous=N'false',
     @repl_freq=N'continuous', @status=N'active', @independent_agent=N'true';
EXEC sp_addpublication_snapshot @publication=N'pub_catalogos_tarifas',
     @frequency_type=1, @job_login=NULL, @job_password=NULL,
     @publisher_security_mode=0, @publisher_login=N'sa', @publisher_password=N'Courier2026*';
EXEC sp_addarticle @publication=N'pub_catalogos_tarifas', @article=N'Tarifario',
     @source_owner=N'dbo', @source_object=N'Tarifario', @type=N'logbased',
     @destination_table=N'Tarifario', @destination_owner=N'dbo', @pre_creation_cmd=N'drop';
EXEC sp_addarticle @publication=N'pub_catalogos_tarifas', @article=N'Clientes_Convenio',
     @source_owner=N'dbo', @source_object=N'Clientes_Convenio', @type=N'logbased',
     @destination_table=N'Clientes_Convenio', @destination_owner=N'dbo', @pre_creation_cmd=N'drop';
GO


-- 2.4 Suscripciones y snapshot
USE CourierDB;
EXEC sp_addsubscription @publication=N'pub_catalogos_tarifas', @subscriber=N'gye-hub',
     @destination_db=N'CourierDB', @subscription_type=N'Push', @sync_type=N'automatic',
     @article=N'all', @update_mode=N'read only', @subscriber_type=0;
EXEC sp_addpushsubscription_agent @publication=N'pub_catalogos_tarifas', @subscriber=N'gye-hub',
     @subscriber_db=N'CourierDB', @subscriber_security_mode=0,
     @subscriber_login=N'sa', @subscriber_password=N'Courier2026*',
     @frequency_type=64, @job_login=NULL, @job_password=NULL;
EXEC sp_addsubscription @publication=N'pub_catalogos_tarifas', @subscriber=N'manta-terminal',
     @destination_db=N'CourierDB', @subscription_type=N'Push', @sync_type=N'automatic',
     @article=N'all', @update_mode=N'read only', @subscriber_type=0;
EXEC sp_addpushsubscription_agent @publication=N'pub_catalogos_tarifas', @subscriber=N'manta-terminal',
     @subscriber_db=N'CourierDB', @subscriber_security_mode=0,
     @subscriber_login=N'sa', @subscriber_password=N'Courier2026*',
     @frequency_type=64, @job_login=NULL, @job_password=NULL;
EXEC sp_startpublication_snapshot @publication=N'pub_catalogos_tarifas';
GO
-- Publicación pub_catalogos_tarifas, artículos y suscripciones (Quito) 
SELECT name FROM CourierDB.dbo.syspublications;
SELECT name FROM CourierDB.dbo.sysarticles;
SELECT name, enabled FROM msdb.dbo.sysjobs;

   --PARTE 3 - Pruebas (ejecutar despues de que la replica llego a Guayaquil y Manta)

-- 3.1 Validaciones de la Funcionalidad 1 
USE CourierDB;
SELECT * FROM dbo.vw_Guias_Global ORDER BY GuiaID;

-- Completitud:
SELECT COUNT(*) AS total_global,
       SUM(CASE WHEN HubOrigenID NOT IN (1,2,3) THEN 1 ELSE 0 END) AS fuera_de_hub
FROM dbo.vw_Guias_Global;

-- Disjuncion: 
SELECT GuiaID, COUNT(*) FROM dbo.vw_Guias_Global GROUP BY GuiaID HAVING COUNT(*) > 1;
SELECT NumeroGuia, COUNT(*) FROM dbo.vw_Guias_Global GROUP BY NumeroGuia HAVING COUNT(*) > 1;

-- Sin tuplas huerfanas: 
SELECT e.* FROM dbo.vw_Eventos_Global e
LEFT JOIN dbo.vw_Guias_Global g ON g.GuiaID = e.GuiaID
WHERE g.GuiaID IS NULL;

-- Eventos por nodo:
SELECT NodoFragmento, COUNT(*) AS eventos FROM dbo.vw_Eventos_Global GROUP BY NodoFragmento;
GO
-- Pruebas negativas Rechazo de datos fuera de su fragmento:
INSERT dbo.Guias_Envio (GuiaID,NumeroGuia,HubOrigenID,Remitente,Destinatario,CiudadDestino,PesoKg)
VALUES (1000500,'GYE-000500',2,'X','Y','Quito',1);                        -- CHECK

INSERT dbo.Eventos_Tracking (GuiaID,TipoEvento,UbicacionEscaneo,FechaHoraEvento)
VALUES (1000001,'RECIBIDO','Hub Quito',SYSUTCDATETIME());                 -- FK derivada

-- 3.2 Replica: cambios en Quito
INSERT dbo.Tarifario VALUES (5,'EXPRESS',20,50,200,2.10,'2026-12-05');
UPDATE dbo.Tarifario SET PrecioKg = 1.30 WHERE TarifaID = 4;
-- Espera ~10 s y consulta Tarifario en Guayaquil y Manta (PARTE 3 de esos archivos).

-- 3.3 Trazabilidad 
EXEC dbo.sp_ConsultarTrazabilidad 'UIO-000001';
EXEC dbo.sp_ConsultarTrazabilidad 'GYE-000001';
EXEC dbo.sp_ConsultarTrazabilidad 'MAN-000001';

EXEC dbo.sp_ConsultarTrazabilidad 'XXX-999999';   -- error controlado

-- 3.4 Deadlock (Funcionalidad 2) 

   ---- VENTANA 1 (conectada a QUITO) ----
   USE CourierDB;
   SET DEADLOCK_PRIORITY NORMAL;
   BEGIN TRAN;
     UPDATE dbo.Ruta_Camion SET ReservadoKg = ReservadoKg + 100 WHERE TramoID = 'A';
     PRINT 'S1: bloqueo tramo A';
     WAITFOR DELAY '00:00:10';
     UPDATE dbo.Ruta_Camion SET ReservadoKg = ReservadoKg + 100 WHERE TramoID = 'B';
   COMMIT;
   PRINT 'S1: confirmada';

   ---- VENTANA 2 (conectada a GUAYAQUIL; ver archivo 02_GUAYAQUIL, seccion 3.4) ----
*/
USE CourierDB;
DBCC TRACEON(1222, -1);   -- opcional: tambien escribe el grafo en el errorlog
GO
-- Despues de la prueba:
 SELECT * FROM CourierDB.dbo.Ruta_Camion;   
----Grafo
USE CourierDB;
SELECT TOP 1 XEvent.query('(event/data/value/deadlock)[1]') AS grafo_deadlock
FROM (
  SELECT CAST(event_data AS XML) AS XEvent, timestamp_utc
  FROM sys.fn_xe_file_target_read_file(N'/var/opt/mssql/log/system_health*.xel',NULL,NULL,NULL)
  WHERE object_name = 'xml_deadlock_report'
) d
ORDER BY timestamp_utc DESC;


-- PARTE 4 - Tolerancia a fallos 
   --Terminal:  docker stop courier_manta_terminal
   
     INSERT dbo.Guias_Envio (GuiaID,NumeroGuia,HubOrigenID,Remitente,Destinatario,CiudadDestino,PesoKg)
       VALUES (4,'UIO-000004',1,'Prueba','Prueba','Guayaquil',1);      -- (autonomia local)


     EXEC dbo.sp_ConsultarTrazabilidad 'UIO-000001';                    -- error controlado (50002)
   --Terminal:  docker start courier_manta_terminal
   --Limpieza:  
   DELETE dbo.Guias_Envio WHERE GuiaID = 4; 
   ---Recuperación
   EXEC dbo.sp_ConsultarTrazabilidad 'UIO-000001';