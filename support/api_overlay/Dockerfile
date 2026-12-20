FROM us-east1-docker.pkg.dev/seismik-15bbb/seismik/api:abuse-scope-20261219
COPY support_internal.py /app/src/api/support_internal.py
COPY patch_api.py /tmp/patch_api.py
RUN python /tmp/patch_api.py && python -c "import ast; [ast.parse(open('/app/src/api/' + n).read()) for n in ('app.py', 'support_internal.py')]"
