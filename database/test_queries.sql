-- Test queries for the telemedicine database (MySQL 8)
-- Note: "Telemedicine (MySQL 8)" already targets the telemedicine database,
-- so you can click "Run on active connection" above any individual query block.

-- 1. Appointments overview (tests Patient/Doctor ISA hierarchy, Consultation_Type, and deferred FK to Triage_Session)
SELECT
  a.Appointment_ID,
  a.Appt_DateTime,
  a.`Status`,
  ct.Type_Name          AS Consultation_Type,
  pu.`Name`             AS Patient_Name,
  du.`Name`             AS Doctor_Name,
  t.Urgency_Level       AS Triage_Urgency,
  a.Follow_Up_Of_ID
FROM Appointment a
JOIN `User` pu           ON pu.User_ID = a.Patient_ID
JOIN `User` du           ON du.User_ID = a.Doctor_ID
JOIN Consultation_Type ct ON ct.Type_ID = a.Type_ID
LEFT JOIN Triage_Session t ON t.Triage_ID = a.Triage_ID
ORDER BY a.Appt_DateTime;

-- 2. Verify MySQL 8 VIRTUAL GENERATED column (Video_Session.Duration)
SELECT
  vs.Session_ID,
  vs.Appointment_ID,
  vs.Start_Time,
  vs.End_Time,
  vs.Duration AS Computed_Duration_Minutes,
  vs.Connection_Quality
FROM Video_Session vs;

-- 3. Clinical summary: diagnoses, prescriptions, and doctor ratings per consultation
SELECT
  cr.Record_ID,
  pu.`Name`         AS Patient_Name,
  du.`Name`         AS Doctor_Name,
  d.ICD10_Code,
  d.Disease_Name,
  m.`Name`          AS Medication,
  pi.Dosage,
  pi.Frequency,
  rr.Rating         AS Patient_Rating
FROM Consultation_Record cr
JOIN Appointment a             ON a.Appointment_ID = cr.Appointment_ID
JOIN `User` pu                 ON pu.User_ID = a.Patient_ID
JOIN `User` du                 ON du.User_ID = a.Doctor_ID
LEFT JOIN Consultation_Diagnosis cd ON cd.Record_ID = cr.Record_ID AND cd.Is_Primary = TRUE
LEFT JOIN Diagnosis d          ON d.ICD10_Code = cd.ICD10_Code
LEFT JOIN Prescription rx      ON rx.Record_ID = cr.Record_ID
LEFT JOIN Prescription_Item pi ON pi.Prescription_ID = rx.Prescription_ID
LEFT JOIN Medication m         ON m.Medication_ID = pi.Medication_ID
LEFT JOIN Review_Rating rr     ON rr.Appointment_ID = a.Appointment_ID;

-- 4. Remote monitoring: device readings that breached thresholds and triggered alerts
SELECT
  ha.Alert_ID,
  pu.`Name`             AS Patient_Name,
  hd.Device_Type,
  dr.Metric,
  dr.Measured_Value,
  dr.Unit,
  mt.Max_Value          AS Threshold_Max,
  ha.Severity,
  ha.`Status`,
  ha.Appointment_ID     AS Escalated_To_Appt
FROM Health_Alert ha
JOIN Device_Reading dr       ON dr.Reading_ID = ha.Reading_ID
JOIN Patient_Device pd       ON pd.Patient_Device_ID = dr.Patient_Device_ID
JOIN Health_Device hd        ON hd.Device_ID = pd.Device_ID
JOIN `User` pu               ON pu.User_ID = pd.Patient_ID
JOIN Monitoring_Threshold mt ON mt.Plan_ID = ha.Plan_ID AND mt.Metric = dr.Metric;

-- 5. Billing & revenue summary per doctor (with insurance & coupon details)
SELECT
  du.`Name`           AS Doctor_Name,
  COUNT(i.Invoice_ID) AS Paid_Invoices,
  SUM(i.Totals)       AS Total_Billed,
  SUM(p.Amount)       AS Total_Collected
FROM Invoice i
JOIN Appointment a ON a.Appointment_ID = i.Appointment_ID
JOIN `User` du     ON du.User_ID = a.Doctor_ID
LEFT JOIN Payment p ON p.Invoice_ID = i.Invoice_ID AND p.`Status` = 'Captured'
GROUP BY du.User_ID, du.`Name`;

-- 6. AI decision-support audit trail
SELECT
  am.Model_Name,
  am.Version_No,
  ar.Confidence_Score,
  ar.Accepted_Flag,
  m.`Name` AS Recommended_Medication,
  ar.Recommendation_Text
FROM AI_Recommendation ar
JOIN AI_Model am        ON am.Model_ID = ar.Model_ID
LEFT JOIN Medication m  ON m.Medication_ID = ar.Medication_ID;

-- 7. OPTIONAL NEGATIVE TEST: Verify MySQL 8 CHECK constraint rejects Rating > 5
-- Uncomment and run the statement below; MySQL 8 should return Error 3819 (Check constraint violated):
-- INSERT INTO Review_Rating (Rating, Comment, Review_Date, Appointment_ID)
-- VALUES (6, 'Invalid rating test', '2026-12-17', 2);
