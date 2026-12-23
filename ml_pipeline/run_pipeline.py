"""Run the compiled pipeline and wait for every step to succeed.

Default: upload it to the Kubeflow server at KFP_HOST, create an experiment and a run.
--local: execute it with the Kubeflow local runner instead (no server needed).
"""
import os
import sys
import time

EXPERIMENT = "iris-project3"
PIPELINE = "iris-mlops-project3-pipeline"
STEPS = ("load-and-preprocess", "train-model", "evaluate-model", "package-model")


def run_on_server():
    import kfp

    client = kfp.Client(host=os.environ.get("KFP_HOST", "http://localhost:8888"))
    stamp = time.strftime("%Y%m%d-%H%M%S")

    # Upload: a new pipeline the first time, a new version after that
    pipeline_id = client.get_pipeline_id(PIPELINE)
    if pipeline_id is None:
        client.upload_pipeline("iris_pipeline.yaml", pipeline_name=PIPELINE)
        print(f"Uploaded pipeline {PIPELINE}")
    else:
        client.upload_pipeline_version(
            "iris_pipeline.yaml", f"{PIPELINE}-{stamp}", pipeline_id=pipeline_id
        )
        print(f"Uploaded new version of {PIPELINE}")

    experiment = client.create_experiment(EXPERIMENT)
    print(f"Experiment: {experiment.display_name}")
    run = client.create_run_from_pipeline_package(
        "iris_pipeline.yaml",
        run_name=f"iris-run-{stamp}",
        experiment_name=EXPERIMENT,
        enable_caching=False,
    )
    result = client.wait_for_run_completion(run.run_id, timeout=900)
    tasks = client.get_run(run.run_id).run_details.task_details or []
    states = {task.display_name: task.state for task in tasks}
    for step in STEPS:
        print(f"  {step:<22} {states.get(step, 'NOT RUN')}")
    print(f"Kubeflow run {run.run_id}: {result.state}")
    if result.state != "SUCCEEDED":
        raise SystemExit(1)


def run_locally():
    from kfp import local

    from pipeline import iris_pipeline

    local.init(
        runner=local.SubprocessRunner(use_venv=False),
        pipeline_root="./local_outputs",
        raise_on_error=True,
    )
    iris_pipeline()
    print("Local pipeline run succeeded")


if __name__ == "__main__":
    run_locally() if "--local" in sys.argv else run_on_server()
