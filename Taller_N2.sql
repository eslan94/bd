CREATE DATABASE IF NOT EXISTS EcoRutaDB;
USE EcoRutaDB;

-- Creación de tablas 
CREATE TABLE Turistas (
    id_turista INT AUTO_INCREMENT PRIMARY KEY,
    nombre VARCHAR(100) NOT NULL,
    email VARCHAR(100) UNIQUE NOT NULL,
    telefono VARCHAR(20),
    nacionalidad VARCHAR(50)
);

CREATE TABLE Experiencias (
    id_experiencia INT AUTO_INCREMENT PRIMARY KEY,
    nombre_actividad VARCHAR(150) NOT NULL,
    descripcion TEXT,
    costo DECIMAL(10, 2) NOT NULL,
    duracion VARCHAR(50)
);

CREATE TABLE Reservas (
    id_reserva INT AUTO_INCREMENT PRIMARY KEY,
    id_turista INT,
    id_experiencia INT,
    fecha_reserva DATE NOT NULL,
    num_participantes INT NOT NULL,
    estado ENUM('Pendiente', 'Confirmada', 'Cancelada') DEFAULT 'Pendiente',
    FOREIGN KEY (id_turista) REFERENCES Turistas(id_turista) ON DELETE CASCADE,
    FOREIGN KEY (id_experiencia) REFERENCES Experiencias(id_experiencia) ON DELETE CASCADE
);

CREATE TABLE Pagos (
    id_pago INT AUTO_INCREMENT PRIMARY KEY,
    id_reserva INT,
    monto DECIMAL(10, 2) NOT NULL,
    metodo_pago VARCHAR(50),
    fecha_pago DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (id_reserva) REFERENCES Reservas(id_reserva) ON DELETE CASCADE
);

-- INSERCIÓN DE DATOS
INSERT INTO Turistas VALUES 
(NULL, 'Esteban Pérez', 'esteban@email.com', '0991234567', 'Ecuatoriana'),
(NULL, 'Maria Lopez', 'maria@email.com', '0987654321', 'Colombiana'),
(NULL, 'John Doe', 'john@email.com', '0911111111', 'Estadounidense'),
(NULL, 'Ana Silva', 'ana@email.com', '0922222222', 'Brasileña'),
(NULL, 'Carlos Ruiz', 'carlos@email.com', '0933333333', 'Ecuatoriana');

INSERT INTO Experiencias VALUES 
(NULL, 'Caminata Volcán Pululahua', 'Senderismo por el cráter', 25.00, '5 horas'),
(NULL, 'Taller de Chocolate', 'Elaboración artesanal desde el grano', 40.00, '3 horas'),
(NULL, 'Hospedaje Rural Intag', 'Noche en comunidad local', 60.00, '24 horas'),
(NULL, 'Ruta del Café', 'Visita a fincas cafeteras', 35.00, '4 horas'),
(NULL, 'Rafting en el Napo', 'Aventura en aguas rápidas', 55.00, '6 horas');

INSERT INTO Reservas VALUES 
(NULL, 1, 1, '2026-04-15', 2, 'Confirmada'),
(NULL, 2, 2, '2026-04-16', 1, 'Pendiente'),
(NULL, 3, 3, '2026-04-17', 3, 'Confirmada'),
(NULL, 4, 4, '2026-04-18', 2, 'Confirmada'),
(NULL, 5, 5, '2026-04-19', 4, 'Cancelada');

INSERT INTO Pagos VALUES 
(NULL, 1, 50.00, 'Tarjeta de Crédito', NOW()),
(NULL, 2, 40.00, 'Efectivo', NOW()),
(NULL, 3, 180.00, 'Transferencia', NOW()),
(NULL, 4, 70.00, 'PayPal', NOW()),
(NULL, 5, 0.00, 'N/A', NOW());

-- CREACIÓN DE ROLES
CREATE ROLE 'admin_role';
CREATE ROLE 'operador_role';

-- ASIGNACIÓN DE PERMISOS
GRANT ALL PRIVILEGES ON EcoRutaDB.* TO 'admin_role';

GRANT SELECT ON EcoRutaDB.* TO 'operador_role';
GRANT INSERT, UPDATE ON EcoRutaDB.Reservas TO 'operador_role';
GRANT INSERT, UPDATE ON EcoRutaDB.Pagos TO 'operador_role';

-- CREACIÓN DE USUARIOS Y ASIGNACIÓN DE ROLES
CREATE USER 'esteban_admin'@'localhost' IDENTIFIED BY 'Admin123!';
GRANT 'admin_role' TO 'esteban_admin'@'localhost';

CREATE USER 'empleado_ecoruta'@'localhost' IDENTIFIED BY 'Operador123!';
GRANT 'operador_role' TO 'empleado_ecoruta'@'localhost';

SET DEFAULT ROLE ALL TO 'esteban_admin'@'localhost', 'empleado_ecoruta'@'localhost';

-- CREACIÓN DE ÍNDICES 
CREATE INDEX idx_experiencia_costo ON Experiencias(costo);

CREATE INDEX idx_reserva_fecha ON Reservas(fecha_reserva);

FLUSH PRIVILEGES;

-- Creación de Vistas
CREATE VIEW vista_detalle_reservas AS
SELECT 
    r.id_reserva, 
    t.nombre AS turista, 
    e.nombre_actividad AS experiencia, 
    r.fecha_reserva, 
    r.estado
FROM Reservas r
JOIN Turistas t ON r.id_turista = t.id_turista
JOIN Experiencias e ON r.id_experiencia = e.id_experiencia;

CREATE VIEW vista_ingresos_experiencias AS
SELECT 
    e.nombre_actividad, 
    SUM(p.monto) AS total_recaudado
FROM Pagos p
JOIN Reservas r ON p.id_reserva = r.id_reserva
JOIN Experiencias e ON r.id_experiencia = e.id_experiencia
GROUP BY e.nombre_actividad;

CREATE VIEW vista_pagos_turistas AS
SELECT 
    t.nombre, 
    p.monto, 
    p.metodo_pago, 
    p.fecha_pago
FROM Turistas t
JOIN Reservas r ON t.id_turista = r.id_turista
JOIN Pagos p ON r.id_reserva = p.id_reserva;

CREATE VIEW vista_experiencias_baratas AS
SELECT * FROM Experiencias WHERE costo < 40;

CREATE VIEW vista_reservas_pendientes AS
SELECT * FROM Reservas WHERE estado = 'Pendiente';

-- Preparar una tabla de auditoría simple para los triggers
CREATE TABLE Auditoria_Reservas (
    id_log INT AUTO_INCREMENT PRIMARY KEY,
    id_reserva INT,
    mensaje VARCHAR(255),
    fecha DATETIME DEFAULT CURRENT_TIMESTAMP
);

-- Creación de Triggers
DELIMITER //
CREATE TRIGGER tr_validar_participantes
BEFORE INSERT ON Reservas
FOR EACH ROW
BEGIN
    IF NEW.num_participantes <= 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Error: El número de participantes debe ser mayor a 0';
    END IF;
END //
DELIMITER ;

DELIMITER //
CREATE TRIGGER tr_auditoria_cancelacion
AFTER UPDATE ON Reservas
FOR EACH ROW
BEGIN
    IF NEW.estado = 'Cancelada' THEN
        INSERT INTO Auditoria_Reservas (id_reserva, mensaje)
        VALUES (OLD.id_reserva, 'La reserva ha sido cancelada por el usuario o sistema');
    END IF;
END //
DELIMITER ;

DELIMITER //
CREATE TRIGGER tr_log_pago
AFTER INSERT ON Pagos
FOR EACH ROW
BEGIN
    INSERT INTO Auditoria_Reservas (id_reserva, mensaje)
    VALUES (NEW.id_reserva, CONCAT('Pago registrado por un monto de: ', NEW.monto));
END //
DELIMITER ;

DELIMITER //
CREATE TRIGGER tr_proteger_turistas
BEFORE DELETE ON Turistas
FOR EACH ROW
BEGIN
    DECLARE total_res INT;
    SELECT COUNT(*) INTO total_res FROM Reservas WHERE id_turista = OLD.id_turista;
    IF total_res > 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'No se puede eliminar un turista con reservas asociadas';
    END IF;
END //
DELIMITER ;

-- Creación de procedimientos almacenados
DELIMITER //
CREATE PROCEDURE sp_registrar_turista(
    IN p_nombre VARCHAR(100),
    IN p_email VARCHAR(100),
    IN p_telefono VARCHAR(20),
    IN p_nacionalidad VARCHAR(50)
)
BEGIN
    INSERT INTO Turistas (nombre, email, telefono, nacionalidad)
    VALUES (p_nombre, p_email, p_telefono, p_nacionalidad);
END //
DELIMITER ;

DELIMITER //
CREATE PROCEDURE sp_cancelar_reserva(IN p_id_reserva INT)
BEGIN
    UPDATE Reservas SET estado = 'Cancelada' WHERE id_reserva = p_id_reserva;
END //
DELIMITER ;

DELIMITER //
CREATE PROCEDURE sp_calcular_pago(IN p_id_reserva INT, OUT p_total DECIMAL(10,2))
BEGIN
    SELECT (e.costo * r.num_participantes) INTO p_total
    FROM Reservas r
    JOIN Experiencias e ON r.id_experiencia = e.id_experiencia
    WHERE r.id_reserva = p_id_reserva;
END //
DELIMITER ;

DELIMITER //
CREATE PROCEDURE sp_actualizar_precio_experiencia(
    IN p_id_exp INT, 
    IN p_nuevo_costo DECIMAL(10,2)
)
BEGIN
    UPDATE Experiencias SET costo = p_nuevo_costo WHERE id_experiencia = p_id_exp;
END //
DELIMITER ;

