-- Dummy seed data for the telemedicine database (MySQL 8)
-- Run once on a fresh telemedicine schema.
USE telemedicine;

START TRANSACTION;

-- 1. Roles, Permissions & Users
INSERT INTO Role (Role_ID, Role_Name) VALUES
  (1, 'Patient'),
  (2, 'Doctor'),
  (3, 'Admin');

INSERT INTO Permission (Permission_ID, Action_Name) VALUES
  (1, 'book_appointment'),
  (2, 'write_prescription'),
  (3, 'manage_users');

INSERT INTO Role_Permission (Role_ID, Permission_ID) VALUES
  (1, 1),
  (2, 2),
  (3, 3);

INSERT INTO `User` (User_ID, `Name`, Email, Password_Hash, Phone, `Status`, Role_ID) VALUES
  (1, 'Omar Hassan',       'omar.hassan@example.com',   '$2b$12$dummyhashpatient1', '+201001112233', 'Active', 1),
  (2, 'Sara Mahmoud',      'sara.mahmoud@example.com',  '$2b$12$dummyhashpatient2', '+201002223344', 'Active', 1),
  (3, 'Dr. Layla Mansour', 'layla.mansour@example.com', '$2b$12$dummyhashdoctor1',  '+201003334455', 'Active', 2),
  (4, 'Dr. Karim Adel',    'karim.adel@example.com',    '$2b$12$dummyhashdoctor2',  '+201004445566', 'Active', 2),
  (5, 'Nour El-Din',       'admin@example.com',         '$2b$12$dummyhashadmin1',   '+201005556677', 'Active', 3);

INSERT INTO Patient (User_ID, DOB, Gender, Blood_Type, National_ID) VALUES
  (1, '1988-04-15', 'Male',   'O+', '28804150101234'),
  (2, '1994-09-22', 'Female', 'A+', '29409220105678');

INSERT INTO Doctor (User_ID, License_No, Experience_Years, Consultation_Fee, Bio) VALUES
  (3, 'EG-MED-40211', 12, 450.00, 'Consultant Cardiologist specializing in hypertension and remote monitoring.'),
  (4, 'EG-MED-51890',  8, 350.00, 'Internal Medicine specialist focusing on preventive care.');

INSERT INTO Admin (User_ID, Admin_Level, Department) VALUES
  (5, 1, 'Platform Operations');

-- 2. Specialties, Clinics & Schedules
INSERT INTO Specialty (Specialty_ID, Specialty_Name) VALUES
  (1, 'Cardiology'),
  (2, 'Internal Medicine');

INSERT INTO Doctor_Specialty (Doctor_ID, Specialty_ID, Is_Primary) VALUES
  (3, 1, TRUE),
  (4, 2, TRUE);

INSERT INTO Clinic (Clinic_ID, Clinic_Name, Address, Phone) VALUES
  (1, 'Nile Heart & Telehealth Center', '15 Corniche El Nil, Cairo', '+20227901122');

INSERT INTO Doctor_Clinic (Doctor_ID, Clinic_ID, Start_Date, Clinic_Role) VALUES
  (3, 1, '2021-01-10', 'Lead Cardiologist'),
  (4, 1, '2022-06-01', 'Attending Physician');

INSERT INTO Doctor_Schedule (Schedule_ID, Day_Of_Week, Start_Time, End_Time, Slot_Length, Doctor_ID) VALUES
  (1, 'Sunday',  '09:00:00', '14:00:00', 30, 3),
  (2, 'Tuesday', '12:00:00', '17:00:00', 20, 4);

-- 3. Triage & Scheduling
INSERT INTO Consultation_Type (Type_ID, Type_Name, Duration_Minutes, Base_Fee, Description) VALUES
  (1, 'Video Consultation', 30, 450.00, 'Standard online video visit'),
  (2, 'Follow-Up',          15, 200.00, 'Short follow-up review');

INSERT INTO Symptom (Symptom_ID, Symptom_Name) VALUES
  (1, 'Elevated Blood Pressure'),
  (2, 'Mild Headache');

INSERT INTO Symptom_Specialty_Map (Symptom_ID, Specialty_ID, Match_Weight) VALUES
  (1, 1, 0.95),
  (2, 2, 0.70);

INSERT INTO Triage_Session (Triage_ID, Session_Date, Urgency_Level, Result, Patient_ID) VALUES
  (1, '2026-12-10 09:15:00', 'Medium', 'Recommend Cardiology video consultation within 24h', 1);

INSERT INTO Triage_Symptom_Entry (Triage_ID, Symptom_ID, Severity, Duration) VALUES
  (1, 1, 'Moderate', '3 days'),
  (1, 2, 'Mild',     '2 days');

-- Appointment 1 links to Triage_Session 1 (tests deferred FK fk_appointment_triage)
-- Appointment 2 is a recursive follow-up of Appointment 1
INSERT INTO Appointment (Appointment_ID, Appt_DateTime, `Status`, Fee, Patient_ID, Doctor_ID, Type_ID, Follow_Up_Of_ID, Triage_ID) VALUES
  (1, '2026-12-10 10:00:00', 'Completed', 450.00, 1, 3, 1, NULL, 1),
  (2, '2026-12-24 10:00:00', 'Scheduled', 200.00, 1, 3, 2, 1,    NULL),
  (3, '2026-12-12 14:00:00', 'Completed', 350.00, 2, 4, 1, NULL, NULL);

-- 4. Video Sessions (Duration is VIRTUAL GENERATED automatically), EHR & Ratings
INSERT INTO Video_Session (Session_ID, Room_Link, Start_Time, End_Time, Connection_Quality, Appointment_ID) VALUES
  (1, 'https://meet.telemed.local/room-1001', '2026-12-10 10:00:00', '2026-12-10 10:25:00', 'Excellent', 1),
  (2, 'https://meet.telemed.local/room-1003', '2026-12-12 14:00:00', '2026-12-12 14:18:00', 'Good',      3);

INSERT INTO Consultation_Record (Record_ID, Complaint, Examination, Advice, Outcome, Appointment_ID) VALUES
  (1, 'Home BP readings around 152/96 with mild headache', 'Alert, no chest pain, normal speech', 'Start Amlodipine 5mg daily, low-sodium diet, log BP twice daily', 'Follow-up in 2 weeks', 1),
  (2, 'Intermittent tension headaches after screen work',  'No neurological deficits',             'Hydration, ergonomic breaks, Paracetamol PRN',                  'Monitor symptoms',     3);

INSERT INTO Diagnosis (ICD10_Code, Disease_Name) VALUES
  ('I10', 'Essential (primary) hypertension'),
  ('R51', 'Headache');

INSERT INTO Consultation_Diagnosis (Record_ID, ICD10_Code, Is_Primary, Diag_Notes) VALUES
  (1, 'I10', TRUE,  'Stage 2 hypertension confirmed via home cuff'),
  (1, 'R51', FALSE, 'Likely secondary to elevated BP'),
  (2, 'R51', TRUE,  'Tension-type headache');

INSERT INTO Vital_Signs (Vital_ID, Systolic_BP, Diastolic_BP, Heart_Rate, Temperature, Weight, Oxygen_Level, Patient_ID) VALUES
  (1, 152, 96, 82, 36.8, 84.50, 98.5, 1),
  (2, 118, 76, 72, 36.6, 62.00, 99.0, 2);

-- Tests MySQL 8 CHECK (Rating BETWEEN 1 AND 5)
INSERT INTO Review_Rating (Review_ID, Rating, Comment, Review_Date, Appointment_ID) VALUES
  (1, 5, 'Very thorough explanation and clear treatment plan.', '2026-12-10', 1),
  (2, 4, 'Quick and helpful consultation.',                     '2026-12-12', 3);

-- 5. Prescriptions & Labs
INSERT INTO Pharmacy (Pharmacy_ID, `Name`, Address, Contact) VALUES
  (1, 'Cairo Care Pharmacy', '42 Tahrir St, Cairo', '+20227905566');

INSERT INTO Medication (Medication_ID, `Name`, Generic_Name, Form, Strength) VALUES
  (1, 'Norvasc', 'Amlodipine',  'Tablet', '5 mg'),
  (2, 'Panadol', 'Paracetamol', 'Tablet', '500 mg');

INSERT INTO Prescription (Prescription_ID, Issue_Date, Validity, QR_Code, Record_ID, Pharmacy_ID) VALUES
  (1, '2026-12-10', '2027-01-10', 'QR-RX-2026-0001', 1, 1);

INSERT INTO Prescription_Item (Prescription_ID, Item_Seq, Dosage, Frequency, Duration, Medication_ID) VALUES
  (1, 1, '1 tablet', 'Once daily', '30 days', 1);

INSERT INTO Lab_Test (Lab_Test_ID, Test_Name, Normal_Range) VALUES
  (1, 'Lipid Profile (LDL)', '< 100 mg/dL');

INSERT INTO Lab_Test_Order (Order_ID, Order_Date, `Status`, Record_ID, Lab_Test_ID) VALUES
  (1, '2026-12-10', 'Completed', 1, 1);

INSERT INTO Lab_Result (Order_ID, Result_Date, `Value`, Unit, Abnormal_Flag) VALUES
  (1, '2026-12-11', '138', 'mg/dL', TRUE);

-- 6. Billing & Insurance
INSERT INTO Coupon (Coupon_Code, Discount_Value, Expiry_Date, Usage_Limit) VALUES
  ('WELCOME50', 50.00, '2027-06-30', 100);

INSERT INTO Insurance_Provider (Provider_ID, Provider_Name, Contact, Coverage_Rules) VALUES
  (1, 'MedShield Egypt', 'claims@medshield.example.com', 'Covers 80% of specialist telehealth consultations.');

INSERT INTO Insurance_Policy (Policy_ID, Policy_Number, Coverage_Pct, Valid_From, Valid_To, Patient_ID, Provider_ID) VALUES
  (1, 'MS-2026-88412', 80.00, '2026-01-01', '2026-12-31', 1, 1);

INSERT INTO Invoice (Invoice_ID, Invoice_Number, Invoice_Date, Totals, Tax, `Status`, Appointment_ID, Coupon_Code, Policy_ID) VALUES
  (1, 'INV-2026-0001', '2026-12-10', 400.00, 0.00, 'Paid', 1, 'WELCOME50', 1),
  (2, 'INV-2026-0002', '2026-12-12', 350.00, 0.00, 'Paid', 3, NULL,        NULL);

INSERT INTO Invoice_Item (Invoice_ID, Line_No, Description, Line_Amount) VALUES
  (1, 1, 'Cardiology Video Consultation', 450.00),
  (1, 2, 'Coupon WELCOME50',              -50.00),
  (2, 1, 'Internal Medicine Consultation', 350.00);

INSERT INTO Payment_Method (Method_ID, Method_Name) VALUES
  (1, 'Credit Card'),
  (2, 'Mobile Wallet');

INSERT INTO Payment (Payment_ID, Gateway_Tx_ID, Amount, Payment_Date, `Status`, Invoice_ID, Method_ID) VALUES
  (1, 'TXN-9001001', 400.00, '2026-12-10 09:50:00', 'Captured', 1, 1),
  (2, 'TXN-9001002', 350.00, '2026-12-12 13:55:00', 'Captured', 2, 2);

-- 7. Remote Monitoring, AI & Consent (Section 9 tables)
INSERT INTO Health_Device (Device_ID, Serial_No, Device_Type, Manufacturer, Model_No, Connectivity, `Status`) VALUES
  (1, 'OMR-BP-77812', 'BP Cuff', 'Omron', 'M7 Intelli IT', 'Bluetooth', 'Active');

INSERT INTO Patient_Device (Patient_Device_ID, Device_Label, Patient_ID, Device_ID) VALUES
  (1, 'Omar Home BP Cuff', 1, 1);

INSERT INTO Device_Reading (Reading_ID, Metric, Measured_Value, Unit, Quality_Flag, Patient_Device_ID, Vital_ID) VALUES
  (1, 'Systolic_BP', 162.00, 'mmHg', 'Good', 1, 1);

INSERT INTO Monitoring_Plan (Plan_ID, Start_Date, End_Date, Frequency, Instructions, `Status`, Patient_ID, Doctor_ID) VALUES
  (1, '2026-12-10', '2027-01-10', 'Twice daily', 'Measure seated after 5 minutes of rest.', 'Active', 1, 3);

INSERT INTO Monitoring_Threshold (Plan_ID, Metric, Min_Value, Max_Value, Alert_Severity) VALUES
  (1, 'Systolic_BP', 90.00, 140.00, 'High');

INSERT INTO Health_Alert (Alert_ID, Severity, Message, `Status`, Reading_ID, Plan_ID, Appointment_ID) VALUES
  (1, 'High', 'Systolic BP reached 162 mmHg (threshold max: 140 mmHg).', 'Open', 1, 1, 2);

INSERT INTO AI_Model (Model_ID, Model_Name, Version_No, Purpose, Accuracy_Score, Last_Trained_On, `Status`) VALUES
  (1, 'CardioAssist', '2.1.0', 'Hypertension treatment & drug check support', 94.60, '2026-11-01', 'Active');

INSERT INTO AI_Recommendation (Recommendation_ID, Recommendation_Text, Confidence_Score, Accepted_Flag, Doctor_Feedback, Model_ID, Record_ID, Medication_ID) VALUES
  (1, 'Consider first-line CCB (Amlodipine 5mg) and order baseline lipid panel.', 92.50, TRUE, 'Agreed with clinical picture.', 1, 1, 1);

INSERT INTO Consent_Record (Consent_ID, Consent_Type, Scope_Desc, Expires_At, Is_Granted, Signature_Method, Patient_ID, Doctor_ID) VALUES
  (1, 'Remote Monitoring & AI', 'Allow BP cuff telemetry and AI decision support during cardiology care', '2027-12-10 00:00:00', TRUE, 'OTP', 1, 3);

COMMIT;
