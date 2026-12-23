"""Iris Kubeflow pipeline: preprocess -> train -> evaluate -> package."""
from kfp import compiler, dsl
from kfp.dsl import Dataset, Input, Metrics, Model, Output

BASE_IMAGE = "python:3.14-slim"
SKLEARN = ["scikit-learn==1.10.0", "pandas==3.1.2", "numpy==2.5.5", "joblib==1.6.0"]


@dsl.component(base_image=BASE_IMAGE, packages_to_install=SKLEARN)
def load_and_preprocess(
    test_size: float, train_data: Output[Dataset], test_data: Output[Dataset]
):
    from sklearn.datasets import load_iris
    from sklearn.model_selection import train_test_split

    frame = load_iris(as_frame=True).frame.drop_duplicates()
    train, test = train_test_split(
        frame, test_size=test_size, random_state=42, stratify=frame["target"]
    )
    train.to_csv(train_data.path, index=False)
    test.to_csv(test_data.path, index=False)
    print(f"train rows: {len(train)}, test rows: {len(test)}")


@dsl.component(base_image=BASE_IMAGE, packages_to_install=SKLEARN)
def train_model(n_estimators: int, train_data: Input[Dataset], model: Output[Model]):
    import joblib
    import pandas as pd
    from sklearn.ensemble import RandomForestClassifier

    train = pd.read_csv(train_data.path)
    clf = RandomForestClassifier(n_estimators=n_estimators, random_state=42)
    clf.fit(train.drop(columns="target").to_numpy(), train["target"])
    joblib.dump(clf, model.path)
    print(f"trained on {len(train)} rows with {n_estimators} trees")


@dsl.component(base_image=BASE_IMAGE, packages_to_install=SKLEARN)
def evaluate_model(
    min_accuracy: float,
    test_data: Input[Dataset],
    model: Input[Model],
    metrics: Output[Metrics],
) -> float:
    import joblib
    import pandas as pd
    from sklearn.metrics import accuracy_score, f1_score

    test = pd.read_csv(test_data.path)
    preds = joblib.load(model.path).predict(test.drop(columns="target").to_numpy())
    accuracy = float(accuracy_score(test["target"], preds))
    metrics.log_metric("accuracy", accuracy)
    metrics.log_metric("f1_macro", float(f1_score(test["target"], preds, average="macro")))
    print(f"accuracy: {accuracy:.4f}")
    if accuracy < min_accuracy:
        raise ValueError(f"accuracy {accuracy:.4f} is below {min_accuracy}")
    return accuracy


@dsl.component(
    base_image=BASE_IMAGE,
    packages_to_install=SKLEARN + ["mlflow==3.18.2", "skops==0.16.0"],
)
def package_model(accuracy: float, model: Input[Model], package: Output[Model]):
    """Package the evaluated model in MLflow format, ready for `mlflow models serve`."""
    import joblib
    import mlflow.sklearn

    mlflow.sklearn.save_model(
        joblib.load(model.path),
        package.path,
        skops_trusted_types=["sklearn.tree._tree.Tree"],
    )
    package.metadata["accuracy"] = accuracy
    print(f"packaged MLflow model (accuracy {accuracy:.4f})")


@dsl.pipeline(
    name="iris-mlops-project3-pipeline",
    description="Preprocess, train, evaluate and package an Iris classifier for Project 3",
)
def iris_pipeline(
    test_size: float = 0.2, n_estimators: int = 100, min_accuracy: float = 0.9
):
    data = load_and_preprocess(test_size=test_size)
    trained = train_model(
        n_estimators=n_estimators, train_data=data.outputs["train_data"]
    )
    evaluated = evaluate_model(
        min_accuracy=min_accuracy,
        test_data=data.outputs["test_data"],
        model=trained.outputs["model"],
    )
    package_model(
        accuracy=evaluated.outputs["Output"], model=trained.outputs["model"]
    )


if __name__ == "__main__":
    compiler.Compiler().compile(iris_pipeline, "iris_pipeline.yaml")
    print("Compiled iris_pipeline.yaml successfully!")
