USE DW_TallerDonald;
GO

-- =============================================
-- POBLAR DimTiempo (genera 2010–2030)
-- =============================================
DECLARE @f DATE = '2010-01-01';
WHILE @f <= '2030-12-31'
BEGIN
    INSERT INTO DimTiempo VALUES (
        CONVERT(INT, CONVERT(VARCHAR,@f,112)),
        @f,
        DAY(@f),
        DATENAME(WEEKDAY,@f),
        DATEPART(WEEK,@f),
        MONTH(@f),
        DATENAME(MONTH,@f),
        DATEPART(QUARTER,@f),
        YEAR(@f),
        0
    );
    SET @f = DATEADD(DAY,1,@f);
END;
GO

-- =============================================
-- POBLAR DimCliente
-- =============================================
INSERT INTO DW_TallerDonald.dbo.DimCliente
(CodigoCliente, CodigoSocio, PrimerNombre, SegundoNombre,
 PrimerApellido, SegundoApellido, NIT, Genero,
 CodigoMunicipio, Municipio, CodigoDepartamento, Departamento)
SELECT
    c.CodigoCliente,
    c.CodigoSocio,
    sn.PrimerNombre,
    sn.SegundoNombre,
    sn.PrimerApellido,
    sn.SegundoApellido,
    sn.NIT,
    sn.Genero,
    snd.CodigoMunicipio,
    m.Descripcion   AS Municipio,
    m.DepartamentoCodigo,
    d.Descripcion   AS Departamento
FROM DonaldV2.dbo.Cliente c
JOIN DonaldV2.dbo.SocioNegocio sn
    ON c.CodigoSocio = sn.CodigoSocio
LEFT JOIN DonaldV2.dbo.SocioNegocioDireccion snd
    ON sn.CodigoSocio = snd.CodigoSocioNegocio
LEFT JOIN DonaldV2.dbo.Municipio m
    ON snd.CodigoMunicipio   = m.CodigoMunicipio
    AND snd.DepartamentoCodigo = m.DepartamentoCodigo
LEFT JOIN DonaldV2.dbo.Departamento d
    ON m.DepartamentoCodigo = d.CodigoDepartamento;
GO

-- =============================================
-- POBLAR DimAutomovil
-- =============================================
INSERT INTO DW_TallerDonald.dbo.DimAutomovil
(CodigoAutomovil, Placa, VIN, Color, Motor,
 CodigoMarca, Marca, CodigoLinea, Linea, Modelo)
SELECT
    a.CodigoAutomovil,
    a.Placa,
    a.VIN,
    a.Color,
    a.Motor,
    ma.CodigoMarca,
    ma.Descripcion,
    l.CodigoLinea,
    l.Descripcion,
    a.Modelo
FROM DonaldV2.dbo.Automovil a
LEFT JOIN DonaldV2.dbo.Marca ma ON a.CodigoMarca = ma.CodigoMarca
LEFT JOIN DonaldV2.dbo.Linea l  ON a.CodigoLinea = l.CodigoLinea
                                    AND a.CodigoMarca = l.CodigoMarca;
GO

-- =============================================
-- POBLAR DimEmpleado
-- =============================================
INSERT INTO DW_TallerDonald.dbo.DimEmpleado
(CodigoEmpleado, CodigoSocio, NombreCompleto,
 CodigoPuestoTrabajo, Puesto,
 CodigoDepartamento, DepartamentoTrabajo,
 CodigoSucursal, Sucursal)
SELECT
    e.CodigoEmpleado,
    e.CodigoSocio,
    ISNULL(sn.PrimerNombre,'') + ' ' + ISNULL(sn.PrimerApellido,''),
    ct.CodigoPuestoTrabajo,
    pt.Descripcion,
    ct.CodigoDepartamentoTrabajo,
    dt.Descripcion,
    ct.CodigoTaller,
    s.NombreSucursal
FROM DonaldV2.dbo.Empleado e
LEFT JOIN DonaldV2.dbo.SocioNegocio sn      ON e.CodigoSocio = sn.CodigoSocio
LEFT JOIN DonaldV2.dbo.ContratroTrabajo ct  ON e.CodigoEmpleado = ct.CodigoEmpleado
    AND ct.Estado = 'A'   -- contrato activo
LEFT JOIN DonaldV2.dbo.PuestoTrabajo pt     ON ct.CodigoPuestoTrabajo = pt.CodigoPuestoTrabajo
LEFT JOIN DonaldV2.dbo.DepartamentoTrabajo dt ON ct.CodigoDepartamentoTrabajo = dt.CodigoDepartamentoTrabajo
LEFT JOIN DonaldV2.dbo.Sucursal s           ON ct.CodigoTaller = s.CodigoTaller;
GO

-- =============================================
-- POBLAR DimMaterial
-- =============================================
INSERT INTO DW_TallerDonald.dbo.DimMaterial
(CodigoMaterial, Descripcion, PrecioCosto, PrecioVenta)
SELECT CodigoMaterial, Descripcion, PrecioCosto, PrecioVenta
FROM DonaldV2.dbo.Material;
GO

-- =============================================
-- POBLAR FactOrdenTrabajo
-- Granularidad: 1 fila por OrdenDeTrabajo
-- MaterialKey = material de mayor costo en la orden
-- =============================================
INSERT INTO DW_TallerDonald.dbo.FactOrdenTrabajo
(TiempoKey, ClienteKey, AutomovilKey, EmpleadoKey, MaterialKey,
 NumeroOrden, NumeroCita, CodigoSucursal,
 TotalOrden, IVA,
 CantidadManoObra, CantidadMateriales,
 CostoManoObra, CostoMateriales, DiasEnOrden)
SELECT
    CONVERT(INT, CONVERT(VARCHAR, ot.FechaOrden, 112)) AS TiempoKey,
    dc.ClienteKey,
    da.AutomovilKey,
    de.EmpleadoKey,
    -- Material representativo: el de mayor valor en la orden
    (SELECT TOP 1 dm2.MaterialKey
     FROM DonaldV2.dbo.DetalleMaterial dmat2
     JOIN DW_TallerDonald.dbo.DimMaterial dm2 ON dmat2.CodigoMaterial = dm2.CodigoMaterial
     WHERE dmat2.NumeroOrden = ot.NumeroOrden
     ORDER BY dmat2.Unidades * dmat2.PrecioVenta DESC) AS MaterialKey,
    ot.NumeroOrden,
    ot.NumeroCita,
    c.CodigoSucursal,
    df.ValorTotal,
    df.IVA,
    ISNULL(mano.CantidadManoObra,  0),
    ISNULL(mat.CantidadMateriales, 0),
    ISNULL(mano.CostoManoObra,     0),
    ISNULL(mat.CostoMateriales,    0),
    DATEDIFF(DAY, ot.FechaOrden, ot.FechaCierre) AS DiasEnOrden
FROM DonaldV2.dbo.OrdeDeTrabajo ot
JOIN DonaldV2.dbo.Cita c
    ON ot.NumeroCita = c.NumeroCita
JOIN DW_TallerDonald.dbo.DimCliente dc
    ON c.CodigoCliente = dc.CodigoCliente
JOIN DW_TallerDonald.dbo.DimAutomovil da
    ON c.CodigoAutomovil = da.CodigoAutomovil
JOIN DW_TallerDonald.dbo.DimEmpleado de
    ON c.CodigoEmpleado = de.CodigoEmpleado
-- Documento fiscal ligado directamente a la orden
LEFT JOIN DonaldV2.dbo.DocumentoFiscal df
    ON ot.NumeroOrden = df.NumeroOrden
-- Mano de obra pre-agregada por orden (evita producto cartesiano)
LEFT JOIN (
    SELECT
        dmo.NumeroOrden,
        SUM(dmo.Unidades)             AS CantidadManoObra,
        SUM(dmo.Unidades * mo.Precio) AS CostoManoObra
    FROM DonaldV2.dbo.DetalleManoDeObra dmo
    LEFT JOIN DonaldV2.dbo.ManoObra mo ON dmo.CodigoManoObra = mo.CodigoManoObra
    GROUP BY dmo.NumeroOrden
) mano ON ot.NumeroOrden = mano.NumeroOrden
-- Materiales pre-agregados por orden (evita producto cartesiano)
LEFT JOIN (
    SELECT
        NumeroOrden,
        SUM(Unidades)               AS CantidadMateriales,
        SUM(Unidades * PrecioVenta) AS CostoMateriales
    FROM DonaldV2.dbo.DetalleMaterial
    GROUP BY NumeroOrden
) mat ON ot.NumeroOrden = mat.NumeroOrden;
GO