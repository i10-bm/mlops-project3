# Serves the Production model exported by ml_pipeline/promote.py
FROM python:3.14-slim
WORKDIR /opt/app
COPY model/requirements.txt requirements.txt
RUN pip install --no-cache-dir -r requirements.txt
COPY model /opt/model
RUN useradd --create-home app
USER app
EXPOSE 8080
# This is the command `mlflow models serve` launches; starting it directly
# avoids keeping the CLI process (about 190 MB) in memory in every pod.
ENV __pyfunc_model_path__=/opt/model
CMD ["uvicorn", "--host", "0.0.0.0", "--port", "8080", "--workers", "1", "mlflow.pyfunc.scoring_server.app:app"]
