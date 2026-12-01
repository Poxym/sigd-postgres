BEGIN;
-- Solo datos técnicos/ORM experimental de Django. La identidad institucional sigue en public.
CREATE SCHEMA IF NOT EXISTS sigd_control;
COMMENT ON SCHEMA sigd_control IS 'SIGD: tablas técnicas de Django aisladas del esquema canónico public';
COMMIT;
