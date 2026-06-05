CREATE DATABASE DW_TallerDonald;
GO
USE DW_TallerDonald;
GO

-- =============================================
-- DIMENSIÓN TIEMPO (sin tabla origen, se genera)
-- =============================================
CREATE TABLE DimTiempo (
    TiempoKey    INT PRIMARY KEY,   -- formato YYYYMMDD ej: 20240115
    Fecha        DATE NOT NULL,
    Dia          TINYINT,
    NombreDia    VARCHAR(20),
    Semana       TINYINT,
    Mes          TINYINT,
    NombreMes    VARCHAR(20),
    Trimestre    TINYINT,
    Anio         SMALLINT,
    EsFeriado    BIT DEFAULT 0
    -- Jerarquía: Anio > Trimestre > Mes > Semana > Dia
);

-- =============================================
-- DIMENSIÓN CLIENTE
-- Origen: Cliente + SocioNegocio + SocioNegocioDireccion
--         + Municipio + Departamento
-- =============================================
CREATE TABLE DimCliente (
    ClienteKey        INT PRIMARY KEY IDENTITY,
    CodigoCliente     INT,
    CodigoSocio       INT,
    PrimerNombre      VARCHAR(30),
    SegundoNombre     VARCHAR(30),
    PrimerApellido    VARCHAR(30),
    SegundoApellido   VARCHAR(30),
    NombreCompleto    AS (PrimerNombre + ' ' + PrimerApellido) PERSISTED,
    NIT               VARCHAR(32),
    Genero            CHAR(1),
    CodigoMunicipio   SMALLINT,
    Municipio         VARCHAR(64),
    CodigoDepartamento SMALLINT,
    Departamento      VARCHAR(64)
    -- Jerarquía: Departamento > Municipio > Cliente
);

-- =============================================
-- DIMENSIÓN AUTOMOVIL
-- Origen: Automovil + Marca + Linea
-- =============================================
CREATE TABLE DimAutomovil (
    AutomovilKey      INT PRIMARY KEY IDENTITY,
    CodigoAutomovil   INT,
    Placa             VARCHAR(32),
    VIN               VARCHAR(60),
    Color             VARCHAR(20),
    Motor             VARCHAR(30),
    CodigoMarca       INT,
    Marca             VARCHAR(30),
    CodigoLinea       INT,
    Linea             VARCHAR(60),
    Modelo            INT
    -- Jerarquía: Marca > Linea > Modelo > Placa
);

-- =============================================
-- DIMENSIÓN EMPLEADO
-- Origen: Empleado + SocioNegocio + ContratroTrabajo
--         + PuestoTrabajo + DepartamentoTrabajo + Sucursal
-- =============================================
CREATE TABLE DimEmpleado (
    EmpleadoKey           INT PRIMARY KEY IDENTITY,
    CodigoEmpleado        INT,
    CodigoSocio           INT,
    NombreCompleto        VARCHAR(120),
    CodigoPuestoTrabajo   SMALLINT,
    Puesto                VARCHAR(128),
    CodigoDepartamento    SMALLINT,
    DepartamentoTrabajo   VARCHAR(128),
    CodigoSucursal        INT,
    Sucursal              VARCHAR(60)
);

-- =============================================
-- DIMENSIÓN MATERIAL
-- Origen: Material
-- =============================================
CREATE TABLE DimMaterial (
    MaterialKey      INT PRIMARY KEY IDENTITY,
    CodigoMaterial   INT,
    Descripcion      VARCHAR(60),
    PrecioCosto      MONEY,
    PrecioVenta      MONEY
);

-- =============================================
-- FACT TABLE — ÓRDENES DE TRABAJO
-- Origen: OrdeDeTrabajo + DetalleManoDeObra
--         + DetalleMaterial + DocumentoFiscal
-- =============================================
CREATE TABLE FactOrdenTrabajo (
    OrdenKey          BIGINT PRIMARY KEY IDENTITY,
    -- Claves foráneas
    TiempoKey         INT REFERENCES DimTiempo(TiempoKey),
    ClienteKey        INT REFERENCES DimCliente(ClienteKey),
    AutomovilKey      INT REFERENCES DimAutomovil(AutomovilKey),
    EmpleadoKey       INT REFERENCES DimEmpleado(EmpleadoKey),
    MaterialKey       INT REFERENCES DimMaterial(MaterialKey),
    -- Datos desgenerados del OLTP (para no hacer joins)
    NumeroOrden       INT,
    NumeroCita        INT,
    CodigoSucursal    INT,
    -- MEDIDAS (hechos cuantificables)
    TotalOrden        MONEY,          -- de DocumentoFiscal.ValorTotal
    IVA               MONEY,          -- de DocumentoFiscal.IVA
    TotalSinIVA       AS (TotalOrden - ISNULL(IVA,0)) PERSISTED,
    CantidadManoObra  INT,            -- SUM de DetalleManoDeObra.Unidades
    CantidadMateriales DECIMAL(10,2), -- SUM de DetalleMaterial.Unidades
    CostoManoObra     MONEY,          -- precio de ManoObra * unidades
    CostoMateriales   MONEY,          -- PrecioVenta * unidades
    DiasEnOrden       SMALLINT        -- diferencia entre apertura y cierre
);