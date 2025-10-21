/**********************************************************************************************
 * Script Name   : data_cleaning.sql
 * Author        : ThanhCD, TienTTM
 * Description   : 
 *   - Extract and normalize product description data (DESCRIPTION) from `master_items_data`
 *   - Clean raw text by removing special characters and unnecessary words
 *   - Map abbreviations to full forms, remove stop words, and standardize descriptions
 *   - Export the cleaned result to a CSV file for further analysis or NLP training
 *
 * Dependencies  :
 *   - Source Table: master_items_data
 *   - Library Tables:
 *       + GS1_Product_Description_Guideline (Acronym Mapping)
 *       + Lib_stop_word (Stop Word List)
 *   - Custom Functions:
 *       + remove_dup_word(text, delimiter)
 *       + set_blank_between_num_text(text)
 *
 * Output File   : ./pred_nt_train_dataset.csv
 **********************************************************************************************/


----------------------------------------------------------------------------------------------------
-- 1️  FILTER SOURCE DATA FROM master_items_data
--      Select records with either non-empty DESCRIPTION or MANUFACTURER_NAME or ID
----------------------------------------------------------------------------------------------------
DROP TABLE IF EXISTS "pred_nt_train_dataset";
CREATE TABLE "pred_nt_train_dataset" AS
SELECT 
    "ID",
    "MFRCATNUM",
    "MANUFACTURER_NAME",
    "DESCRIPTION"
FROM master_items_data
WHERE ("ID" <> '' OR "DESCRIPTION" <> '' OR "MANUFACTURER_NAME" <> '');


----------------------------------------------------------------------------------------------------
-- 2️  CLEAN RAW DESCRIPTION STRINGS
--      - Remove special characters, noise words, and excessive spaces
----------------------------------------------------------------------------------------------------
ALTER TABLE "pred_nt_train_dataset"
    ADD "DESCRIPTION_NEW" VARCHAR DEFAULT '';

-- Copy raw description into a new working column
UPDATE "pred_nt_train_dataset"
SET "DESCRIPTION_NEW" = "DESCRIPTION";

-- Replace unwanted characters and phrases
UPDATE "pred_nt_train_dataset" SET "DESCRIPTION_NEW" = REPLACE("DESCRIPTION_NEW", ', ', ' ');
UPDATE "pred_nt_train_dataset" SET "DESCRIPTION_NEW" = REPLACE("DESCRIPTION_NEW", '; ', ' ');
UPDATE "pred_nt_train_dataset" SET "DESCRIPTION_NEW" = REPLACE("DESCRIPTION_NEW", '*', ' ');
UPDATE "pred_nt_train_dataset" SET "DESCRIPTION_NEW" = REPLACE("DESCRIPTION_NEW", 'DO NOT USE', ' ');

-- Normalize spacing and strip any leftover special characters
UPDATE "pred_nt_train_dataset" SET "DESCRIPTION_NEW" = REGEXP_REPLACE("DESCRIPTION_NEW", '\s+', ' ', 'g');
UPDATE "pred_nt_train_dataset" SET "DESCRIPTION_NEW" = REGEXP_REPLACE("DESCRIPTION_NEW", '[@#&^%$!+=<>?\[\]{}|`~]', ' ', 'g');
UPDATE "pred_nt_train_dataset" SET "DESCRIPTION_NEW" = TRIM("DESCRIPTION_NEW");


----------------------------------------------------------------------------------------------------
-- 3️  TOKENIZE & MAP ABBREVIATIONS
--      - Split description text into words
--      - Map acronyms using GS1 description guideline
--      - Remove stop words using custom stop word library
----------------------------------------------------------------------------------------------------

-- Initialize sequence for token ordering
DROP SEQUENCE IF EXISTS cat_seq;
CREATE SEQUENCE cat_seq;

-- Create a temporary table to hold tokenized words
DROP TABLE IF EXISTS "pred_nt_train_dataset_Temp";
CREATE TABLE "pred_nt_train_dataset_Temp" AS
SELECT 
    NEXTVAL('cat_seq') AS "STT",
    "ID",
    "DESCRIPTION_NEW",
    REGEXP_SPLIT_TO_TABLE("DESCRIPTION_NEW", ' ') AS "Word",
    ''::TEXT AS "Word_New"
FROM "pred_nt_train_dataset";

-- Map abbreviations to their full forms using GS1 Guideline table
UPDATE "pred_nt_train_dataset_Temp" a
SET "Word_New" = b."Word"
FROM "GS1_Product_Description_Guideline" b
WHERE a."Word" = b."Acronym" AND LENGTH(b."Acronym") > 1;

-- Keep original word if no mapping found
UPDATE "pred_nt_train_dataset_Temp"
SET "Word_New" = "Word"
WHERE "Word_New" = '';

-- Remove stop words from mapped text
UPDATE "pred_nt_train_dataset_Temp" a
SET "Word_New" = ''
FROM "Lib_stop_word" b
WHERE a."Word_New" = b."stop_word";


----------------------------------------------------------------------------------------------------
-- 4️  REBUILD CLEANED DESCRIPTION
--      - Recombine cleaned tokens into final text
--      - Remove duplicate words and normalize spaces
----------------------------------------------------------------------------------------------------
DROP TABLE IF EXISTS "pred_nt_train_dataset_Temp1";
CREATE TABLE "pred_nt_train_dataset_Temp1" AS
SELECT 
    "ID",
    "DESCRIPTION_NEW",
    STRING_AGG("Word_New", ' ') AS "DESCRIPTION_TRANSFORM"
FROM (
    SELECT * FROM "pred_nt_train_dataset_Temp"
    ORDER BY "ID", "STT"::INT
) a
GROUP BY "ID", "DESCRIPTION_NEW";

-- Update main table with transformed description
UPDATE "pred_nt_train_dataset" a
SET "DESCRIPTION_NEW" = b."DESCRIPTION_TRANSFORM"
FROM "pred_nt_train_dataset_Temp1" b
WHERE a."ID" = b."ID";

-- Apply deduplication and normalization functions
UPDATE "pred_nt_train_dataset" SET "DESCRIPTION_NEW" = REMOVE_DUP_WORD(TRIM("DESCRIPTION_NEW"), ' ');
UPDATE "pred_nt_train_dataset" SET "DESCRIPTION_NEW" = TRIM("DESCRIPTION_NEW");
UPDATE "pred_nt_train_dataset" 
SET "DESCRIPTION_NEW" = 'UNKNOWN' 
WHERE "DESCRIPTION_NEW" = '' OR "DESCRIPTION_NEW" IS NULL;


----------------------------------------------------------------------------------------------------
-- 5️  CLEAN CATNUM PATTERNS WITHIN DESCRIPTION
--      - Standardize manufacturer catalog number (MFRCATNUM)
--      - Remove any repeated CATNUM patterns from the description
----------------------------------------------------------------------------------------------------
ALTER TABLE "pred_nt_train_dataset"
    ADD "MFRCATNUM_C" VARCHAR DEFAULT '',
    ADD "DESCRIPTION_C" VARCHAR DEFAULT '';

-- Clean MFRCATNUM (remove non-alphanumeric characters)
UPDATE "pred_nt_train_dataset"
SET "MFRCATNUM_C" = UPPER(REGEXP_REPLACE("MFRCATNUM", '[^a-zA-Z0-9]+', '', 'g'));

-- Clean description and remove CATNUM occurrences
UPDATE "pred_nt_train_dataset"
SET "DESCRIPTION_C" = SET_BLANK_BETWEEN_NUM_TEXT(
    REPLACE(
        UPPER(REGEXP_REPLACE("DESCRIPTION_NEW", '[^a-zA-Z0-9./ ]+', '', 'g')),
        "MFRCATNUM_C",
        ''
    )
);


----------------------------------------------------------------------------------------------------
-- 6️  EXPORT FINAL CLEANED DATASET
--      Export the fully cleaned and transformed table to CSV for external processing
----------------------------------------------------------------------------------------------------
COPY (
    SELECT * FROM "pred_nt_train_dataset"
)
TO './pred_nt_train_dataset.csv'
WITH CSV HEADER DELIMITER E'\t';
