# Runtime for every Kubeflow pipeline step. It shares its base with the serving image
# (same scikit-learn/MLflow versions), so it adds almost no disk space.
FROM mlops-iris-runtime:1.0
RUN pip install --no-cache-dir --no-deps kfp==2.18.3
WORKDIR /tmp
CMD ["python3"]
