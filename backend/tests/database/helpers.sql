SET TIME ZONE 'UTC';

CREATE FUNCTION pg_temp.verify(ok boolean, description text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
    IF ok IS NOT TRUE THEN RAISE EXCEPTION 'Failed: %', description; END IF;
END;
$$;

-- An unrelated failure must not make a negative test pass.
CREATE FUNCTION pg_temp.reject(expected text, statement text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
    BEGIN
        EXECUTE statement;
    EXCEPTION WHEN OTHERS THEN
        IF SQLSTATE = expected THEN RETURN; END IF;
        RAISE EXCEPTION 'Expected %, got % (%) from %', expected, SQLSTATE, SQLERRM, statement;
    END;
    RAISE EXCEPTION 'Expected % from %', expected, statement;
END;
$$;
