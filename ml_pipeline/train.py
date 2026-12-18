import os
import json
import joblib
from sklearn.datasets import load_iris
from sklearn.model_selection import train_test_split
from sklearn.ensemble import RandomForestClassifier
from sklearn.metrics import accuracy_score
import mlflow
import mlflow.sklearn

# 1. Load & preprocess data
iris = load_iris()
X_train, X_test, y_train, y_test = train_test_split(
    iris.data, iris.target, test_size=0.2, random_state=42
)

# 2. Train model
n_estimators = 100
clf = RandomForestClassifier(n_estimators=n_estimators, random_state=42)
clf.fit(X_train, y_train)

# 3. Evaluate model
preds = clf.predict(X_test)
acc = accuracy_score(y_test, preds)
print(f"Model Accuracy: {acc:.4f}")

# 4. Save local artifacts
os.makedirs("artifacts", exist_ok=True)
joblib.dump(clf, "artifacts/iris_model.joblib")
with open("artifacts/metrics.json", "w") as f:
    json.dump({"accuracy": acc, "n_estimators": n_estimators}, f, indent=2)

# 5. Log & register in MLflow (SQLite by default)
mlflow_uri = os.environ.get("MLFLOW_TRACKING_URI", "sqlite:///mlflow.db")
mlflow.set_tracking_uri(mlflow_uri)
mlflow.set_experiment("project3-iris-k8s")
with mlflow.start_run() as run:
    mlflow.log_param("n_estimators", n_estimators)
    mlflow.log_metric("accuracy", acc)
    mlflow.sklearn.log_model(
        clf,
        name="model",
        registered_model_name="IrisProject3Model",
        skops_trusted_types=["sklearn.tree._tree.Tree"]
    )
    print(f"Logged to MLflow at {mlflow_uri} (run_id: {run.info.run_id})")
