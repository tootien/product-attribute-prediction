# product-attribute-prediction
# 🧠 Noun-Type Suggestion Model (Docker Deployment)

This project provides a **Dockerized NLP model** to automatically suggest **NOUN** and **TYPE** labels based on product descriptions and manufacturer names.  
The model is built with **DistilBERT** and runs inside a **Docker container** for easy portability and reproducibility.

---

## 📁 Project Overview

```

product-attribute-prediction/
├── app/
│ └── app.py # Main application (API or CLI entry point)
│
├── model/
│ ├── label_noun_dict.json # Noun label dictionary
│ └── label_type_dict.json # Type label dictionary
│
├── notebooks/
│ ├── attribute_pred.ipynb # Model training notebook
│ └── test_attribute_pred.ipynb # Notebook for testing predictions
│
├── scripts/
│ ├── predict_nt.sh # Shell script for batch predictions
│ └── clean_data.sql # SQL preprocessing before model training
│
├── docker/
│ ├── Dockerfile # Docker build configuration
│ └── docker-compose.yml # Docker Compose service definition
│
├── requirements.txt # Python dependencies
├── README.md # Project documentation

```

---

## ⚙️ Requirements

Before using this project, ensure that:

- **Docker** and **Docker Compose** are installed and running.
- You have access to the folder containing:
  - `app.py`
  - `model.pt`
  - `label_noun_dict.json`
  - `label_type_dict.json`
  - `docker-compose.yml`
- Your working directory has the **input text file** for prediction.

---

## 📥 Input File Format

The input file must be **tab-separated (`.txt` or `.tsv`)** and contain at least:

| Column | Description |
|--------|--------------|
| `DESCRIPTION` | Product description |
| `MANUFACTURER_NAME` | Manufacturer or brand name |

---

## Example:

```

DESCRIPTION	MANUFACTURER_NAME
Surgical Mask 3-ply	ABC Health
Latex Gloves Medium	MedTech

````

---

## 📤 Output File Format

The output file will be a **tab-separated text file** containing:

| DESCRIPTION | MANUFACTURER_NAME | Predicted_NOUN | Predicted_TYPE |
|--------------|------------------|----------------|----------------|
| Surgical Mask 3-ply | ABC Health | Mask | Medical Device |
| Latex Gloves Medium | MedTech | Gloves | PPE |

---

## 🚀 How to Run

1. Place your **input file** (e.g., `sample_input.txt`) in your **current working directory**.

2. Run the following command in your terminal:

   ```
   predict_nt.sh <input_file> <output_file>
   
   Example:
   predict_nt.sh UDB_20250305_Same_Mfr_MCN_Diff_UNSPSC.txt result1.txt
   ````

3. The script will:
```
   * Validate input arguments.
   * Mount your current folder into the Docker container.
   * Execute the model inside Docker.
   * Save the output predictions to the specified output file.
````
---

## 🧩 What Happens Internally

* The `predict_nt.sh` script uses **docker-compose** to run the model defined in `docker-compose.yml`.
* The container executes `app.py`, which:

  * Loads the trained model (`model.pt`).
  * Processes the input text.
  * Predicts NOUN and TYPE labels.
  * Saves results to `/app/data/<output_file>` (mapped to your local directory).

---

## ⚡ Notes

* The container automatically cleans up after running (`--rm` flag).
* GPU acceleration is enabled if available.
* All input/output operations occur in your **current directory**.
* If the model or config files are missing, ensure their paths in `docker-compose.yml` are correct.

---

## 🧑‍💻 Author

**ThanhCD & TienTTM**
Data Technician & Analytic Engineer
📅 Last Updated: October 2025

---

## 🧾 Example Workflow Summary

| Step | Action             | Description                               |
| ---- | ------------------ | ----------------------------------------- |
| 1    | Prepare input file | Save in current working directory         |
| 2    | Run script         | `bash predict_nt.sh input.txt output.txt` |
| 3    | Docker starts      | Loads model and runs prediction           |
| 4    | Output saved       | Results appear in `output.txt`            |
| 5    | Done               | Container removed automatically           |

---

✅ **Quick Start Command:**

```bash
bash predict_nt.sh input.txt output.txt
```

The prediction results will be saved in your current directory.
