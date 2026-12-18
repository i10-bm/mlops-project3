from kfp import dsl, compiler

@dsl.component
def load_and_preprocess() -> str:
    return "Iris dataset loaded and split (80/20)"

@dsl.component
def train_model(data_info: str) -> str:
    return f"RandomForest trained on: {data_info}"

@dsl.component
def evaluate_model(model_info: str) -> str:
    return f"Evaluation complete for: {model_info}"

@dsl.pipeline(
    name="iris-mlops-project3-pipeline",
    description="Load, train, and evaluate Iris classifier for Project 3"
)
def iris_pipeline():
    step1 = load_and_preprocess()
    step2 = train_model(data_info=step1.output)
    evaluate_model(model_info=step2.output)

if __name__ == "__main__":
    compiler.Compiler().compile(
        pipeline_func=iris_pipeline,
        package_path="iris_pipeline.yaml"
    )
    print("Compiled iris_pipeline.yaml successfully!")
