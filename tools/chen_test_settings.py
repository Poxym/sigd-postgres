"""Configuración de pruebas externa: el repositorio de Carlos permanece intacto."""
from config.settings.test import *
from config.settings.base import DATABASES as BASE_DATABASES
DATABASES=BASE_DATABASES
TEST_RUNNER='chen_test_runner.ChenRunner'
