# Batch Reactor Yield Prediction

An end-to-end machine learning project for predicting batch reactor yield from time-series sensor readings.

The project includes data cleaning and exploratory analysis, batch-level feature engineering, a serialized XGBoost prediction model, and a FastAPI service that exposes health and prediction endpoints.

## Overview

Each prediction request contains approximately one complete production batch: a sequence of minute-level sensor readings associated with a unique `batch_id`. The service normalizes reactor, shift, catalyst-lot, temperature, pressure, and unit values before aggregating the readings into batch-level features.

The API requires at least 160 readings per batch. Sensor values may be `null`; the response reports the missing fraction for each sensor and adds warnings when a sensor is entirely missing.

## Features

- Data cleaning for reactor names, operator shifts, catalyst lots, measurement units, duplicates, and outliers
- Temperature conversion to Celsius and pressure conversion to bar
- Batch-level aggregation of sensor statistics
- XGBoost yield prediction
- Pydantic request validation
- `/health` and `/predict` FastAPI endpoints
- Dockerized Uvicorn deployment
- Unit tests for cleaning, feature generation, and API behavior
- DVC tracking for raw data

## Project Structure

```text
backend/
  main.py             FastAPI application and model lifecycle
  routes.py           Health and prediction endpoints
  schemas.py          Pydantic request and response models
src/
  cleaning.py         Sensor and categorical data cleaning
  features.py         Batch validation and feature aggregation
model/
  model.pkl           Serialized prediction model
  preprocessing.pkl   Serialized preprocessing model
data/
  raw/                DVC-tracked raw readings
  processed/          Cleaned and processed datasets
notebooks/            Import, cleaning, and model-training notebooks
docs/                 Data dictionary and analysis findings
tests/                Cleaning, feature, and API tests
dockerfile            Production container configuration
```

## API

Interactive documentation is available at `http://localhost:8000/docs` when the server is running.

### Health check

```http
GET /health
```

A successful response confirms that both the model and preprocessing objects have loaded:

```json
{
  "status": "success",
  "model_loaded": true,
  "preprocessing_loaded": true
}
```

### Yield prediction

```http
POST /predict
Content-Type: application/json
```

Send a JSON array containing the readings for one batch. A test fixture with a valid 180-reading batch is available at `tests/fixtures/batch_data.json`.

Example:

```bash
curl -X POST "http://localhost:8000/predict" \
  -H "Content-Type: application/json" \
  --data-binary "@tests/fixtures/batch_data.json"
```

Example response:

```json
{
  "predicted_yield": 58.11811828613281,
  "n_readings": 180,
  "missing_fraction": {
    "temp_c": 0.0,
    "pressure_bar": 0.0,
    "agitator_rpm": 0.0,
    "feed_rate": 0.0,
    "ph": 0.0
  },
  "warnings": [],
  "model_version": "1.0.0"
}
```

## Input Fields

| Field | Type | Required | Description |
|---|---|---:|---|
| `temp_c` | number or `null` | No | Temperature reading |
| `pressure_bar` | number or `null` | No | Pressure reading |
| `agitator_rpm` | number or `null` | No | Agitator speed |
| `feed_rate` | number or `null` | No | Reactor feed rate |
| `ph` | number or `null` | No | pH reading |
| `catalyst_lot` | string | Yes | Catalyst lot identifier |
| `reactor_id` | string | Yes | Reactor identifier |
| `feed_purity` | number | Yes | Feed purity |
| `temp_unit` | string | Yes | Temperature unit |
| `pressure_unit` | string | Yes | Pressure unit |
| `timestamp` | ISO datetime | Yes | Reading timestamp |
| `ambient_humidity` | number | Yes | Ambient humidity |
| `batch_id` | integer | Yes | Unique batch identifier |
| `operator_shift` | string | Yes | Operator shift |

Unknown fields are rejected.

## Local Setup

### Prerequisites

- Python 3.11 or newer
- pip
- DVC, if raw data needs to be restored

### Install dependencies

```bash
python -m venv .venv
```

Activate the environment:

```powershell
.venv\Scripts\Activate.ps1
```

Install runtime and development dependencies:

```bash
python -m pip install --upgrade pip
python -m pip install -r requirements.txt
python -m pip install -r requirements-dev.txt
```

### Configure model paths

The application loads `model/model.pkl` and `model/preprocessing.pkl` by default. A custom configuration can be set in `.env`:

```dotenv
MODEL_PATH=model/model.pkl
PREPROCESSING_PATH=model/preprocessing.pkl
```

Start a server:

```bash
uvicorn backend.main:app --host 0.0.0.0 --port 8000 --reload
```

## DVC Data

The raw dataset is tracked with DVC:

```bash
dvc pull
```

Processed files are stored under `data/processed/`.

## Docker

Build the image:

```bash
docker build -t batch-reactor-api .
```

Run the container:

```bash
docker run --rm -p 8000:8000 \
  --env MODEL_PATH=/app/model/model.pkl \
  --env PREPROCESSING_PATH=/app/model/preprocessing.pkl \
  batch-reactor-api
```

## Tests

Run the complete test suite:

```bash
pytest
```

Run a focused test group:

```bash
pytest tests/test_cleaning.py
pytest tests/test_features.py
pytest tests/test_api.py
```

## Response and Error Behavior

- `200` — prediction completed successfully
- `422` — fewer than 160 readings, mixed batch identifiers, or missing required cleaned fields
- `503` — model or preprocessing artifact unavailable
- `500` — unexpected prediction error