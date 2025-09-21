-- answers.sql
-- Complete relational database schema for an E-COMMERCE STORE
-- MySQL (InnoDB) script: CREATE DATABASE, CREATE TABLEs, constraints, relationships
-- Author: ChatGPT
-- Date: 2025-09-21

-- ============================
-- 1. Create database and use
-- ============================
DROP DATABASE IF EXISTS ecommerce_store;
CREATE DATABASE ecommerce_store CHARACTER SET = 'utf8mb4' COLLATE = 'utf8mb4_unicode_ci';
USE ecommerce_store;

-- ============================
-- 2. Tables
-- ============================
-- Note: InnoDB for FK support. Check constraints are included (MySQL 8+ enforces them).

-- ----------------------------
-- Users (customers)
-- ----------------------------
CREATE TABLE Users (
    user_id INT AUTO_INCREMENT PRIMARY KEY,
    email VARCHAR(255) NOT NULL UNIQUE,
    password_hash VARCHAR(255) NOT NULL,        -- store hashed password
    first_name VARCHAR(100) NOT NULL,
    last_name VARCHAR(100) NOT NULL,
    phone VARCHAR(30),
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NULL ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB;

-- ----------------------------
-- Addresses (one user -> many addresses)
-- ----------------------------
CREATE TABLE Addresses (
    address_id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT NOT NULL,
    label VARCHAR(50),                          -- e.g., "Home", "Work"
    street VARCHAR(255) NOT NULL,
    city VARCHAR(100) NOT NULL,
    state VARCHAR(100),
    postal_code VARCHAR(20),
    country VARCHAR(100) NOT NULL,
    is_default BOOLEAN NOT NULL DEFAULT FALSE,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id) REFERENCES Users(user_id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB;

-- ----------------------------
-- Categories (hierarchical optional via parent_category_id)
-- ----------------------------
CREATE TABLE Categories (
    category_id INT AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(100) NOT NULL UNIQUE,
    description TEXT,
    parent_category_id INT NULL,
    FOREIGN KEY (parent_category_id) REFERENCES Categories(category_id) ON DELETE SET NULL
) ENGINE=InnoDB;

-- ----------------------------
-- Products
-- ----------------------------
CREATE TABLE Products (
    product_id INT AUTO_INCREMENT PRIMARY KEY,
    sku VARCHAR(50) NOT NULL UNIQUE,           -- stock keeping unit
    name VARCHAR(255) NOT NULL,
    description TEXT,
    price DECIMAL(10,2) NOT NULL CHECK (price >= 0),
    stock_quantity INT NOT NULL DEFAULT 0 CHECK (stock_quantity >= 0),
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NULL ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB;

-- ----------------------------
-- Product <-> Category (Many-to-Many)
-- ----------------------------
CREATE TABLE ProductCategories (
    product_id INT NOT NULL,
    category_id INT NOT NULL,
    PRIMARY KEY (product_id, category_id),
    FOREIGN KEY (product_id) REFERENCES Products(product_id) ON DELETE CASCADE ON UPDATE CASCADE,
    FOREIGN KEY (category_id) REFERENCES Categories(category_id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB;

-- ----------------------------
-- Orders (one user -> many orders)
-- ----------------------------
CREATE TABLE Orders (
    order_id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT NOT NULL,
    shipping_address_id INT NOT NULL,
    order_status ENUM('pending','processing','shipped','delivered','cancelled','refunded') NOT NULL DEFAULT 'pending',
    order_total DECIMAL(12,2) NOT NULL CHECK (order_total >= 0),
    placed_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NULL ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id) REFERENCES Users(user_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    FOREIGN KEY (shipping_address_id) REFERENCES Addresses(address_id) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB;

-- ----------------------------
-- OrderItems (Order <-> Product : Many-to-Many with attributes)
-- primary key is composite (order_id, product_id)
-- ----------------------------
CREATE TABLE OrderItems (
    order_id INT NOT NULL,
    product_id INT NOT NULL,
    unit_price DECIMAL(10,2) NOT NULL CHECK (unit_price >= 0),
    quantity INT NOT NULL CHECK (quantity > 0),
    discount DECIMAL(10,2) NOT NULL DEFAULT 0 CHECK (discount >= 0),
    PRIMARY KEY (order_id, product_id),
    FOREIGN KEY (order_id) REFERENCES Orders(order_id) ON DELETE CASCADE ON UPDATE CASCADE,
    FOREIGN KEY (product_id) REFERENCES Products(product_id) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB;

-- ----------------------------
-- Payments (one-to-one with Orders enforced by UNIQUE on order_id)
-- ----------------------------
CREATE TABLE Payments (
    payment_id INT AUTO_INCREMENT PRIMARY KEY,
    order_id INT NOT NULL UNIQUE,
    amount DECIMAL(12,2) NOT NULL CHECK (amount >= 0),
    payment_method ENUM('card','paypal','bank_transfer','cash_on_delivery') NOT NULL,
    payment_status ENUM('initiated','completed','failed','refunded') NOT NULL DEFAULT 'initiated',
    paid_at DATETIME,
    transaction_reference VARCHAR(255) UNIQUE,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (order_id) REFERENCES Orders(order_id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB;

-- ----------------------------
-- ProductReviews (one user can review many products; one review per user per product)
-- ----------------------------
CREATE TABLE ProductReviews (
    review_id INT AUTO_INCREMENT PRIMARY KEY,
    product_id INT NOT NULL,
    user_id INT NOT NULL,
    rating TINYINT NOT NULL CHECK (rating BETWEEN 1 AND 5),
    title VARCHAR(255),
    body TEXT,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    UNIQUE (product_id, user_id),
    FOREIGN KEY (product_id) REFERENCES Products(product_id) ON DELETE CASCADE ON UPDATE CASCADE,
    FOREIGN KEY (user_id) REFERENCES Users(user_id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB;

-- ----------------------------
-- InventoryTransactions (track stock movements)
-- ----------------------------
CREATE TABLE InventoryTransactions (
    tx_id INT AUTO_INCREMENT PRIMARY KEY,
    product_id INT NOT NULL,
    change_amount INT NOT NULL,                 -- positive for restock, negative for sale/adjustment
    reason VARCHAR(100) NOT NULL,
    tx_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (product_id) REFERENCES Products(product_id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB;

-- ============================
-- 3. Example: Indexes to improve lookup performance
-- ============================
CREATE INDEX idx_products_name ON Products(name(100));
CREATE INDEX idx_orders_userid ON Orders(user_id);
CREATE INDEX idx_orderitems_product ON OrderItems(product_id);

-- ============================
-- 4. Referential integrity & sample constraints verification
-- ============================
-- Example check: ensure order_total equals sum(order_items) would be enforced at application level or via triggers.
-- (Optional) Sample trigger to keep stock consistent when inserting OrderItems:
-- Note: Triggers are optional and may require additional privileges.
DELIMITER $$
CREATE TRIGGER trg_reduce_stock_after_orderitem_insert
AFTER INSERT ON OrderItems
FOR EACH ROW
BEGIN
    -- reduce product stock by ordered quantity
    UPDATE Products
    SET stock_quantity = stock_quantity - NEW.quantity
    WHERE product_id = NEW.product_id;
END$$
DELIMITER ;

-- ============================
-- 5. (Optional) Seed minimal sample data (can be removed for production)
-- ============================
INSERT INTO Users (email, password_hash, first_name, last_name, phone)
VALUES
('alice@example.com', 'hash1', 'Alice', 'Brown', '08000000001'),
('bob@example.com', 'hash2', 'Bob', 'Smith', '08000000002');

INSERT INTO Addresses (user_id, label, street, city, state, postal_code, country, is_default)
VALUES
(1, 'Home', '12 Green St', 'Lagos', 'Lagos', '100001', 'Nigeria', TRUE),
(2, 'Home', '45 Blue Ave', 'Abuja', 'FCT', '900001', 'Nigeria', TRUE);

INSERT INTO Categories (name, description) VALUES
('Electronics', 'Electronic devices and accessories'),
('Computers', 'Laptops, desktops and accessories'),
('Mobile', 'Smartphones and mobile accessories');

INSERT INTO Products (sku, name, description, price, stock_quantity)
VALUES
('SKU-1001', 'Laptop Pro 15"', 'High performance laptop', 250000.00, 10),
('SKU-2001', 'Wireless Mouse', 'Ergonomic mouse', 2500.00, 100),
('SKU-3001', 'Smartphone X', 'Latest smartphone', 120000.00, 25);

INSERT INTO ProductCategories (product_id, category_id)
VALUES
(1, 1), (1, 2),
(2, 1),
(3, 1), (3, 3);

-- Commit sample order & items
INSERT INTO Orders (user_id, shipping_address_id, order_status, order_total)
VALUES (1, 1, 'pending', 252500.00);

INSERT INTO OrderItems (order_id, product_id, unit_price, quantity, discount)
VALUES (1, 1, 250000.00, 1, 0),
       (1, 2, 2500.00, 1, 0);

-- Sample payment for that order (one-to-one enforced)
INSERT INTO Payments (order_id, amount, payment_method, payment_status, transaction_reference, paid_at)
VALUES (1, 252500.00, 'card', 'completed', 'TXN-0001', NOW());

-- Update inventory transaction
INSERT INTO InventoryTransactions (product_id, change_amount, reason)
VALUES (1, -1, 'Sale order #1'), (2, -1, 'Sale order #1');

-- ============================
-- End of schema
-- ============================