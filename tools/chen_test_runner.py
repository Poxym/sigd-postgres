from pathlib import Path
from django.test.runner import DiscoverRunner
from django.db import connection,transaction

class ChenRunner(DiscoverRunner):
    def setup_databases(self,**kwargs):
        result=super().setup_databases(**kwargs)
        # Sobre la BD de pruebas recién creada con las migraciones originales de Carlos.
        root=Path(__file__).resolve().parents[1]
        for p in sorted((root/'migrations/chen').glob('*.sql')):
            with transaction.atomic():
                with connection.cursor() as c:c.execute(p.read_text(encoding='utf-8-sig'))
        return result
