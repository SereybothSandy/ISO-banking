-- ============================================================
-- ISO BANKING DATABASE PROJECT (Educational MySQL 8.0 project)
-- Note: This is an ISO 20022-inspired banking data model for
-- learning purposes. It is NOT a certified ISO 20022 implementation.
-- Run this entire script in MySQL Workbench.
-- ============================================================

DROP DATABASE IF EXISTS iso_banking;
CREATE DATABASE iso_banking CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
USE iso_banking;

-- 1. Currency reference data
CREATE TABLE currencies (
    currency_code CHAR(3) PRIMARY KEY,
    currency_name VARCHAR(60) NOT NULL,
    minor_unit TINYINT NOT NULL DEFAULT 2
);

-- 2. Bank branches
CREATE TABLE branches (
    branch_id INT AUTO_INCREMENT PRIMARY KEY,
    branch_code VARCHAR(12) NOT NULL UNIQUE,
    branch_name VARCHAR(100) NOT NULL,
    address_line VARCHAR(200) NOT NULL,
    city VARCHAR(80) NOT NULL,
    country_code CHAR(2) NOT NULL,
    phone VARCHAR(25)
);

-- 3. Employees
CREATE TABLE employees (
    employee_id INT AUTO_INCREMENT PRIMARY KEY,
    branch_id INT NOT NULL,
    first_name VARCHAR(60) NOT NULL,
    last_name VARCHAR(60) NOT NULL,
    job_title VARCHAR(80) NOT NULL,
    email VARCHAR(120) UNIQUE,
    hire_date DATE NOT NULL,
    CONSTRAINT fk_employee_branch FOREIGN KEY (branch_id)
        REFERENCES branches(branch_id)
);

-- 4. Customers
CREATE TABLE customers (
    customer_id INT AUTO_INCREMENT PRIMARY KEY,
    customer_number VARCHAR(20) NOT NULL UNIQUE,
    first_name VARCHAR(60) NOT NULL,
    last_name VARCHAR(60) NOT NULL,
    date_of_birth DATE,
    email VARCHAR(120) UNIQUE,
    phone VARCHAR(25),
    customer_status ENUM('ACTIVE','INACTIVE','BLOCKED') NOT NULL DEFAULT 'ACTIVE',
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- 5. Customer addresses
CREATE TABLE customer_addresses (
    address_id INT AUTO_INCREMENT PRIMARY KEY,
    customer_id INT NOT NULL,
    address_type ENUM('HOME','MAILING','WORK') NOT NULL DEFAULT 'HOME',
    address_line VARCHAR(200) NOT NULL,
    city VARCHAR(80) NOT NULL,
    postal_code VARCHAR(20),
    country_code CHAR(2) NOT NULL,
    is_primary BOOLEAN NOT NULL DEFAULT FALSE,
    FOREIGN KEY (customer_id) REFERENCES customers(customer_id)
        ON DELETE CASCADE
);

-- 6. Customer verification records (demo metadata only; no real documents)
CREATE TABLE customer_verifications (
    verification_id INT AUTO_INCREMENT PRIMARY KEY,
    customer_id INT NOT NULL,
    verification_type ENUM('IDENTITY','ADDRESS','BUSINESS') NOT NULL,
    verification_status ENUM('PENDING','VERIFIED','REJECTED') NOT NULL DEFAULT 'PENDING',
    verified_by INT NULL,
    verified_at DATETIME NULL,
    notes VARCHAR(255),
    FOREIGN KEY (customer_id) REFERENCES customers(customer_id),
    FOREIGN KEY (verified_by) REFERENCES employees(employee_id)
);

-- 7. Account types
CREATE TABLE account_types (
    account_type_id INT AUTO_INCREMENT PRIMARY KEY,
    type_name VARCHAR(50) NOT NULL UNIQUE,
    description VARCHAR(255),
    minimum_balance DECIMAL(18,2) NOT NULL DEFAULT 0.00,
    interest_rate DECIMAL(6,3) NOT NULL DEFAULT 0.000
);

-- 8. Customer accounts
CREATE TABLE accounts (
    account_id BIGINT AUTO_INCREMENT PRIMARY KEY,
    account_number VARCHAR(24) NOT NULL UNIQUE,
    account_type_id INT NOT NULL,
    branch_id INT NOT NULL,
    currency_code CHAR(3) NOT NULL,
    balance DECIMAL(18,2) NOT NULL DEFAULT 0.00,
    account_status ENUM('ACTIVE','DORMANT','FROZEN','CLOSED') NOT NULL DEFAULT 'ACTIVE',
    opened_on DATE NOT NULL,
    FOREIGN KEY (account_type_id) REFERENCES account_types(account_type_id),
    FOREIGN KEY (branch_id) REFERENCES branches(branch_id),
    FOREIGN KEY (currency_code) REFERENCES currencies(currency_code),
    CHECK (balance >= 0)
);

-- 9. Account holders (supports joint accounts)
CREATE TABLE account_holders (
    account_id BIGINT NOT NULL,
    customer_id INT NOT NULL,
    holder_role ENUM('PRIMARY','JOINT','AUTHORIZED') NOT NULL DEFAULT 'PRIMARY',
    added_on DATE NOT NULL,
    PRIMARY KEY (account_id, customer_id),
    FOREIGN KEY (account_id) REFERENCES accounts(account_id) ON DELETE CASCADE,
    FOREIGN KEY (customer_id) REFERENCES customers(customer_id)
);

-- 10. Card records
CREATE TABLE cards (
    card_id BIGINT AUTO_INCREMENT PRIMARY KEY,
    account_id BIGINT NOT NULL,
    card_token VARCHAR(40) NOT NULL UNIQUE,
    card_type ENUM('DEBIT','CREDIT') NOT NULL,
    last_four CHAR(4) NOT NULL,
    expiry_month TINYINT NOT NULL,
    expiry_year SMALLINT NOT NULL,
    card_status ENUM('ACTIVE','BLOCKED','EXPIRED') NOT NULL DEFAULT 'ACTIVE',
    issued_on DATE NOT NULL,
    FOREIGN KEY (account_id) REFERENCES accounts(account_id),
    CHECK (expiry_month BETWEEN 1 AND 12)
);

-- 11. Transaction types
CREATE TABLE transaction_types (
    transaction_type_id INT AUTO_INCREMENT PRIMARY KEY,
    type_code VARCHAR(20) NOT NULL UNIQUE,
    type_name VARCHAR(60) NOT NULL
);

-- 12. Transaction channels
CREATE TABLE transaction_channels (
    channel_id INT AUTO_INCREMENT PRIMARY KEY,
    channel_name VARCHAR(40) NOT NULL UNIQUE
);

-- 13. Bank transactions (ledger-style transaction records)
CREATE TABLE bank_transactions (
    transaction_id BIGINT AUTO_INCREMENT PRIMARY KEY,
    reference_number VARCHAR(36) NOT NULL UNIQUE,
    account_id BIGINT NOT NULL,
    transaction_type_id INT NOT NULL,
    channel_id INT NOT NULL,
    amount DECIMAL(18,2) NOT NULL,
    currency_code CHAR(3) NOT NULL,
    transaction_status ENUM('PENDING','COMPLETED','FAILED','REVERSED') NOT NULL DEFAULT 'PENDING',
    description VARCHAR(255),
    occurred_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (account_id) REFERENCES accounts(account_id),
    FOREIGN KEY (transaction_type_id) REFERENCES transaction_types(transaction_type_id),
    FOREIGN KEY (channel_id) REFERENCES transaction_channels(channel_id),
    FOREIGN KEY (currency_code) REFERENCES currencies(currency_code),
    CHECK (amount > 0),
    INDEX idx_transactions_account_date (account_id, occurred_at),
    INDEX idx_transactions_status (transaction_status)
);

-- 14. Beneficiaries / saved payees
CREATE TABLE beneficiaries (
    beneficiary_id INT AUTO_INCREMENT PRIMARY KEY,
    customer_id INT NOT NULL,
    beneficiary_name VARCHAR(120) NOT NULL,
    bank_name VARCHAR(120) NOT NULL,
    masked_account_reference VARCHAR(30) NOT NULL,
    country_code CHAR(2) NOT NULL,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (customer_id) REFERENCES customers(customer_id)
);

-- 15. Payment orders (ISO 20022-inspired payment message fields)
CREATE TABLE payment_orders (
    payment_id BIGINT AUTO_INCREMENT PRIMARY KEY,
    payment_reference VARCHAR(36) NOT NULL UNIQUE,
    debtor_account_id BIGINT NOT NULL,
    beneficiary_id INT NOT NULL,
    end_to_end_id VARCHAR(35) NOT NULL,
    instruction_id VARCHAR(35),
    amount DECIMAL(18,2) NOT NULL,
    currency_code CHAR(3) NOT NULL,
    requested_execution_date DATE NOT NULL,
    payment_status ENUM('RECEIVED','PENDING','ACCEPTED','REJECTED','SETTLED','CANCELLED') NOT NULL DEFAULT 'RECEIVED',
    remittance_information VARCHAR(140),
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (debtor_account_id) REFERENCES accounts(account_id),
    FOREIGN KEY (beneficiary_id) REFERENCES beneficiaries(beneficiary_id),
    FOREIGN KEY (currency_code) REFERENCES currencies(currency_code),
    CHECK (amount > 0),
    UNIQUE KEY uq_payment_end_to_end (end_to_end_id)
);

-- 16. Loans
CREATE TABLE loans (
    loan_id BIGINT AUTO_INCREMENT PRIMARY KEY,
    customer_id INT NOT NULL,
    linked_account_id BIGINT NOT NULL,
    principal_amount DECIMAL(18,2) NOT NULL,
    annual_interest_rate DECIMAL(6,3) NOT NULL,
    term_months SMALLINT NOT NULL,
    start_date DATE NOT NULL,
    loan_status ENUM('PENDING','ACTIVE','PAID','DEFAULTED') NOT NULL DEFAULT 'PENDING',
    FOREIGN KEY (customer_id) REFERENCES customers(customer_id),
    FOREIGN KEY (linked_account_id) REFERENCES accounts(account_id),
    CHECK (principal_amount > 0),
    CHECK (term_months > 0)
);

-- 17. Loan repayments
CREATE TABLE loan_repayments (
    repayment_id BIGINT AUTO_INCREMENT PRIMARY KEY,
    loan_id BIGINT NOT NULL,
    payment_date DATE NOT NULL,
    amount DECIMAL(18,2) NOT NULL,
    payment_reference VARCHAR(36) NOT NULL UNIQUE,
    repayment_status ENUM('SCHEDULED','PAID','LATE','FAILED') NOT NULL DEFAULT 'SCHEDULED',
    FOREIGN KEY (loan_id) REFERENCES loans(loan_id) ON DELETE CASCADE,
    CHECK (amount > 0)
);

-- 18. Standing orders / recurring transfers
CREATE TABLE standing_orders (
    standing_order_id BIGINT AUTO_INCREMENT PRIMARY KEY,
    source_account_id BIGINT NOT NULL,
    beneficiary_id INT NOT NULL,
    amount DECIMAL(18,2) NOT NULL,
    currency_code CHAR(3) NOT NULL,
    frequency ENUM('WEEKLY','MONTHLY','QUARTERLY') NOT NULL,
    start_date DATE NOT NULL,
    end_date DATE NULL,
    order_status ENUM('ACTIVE','PAUSED','CANCELLED') NOT NULL DEFAULT 'ACTIVE',
    FOREIGN KEY (source_account_id) REFERENCES accounts(account_id),
    FOREIGN KEY (beneficiary_id) REFERENCES beneficiaries(beneficiary_id),
    FOREIGN KEY (currency_code) REFERENCES currencies(currency_code),
    CHECK (amount > 0)
);

-- 19. Audit log
CREATE TABLE audit_logs (
    audit_id BIGINT AUTO_INCREMENT PRIMARY KEY,
    employee_id INT NULL,
    customer_id INT NULL,
    action_type VARCHAR(60) NOT NULL,
    entity_name VARCHAR(60) NOT NULL,
    entity_id VARCHAR(40) NOT NULL,
    action_timestamp TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    details VARCHAR(255),
    FOREIGN KEY (employee_id) REFERENCES employees(employee_id),
    FOREIGN KEY (customer_id) REFERENCES customers(customer_id)
);

-- 20. Digital banking access profiles (store password hashes only in real systems)
CREATE TABLE digital_profiles (
    profile_id BIGINT AUTO_INCREMENT PRIMARY KEY,
    customer_id INT NOT NULL UNIQUE,
    username VARCHAR(60) NOT NULL UNIQUE,
    password_hash VARCHAR(255) NOT NULL,
    mfa_enabled BOOLEAN NOT NULL DEFAULT TRUE,
    profile_status ENUM('ACTIVE','LOCKED','DISABLED') NOT NULL DEFAULT 'ACTIVE',
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (customer_id) REFERENCES customers(customer_id)
);

-- ============================================================
-- SAMPLE DATA
-- ============================================================

INSERT INTO currencies VALUES
('SGD','Singapore Dollar',2), ('USD','US Dollar',2), ('EUR','Euro',2);

INSERT INTO branches (branch_code,branch_name,address_line,city,country_code,phone) VALUES
('SG001','Central Branch','10 Market Street','Singapore','SG','6000-1000'),
('SG002','North Branch','25 North Avenue','Singapore','SG','6000-2000');

INSERT INTO employees (branch_id,first_name,last_name,job_title,email,hire_date) VALUES
(1,'Aisha','Tan','Branch Manager','aisha.tan@example.test','2022-03-01'),
(2,'Daniel','Lim','Customer Officer','daniel.lim@example.test','2023-06-15');

INSERT INTO customers (customer_number,first_name,last_name,date_of_birth,email,phone) VALUES
('CUST1001','Jamie','Lee','2000-04-12','jamie.lee@example.test','9000-1001'),
('CUST1002','Morgan','Chen','1995-09-23','morgan.chen@example.test','9000-1002'),
('CUST1003','Taylor','Wong','1988-01-08','taylor.wong@example.test','9000-1003');

INSERT INTO customer_addresses
(customer_id,address_type,address_line,city,postal_code,country_code,is_primary) VALUES
(1,'HOME','12 Example Road','Singapore','123456','SG',TRUE),
(2,'HOME','88 Sample Avenue','Singapore','234567','SG',TRUE),
(3,'MAILING','5 Demo Street','Singapore','345678','SG',TRUE);

INSERT INTO customer_verifications
(customer_id,verification_type,verification_status,verified_by,verified_at,notes) VALUES
(1,'IDENTITY','VERIFIED',1,NOW(),'Demo verification record'),
(2,'IDENTITY','PENDING',NULL,NULL,'Awaiting review'),
(3,'ADDRESS','VERIFIED',2,NOW(),'Demo address check');

INSERT INTO account_types (type_name,description,minimum_balance,interest_rate) VALUES
('SAVINGS','Personal savings account',0.00,1.250),
('CURRENT','Everyday transaction account',0.00,0.000),
('FIXED_DEPOSIT','Fixed-term deposit account',1000.00,2.100);

INSERT INTO accounts
(account_number,account_type_id,branch_id,currency_code,balance,account_status,opened_on) VALUES
('SG1000000001',1,1,'SGD',5200.00,'ACTIVE','2024-01-10'),
('SG1000000002',2,1,'SGD',1800.00,'ACTIVE','2024-02-12'),
('SG1000000003',1,2,'SGD',7500.00,'ACTIVE','2024-03-05'),
('US2000000001',2,2,'USD',900.00,'ACTIVE','2024-04-20');

INSERT INTO account_holders (account_id,customer_id,holder_role,added_on) VALUES
(1,1,'PRIMARY','2024-01-10'),
(2,1,'PRIMARY','2024-02-12'),
(3,2,'PRIMARY','2024-03-05'),
(4,3,'PRIMARY','2024-04-20'),
(1,2,'JOINT','2024-05-01');

INSERT INTO cards
(account_id,card_token,card_type,last_four,expiry_month,expiry_year,card_status,issued_on) VALUES
(1,'TOKEN-DEMO-0001','DEBIT','1234',12,2028,'ACTIVE','2024-01-15'),
(2,'TOKEN-DEMO-0002','DEBIT','5678',8,2027,'ACTIVE','2024-02-15'),
(3,'TOKEN-DEMO-0003','CREDIT','9012',5,2029,'ACTIVE','2024-03-10');

INSERT INTO transaction_types (type_code,type_name) VALUES
('DEP','Deposit'),('WDL','Withdrawal'),('TRF','Transfer'),('FEE','Service Fee');

INSERT INTO transaction_channels (channel_name) VALUES
('ATM'),('MOBILE_APP'),('BRANCH'),('ONLINE_BANKING');

INSERT INTO bank_transactions
(reference_number,account_id,transaction_type_id,channel_id,amount,currency_code,transaction_status,description,occurred_at) VALUES
('TXN-DEMO-001',1,1,3,1000.00,'SGD','COMPLETED','Cash deposit','2026-01-05 10:00:00'),
('TXN-DEMO-002',1,2,2,150.00,'SGD','COMPLETED','Utility bill','2026-01-07 11:30:00'),
('TXN-DEMO-003',2,1,4,500.00,'SGD','COMPLETED','Salary credit','2026-01-08 09:00:00'),
('TXN-DEMO-004',3,3,2,250.00,'SGD','PENDING','Transfer to payee','2026-01-09 14:15:00'),
('TXN-DEMO-005',4,2,1,50.00,'USD','FAILED','Demo ATM withdrawal','2026-01-10 16:45:00');

INSERT INTO beneficiaries
(customer_id,beneficiary_name,bank_name,masked_account_reference,country_code) VALUES
(1,'Alex Example','Example Bank','****7788','SG'),
(2,'Sam Sample','Sample Bank','****1122','SG'),
(3,'Casey Demo','Demo Bank','****9900','US');

INSERT INTO payment_orders
(payment_reference,debtor_account_id,beneficiary_id,end_to_end_id,instruction_id,amount,currency_code,requested_execution_date,payment_status,remittance_information) VALUES
('PAY-DEMO-001',1,1,'E2E-DEMO-001','INST-DEMO-001',125.00,'SGD','2026-01-12','ACCEPTED','Shared expenses'),
('PAY-DEMO-002',3,2,'E2E-DEMO-002','INST-DEMO-002',300.00,'SGD','2026-01-13','PENDING','Invoice 1002');

INSERT INTO loans
(customer_id,linked_account_id,principal_amount,annual_interest_rate,term_months,start_date,loan_status) VALUES
(2,3,12000.00,4.500,36,'2025-06-01','ACTIVE'),
(3,4,5000.00,5.200,24,'2025-08-01','ACTIVE');

INSERT INTO loan_repayments
(loan_id,payment_date,amount,payment_reference,repayment_status) VALUES
(1,'2026-01-01',360.00,'LR-DEMO-001','PAID'),
(1,'2026-02-01',360.00,'LR-DEMO-002','SCHEDULED'),
(2,'2026-01-15',220.00,'LR-DEMO-003','SCHEDULED');

INSERT INTO standing_orders
(source_account_id,beneficiary_id,amount,currency_code,frequency,start_date,end_date,order_status) VALUES
(1,1,75.00,'SGD','MONTHLY','2026-01-01',NULL,'ACTIVE'),
(3,2,40.00,'SGD','WEEKLY','2026-01-01','2026-12-31','ACTIVE');

INSERT INTO audit_logs
(employee_id,customer_id,action_type,entity_name,entity_id,details) VALUES
(1,1,'ACCOUNT_OPENED','accounts','1','Demo account opened'),
(2,2,'KYC_REVIEWED','customer_verifications','2','Demo review action');

INSERT INTO digital_profiles
(customer_id,username,password_hash,mfa_enabled,profile_status) VALUES
(1,'jamie_demo','$2y$demo_hash_not_a_real_password',TRUE,'ACTIVE'),
(2,'morgan_demo','$2y$demo_hash_not_a_real_password',TRUE,'ACTIVE'),
(3,'taylor_demo','$2y$demo_hash_not_a_real_password',TRUE,'ACTIVE');

-- ============================================================
-- USEFUL PROJECT QUERIES
-- Run each SELECT separately to view its result.
-- ============================================================

-- Q1. List all customers
SELECT customer_id, customer_number, first_name, last_name, email, customer_status
FROM customers;

-- Q2. Show each account with its owner, type, branch and currency
SELECT a.account_number, CONCAT(c.first_name,' ',c.last_name) AS account_holder,
       at.type_name, b.branch_name, a.currency_code, a.balance, a.account_status
FROM accounts a
JOIN account_holders ah ON ah.account_id = a.account_id
JOIN customers c ON c.customer_id = ah.customer_id
JOIN account_types at ON at.account_type_id = a.account_type_id
JOIN branches b ON b.branch_id = a.branch_id
ORDER BY a.account_number, ah.holder_role;

-- Q3. Find all accounts belonging to one customer (change customer number)
SELECT c.customer_number, a.account_number, a.balance, a.currency_code
FROM customers c
JOIN account_holders ah ON ah.customer_id = c.customer_id
JOIN accounts a ON a.account_id = ah.account_id
WHERE c.customer_number = 'CUST1001';

-- Q4. Total balance by currency
SELECT currency_code, SUM(balance) AS total_balance
FROM accounts
GROUP BY currency_code;

-- Q5. Completed transactions with customer and account details
SELECT bt.reference_number, a.account_number,
       CONCAT(c.first_name,' ',c.last_name) AS customer_name,
       tt.type_name, bt.amount, bt.currency_code, bt.occurred_at
FROM bank_transactions bt
JOIN accounts a ON a.account_id = bt.account_id
JOIN account_holders ah ON ah.account_id = a.account_id AND ah.holder_role = 'PRIMARY'
JOIN customers c ON c.customer_id = ah.customer_id
JOIN transaction_types tt ON tt.transaction_type_id = bt.transaction_type_id
WHERE bt.transaction_status = 'COMPLETED'
ORDER BY bt.occurred_at DESC;

-- Q6. Transactions for a selected account
SELECT *
FROM bank_transactions
WHERE account_id = 1
ORDER BY occurred_at DESC;

-- Q7. Count transactions by status
SELECT transaction_status, COUNT(*) AS transaction_count
FROM bank_transactions
GROUP BY transaction_status;

-- Q8. Customers with more than one account
SELECT c.customer_id, c.first_name, c.last_name, COUNT(*) AS number_of_accounts
FROM customers c
JOIN account_holders ah ON ah.customer_id = c.customer_id
GROUP BY c.customer_id, c.first_name, c.last_name
HAVING COUNT(*) > 1;

-- Q9. List pending payment orders
SELECT payment_reference, end_to_end_id, amount, currency_code,
       requested_execution_date, payment_status
FROM payment_orders
WHERE payment_status IN ('RECEIVED','PENDING')
ORDER BY requested_execution_date;

-- Q10. Payment orders with beneficiary details
SELECT p.payment_reference, p.end_to_end_id, p.amount, p.currency_code,
       b.beneficiary_name, b.bank_name, b.masked_account_reference, p.payment_status
FROM payment_orders p
JOIN beneficiaries b ON b.beneficiary_id = p.beneficiary_id;

-- Q11. Active loans with customer names
SELECT l.loan_id, CONCAT(c.first_name,' ',c.last_name) AS customer_name,
       l.principal_amount, l.annual_interest_rate, l.term_months, l.loan_status
FROM loans l
JOIN customers c ON c.customer_id = l.customer_id
WHERE l.loan_status = 'ACTIVE';

-- Q12. Repayment history for each loan
SELECT l.loan_id, c.first_name, c.last_name, r.payment_date,
       r.amount, r.repayment_status, r.payment_reference
FROM loan_repayments r
JOIN loans l ON l.loan_id = r.loan_id
JOIN customers c ON c.customer_id = l.customer_id
ORDER BY l.loan_id, r.payment_date;

-- Q13. List active cards (show only masked card details)
SELECT card_id, account_id, card_type, CONCAT('**** **** **** ',last_four) AS masked_card,
       expiry_month, expiry_year, card_status
FROM cards
WHERE card_status = 'ACTIVE';

-- Q14. Customers whose verification is still pending
SELECT c.customer_number, c.first_name, c.last_name,
       v.verification_type, v.verification_status
FROM customers c
JOIN customer_verifications v ON v.customer_id = c.customer_id
WHERE v.verification_status = 'PENDING';

-- Q15. Active standing orders
SELECT so.standing_order_id, a.account_number, b.beneficiary_name,
       so.amount, so.currency_code, so.frequency, so.start_date, so.order_status
FROM standing_orders so
JOIN accounts a ON a.account_id = so.source_account_id
JOIN beneficiaries b ON b.beneficiary_id = so.beneficiary_id
WHERE so.order_status = 'ACTIVE';

-- Q16. Branch employee list
SELECT b.branch_name, e.first_name, e.last_name, e.job_title, e.email
FROM employees e
JOIN branches b ON b.branch_id = e.branch_id
ORDER BY b.branch_name, e.last_name;

-- Q17. Monthly completed transaction totals (by currency)
SELECT DATE_FORMAT(occurred_at,'%Y-%m') AS transaction_month,
       currency_code, SUM(amount) AS total_amount, COUNT(*) AS transaction_count
FROM bank_transactions
WHERE transaction_status = 'COMPLETED'
GROUP BY DATE_FORMAT(occurred_at,'%Y-%m'), currency_code
ORDER BY transaction_month, currency_code;

-- Q18. Account balances below a chosen threshold
SELECT account_number, currency_code, balance
FROM accounts
WHERE balance < 2000.00
ORDER BY balance;

-- Q19. Audit trail
SELECT audit_timestamp, action_type, entity_name, entity_id, details
FROM (
    SELECT action_timestamp AS audit_timestamp, action_type, entity_name, entity_id, details
    FROM audit_logs
) AS audit_view
ORDER BY audit_timestamp DESC;

-- Q20. Simple banking dashboard summary
SELECT
    (SELECT COUNT(*) FROM customers WHERE customer_status='ACTIVE') AS active_customers,
    (SELECT COUNT(*) FROM accounts WHERE account_status='ACTIVE') AS active_accounts,
    (SELECT COUNT(*) FROM bank_transactions) AS total_transactions,
    (SELECT COUNT(*) FROM payment_orders WHERE payment_status IN ('RECEIVED','PENDING')) AS pending_payments,
    (SELECT COUNT(*) FROM loans WHERE loan_status='ACTIVE') AS active_loans;

-- ============================================================
-- OPTIONAL DEMONSTRATION: safely test a balance update in a
-- transaction, then ROLLBACK so the sample balance is unchanged.
-- This is a classroom illustration, not production banking logic.
-- ============================================================
START TRANSACTION;
UPDATE accounts SET balance = balance + 100.00 WHERE account_id = 1;
SELECT account_number, balance FROM accounts WHERE account_id = 1;
ROLLBACK;

-- End of ISO Banking project database script.
