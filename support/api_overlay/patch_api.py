import pathlib

path = pathlib.Path("/app/src/api/app.py")
source = path.read_text(encoding="utf-8")
import_line = "from api.email_actions import router as email_actions_router\n"
include_line = "    app.include_router(email_actions_router)\n"
assert import_line in source and include_line in source
source = source.replace(import_line, import_line + "from api.support_internal import router as support_internal_router\n", 1)
source = source.replace(include_line, include_line + "    app.include_router(support_internal_router)\n", 1)
path.write_text(source, encoding="utf-8")
print("API_PATCH_OK")
