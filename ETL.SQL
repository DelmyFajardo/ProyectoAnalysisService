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
FROM Donaldv2.dbo.Cliente c
JOIN Donaldv2.dbo.SocioNegocio sn
    ON c.CodigoSocio = sn.CodigoSocio
LEFT JOIN Donaldv2.dbo.SocioNegocioDireccion snd
    ON sn.CodigoSocio = snd.CodigoSocioNegocio
LEFT JOIN Donaldv2.dbo.Municipio m
    ON snd.CodigoMunicipio   = m.CodigoMunicipio
    AND snd.DepartamentoCodigo = m.DepartamentoCodigo
LEFT JOIN Donaldv2.dbo.Departamento d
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
FROM Donaldv2.dbo.Automovil a
LEFT JOIN Donaldv2.dbo.Marca ma ON a.CodigoMarca = ma.CodigoMarca
LEFT JOIN Donaldv2.dbo.Linea l  ON a.CodigoLinea = l.CodigoLinea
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
FROM Donaldv2.dbo.Empleado e
LEFT JOIN Donaldv2.dbo.SocioNegocio sn      ON e.CodigoSocio = sn.CodigoSocio
LEFT JOIN Donaldv2.dbo.ContratroTrabajo ct  ON e.CodigoEmpleado = ct.CodigoEmpleado
    AND ct.Estado = 'A'   -- contrato activo
LEFT JOIN Donaldv2.dbo.PuestoTrabajo pt     ON ct.CodigoPuestoTrabajo = pt.CodigoPuestoTrabajo
LEFT JOIN Donaldv2.dbo.DepartamentoTrabajo dt ON ct.CodigoDepartamentoTrabajo = dt.CodigoDepartamentoTrabajo
LEFT JOIN Donaldv2.dbo.Sucursal s           ON ct.CodigoTaller = s.CodigoTaller;
GO

-- =============================================
-- POBLAR DimMaterial
-- =============================================
INSERT INTO DW_TallerDonald.dbo.DimMaterial
(CodigoMaterial, Descripcion, PrecioCosto, PrecioVenta)
SELECT CodigoMaterial, Descripcion, PrecioCosto, PrecioVenta
FROM Donaldv2.dbo.Material;
GO

-- =============================================
-- POBLAR FactOrdenTrabajo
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
    dm.MaterialKey,
    ot.NumeroOrden,
    ot.NumeroCita,
    c.CodigoSucursal,
    -- Total del documento fiscal asociado
    df.ValorTotal,
    df.IVA,
    -- Mano de obra
    SUM(dmo.Unidades)                            AS CantidadManoObra,
    -- Materiales
    SUM(dmat.Unidades)                           AS CantidadMateriales,
    -- Costos calculados
    SUM(dmo.Unidades  * mo.Precio)               AS CostoManoObra,
    SUM(dmat.Unidades * dmat.PrecioVenta)        AS CostoMateriales,
    -- Días en taller (si tienes fecha de cierre puedes calcularla)
    NULL AS DiasEnOrden
FROM Donaldv2.dbo.OrdeDeTrabajo ot
-- Llegar al cliente vía Cita
JOIN Donaldv2.dbo.Cita c
    ON ot.NumeroCita = c.NumeroCita
JOIN DW_TallerDonald.dbo.DimCliente dc
    ON c.CodigoCliente = dc.CodigoCliente
-- Automóvil vía Cita
JOIN DW_TallerDonald.dbo.DimAutomovil da
    ON c.CodigoAutomovil = da.CodigoAutomovil
-- Empleado vía Cita
JOIN DW_TallerDonald.dbo.DimEmpleado de
    ON c.CodigoEmpleado = de.CodigoEmpleado
-- Documento fiscal (una orden → un documento)
LEFT JOIN Donaldv2.dbo.DetalleManoDeObra dmo_doc
    ON ot.NumeroOrden = dmo_doc.NumeroOrden
LEFT JOIN Donaldv2.dbo.DocumentoFiscal df
    ON dmo_doc.Serie = df.Serie
    AND dmo_doc.Numero = df.Numero
    AND dmo_doc.CodigoTipoDocumentoFiscal = df.CodigoTipoDocumentoFiscal
-- Mano de obra
LEFT JOIN Donaldv2.dbo.DetalleManoDeObra dmo
    ON ot.NumeroOrden = dmo.NumeroOrden
LEFT JOIN Donaldv2.dbo.ManoObra mo
    ON dmo.CodigoManoObra = mo.CodigoManoObra
-- Materiales
LEFT JOIN Donaldv2.dbo.DetalleMaterial dmat
    ON ot.NumeroOrden = dmat.NumeroOrden
LEFT JOIN DW_TallerDonald.dbo.DimMaterial dm
    ON dmat.CodigoMaterial = dm.CodigoMaterial
GROUP BY
    ot.FechaOrden, dc.ClienteKey, da.AutomovilKey,
    de.EmpleadoKey, dm.MaterialKey,
    ot.NumeroOrden, ot.NumeroCita,
    c.CodigoSucursal, df.ValorTotal, df.IVA;
GO