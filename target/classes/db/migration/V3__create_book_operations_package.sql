CREATE OR REPLACE PACKAGE BOOK_OPERATIONS AS
    FUNCTION TO_XML(P_RAW_DATA CLOB) RETURN CLOB;
    FUNCTION TO_JSON(P_RAW_DATA CLOB) RETURN CLOB;
    PROCEDURE INSERT_BOOKS(P_XML_DATA CLOB, P_JSON_DATA CLOB);
    PROCEDURE FETCH_BOOKS(P_CURSOR OUT SYS_REFCURSOR);
END BOOK_OPERATIONS;
/

CREATE OR REPLACE PACKAGE BODY BOOK_OPERATIONS AS

    FUNCTION TO_XML(P_RAW_DATA CLOB) RETURN CLOB IS
        V_XML CLOB := '<books>';
        V_ITEM VARCHAR2(4000);
        V_TITLE VARCHAR2(255);
        V_AUTHOR VARCHAR2(255);
        V_PUBLISHER VARCHAR2(255);
        V_INDEX NUMBER := 1;
    BEGIN
        LOOP
            V_ITEM := REGEXP_SUBSTR(P_RAW_DATA, '[^;]+', 1, V_INDEX);
            EXIT WHEN V_ITEM IS NULL;

            V_TITLE := REGEXP_SUBSTR(V_ITEM, '[^|]+', 1, 1);
            V_AUTHOR := REGEXP_SUBSTR(V_ITEM, '[^|]+', 1, 2);
            V_PUBLISHER := REGEXP_SUBSTR(V_ITEM, '[^|]+', 1, 3);

            IF V_TITLE IS NULL OR V_AUTHOR IS NULL OR V_PUBLISHER IS NULL THEN
                RAISE_APPLICATION_ERROR(-20001, 'Malformed raw book data.');
            END IF;

            V_XML := V_XML ||
                '<book>' ||
                '<title>' || V_TITLE || '</title>' ||
                '<author>' || V_AUTHOR || '</author>' ||
                '<publisher>' || V_PUBLISHER || '</publisher>' ||
                '</book>';

            V_INDEX := V_INDEX + 1;
        END LOOP;

        V_XML := V_XML || '</books>';
        RETURN V_XML;
    END TO_XML;

    FUNCTION TO_JSON(P_RAW_DATA CLOB) RETURN CLOB IS
        V_JSON CLOB := '[';
        V_ITEM VARCHAR2(4000);
        V_TITLE VARCHAR2(255);
        V_AUTHOR VARCHAR2(255);
        V_PUBLISHER VARCHAR2(255);
        V_INDEX NUMBER := 1;
    BEGIN
        LOOP
            V_ITEM := REGEXP_SUBSTR(P_RAW_DATA, '[^;]+', 1, V_INDEX);
            EXIT WHEN V_ITEM IS NULL;

            V_TITLE := REGEXP_SUBSTR(V_ITEM, '[^|]+', 1, 1);
            V_AUTHOR := REGEXP_SUBSTR(V_ITEM, '[^|]+', 1, 2);
            V_PUBLISHER := REGEXP_SUBSTR(V_ITEM, '[^|]+', 1, 3);

            IF V_TITLE IS NULL OR V_AUTHOR IS NULL OR V_PUBLISHER IS NULL THEN
                RAISE_APPLICATION_ERROR(-20002, 'Malformed raw book data.');
            END IF;

            IF V_INDEX > 1 THEN
                V_JSON := V_JSON || ',';
            END IF;

            V_JSON := V_JSON ||
                '{"title":"' || REPLACE(V_TITLE, '"', '\"') ||
                '","author":"' || REPLACE(V_AUTHOR, '"', '\"') ||
                '","publisher":"' || REPLACE(V_PUBLISHER, '"', '\"') || '"}';

            V_INDEX := V_INDEX + 1;
        END LOOP;

        V_JSON := V_JSON || ']';
        RETURN V_JSON;
    END TO_JSON;

    PROCEDURE INSERT_BOOKS(P_XML_DATA CLOB, P_JSON_DATA CLOB) IS
        V_AUTHOR_ID NUMBER;
        V_PUBLISHER_ID NUMBER;
    BEGIN
        SAVEPOINT BOOK_IMPORT_START;

        FOR REC IN (
            SELECT TITLE, AUTHOR_NAME, PUBLISHER_NAME
            FROM JSON_TABLE(
                P_JSON_DATA,
                '$[*]'
                COLUMNS (
                    TITLE VARCHAR2(255) PATH '$.title',
                    AUTHOR_NAME VARCHAR2(255) PATH '$.author',
                    PUBLISHER_NAME VARCHAR2(255) PATH '$.publisher'
                )
            )
        ) LOOP
            IF REC.TITLE IS NULL OR REC.AUTHOR_NAME IS NULL OR REC.PUBLISHER_NAME IS NULL THEN
                RAISE_APPLICATION_ERROR(-20003, 'Book validation failed.');
            END IF;

            MERGE INTO AUTHORS A
            USING (SELECT REC.AUTHOR_NAME AS NAME FROM DUAL) S
            ON (A.NAME = S.NAME)
            WHEN NOT MATCHED THEN
                INSERT (NAME) VALUES (S.NAME);

            SELECT ID INTO V_AUTHOR_ID
            FROM AUTHORS
            WHERE NAME = REC.AUTHOR_NAME;

            MERGE INTO PUBLISHERS P
            USING (SELECT REC.PUBLISHER_NAME AS NAME FROM DUAL) S
            ON (P.NAME = S.NAME)
            WHEN NOT MATCHED THEN
                INSERT (NAME) VALUES (S.NAME);

            SELECT ID INTO V_PUBLISHER_ID
            FROM PUBLISHERS
            WHERE NAME = REC.PUBLISHER_NAME;

            INSERT INTO BOOKS (TITLE, AUTHOR_ID, PUBLISHER_ID)
            VALUES (REC.TITLE, V_AUTHOR_ID, V_PUBLISHER_ID);
        END LOOP;

        COMMIT;
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK TO BOOK_IMPORT_START;
            RAISE_APPLICATION_ERROR(-20010, 'Insert failed: ' || SQLERRM);
    END INSERT_BOOKS;

    PROCEDURE FETCH_BOOKS(P_CURSOR OUT SYS_REFCURSOR) IS
    BEGIN
        OPEN P_CURSOR FOR
            SELECT
                B.ID,
                B.TITLE,
                A.NAME AS AUTHOR_NAME,
                P.NAME AS PUBLISHER_NAME
            FROM BOOKS B
            JOIN AUTHORS A ON B.AUTHOR_ID = A.ID
            JOIN PUBLISHERS P ON B.PUBLISHER_ID = P.ID
            ORDER BY B.ID;
    END FETCH_BOOKS;

END BOOK_OPERATIONS;
/