SELECT 'CREATE DATABASE auth OWNER choseitaku'
WHERE NOT EXISTS (
    SELECT FROM pg_database WHERE datname = 'auth'
)
\gexec

SELECT 'CREATE DATABASE meta OWNER choseitaku'
WHERE NOT EXISTS (
    SELECT FROM pg_database WHERE datname = 'meta'
)
\gexec

SELECT 'CREATE DATABASE langgraph OWNER choseitaku'
WHERE NOT EXISTS (
    SELECT FROM pg_database WHERE datname = 'langgraph'
)
\gexec
