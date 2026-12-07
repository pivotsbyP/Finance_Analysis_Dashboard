CREATE TABLE hospital_admissions (
    admission_id VARCHAR(15) PRIMARY KEY,
    patient_id VARCHAR(15),
    patient_name VARCHAR(100),
    gender VARCHAR(10),
    date_of_birth DATE,
    age INT,
    blood_group VARCHAR(5),
    phone VARCHAR(15),
    city VARCHAR(50),
    state VARCHAR(50),
    insurance_provider VARCHAR(50),
    insurance_id VARCHAR(30),
    admission_date DATE,
    discharge_date DATE,
    length_of_stay_days INT,
    admission_type VARCHAR(20),
    department VARCHAR(50),
    attending_doctor VARCHAR(50),
    diagnosis_code VARCHAR(10),
    diagnosis VARCHAR(100),
    room_type VARCHAR(30),
    ward VARCHAR(40),
    room_number VARCHAR(10),
    bed_number VARCHAR(5),
    room_charge_per_day_inr INT,
    primary_medication VARCHAR(80),
    dosage VARCHAR(40),
    frequency VARCHAR(40),
    secondary_medication VARCHAR(80),
    secondary_dosage VARCHAR(40),
    procedure_name VARCHAR(100),
    lab_test VARCHAR(80),
    lab_result VARCHAR(20),
    bp_systolic INT,
    bp_diastolic INT,
    heart_rate_bpm INT,
    temperature_f NUMERIC(4,1),
    spo2_percent INT,
    room_charges_inr BIGINT,
    medication_charges_inr BIGINT,
    procedure_lab_charges_inr BIGINT,
    total_bill_inr BIGINT,
    insurance_covered_inr BIGINT,
    patient_payable_inr BIGINT,
    discharge_status VARCHAR(50),
    readmitted_within_30d VARCHAR(3)
);

SELECT COUNT(*) FROM hospital_admissions;   -- should return 100000


--Patient demographics


-- 1.1 Age distribution and most-admitted age group
SELECT
  CASE
    WHEN age < 18 THEN '0-17'
    WHEN age BETWEEN 18 AND 35 THEN '18-35'
    WHEN age BETWEEN 36 AND 50 THEN '36-50'
    WHEN age BETWEEN 51 AND 65 THEN '51-65'
    ELSE '65+'
  END AS age_group,
  COUNT(*) AS admissions,
  ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct
FROM hospital_admissions
GROUP BY 1
ORDER BY admissions DESC;

-- 1.2 Diagnosis mix by gender
SELECT diagnosis, gender, COUNT(*) AS admissions
FROM hospital_admissions
GROUP BY diagnosis, gender
ORDER BY diagnosis, gender;

-- 1.3 Top states and cities by admissions
SELECT state, city, COUNT(*) AS admissions
FROM hospital_admissions
GROUP BY state, city
ORDER BY admissions DESC;

-- 1.4 Most common diagnosis in each city
SELECT city, diagnosis, admissions
FROM (
  SELECT city, diagnosis, COUNT(*) AS admissions,
         RANK() OVER (PARTITION BY city ORDER BY COUNT(*) DESC) AS rnk
  FROM hospital_admissions
  GROUP BY city, diagnosis
) t
WHERE rnk = 1
ORDER BY admissions DESC;

-- 1.5 Blood group distribution
SELECT blood_group, COUNT(DISTINCT patient_id) AS patients,
       ROUND(100.0 * COUNT(DISTINCT patient_id) /
             SUM(COUNT(DISTINCT patient_id)) OVER (), 2) AS pct
FROM hospital_admissions
GROUP BY blood_group
ORDER BY patients DESC;

-- 1.6 Blood group vs diagnosis (top 3 diagnoses per blood group)
SELECT blood_group, diagnosis, cnt
FROM (
  SELECT blood_group, diagnosis, COUNT(*) AS cnt,
         ROW_NUMBER() OVER (PARTITION BY blood_group ORDER BY COUNT(*) DESC) AS rn
  FROM hospital_admissions
  GROUP BY blood_group, diagnosis
) t
WHERE rn <= 3
ORDER BY blood_group, cnt DESC;

--Admissions and operations

-- 2.1 Monthly admission trend
SELECT DATE_TRUNC('month', admission_date)::date AS month,
       COUNT(*) AS admissions
FROM hospital_admissions
GROUP BY 1
ORDER BY 1;

-- 2.2 Seasonality: seasonal diseases by calendar month
SELECT EXTRACT(MONTH FROM admission_date)::int AS month_no,
       diagnosis, COUNT(*) AS admissions
FROM hospital_admissions
WHERE diagnosis IN ('Dengue Fever','Malaria','Typhoid Fever','Pneumonia','Asthma')
GROUP BY 1, 2
ORDER BY 2, 1;

-- 2.3 Average length of stay by department
SELECT department,
       ROUND(AVG(length_of_stay_days), 2) AS avg_los,
       COUNT(*) AS admissions
FROM hospital_admissions
GROUP BY department
ORDER BY avg_los DESC;

-- 2.4 Average length of stay by diagnosis
SELECT diagnosis, ROUND(AVG(length_of_stay_days), 2) AS avg_los
FROM hospital_admissions
GROUP BY diagnosis
ORDER BY avg_los DESC;

-- 2.5 Department load over time (by year)
SELECT EXTRACT(YEAR FROM admission_date)::int AS yr, department, COUNT(*) AS admissions
FROM hospital_admissions
GROUP BY 1, 2
ORDER BY 1, admissions DESC;

-- 2.6 Admission type share and length of stay
SELECT admission_type,
       COUNT(*) AS admissions,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct,
       ROUND(AVG(length_of_stay_days), 2) AS avg_los
FROM hospital_admissions
GROUP BY admission_type
ORDER BY admissions DESC;

-- 2.7 Top 10 doctors: patients, average stay, readmission rate
SELECT attending_doctor,
       COUNT(*) AS patients,
       ROUND(AVG(length_of_stay_days), 2) AS avg_los,
       ROUND(100.0 * SUM((readmitted_within_30d = 'Yes')::int) / COUNT(*), 2) AS readmit_rate_pct
FROM hospital_admissions
GROUP BY attending_doctor
ORDER BY patients DESC
LIMIT 10;

--Room and bed utilisation

-- 3.1 Room type usage and ICU share
SELECT room_type,
       COUNT(*) AS admissions,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct
FROM hospital_admissions
GROUP BY room_type
ORDER BY admissions DESC;

-- 3.2 Which diagnoses go to the ICU
SELECT diagnosis,
       COUNT(*) AS total,
       SUM((room_type = 'ICU')::int) AS icu_cases,
       ROUND(100.0 * SUM((room_type = 'ICU')::int) / COUNT(*), 2) AS icu_pct
FROM hospital_admissions
GROUP BY diagnosis
ORDER BY icu_pct DESC;

-- 3.3 Revenue per patient-day by ward (top 15)
SELECT ward,
       SUM(room_charges_inr) AS room_revenue,
       SUM(length_of_stay_days) AS bed_days,
       ROUND(SUM(room_charges_inr)::numeric / SUM(length_of_stay_days), 2) AS revenue_per_bed_day
FROM hospital_admissions
GROUP BY ward
ORDER BY room_revenue DESC
LIMIT 15;

-- 3.4 Room type vs patient outcome
SELECT room_type, discharge_status, COUNT(*) AS cnt,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (PARTITION BY room_type), 2) AS pct_within_room
FROM hospital_admissions
GROUP BY room_type, discharge_status
ORDER BY room_type, cnt DESC;


--Clinical outcomes and quality

-- 4.1 Overall 30-day readmission rate
SELECT ROUND(100.0 * SUM((readmitted_within_30d = 'Yes')::int) / COUNT(*), 2) AS readmit_rate_pct
FROM hospital_admissions;

-- 4.2 Readmission rate by diagnosis
SELECT diagnosis,
       COUNT(*) AS admissions,
       ROUND(100.0 * SUM((readmitted_within_30d = 'Yes')::int) / COUNT(*), 2) AS readmit_rate_pct
FROM hospital_admissions
GROUP BY diagnosis
ORDER BY readmit_rate_pct DESC;

-- 4.3 Mortality by department
SELECT department,
       COUNT(*) AS admissions,
       SUM((discharge_status = 'Deceased')::int) AS deaths,
       ROUND(100.0 * SUM((discharge_status = 'Deceased')::int) / COUNT(*), 2) AS mortality_pct
FROM hospital_admissions
GROUP BY department
ORDER BY mortality_pct DESC;

-- 4.4 Mortality by diagnosis
SELECT diagnosis,
       ROUND(100.0 * SUM((discharge_status = 'Deceased')::int) / COUNT(*), 2) AS mortality_pct
FROM hospital_admissions
GROUP BY diagnosis
ORDER BY mortality_pct DESC;

-- 4.5 Lab result flag vs length of stay and outcome
SELECT lab_result,
       COUNT(*) AS cnt,
       ROUND(AVG(length_of_stay_days), 2) AS avg_los,
       ROUND(100.0 * SUM((discharge_status = 'Deceased')::int) / COUNT(*), 2) AS mortality_pct
FROM hospital_admissions
GROUP BY lab_result
ORDER BY avg_los DESC;

-- 4.6 Average vitals by discharge status
SELECT discharge_status,
       ROUND(AVG(bp_systolic), 1)  AS avg_sys_bp,
       ROUND(AVG(bp_diastolic), 1) AS avg_dia_bp,
       ROUND(AVG(heart_rate_bpm), 1) AS avg_hr,
       ROUND(AVG(temperature_f), 2)  AS avg_temp_f,
       ROUND(AVG(spo2_percent), 1)   AS avg_spo2
FROM hospital_admissions
GROUP BY discharge_status;

-- 4.7 Left Against Medical Advice (AMA) by diagnosis
SELECT diagnosis, COUNT(*) AS ama_cases
FROM hospital_admissions
WHERE discharge_status = 'Discharged Against Medical Advice'
GROUP BY diagnosis
ORDER BY ama_cases DESC;

--Medication analysis

-- 5.1 Most prescribed primary medications
SELECT primary_medication, COUNT(*) AS prescriptions
FROM hospital_admissions
GROUP BY primary_medication
ORDER BY prescriptions DESC
LIMIT 15;

-- 5.2 Average medication bill per primary drug
SELECT primary_medication,
       COUNT(*) AS prescriptions,
       ROUND(AVG(medication_charges_inr), 0) AS avg_med_bill,
       SUM(medication_charges_inr) AS total_med_bill
FROM hospital_admissions
GROUP BY primary_medication
ORDER BY total_med_bill DESC
LIMIT 15;

-- 5.3 Dosage and frequency by diagnosis
SELECT diagnosis, primary_medication, dosage, frequency, COUNT(*) AS cnt
FROM hospital_admissions
GROUP BY 1, 2, 3, 4
ORDER BY diagnosis, cnt DESC;

-- 5.4 Medication use by age group
SELECT CASE WHEN age < 18 THEN '0-17'
            WHEN age <= 35 THEN '18-35'
            WHEN age <= 50 THEN '36-50'
            WHEN age <= 65 THEN '51-65'
            ELSE '65+' END AS age_group,
       primary_medication, COUNT(*) AS cnt
FROM hospital_admissions
GROUP BY 1, 2
ORDER BY 1, cnt DESC;

-- 5.5 Most common diagnosis and medication combinations
SELECT diagnosis, primary_medication,
       COALESCE(NULLIF(secondary_medication, ''), '(none)') AS secondary_medication,
       COUNT(*) AS cnt
FROM hospital_admissions
GROUP BY 1, 2, 3
ORDER BY cnt DESC
LIMIT 20;

--Billing and insurance

-- 6.1 Average bill by department
SELECT department, ROUND(AVG(total_bill_inr), 0) AS avg_bill, SUM(total_bill_inr) AS revenue
FROM hospital_admissions
GROUP BY department
ORDER BY avg_bill DESC;

-- 6.2 Average bill by diagnosis and by room type
SELECT diagnosis, ROUND(AVG(total_bill_inr), 0) AS avg_bill
FROM hospital_admissions GROUP BY diagnosis ORDER BY avg_bill DESC;

SELECT room_type, ROUND(AVG(total_bill_inr), 0) AS avg_bill
FROM hospital_admissions GROUP BY room_type ORDER BY avg_bill DESC;

-- 6.3 What drives the bill: share of room, medication and procedure/lab
SELECT ROUND(100.0 * SUM(room_charges_inr) / SUM(total_bill_inr), 2)           AS room_pct,
       ROUND(100.0 * SUM(medication_charges_inr) / SUM(total_bill_inr), 2)     AS medication_pct,
       ROUND(100.0 * SUM(procedure_lab_charges_inr) / SUM(total_bill_inr), 2)  AS procedure_lab_pct
FROM hospital_admissions;

-- 6.4 Insurance coverage by provider
SELECT insurance_provider,
       COUNT(*) AS admissions,
       SUM(total_bill_inr) AS billed,
       SUM(insurance_covered_inr) AS covered,
       SUM(patient_payable_inr) AS patient_paid,
       ROUND(100.0 * SUM(insurance_covered_inr) / SUM(total_bill_inr), 2) AS coverage_pct
FROM hospital_admissions
GROUP BY insurance_provider
ORDER BY coverage_pct DESC;

-- 6.5 Self-pay vs insured out-of-pocket cost for the same diagnosis
SELECT diagnosis,
       ROUND(AVG(patient_payable_inr) FILTER (WHERE insurance_provider = 'Self-Pay'), 0) AS self_pay_avg,
       ROUND(AVG(patient_payable_inr) FILTER (WHERE insurance_provider <> 'Self-Pay'), 0) AS insured_avg
FROM hospital_admissions
GROUP BY diagnosis
ORDER BY self_pay_avg DESC;

-- 6.6 Most expensive procedures
SELECT procedure_name,
       COUNT(*) AS cnt,
       ROUND(AVG(procedure_lab_charges_inr), 0) AS avg_charge,
       SUM(procedure_lab_charges_inr) AS total_charge
FROM hospital_admissions
GROUP BY procedure_name
ORDER BY avg_charge DESC
LIMIT 15;

--Predictive and advanced analysis


-- 7.1 Outliers: bills more than 3 standard deviations above the diagnosis average
SELECT admission_id, diagnosis, total_bill_inr, length_of_stay_days
FROM (
  SELECT *,
         AVG(total_bill_inr) OVER (PARTITION BY diagnosis) AS avg_bill,
         STDDEV(total_bill_inr) OVER (PARTITION BY diagnosis) AS sd_bill
  FROM hospital_admissions
) t
WHERE total_bill_inr > avg_bill + 3 * sd_bill
ORDER BY total_bill_inr DESC;

-- 7.2 Outliers: unusually long stays (above the 99th percentile within each diagnosis)
SELECT admission_id, diagnosis, length_of_stay_days
FROM (
  SELECT *, PERCENTILE_CONT(0.99) WITHIN GROUP (ORDER BY length_of_stay_days)
            OVER (PARTITION BY diagnosis) AS p99
  FROM hospital_admissions
) t
WHERE length_of_stay_days > p99
ORDER BY length_of_stay_days DESC;

-- 7.3 Risk segmentation (rule-based low/medium/high)
SELECT admission_id, patient_id, age, diagnosis,
  CASE
    WHEN (age >= 65)::int + (spo2_percent < 92)::int + (bp_systolic >= 160)::int
         + (lab_result = 'Critical')::int + (room_type = 'ICU')::int >= 3 THEN 'High'
    WHEN (age >= 65)::int + (spo2_percent < 92)::int + (bp_systolic >= 160)::int
         + (lab_result = 'Critical')::int + (room_type = 'ICU')::int >= 1 THEN 'Medium'
    ELSE 'Low'
  END AS risk_group
FROM hospital_admissions;

-- 7.4 Patients with the most admissions (frequent-return patients)
SELECT patient_id, patient_name, COUNT(*) AS admissions,
       SUM((readmitted_within_30d = 'Yes')::int) AS readmissions
FROM hospital_admissions
GROUP BY patient_id, patient_name
HAVING COUNT(*) >= 3
ORDER BY admissions DESC, readmissions DESC;

-- 7.5 Common traits of readmitted patients
SELECT readmitted_within_30d,
       ROUND(AVG(age), 1) AS avg_age,
       ROUND(AVG(length_of_stay_days), 2) AS avg_los,
       ROUND(100.0 * AVG((lab_result = 'Critical')::int), 2) AS pct_critical_lab,
       ROUND(100.0 * AVG((room_type = 'ICU')::int), 2) AS pct_icu
FROM hospital_admissions
GROUP BY readmitted_within_30d;

