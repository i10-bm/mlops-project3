"""Execute the pipeline with the Kubeflow local runner (no Kubeflow server needed).

Artifacts from every step are written to ./local_outputs.
"""
from kfp import local

from pipeline import iris_pipeline

if __name__ == "__main__":
    local.init(
        runner=local.SubprocessRunner(use_venv=False),
        pipeline_root="./local_outputs",
        raise_on_error=True,
    )
    iris_pipeline()
    print("Pipeline run succeeded")
