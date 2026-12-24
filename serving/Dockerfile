# Python packages only; also the base of the Kubeflow step image
FROM python:3.14-slim AS runtime
WORKDIR /opt/app
COPY model/requirements.txt requirements.txt
RUN pip install --no-cache-dir -r requirements.txt

# Serves the Production model exported by ml_pipeline/promote.py
FROM runtime
COPY model /opt/model
RUN useradd --create-home app
USER app
EXPOSE 8080
# This is the command `mlflow models serve` launches; starting it directly
# avoids keeping the CLI process (about 190 MB) in memory in every pod.
ENV __pyfunc_model_path__=/opt/model
CMD ["uvicorn", "--host", "0.0.0.0", "--port", "8080", "--workers", "1", "mlflow.pyfunc.scoring_server.app:app"]
