-- Telemedicine platform: logical schema (MySQL 8), normalized to 3NF
-- 61 tables: the original 50 plus the 11 new entities (Health_Device ... Consent_Record).
-- 3NF fix applied: Vital_Signs.Blood_Pressure split into Systolic_BP / Diastolic_BP (1NF atomicity).
-- Consultation_Type (entity 57) is created just before Appointment so the FK works; all other
-- new tables are in section 9 at the end. Nothing was run against a live MySQL server.
CREATE DATABASE IF NOT EXISTS telemedicine;
USE telemedicine;

-- ========== 1. USERS & ACCESS CONTROL ==========
CREATE TABLE Role (
  Role_ID INT AUTO_INCREMENT PRIMARY KEY,
  Role_Name VARCHAR(50) NOT NULL UNIQUE
);

CREATE TABLE Permission (
  Permission_ID INT AUTO_INCREMENT PRIMARY KEY,
  Action_Name VARCHAR(100) NOT NULL UNIQUE
);

CREATE TABLE Role_Permission (
  Role_ID INT NOT NULL,
  Permission_ID INT NOT NULL,
  Assigned_At DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (Role_ID, Permission_ID),
  FOREIGN KEY (Role_ID) REFERENCES Role(Role_ID) ON DELETE CASCADE,
  FOREIGN KEY (Permission_ID) REFERENCES Permission(Permission_ID) ON DELETE CASCADE
);

CREATE TABLE `User` (
  User_ID INT AUTO_INCREMENT PRIMARY KEY,
  `Name` VARCHAR(100) NOT NULL,
  Email VARCHAR(150) NOT NULL UNIQUE,
  Password_Hash VARCHAR(255) NOT NULL,
  Phone VARCHAR(20),
  `Status` VARCHAR(20) NOT NULL DEFAULT 'Active',
  Role_ID INT NOT NULL,                          -- Has_Role (N:1)
  FOREIGN KEY (Role_ID) REFERENCES Role(Role_ID)
);

-- ISA: one table per subclass, PK = FK to User
CREATE TABLE Patient (
  User_ID INT PRIMARY KEY,
  DOB DATE NOT NULL,
  Gender VARCHAR(10),
  Blood_Type VARCHAR(3),
  National_ID VARCHAR(20) UNIQUE,
  FOREIGN KEY (User_ID) REFERENCES `User`(User_ID) ON DELETE CASCADE
);

CREATE TABLE Doctor (
  User_ID INT PRIMARY KEY,
  License_No VARCHAR(50) NOT NULL UNIQUE,
  Experience_Years INT,
  Consultation_Fee DECIMAL(10,2),
  Bio TEXT,
  FOREIGN KEY (User_ID) REFERENCES `User`(User_ID) ON DELETE CASCADE
);

CREATE TABLE Admin (
  User_ID INT PRIMARY KEY,
  Admin_Level INT,
  Department VARCHAR(100),
  FOREIGN KEY (User_ID) REFERENCES `User`(User_ID) ON DELETE CASCADE
);

CREATE TABLE Audit_Log (
  Log_ID INT AUTO_INCREMENT PRIMARY KEY,
  `Action` VARCHAR(100) NOT NULL,
  Target_Record VARCHAR(100),
  `Timestamp` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  User_ID INT NOT NULL,                          -- Generates
  FOREIGN KEY (User_ID) REFERENCES `User`(User_ID)
);

CREATE TABLE Notification (
  Notification_ID INT AUTO_INCREMENT PRIMARY KEY,
  `Type` VARCHAR(50),
  `Text` TEXT NOT NULL,
  Read_Status BOOLEAN NOT NULL DEFAULT FALSE,
  Created_At DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  User_ID INT NOT NULL,                          -- Receives
  FOREIGN KEY (User_ID) REFERENCES `User`(User_ID) ON DELETE CASCADE
);

-- ========== 2. DOCTORS & CLINICS ==========
CREATE TABLE Specialty (
  Specialty_ID INT AUTO_INCREMENT PRIMARY KEY,
  Specialty_Name VARCHAR(100) NOT NULL UNIQUE
);

CREATE TABLE Doctor_Specialty (
  Doctor_ID INT NOT NULL,
  Specialty_ID INT NOT NULL,
  Is_Primary BOOLEAN NOT NULL DEFAULT FALSE,
  PRIMARY KEY (Doctor_ID, Specialty_ID),
  FOREIGN KEY (Doctor_ID) REFERENCES Doctor(User_ID) ON DELETE CASCADE,
  FOREIGN KEY (Specialty_ID) REFERENCES Specialty(Specialty_ID)
);

CREATE TABLE Doctor_Qualification (              -- weak entity of Doctor
  Doctor_ID INT NOT NULL,
  Degree VARCHAR(100) NOT NULL,
  Institution VARCHAR(150) NOT NULL,
  Grad_Year YEAR,
  PRIMARY KEY (Doctor_ID, Degree, Institution),
  FOREIGN KEY (Doctor_ID) REFERENCES Doctor(User_ID) ON DELETE CASCADE
);

CREATE TABLE Clinic (
  Clinic_ID INT AUTO_INCREMENT PRIMARY KEY,
  Clinic_Name VARCHAR(150) NOT NULL,
  Address VARCHAR(255),
  Phone VARCHAR(20)
);

CREATE TABLE Doctor_Clinic (
  Doctor_ID INT NOT NULL,
  Clinic_ID INT NOT NULL,
  Start_Date DATE,
  Clinic_Role VARCHAR(100),
  PRIMARY KEY (Doctor_ID, Clinic_ID),
  FOREIGN KEY (Doctor_ID) REFERENCES Doctor(User_ID) ON DELETE CASCADE,
  FOREIGN KEY (Clinic_ID) REFERENCES Clinic(Clinic_ID) ON DELETE CASCADE
);

-- ========== 3. SCHEDULING ==========
CREATE TABLE Doctor_Schedule (
  Schedule_ID INT AUTO_INCREMENT PRIMARY KEY,
  Day_Of_Week VARCHAR(10) NOT NULL,
  Start_Time TIME NOT NULL,
  End_Time TIME NOT NULL,
  Slot_Length INT NOT NULL,                      -- minutes
  Doctor_ID INT NOT NULL,                        -- Defines
  FOREIGN KEY (Doctor_ID) REFERENCES Doctor(User_ID) ON DELETE CASCADE
);

CREATE TABLE Schedule_Exception (
  Exception_ID INT AUTO_INCREMENT PRIMARY KEY,
  Exception_Date DATE NOT NULL,
  Start_Time TIME,
  End_Time TIME,
  Reason VARCHAR(255),
  Doctor_ID INT NOT NULL,                        -- Overrides
  FOREIGN KEY (Doctor_ID) REFERENCES Doctor(User_ID) ON DELETE CASCADE
);

-- entity 57, created here so Appointment can reference it
CREATE TABLE Consultation_Type (
  Type_ID INT AUTO_INCREMENT PRIMARY KEY,
  Type_Name VARCHAR(50) NOT NULL UNIQUE,
  Duration_Minutes INT,
  Base_Fee DECIMAL(10,2),
  Description VARCHAR(255)
);

CREATE TABLE Appointment (
  Appointment_ID INT AUTO_INCREMENT PRIMARY KEY,
  Appt_DateTime DATETIME NOT NULL,
  `Status` VARCHAR(20) NOT NULL DEFAULT 'Scheduled',
  Fee DECIMAL(10,2),
  Patient_ID INT NOT NULL,                       -- Books
  Doctor_ID INT NOT NULL,                        -- Conducts
  Type_ID INT NOT NULL,                          -- Classifies (replaces Appt_Type)
  Follow_Up_Of_ID INT NULL,                      -- Follow_Up_Of (recursive)
  Triage_ID INT NULL UNIQUE,                     -- Leads_To (1:1)
  FOREIGN KEY (Patient_ID) REFERENCES Patient(User_ID),
  FOREIGN KEY (Doctor_ID) REFERENCES Doctor(User_ID),
  FOREIGN KEY (Type_ID) REFERENCES Consultation_Type(Type_ID),
  FOREIGN KEY (Follow_Up_Of_ID) REFERENCES Appointment(Appointment_ID)
  -- Triage_ID FK is added at the end of the file (Triage_Session is created later)
);

CREATE TABLE Appointment_Status_Log (            -- weak entity of Appointment
  Appointment_ID INT NOT NULL,
  Changed_At DATETIME NOT NULL,
  Old_Status VARCHAR(20),
  New_Status VARCHAR(20) NOT NULL,
  PRIMARY KEY (Appointment_ID, Changed_At),
  FOREIGN KEY (Appointment_ID) REFERENCES Appointment(Appointment_ID) ON DELETE CASCADE
);

CREATE TABLE Waiting_List (
  Patient_ID INT NOT NULL,
  Doctor_ID INT NOT NULL,
  Requested_Date DATE NOT NULL,
  Priority INT,
  PRIMARY KEY (Patient_ID, Doctor_ID, Requested_Date),
  FOREIGN KEY (Patient_ID) REFERENCES Patient(User_ID) ON DELETE CASCADE,
  FOREIGN KEY (Doctor_ID) REFERENCES Doctor(User_ID) ON DELETE CASCADE
);

-- ========== 4. TRIAGE ==========
CREATE TABLE Symptom (
  Symptom_ID INT AUTO_INCREMENT PRIMARY KEY,
  Symptom_Name VARCHAR(100) NOT NULL UNIQUE
);

CREATE TABLE Triage_Session (
  Triage_ID INT AUTO_INCREMENT PRIMARY KEY,
  Session_Date DATETIME NOT NULL,
  Urgency_Level VARCHAR(20),
  Result VARCHAR(255),
  Patient_ID INT NOT NULL,                       -- Starts
  FOREIGN KEY (Patient_ID) REFERENCES Patient(User_ID)
);

CREATE TABLE Triage_Symptom_Entry (
  Triage_ID INT NOT NULL,
  Symptom_ID INT NOT NULL,
  Severity VARCHAR(20),
  Duration VARCHAR(50),
  PRIMARY KEY (Triage_ID, Symptom_ID),
  FOREIGN KEY (Triage_ID) REFERENCES Triage_Session(Triage_ID) ON DELETE CASCADE,
  FOREIGN KEY (Symptom_ID) REFERENCES Symptom(Symptom_ID)
);

CREATE TABLE Symptom_Specialty_Map (
  Symptom_ID INT NOT NULL,
  Specialty_ID INT NOT NULL,
  Match_Weight DECIMAL(5,2),
  PRIMARY KEY (Symptom_ID, Specialty_ID),
  FOREIGN KEY (Symptom_ID) REFERENCES Symptom(Symptom_ID) ON DELETE CASCADE,
  FOREIGN KEY (Specialty_ID) REFERENCES Specialty(Specialty_ID) ON DELETE CASCADE
);

-- ========== 5. CONSULTATIONS & EHR ==========
CREATE TABLE Video_Session (
  Session_ID INT AUTO_INCREMENT PRIMARY KEY,
  Room_Link VARCHAR(255) NOT NULL,
  Start_Time DATETIME,
  End_Time DATETIME,
  Duration INT GENERATED ALWAYS AS (TIMESTAMPDIFF(MINUTE, Start_Time, End_Time)) VIRTUAL,  -- derived
  Connection_Quality VARCHAR(20),
  Appointment_ID INT NOT NULL UNIQUE,            -- Has_Video (1:1)
  FOREIGN KEY (Appointment_ID) REFERENCES Appointment(Appointment_ID) ON DELETE CASCADE
);

CREATE TABLE Consultation_Record (
  Record_ID INT AUTO_INCREMENT PRIMARY KEY,
  Complaint TEXT,
  Examination TEXT,
  Advice TEXT,
  Outcome VARCHAR(255),
  Appointment_ID INT NOT NULL UNIQUE,            -- Produces (1:1)
  FOREIGN KEY (Appointment_ID) REFERENCES Appointment(Appointment_ID)
);

CREATE TABLE Diagnosis (
  ICD10_Code VARCHAR(10) PRIMARY KEY,
  Disease_Name VARCHAR(200) NOT NULL
);

CREATE TABLE Consultation_Diagnosis (
  Record_ID INT NOT NULL,
  ICD10_Code VARCHAR(10) NOT NULL,
  Is_Primary BOOLEAN NOT NULL DEFAULT FALSE,
  Diag_Notes TEXT,
  PRIMARY KEY (Record_ID, ICD10_Code),
  FOREIGN KEY (Record_ID) REFERENCES Consultation_Record(Record_ID) ON DELETE CASCADE,
  FOREIGN KEY (ICD10_Code) REFERENCES Diagnosis(ICD10_Code)
);

CREATE TABLE Medical_History (
  History_ID INT AUTO_INCREMENT PRIMARY KEY,
  `Condition` VARCHAR(200) NOT NULL,
  Since_When DATE,
  Notes TEXT,
  Patient_ID INT NOT NULL,                       -- Has_History
  FOREIGN KEY (Patient_ID) REFERENCES Patient(User_ID) ON DELETE CASCADE
);

CREATE TABLE Allergy (
  Allergy_ID INT AUTO_INCREMENT PRIMARY KEY,
  Allergen VARCHAR(100) NOT NULL,
  Reaction VARCHAR(200),
  Severity VARCHAR(20),
  Patient_ID INT NOT NULL,                       -- Has_Allergy
  FOREIGN KEY (Patient_ID) REFERENCES Patient(User_ID) ON DELETE CASCADE
);

CREATE TABLE Vital_Signs (
  Vital_ID INT AUTO_INCREMENT PRIMARY KEY,
  Systolic_BP SMALLINT,                          -- 1NF fix: was Blood_Pressure VARCHAR(10) e.g. '120/80'
  Diastolic_BP SMALLINT,
  Heart_Rate INT,
  Temperature DECIMAL(4,1),
  Weight DECIMAL(5,2),
  Oxygen_Level DECIMAL(4,1),
  `Timestamp` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  Patient_ID INT NOT NULL,                       -- Records_Vitals
  FOREIGN KEY (Patient_ID) REFERENCES Patient(User_ID) ON DELETE CASCADE
);

CREATE TABLE Medical_Attachment (
  Attachment_ID INT AUTO_INCREMENT PRIMARY KEY,
  File_Type VARCHAR(30),
  File_URL VARCHAR(500) NOT NULL,
  Uploaded_At DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  Patient_ID INT NOT NULL,                       -- Uploads
  Record_ID INT NULL,                            -- Attached_To (optional)
  FOREIGN KEY (Patient_ID) REFERENCES Patient(User_ID) ON DELETE CASCADE,
  FOREIGN KEY (Record_ID) REFERENCES Consultation_Record(Record_ID) ON DELETE SET NULL
);

CREATE TABLE Review_Rating (
  Review_ID INT AUTO_INCREMENT PRIMARY KEY,
  Rating TINYINT NOT NULL CHECK (Rating BETWEEN 1 AND 5),
  Comment TEXT,
  Review_Date DATE,
  Appointment_ID INT NOT NULL UNIQUE,            -- Rated_By (1:1)
  FOREIGN KEY (Appointment_ID) REFERENCES Appointment(Appointment_ID) ON DELETE CASCADE
);

-- ========== 6. PRESCRIPTIONS & LABS ==========
CREATE TABLE Pharmacy (
  Pharmacy_ID INT AUTO_INCREMENT PRIMARY KEY,
  `Name` VARCHAR(150) NOT NULL,
  Address VARCHAR(255),
  Contact VARCHAR(50)
);

CREATE TABLE Prescription (
  Prescription_ID INT AUTO_INCREMENT PRIMARY KEY,
  Issue_Date DATE NOT NULL,
  Validity DATE,
  QR_Code VARCHAR(255),
  Record_ID INT NOT NULL UNIQUE,                 -- Issues (1:1)
  Pharmacy_ID INT NULL,                          -- Fills (optional)
  FOREIGN KEY (Record_ID) REFERENCES Consultation_Record(Record_ID),
  FOREIGN KEY (Pharmacy_ID) REFERENCES Pharmacy(Pharmacy_ID) ON DELETE SET NULL
);

CREATE TABLE Medication (
  Medication_ID INT AUTO_INCREMENT PRIMARY KEY,
  `Name` VARCHAR(150) NOT NULL,
  Generic_Name VARCHAR(150),
  Form VARCHAR(50),
  Strength VARCHAR(50)
);

CREATE TABLE Prescription_Item (                 -- weak entity of Prescription
  Prescription_ID INT NOT NULL,
  Item_Seq INT NOT NULL,
  Dosage VARCHAR(50),
  Frequency VARCHAR(50),
  Duration VARCHAR(50),
  Medication_ID INT NOT NULL,                    -- Prescribes
  PRIMARY KEY (Prescription_ID, Item_Seq),
  FOREIGN KEY (Prescription_ID) REFERENCES Prescription(Prescription_ID) ON DELETE CASCADE,
  FOREIGN KEY (Medication_ID) REFERENCES Medication(Medication_ID)
);

CREATE TABLE Drug_Interaction (
  Interaction_ID INT AUTO_INCREMENT PRIMARY KEY,
  Severity VARCHAR(20),
  Warning_Desc TEXT,
  Medication_A_ID INT NOT NULL,                  -- Drug_A
  Medication_B_ID INT NOT NULL,                  -- Drug_B
  FOREIGN KEY (Medication_A_ID) REFERENCES Medication(Medication_ID),
  FOREIGN KEY (Medication_B_ID) REFERENCES Medication(Medication_ID)
);

CREATE TABLE Lab_Test (
  Lab_Test_ID INT AUTO_INCREMENT PRIMARY KEY,
  Test_Name VARCHAR(150) NOT NULL,
  Normal_Range VARCHAR(100)
);

CREATE TABLE Lab_Test_Order (
  Order_ID INT AUTO_INCREMENT PRIMARY KEY,
  Order_Date DATE NOT NULL,
  `Status` VARCHAR(20),
  Record_ID INT NOT NULL,                        -- Orders_Lab
  Lab_Test_ID INT NOT NULL,                      -- Tests_For
  FOREIGN KEY (Record_ID) REFERENCES Consultation_Record(Record_ID),
  FOREIGN KEY (Lab_Test_ID) REFERENCES Lab_Test(Lab_Test_ID)
);

CREATE TABLE Lab_Result (                        -- weak entity of Lab_Test_Order
  Order_ID INT NOT NULL,
  Result_Date DATE NOT NULL,
  `Value` VARCHAR(50),
  Unit VARCHAR(20),
  Abnormal_Flag BOOLEAN,
  PRIMARY KEY (Order_ID, Result_Date),
  FOREIGN KEY (Order_ID) REFERENCES Lab_Test_Order(Order_ID) ON DELETE CASCADE
);

-- ========== 7. MESSAGING ==========
CREATE TABLE Chat_Thread (
  Thread_ID INT AUTO_INCREMENT PRIMARY KEY,
  Creation_Date DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `Status` VARCHAR(20),
  Patient_ID INT NOT NULL,                       -- Initiates
  Doctor_ID INT NOT NULL,                        -- Participates
  FOREIGN KEY (Patient_ID) REFERENCES Patient(User_ID),
  FOREIGN KEY (Doctor_ID) REFERENCES Doctor(User_ID)
);

CREATE TABLE Message (
  Message_ID INT AUTO_INCREMENT PRIMARY KEY,
  Sender_ID INT NOT NULL,                        -- Sender (a User)
  `Text` TEXT,
  Attachment VARCHAR(500),
  Sent_Time DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  Read_Flag BOOLEAN NOT NULL DEFAULT FALSE,
  Thread_ID INT NOT NULL,                        -- Contains_Msg
  FOREIGN KEY (Sender_ID) REFERENCES `User`(User_ID),
  FOREIGN KEY (Thread_ID) REFERENCES Chat_Thread(Thread_ID) ON DELETE CASCADE
);

-- ========== 8. BILLING & INSURANCE ==========
CREATE TABLE Coupon (
  Coupon_Code VARCHAR(30) PRIMARY KEY,
  Discount_Value DECIMAL(10,2) NOT NULL,
  Expiry_Date DATE,
  Usage_Limit INT
);

CREATE TABLE Insurance_Provider (
  Provider_ID INT AUTO_INCREMENT PRIMARY KEY,
  Provider_Name VARCHAR(150) NOT NULL,
  Contact VARCHAR(100),
  Coverage_Rules TEXT
);

CREATE TABLE Insurance_Policy (
  Policy_ID INT AUTO_INCREMENT PRIMARY KEY,
  Policy_Number VARCHAR(50) NOT NULL UNIQUE,
  Coverage_Pct DECIMAL(5,2),
  Valid_From DATE,                               -- Validity_Dates flattened
  Valid_To DATE,
  Patient_ID INT NOT NULL,                       -- Holds_Policy
  Provider_ID INT NOT NULL,                      -- Issues_Policy
  FOREIGN KEY (Patient_ID) REFERENCES Patient(User_ID),
  FOREIGN KEY (Provider_ID) REFERENCES Insurance_Provider(Provider_ID)
);

CREATE TABLE Invoice (
  Invoice_ID INT AUTO_INCREMENT PRIMARY KEY,
  Invoice_Number VARCHAR(30) NOT NULL UNIQUE,
  Invoice_Date DATE NOT NULL,
  Totals DECIMAL(10,2) NOT NULL,
  Tax DECIMAL(10,2) DEFAULT 0,
  `Status` VARCHAR(20),
  Appointment_ID INT NOT NULL UNIQUE,            -- Billed_By (1:1)
  Coupon_Code VARCHAR(30) NULL,                  -- Discounts (optional)
  Policy_ID INT NULL,                            -- Covers (optional)
  FOREIGN KEY (Appointment_ID) REFERENCES Appointment(Appointment_ID),
  FOREIGN KEY (Coupon_Code) REFERENCES Coupon(Coupon_Code) ON DELETE SET NULL,
  FOREIGN KEY (Policy_ID) REFERENCES Insurance_Policy(Policy_ID) ON DELETE SET NULL
);

CREATE TABLE Invoice_Item (                      -- weak entity of Invoice
  Invoice_ID INT NOT NULL,
  Line_No INT NOT NULL,
  Description VARCHAR(255),
  Line_Amount DECIMAL(10,2) NOT NULL,
  PRIMARY KEY (Invoice_ID, Line_No),
  FOREIGN KEY (Invoice_ID) REFERENCES Invoice(Invoice_ID) ON DELETE CASCADE
);

CREATE TABLE Payment_Method (
  Method_ID INT AUTO_INCREMENT PRIMARY KEY,
  Method_Name VARCHAR(50) NOT NULL UNIQUE
);

CREATE TABLE Payment (
  Payment_ID INT AUTO_INCREMENT PRIMARY KEY,
  Gateway_Tx_ID VARCHAR(100) UNIQUE,
  Amount DECIMAL(10,2) NOT NULL,
  Payment_Date DATETIME NOT NULL,
  `Status` VARCHAR(20),
  Invoice_ID INT NOT NULL,                       -- Paid_By
  Method_ID INT NOT NULL,                        -- Uses_Method
  FOREIGN KEY (Invoice_ID) REFERENCES Invoice(Invoice_ID),
  FOREIGN KEY (Method_ID) REFERENCES Payment_Method(Method_ID)
);

CREATE TABLE Refund (
  Refund_ID INT AUTO_INCREMENT PRIMARY KEY,
  Amount DECIMAL(10,2) NOT NULL,
  Reason VARCHAR(255),
  `Status` VARCHAR(20),
  Payment_ID INT NOT NULL,                       -- Refunded_By
  FOREIGN KEY (Payment_ID) REFERENCES Payment(Payment_ID)
);

-- ========== 9. REMOTE MONITORING, AI & CONSENT ==========
CREATE TABLE Health_Device (
  Device_ID INT AUTO_INCREMENT PRIMARY KEY,
  Serial_No VARCHAR(50) NOT NULL UNIQUE,
  Device_Type VARCHAR(50) NOT NULL,              -- e.g. BP cuff, glucometer, pulse oximeter
  Manufacturer VARCHAR(100),
  Model_No VARCHAR(50),
  Connectivity VARCHAR(30),                      -- Bluetooth / Wi-Fi / Cellular
  `Status` VARCHAR(20) NOT NULL DEFAULT 'Active'
);

CREATE TABLE Patient_Device (                    -- associative: Patient M:N Health_Device
  Patient_Device_ID INT AUTO_INCREMENT PRIMARY KEY,
  Device_Label VARCHAR(50),                      -- e.g. "home cuff"
  Assigned_At DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  Unassigned_At DATETIME NULL,
  Is_Active BOOLEAN NOT NULL DEFAULT TRUE,
  Patient_ID INT NOT NULL,                       -- Registers
  Device_ID INT NOT NULL,                        -- Linked_As
  FOREIGN KEY (Patient_ID) REFERENCES Patient(User_ID) ON DELETE CASCADE,
  FOREIGN KEY (Device_ID) REFERENCES Health_Device(Device_ID) ON DELETE CASCADE
);

CREATE TABLE Device_Reading (
  Reading_ID INT AUTO_INCREMENT PRIMARY KEY,
  Metric VARCHAR(40) NOT NULL,                   -- must match a Monitoring_Threshold.Metric
  Measured_Value DECIMAL(8,2) NOT NULL,
  Unit VARCHAR(20),
  Recorded_At DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  Quality_Flag VARCHAR(20),                      -- Good / Noisy / Suspect
  Patient_Device_ID INT NOT NULL,                -- Captures
  Vital_ID INT NULL,                             -- Sources_Vitals (optional)
  FOREIGN KEY (Patient_Device_ID) REFERENCES Patient_Device(Patient_Device_ID) ON DELETE CASCADE,
  FOREIGN KEY (Vital_ID) REFERENCES Vital_Signs(Vital_ID) ON DELETE SET NULL
);

CREATE TABLE Monitoring_Plan (
  Plan_ID INT AUTO_INCREMENT PRIMARY KEY,
  Start_Date DATE NOT NULL,
  End_Date DATE,
  Frequency VARCHAR(50),                         -- e.g. "twice daily"
  Instructions TEXT,
  `Status` VARCHAR(20) NOT NULL DEFAULT 'Active',
  Patient_ID INT NOT NULL,                       -- Monitors
  Doctor_ID INT NOT NULL,                        -- Prescribes_Plan
  FOREIGN KEY (Patient_ID) REFERENCES Patient(User_ID) ON DELETE CASCADE,
  FOREIGN KEY (Doctor_ID) REFERENCES Doctor(User_ID)
);

CREATE TABLE Monitoring_Threshold (              -- weak entity of Monitoring_Plan
  Plan_ID INT NOT NULL,
  Metric VARCHAR(40) NOT NULL,                   -- partial key
  Min_Value DECIMAL(8,2),
  Max_Value DECIMAL(8,2),
  Alert_Severity VARCHAR(20),
  PRIMARY KEY (Plan_ID, Metric),
  FOREIGN KEY (Plan_ID) REFERENCES Monitoring_Plan(Plan_ID) ON DELETE CASCADE
);

CREATE TABLE Health_Alert (
  Alert_ID INT AUTO_INCREMENT PRIMARY KEY,
  Alert_Time DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  Severity VARCHAR(20) NOT NULL,
  Message TEXT NOT NULL,
  `Status` VARCHAR(20) NOT NULL DEFAULT 'Open',
  Acknowledged_At DATETIME NULL,
  Reading_ID INT NOT NULL,                       -- Triggers
  Plan_ID INT NOT NULL,                          -- Governs
  Appointment_ID INT NULL UNIQUE,                -- Escalates_To (optional 1:1)
  FOREIGN KEY (Reading_ID) REFERENCES Device_Reading(Reading_ID) ON DELETE CASCADE,
  FOREIGN KEY (Plan_ID) REFERENCES Monitoring_Plan(Plan_ID) ON DELETE CASCADE,
  FOREIGN KEY (Appointment_ID) REFERENCES Appointment(Appointment_ID) ON DELETE SET NULL
);

CREATE TABLE Referral (
  Referral_ID INT AUTO_INCREMENT PRIMARY KEY,
  Referral_Date DATE NOT NULL,
  Reason TEXT,
  Urgency VARCHAR(20),
  `Status` VARCHAR(20) NOT NULL DEFAULT 'Pending',
  Notes TEXT,
  Record_ID INT NOT NULL,                        -- Refers_From
  Doctor_ID INT NOT NULL,                        -- Receives_Referral
  Specialty_ID INT NOT NULL,                     -- For_Spec
  FOREIGN KEY (Record_ID) REFERENCES Consultation_Record(Record_ID) ON DELETE CASCADE,
  FOREIGN KEY (Doctor_ID) REFERENCES Doctor(User_ID),
  FOREIGN KEY (Specialty_ID) REFERENCES Specialty(Specialty_ID)
);

CREATE TABLE AI_Model (
  Model_ID INT AUTO_INCREMENT PRIMARY KEY,
  Model_Name VARCHAR(100) NOT NULL,
  Version_No VARCHAR(20) NOT NULL,
  Purpose VARCHAR(255),                          -- triage / diagnosis support / drug check
  Accuracy_Score DECIMAL(5,2),
  Last_Trained_On DATE,
  `Status` VARCHAR(20) NOT NULL DEFAULT 'Active',
  UNIQUE (Model_Name, Version_No)
);

CREATE TABLE AI_Recommendation (
  Recommendation_ID INT AUTO_INCREMENT PRIMARY KEY,
  Generated_At DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  Recommendation_Text TEXT NOT NULL,
  Confidence_Score DECIMAL(5,2),
  Accepted_Flag BOOLEAN,                         -- doctor accepted or rejected it
  Doctor_Feedback TEXT,
  Model_ID INT NOT NULL,                         -- Produces_Rec
  Record_ID INT NOT NULL,                        -- Suggests
  Medication_ID INT NULL,                        -- Recommends_Med (optional)
  FOREIGN KEY (Model_ID) REFERENCES AI_Model(Model_ID),
  FOREIGN KEY (Record_ID) REFERENCES Consultation_Record(Record_ID) ON DELETE CASCADE,
  FOREIGN KEY (Medication_ID) REFERENCES Medication(Medication_ID) ON DELETE SET NULL
);

CREATE TABLE Consent_Record (
  Consent_ID INT AUTO_INCREMENT PRIMARY KEY,
  Consent_Type VARCHAR(50) NOT NULL,             -- data sharing / remote monitoring / AI processing
  Scope_Desc VARCHAR(255),
  Granted_At DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  Expires_At DATETIME NULL,
  Is_Granted BOOLEAN NOT NULL DEFAULT TRUE,
  Signature_Method VARCHAR(30),                  -- e-signature / OTP / paper
  Patient_ID INT NOT NULL,                       -- Grants_Consent
  Doctor_ID INT NULL,                            -- Shared_With (optional)
  FOREIGN KEY (Patient_ID) REFERENCES Patient(User_ID) ON DELETE CASCADE,
  FOREIGN KEY (Doctor_ID) REFERENCES Doctor(User_ID) ON DELETE SET NULL
);

-- ========== DEFERRED FOREIGN KEY ==========
-- Appointment.Leads_To points at Triage_Session, which is defined in section 4 (after Appointment),
-- so the constraint is added here instead of inline. MySQL would reject the inline version.
ALTER TABLE Appointment
  ADD CONSTRAINT fk_appointment_triage FOREIGN KEY (Triage_ID) REFERENCES Triage_Session(Triage_ID);
