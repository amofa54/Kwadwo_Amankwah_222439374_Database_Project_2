# CPEN 211 Project 2 – Hospital Management and Patient Record System

PostgreSQL database `hospital_db` plus **Odo HMS**, a web and mobile application for a fictional
Accra hospital (Odo Medical Centre). All patient data is synthetic.

## Folders (one per deliverable)

| Folder | Deliverable | Contents |
|---|---|---|
| `0_Full_Project_Report.docx` | All | The complete report, with 56 boxes for your screenshots |
| `01_ER_Diagram` | 1. ER diagram | `ER_Diagram.png` |
| `02_Database_Scripts` | 2. PostgreSQL database scripts | `01_create_database.sql`, `02_create_tables.sql` |
| `03_Sample_Records` | 3. Sample database records | `03_insert_data.sql`, `03b_check_record_counts.sql` |
| `04_Advanced_Queries` | 4. Advanced SQL queries | `04_queries.sql` (CTEs and window functions in Q1, Q3, Q7, Q8) |
| `05_Indexing_Performance` | 5. Indexing and performance report | `05a`, `05b`, `05c` scripts and `Indexing_Performance_Report.docx` |
| `06_Transactions` | 6. Transaction demonstration | `06a`–`06d` scripts and `Transaction_Demonstration.docx` |
| `07_Security` | 7. Database security configuration | `07_security.sql`, `08_backup_restore.bat`, `08_verify_restore.sql`, `Security_Configuration.docx` |
| `08_Application_Source_Code` | 8. Application source code | The Flask app; see its own README |
| `09_Screenshots` | 9. Screenshots | `Screenshot_Guide.docx`, `expected_output/` (put your S01–S56 images here) |
| `10_Demo_Video` | 10. Demonstration video | `Demo_Video_Script.docx` (put your video here, or link it) |

## Order to run (pgAdmin 4)

| Step | File | Connected to |
|---|---|---|
| 1 | `02_Database_Scripts/01_create_database.sql` (one statement) | postgres |
| 2 | `02_Database_Scripts/02_create_tables.sql` | hospital_db |
| 3 | `03_Sample_Records/03_insert_data.sql`, then `03b_check_record_counts.sql` | hospital_db |
| 4 | `04_Advanced_Queries/04_queries.sql` (each query alone) | hospital_db |
| 5 | `05_Indexing_Performance/05a` → `05b` (each EXPLAIN alone) → `05c` | hospital_db |
| 6 | `06_Transactions/06a` → `06b` (part by part) → `06c` + `06d` (two tabs) | hospital_db |
| 7 | `07_Security/07_security.sql` (PART A, then each demo) | hospital_db |
| 8 | `07_Security/08_backup_restore.bat`, then `08_verify_restore.sql` | Command Prompt, then hospital_db_restored |
| 9 | `08_Application_Source_Code`: `pip install -r requirements.txt`, then `python app.py` | browser and phone |

`09_Screenshots/Screenshot_Guide.docx` says exactly what to screenshot at each step.

## Submitting to GitHub

**With GitHub Desktop (easiest):**

1. Install GitHub Desktop and sign in.
2. Choose File → Add local repository → select this folder → "create a repository", then Create repository.
3. Click Publish repository. Untick "Keep this code private" if the lecturer must see it.
4. Open the repository on github.com and copy its URL (for example https://github.com/your-name/CPEN211_Project2). Send that URL.

**Or with the command line, from this folder:**

```
git init
git add .
git commit -m "CPEN 211 Project 2 - hospital management system"
git branch -M main
git remote add origin https://github.com/YOUR-USERNAME/CPEN211_Project2.git
git push -u origin main
```

Create the empty repository on github.com first, using New repository, and use its URL in the `git remote add` line.
Large videos (over 100 MB) do not belong in the repository: upload the video to Google Drive or YouTube (unlisted) and add its link to the line below.

**Demo video link:** _add your link here_
