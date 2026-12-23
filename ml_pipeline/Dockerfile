# Runtime for every Kubeflow pipeline step. It reuses the serving image's layers
# (same scikit-learn/MLflow versions), so it adds almost no disk space.
ARG MODEL_IMAGE=mlops-iris-model:1.0
FROM ${MODEL_IMAGE}
USER root
RUN pip install --no-cache-dir --no-deps kfp==2.18.3
WORKDIR /tmp
CMD ["python3"]
