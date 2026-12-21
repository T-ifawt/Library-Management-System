# Library Management System Based on MySQL

## Project Overview

This project presents the design and implementation of a relational **Library Management System** using **MySQL**. The system manages library members, books, publishers, categories, loans, reservations, and fines. It demonstrates core database concepts including:

- Entity-Relationship modeling
- Relational schema design and normalization
- Primary keys, foreign keys, unique constraints, and check constraints
- Triggers and stored procedures for business logic
- Index design and query optimization
- SQL reporting queries and execution-plan analysis

The project was completed as a course report for **Database Fundamentals & Systems** at **Nanjing University of Information Science & Technology**.

## Features

- Register and maintain library members
- Maintain book records, publishers, and categories
- Record borrowing and returning operations
- Automatically update available book copies using triggers
- Detect overdue loans
- Calculate late-return fines through a stored procedure
- Manage book reservations
- Generate reports on:
  - Active and overdue loans
  - Circulation by category
  - Most-borrowed books
  - Member borrowing history
  - Outstanding fines
  - Monthly circulation statistics

## Database Schema

The database is named `library_management` and contains the following main tables:

| Table | Primary Key | Important Foreign Keys | Purpose |
|---|---|---|---|
| `category` | `category_id` | — | Stores book categories and descriptions |
| `publisher` | `publisher_id` | — | Stores publisher contact information |
| `member` | `member_id` | — | Stores library members and membership status |
| `book` | `book_id` | `publisher_id`, `category_id` | Stores bibliographic data and copy counts |
| `loan` | `loan_id` | `member_id`, `book_id` | Stores borrowing, due-date, return-date, and status data |
| `reservation` | `reservation_id` | `member_id`, `book_id` | Stores book reservations and expiry dates |
| `fine` | `fine_id` | `loan_id` | Stores late-return fees and payment status |

## Technology Stack

- **Database:** MySQL 8.0 or later
- **Storage Engine:** InnoDB
- **Character Set:** `utf8mb4`
- **Collation:** `utf8mb4_0900_ai_ci`
- **Tools:** MySQL Workbench / MySQL command-line client

InnoDB is used because it supports transactions, foreign keys, row-level locking, and crash recovery.

## Project Files

| File | Description |
|---|---|
| `Library_Management_System_MySQL.sql` | Complete MySQL script: database creation, tables, indexes, sample data, triggers, stored procedure, and verification queries |
| `Final exam database fundamentals & system-Mariem aarab 202453080003 & Normatova Zuhrakhon 202453080005.doc` | Course report describing the design, implementation, and performance analysis |
| `README.md` | Project documentation |

## Getting Started

### Prerequisites

- MySQL 8.0 or later
- MySQL Workbench or MySQL command-line client
- A user account with permission to create and drop databases

### Installation

1. Open MySQL Workbench or a terminal connected to MySQL.
2. Run the SQL script:

```bash
mysql -u root -p < Library_Management_System_MySQL.sql
USE library_management;
SHOW TABLES;
Business Logic
Triggers
The script defines triggers to maintain data consistency:

trg_loan_after_insert
Decreases book.available_copies when a new loan with status BORROWED is inserted.

trg_loan_after_update
Restores book.available_copies when a loan status changes from BORROWED to RETURNED.

chk_member_join_date_insert and chk_member_join_date_update
Prevent a member's join_date from being set in the future.

Stored Procedure
return_book(p_loan_id)
Processes a book return, updates the loan status and return date, calculates late days, and inserts a fine record when the return is late.

Example:

sql
CALL return_book(1);
Example Queries
The SQL script includes typical business queries, including:

Current borrowed and overdue loans

Overdue loans by date

Circulation count by category

Most frequently borrowed books

Borrowing history of a selected member

Available book search by title or author

Outstanding fines

Monthly circulation report

Example query:

sql
SELECT m.member_no,
       m.full_name,
       b.title,
       l.loan_date,
       l.due_date,
       l.return_date,
       l.status
FROM loan l
JOIN member m ON m.member_id = l.member_id
JOIN book b ON b.book_id = l.book_id
WHERE l.status IN ('BORROWED', 'OVERDUE')
ORDER BY l.due_date;
Performance Analysis
The project includes index design and execution-plan analysis. Important indexes include:

idx_book_title

idx_book_author

idx_book_category

idx_book_publisher

idx_loan_member_status

idx_loan_book

idx_loan_due_status

idx_reservation_book_status

idx_reservation_member

idx_fine_loan

idx_fine_paid

The script also includes EXPLAIN examples for analyzing query execution plans.

Limitations and Future Work
Possible future improvements include:

Concurrency testing with multiple simultaneous users

More advanced analytics and reporting

A comprehensive backup and recovery strategy

Application-level validation and user interface

Additional security controls such as role-based access and auditing

Automated overdue-status updates

Reservation expiration processing

Authors
Mariem Aarab — Student ID: 202453080003

Normatova Zuhrakhon — Student ID: 202453080005

Major: Computer Science and Technology
School: Nanjing University of Information Science & Technology
Course: Database Fundamentals & Systems
Tutor: 谈玲 Ling Tan

Acknowledgement
This project was completed as part of the Database Fundamentals & Systems course. It applies relational database design, SQL programming, integrity constraints, triggers, stored procedures, indexing, and query optimization to a practical library management scenario.