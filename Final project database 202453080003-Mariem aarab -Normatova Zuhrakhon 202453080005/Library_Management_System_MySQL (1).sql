
DROP DATABASE IF EXISTS library_management;
CREATE DATABASE library_management
    DEFAULT CHARACTER SET utf8mb4
    COLLATE utf8mb4_0900_ai_ci;

USE library_management;

SET FOREIGN_KEY_CHECKS = 0;
DROP TABLE IF EXISTS fine;
DROP TABLE IF EXISTS reservation;
DROP TABLE IF EXISTS loan;
DROP TABLE IF EXISTS book;
DROP TABLE IF EXISTS publisher;
DROP TABLE IF EXISTS category;
DROP TABLE IF EXISTS member;
SET FOREIGN_KEY_CHECKS = 1;

-- -------------------------------------------------------------
-- 1. Reference and entity tables
-- -------------------------------------------------------------

CREATE TABLE category (
    category_id   INT UNSIGNED NOT NULL AUTO_INCREMENT,
    category_name VARCHAR(100) NOT NULL,
    description   VARCHAR(255) NULL,
    PRIMARY KEY (category_id),
    UNIQUE KEY uq_category_name (category_name)
) ENGINE = InnoDB;

CREATE TABLE publisher (
    publisher_id INT UNSIGNED NOT NULL AUTO_INCREMENT,
    publisher_name VARCHAR(150) NOT NULL,
    contact_person VARCHAR(100) NULL,
    phone          VARCHAR(30) NULL,
    email          VARCHAR(150) NULL,
    PRIMARY KEY (publisher_id),
    UNIQUE KEY uq_publisher_name (publisher_name)
) ENGINE = InnoDB;


CREATE TABLE member (
    member_id INT UNSIGNED NOT NULL AUTO_INCREMENT,
    member_no VARCHAR(20) NOT NULL,
    full_name VARCHAR(100) NOT NULL,
    email VARCHAR(150) NOT NULL,
    phone VARCHAR(30) NULL,
    address VARCHAR(255) NULL,
    join_date DATE NOT NULL,
    status ENUM('ACTIVE', 'SUSPENDED', 'INACTIVE')
        NOT NULL DEFAULT 'ACTIVE',

    PRIMARY KEY (member_id),
    UNIQUE KEY uq_member_no (member_no),
    UNIQUE KEY uq_member_email (email)
) ENGINE = InnoDB;


DELIMITER //

CREATE TRIGGER chk_member_join_date_insert
BEFORE INSERT ON member
FOR EACH ROW
BEGIN
    IF NEW.join_date > CURDATE() THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Join date cannot be in the future';
    END IF;
END//


CREATE TRIGGER chk_member_join_date_update
BEFORE UPDATE ON member
FOR EACH ROW
BEGIN
    IF NEW.join_date > CURDATE() THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Join date cannot be in the future';
    END IF;
END//

DELIMITER ;

CREATE TABLE book (
    book_id           INT UNSIGNED NOT NULL AUTO_INCREMENT,
    isbn              VARCHAR(20) NOT NULL,
    title             VARCHAR(200) NOT NULL,
    author            VARCHAR(150) NOT NULL,
    publisher_id      INT UNSIGNED NOT NULL,
    category_id       INT UNSIGNED NOT NULL,
    publication_year  SMALLINT UNSIGNED NULL,
    total_copies      INT UNSIGNED NOT NULL DEFAULT 1,
    available_copies  INT UNSIGNED NOT NULL DEFAULT 1,
    shelf_location    VARCHAR(50) NULL,
    PRIMARY KEY (book_id),
    UNIQUE KEY uq_book_isbn (isbn),
    KEY idx_book_title (title),
    KEY idx_book_author (author),
    KEY idx_book_category (category_id),
    KEY idx_book_publisher (publisher_id),
    CONSTRAINT fk_book_publisher
        FOREIGN KEY (publisher_id) REFERENCES publisher(publisher_id),
    CONSTRAINT fk_book_category
        FOREIGN KEY (category_id) REFERENCES category(category_id),
    CONSTRAINT chk_book_copies
        CHECK (available_copies <= total_copies),
    CONSTRAINT chk_book_year
        CHECK (publication_year IS NULL OR publication_year BETWEEN 1900 AND 2100)
) ENGINE = InnoDB;

CREATE TABLE loan (
    loan_id     INT UNSIGNED NOT NULL AUTO_INCREMENT,
    member_id   INT UNSIGNED NOT NULL,
    book_id     INT UNSIGNED NOT NULL,
    loan_date   DATE NOT NULL,
    due_date    DATE NOT NULL,
    return_date DATE NULL,
    status      ENUM('BORROWED', 'RETURNED', 'OVERDUE') NOT NULL DEFAULT 'BORROWED',
    PRIMARY KEY (loan_id),
    KEY idx_loan_member_status (member_id, status),
    KEY idx_loan_book (book_id),
    KEY idx_loan_due_status (due_date, status),
    CONSTRAINT fk_loan_member
        FOREIGN KEY (member_id) REFERENCES member(member_id),
    CONSTRAINT fk_loan_book
        FOREIGN KEY (book_id) REFERENCES book(book_id),
    CONSTRAINT chk_loan_dates
        CHECK (due_date >= loan_date),
    CONSTRAINT chk_return_date
        CHECK (return_date IS NULL OR return_date >= loan_date)
) ENGINE = InnoDB;

CREATE TABLE reservation (
    reservation_id INT UNSIGNED NOT NULL AUTO_INCREMENT,
    member_id      INT UNSIGNED NOT NULL,
    book_id        INT UNSIGNED NOT NULL,
    reserve_date   DATE NOT NULL,
    expiry_date    DATE NOT NULL,
    status         ENUM('WAITING', 'FULFILLED', 'CANCELLED', 'EXPIRED')
                   NOT NULL DEFAULT 'WAITING',
    PRIMARY KEY (reservation_id),
    KEY idx_reservation_book_status (book_id, status),
    KEY idx_reservation_member (member_id),
    CONSTRAINT fk_reservation_member
        FOREIGN KEY (member_id) REFERENCES member(member_id),
    CONSTRAINT fk_reservation_book
        FOREIGN KEY (book_id) REFERENCES book(book_id),
    CONSTRAINT chk_reservation_dates
        CHECK (expiry_date >= reserve_date)
) ENGINE = InnoDB;

CREATE TABLE fine (
    fine_id    INT UNSIGNED NOT NULL AUTO_INCREMENT,
    loan_id    INT UNSIGNED NOT NULL,
    amount     DECIMAL(8,2) NOT NULL,
    reason     VARCHAR(200) NOT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    paid       BOOLEAN NOT NULL DEFAULT FALSE,
    PRIMARY KEY (fine_id),
    KEY idx_fine_loan (loan_id),
    KEY idx_fine_paid (paid),
    CONSTRAINT fk_fine_loan
        FOREIGN KEY (loan_id) REFERENCES loan(loan_id),
    CONSTRAINT chk_fine_amount CHECK (amount >= 0)
) ENGINE = InnoDB;

-- -------------------------------------------------------------
-- 2. Business logic: update available copies and process returns
-- -------------------------------------------------------------

DELIMITER //

CREATE TRIGGER trg_loan_after_insert
AFTER INSERT ON loan
FOR EACH ROW
BEGIN
    IF NEW.status = 'BORROWED' THEN
        UPDATE book
           SET available_copies = available_copies - 1
         WHERE book_id = NEW.book_id;
    END IF;
END//

CREATE TRIGGER trg_loan_after_update
AFTER UPDATE ON loan
FOR EACH ROW
BEGIN
    IF OLD.status = 'BORROWED' AND NEW.status = 'RETURNED' THEN
        UPDATE book
           SET available_copies = available_copies + 1
         WHERE book_id = NEW.book_id;
    END IF;
END//

CREATE PROCEDURE return_book(IN p_loan_id INT UNSIGNED)
BEGIN
    DECLARE v_book_id INT UNSIGNED;
    DECLARE v_due_date DATE;
    DECLARE v_return_date DATE;
    DECLARE v_late_days INT;
    DECLARE v_fine_amount DECIMAL(8,2);

    SELECT book_id, due_date
      INTO v_book_id, v_due_date
      FROM loan
     WHERE loan_id = p_loan_id;

    SET v_return_date = CURDATE();

    UPDATE loan
       SET return_date = v_return_date,
           status = 'RETURNED'
     WHERE loan_id = p_loan_id;

    SET v_late_days = DATEDIFF(v_return_date, v_due_date);

    IF v_late_days > 0 THEN
        SET v_fine_amount = v_late_days * 0.50;

        INSERT INTO fine(loan_id, amount, reason)
        VALUES (p_loan_id, v_fine_amount, 'Late return fee');
    END IF;
END//

DELIMITER ;

-- -------------------------------------------------------------
-- 3. Sample data
-- -------------------------------------------------------------

INSERT INTO category(category_name, description) VALUES
('Computer Science', 'Programming, databases, algorithms and computing systems'),
('Literature', 'Fiction, poetry and literary criticism'),
('History', 'World history, regional history and historical biography'),
('Economics', 'Microeconomics, macroeconomics and finance'),
('Natural Science', 'Physics, chemistry, biology and mathematics');

INSERT INTO publisher(publisher_name, contact_person, phone, email) VALUES
('Pearson Education', 'Alice Wang', '025-88001001', 'service@pearson.example'),
('O''Reilly Media', 'David Chen', '025-88001002', 'support@oreilly.example'),
('Cambridge University Press', 'Emma Liu', '025-88001003', 'orders@cambridge.example'),
('People''s Literature Publishing House', 'Zhang Wei', '025-88001004', 'info@plph.example'),
('MIT Press', 'Sophie Li', '025-88001005', 'sales@mitpress.example');

INSERT INTO member(member_no, full_name, email, phone, address, join_date, status) VALUES
('M2026001', 'Lin Hao', 'lin.hao@example.com', '13800000001', 'Nanjing, Jiangsu', '2026-01-10', 'ACTIVE'),
('M2026002', 'Chen Yu', 'chen.yu@example.com', '13800000002', 'Nanjing, Jiangsu', '2026-02-15', 'ACTIVE'),
('M2026003', 'Wang Fang', 'wang.fang@example.com', '13800000003', 'Suzhou, Jiangsu', '2026-03-01', 'ACTIVE'),
('M2026004', 'Zhao Lei', 'zhao.lei@example.com', '13800000004', 'Wuxi, Jiangsu', '2026-04-20', 'SUSPENDED'),
('M2026005', 'Sun Li', 'sun.li@example.com', '13800000005', 'Shanghai', '2026-05-08', 'ACTIVE'),
('M2026006', 'Zhou Jie', 'zhou.jie@example.com', '13800000006', 'Hangzhou, Zhejiang', '2026-06-18', 'ACTIVE'),
('M2026007', 'Wu Min', 'wu.min@example.com', '13800000007', 'Nanjing, Jiangsu', '2026-07-22', 'ACTIVE'),
('M2026008', 'Zheng Tao', 'zheng.tao@example.com', '13800000008', 'Hefei, Anhui', '2026-08-30', 'INACTIVE');

INSERT INTO book(isbn, title, author, publisher_id, category_id, publication_year, total_copies, available_copies, shelf_location) VALUES
('9780134685991', 'Effective Java', 'Joshua Bloch', 1, 1, 2018, 5, 4, 'CS-A-01'),
('9781491950357', 'Designing Data-Intensive Applications', 'Martin Kleppmann', 2, 1, 2017, 4, 3, 'CS-B-12'),
('9780134093413', 'Database System Concepts', 'Abraham Silberschatz; Henry F. Korth; S. Sudarshan', 1, 1, 2020, 6, 5, 'CS-C-08'),
('9780262033848', 'Introduction to Algorithms', 'Thomas H. Cormen; Charles E. Leiserson; Ronald L. Rivest; Clifford Stein', 5, 1, 2022, 3, 3, 'CS-D-03'),
('9787020002207', 'Dream of the Red Chamber', 'Cao Xueqin', 4, 2, 2008, 8, 7, 'LIT-A-10'),
('9787020042487', 'The Ordinary World', 'Lu Yao', 4, 2, 2012, 5, 5, 'LIT-B-04'),
('9780521853385', 'A History of Western Philosophy', 'Bertrand Russell', 3, 3, 2004, 4, 4, 'HIS-A-02'),
('9780134685992', 'Principles of Economics', 'N. Gregory Mankiw', 1, 4, 2021, 4, 4, 'ECO-A-06'),
('9780521853386', 'The Selfish Gene', 'Richard Dawkins', 3, 5, 2016, 3, 3, 'SCI-A-11'),
('9781449373320', 'Learning SQL', 'Alan Beaulieu', 2, 1, 2020, 5, 4, 'CS-B-15'),
('9780135957554', 'Modern Database Management', 'Jeffrey A. Hoffer; Ramesh Venkataraman; Heikki Topi', 1, 1, 2021, 3, 3, 'CS-C-09'),
('9787020008735', 'The Old Man and the Sea', 'Ernest Hemingway', 4, 2, 2013, 6, 6, 'LIT-C-01');

-- Active and historical loans. Trigger maintains available_copies.
INSERT INTO loan(member_id, book_id, loan_date, due_date, return_date, status) VALUES
(1, 1, '2026-12-01', '2026-12-15', NULL, 'BORROWED'),
(2, 2, '2026-11-20', '2026-12-04', NULL, 'OVERDUE'),
(3, 3, '2026-11-10', '2026-11-24', '2026-11-22', 'RETURNED'),
(1, 5, '2026-10-05', '2026-10-19', '2026-10-18', 'RETURNED'),
(4, 10, '2026-10-12', '2026-10-26', '2026-10-25', 'RETURNED'),
(5, 8, '2026-11-01', '2026-11-15', '2026-11-14', 'RETURNED'),
(6, 2, '2026-09-15', '2026-09-29', '2026-09-28', 'RETURNED'),
(7, 11, '2026-11-25', '2026-12-09', NULL, 'OVERDUE'),
(2, 4, '2026-12-05', '2026-12-19', NULL, 'BORROWED'),
(3, 6, '2026-11-28', '2026-12-12', NULL, 'BORROWED');

INSERT INTO reservation(member_id, book_id, reserve_date, expiry_date, status) VALUES
(4, 1, '2026-12-10', '2026-12-20', 'WAITING'),
(5, 2, '2026-12-11', '2026-12-21', 'WAITING'),
(6, 3, '2026-11-20', '2026-11-30', 'EXPIRED'),
(7, 12, '2026-12-12', '2026-12-22', 'WAITING');

INSERT INTO fine(loan_id, amount, reason, paid) VALUES
(2, 5.50, 'Late return fee estimated for overdue sample loan', FALSE),
(8, 3.00, 'Late return fee estimated for overdue sample loan', FALSE);

-- -------------------------------------------------------------
-- 4. Typical business queries
-- -------------------------------------------------------------

-- Q1: Current borrowed and overdue loans with member and book details.
SELECT m.member_no,
       m.full_name,
       b.title,
       l.loan_date,
       l.due_date,
       l.return_date,
       l.status
  FROM loan l
  JOIN member m ON m.member_id = l.member_id
  JOIN book b   ON b.book_id = l.book_id
 WHERE l.status IN ('BORROWED', 'OVERDUE')
 ORDER BY l.due_date;

-- Q2: Loans that are overdue by date even if status has not yet been updated.
SELECT l.loan_id,
       m.full_name,
       b.title,
       l.due_date,
       DATEDIFF(CURDATE(), l.due_date) AS overdue_days
  FROM loan l
  JOIN member m ON m.member_id = l.member_id
  JOIN book b   ON b.book_id = l.book_id
 WHERE l.return_date IS NULL
   AND l.due_date < CURDATE()
 ORDER BY overdue_days DESC;

-- Q3: Circulation count by category.
SELECT c.category_name,
       COUNT(l.loan_id) AS total_loans,
       SUM(CASE WHEN l.status = 'RETURNED' THEN 1 ELSE 0 END) AS returned_loans,
       SUM(CASE WHEN l.status IN ('BORROWED', 'OVERDUE') THEN 1 ELSE 0 END) AS active_loans
  FROM category c
  LEFT JOIN book b ON b.category_id = c.category_id
  LEFT JOIN loan l ON l.book_id = b.book_id
 GROUP BY c.category_id, c.category_name
 ORDER BY total_loans DESC;

-- Q4: Most frequently borrowed books.
SELECT b.book_id,
       b.title,
       b.author,
       COUNT(l.loan_id) AS borrow_count
  FROM book b
  LEFT JOIN loan l ON l.book_id = b.book_id
 GROUP BY b.book_id, b.title, b.author
 ORDER BY borrow_count DESC, b.title
 LIMIT 5;

-- Q5: Borrowing history of a selected member.
SELECT m.member_no,
       m.full_name,
       b.title,
       l.loan_date,
       l.due_date,
       l.return_date,
       l.status
  FROM loan l
  JOIN member m ON m.member_id = l.member_id
  JOIN book b   ON b.book_id = l.book_id
 WHERE m.member_no = 'M2026002'
 ORDER BY l.loan_date DESC;

-- Q6: Search available books by title or author.
SELECT b.title,
       b.author,
       c.category_name,
       b.available_copies,
       b.shelf_location
  FROM book b
  JOIN category c ON c.category_id = b.category_id
 WHERE b.available_copies > 0
   AND (b.title LIKE '%database%' OR b.author LIKE '%database%')
 ORDER BY b.title;

-- Q7: Outstanding fines.
SELECT m.member_no,
       m.full_name,
       b.title,
       f.amount,
       f.reason,
       f.created_at
  FROM fine f
  JOIN loan l ON l.loan_id = f.loan_id
  JOIN member m ON m.member_id = l.member_id
  JOIN book b ON b.book_id = l.book_id
 WHERE f.paid = FALSE
 ORDER BY f.created_at;

-- Q8: Monthly circulation report.
SELECT DATE_FORMAT(l.loan_date, '%Y-%m') AS loan_month,
       COUNT(*) AS loans_issued
  FROM loan l
 GROUP BY DATE_FORMAT(l.loan_date, '%Y-%m')
 ORDER BY loan_month;

-- -------------------------------------------------------------
-- 5. Execution-plan examples for performance analysis
-- -------------------------------------------------------------

EXPLAIN
SELECT m.full_name, b.title, l.due_date
  FROM loan l
  JOIN member m ON m.member_id = l.member_id
  JOIN book b ON b.book_id = l.book_id
 WHERE l.status = 'OVERDUE'
   AND l.due_date < CURDATE();

EXPLAIN
SELECT b.title, COUNT(l.loan_id) AS borrow_count
  FROM book b
  LEFT JOIN loan l ON l.book_id = b.book_id
 GROUP BY b.book_id, b.title
 ORDER BY borrow_count DESC;

