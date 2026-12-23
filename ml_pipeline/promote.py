"""Move the newest registered model Staging -> Production, then export it for serving."""
import os
import shutil

import mlflow
from mlflow import MlflowClient
from sklearn.datasets import load_iris
from sklearn.metrics import accuracy_score
from sklearn.model_selection import train_test_split

MODEL_NAME = "IrisProject3Model"
MIN_ACCURACY = 0.9
HERE = os.path.dirname(os.path.abspath(__file__))
EXPORT_DIR = os.path.join(HERE, "..", "serving", "model")

mlflow.set_tracking_uri(os.environ.get("MLFLOW_TRACKING_URI", "sqlite:///mlflow.db"))
client = MlflowClient()

versions = client.search_model_versions(f"name='{MODEL_NAME}'")
if not versions:
    raise SystemExit(f"{MODEL_NAME} is not registered; run train.py first")
version = max(versions, key=lambda v: int(v.version)).version

# 1. Staging
client.transition_model_version_stage(MODEL_NAME, version, "Staging")
print(f"{MODEL_NAME} v{version} -> Staging")

# 2. Quality gate: score the Staging model on the same held-out split as train.py
iris = load_iris()
_, X_test, _, y_test = train_test_split(
    iris.data, iris.target, test_size=0.2, random_state=42
)
model = mlflow.pyfunc.load_model(f"models:/{MODEL_NAME}/Staging")
accuracy = accuracy_score(y_test, model.predict(X_test))
print(f"Staging accuracy: {accuracy:.4f} (minimum {MIN_ACCURACY})")
if accuracy < MIN_ACCURACY:
    raise SystemExit("Quality gate failed; model stays in Staging")

# 3. Production
client.transition_model_version_stage(
    MODEL_NAME, version, "Production", archive_existing_versions=True
)
print(f"{MODEL_NAME} v{version} -> Production")

# 4. Export the Production model for the serving image
shutil.rmtree(EXPORT_DIR, ignore_errors=True)
mlflow.artifacts.download_artifacts(
    artifact_uri=f"models:/{MODEL_NAME}/Production", dst_path=EXPORT_DIR
)
print(f"Exported to {os.path.normpath(EXPORT_DIR)}")
