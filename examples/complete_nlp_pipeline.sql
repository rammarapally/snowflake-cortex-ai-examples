-- ============================================================================
-- Snowflake Cortex AI - Complete End-to-End NLP Pipeline
-- ============================================================================
-- Production-ready example combining multiple Cortex AI functions
-- in a comprehensive, real-world scenario
-- Author: Ram Marapally (https://github.com/rammarapally)
-- ============================================================================

-- ============================================================================
-- SETUP: Database and Schema Configuration
-- ============================================================================

CREATE DATABASE IF NOT EXISTS cortex_ai_demo;
CREATE SCHEMA IF NOT EXISTS cortex_ai_demo.complete_pipeline;
USE DATABASE cortex_ai_demo;
USE SCHEMA complete_pipeline;

-- ============================================================================
-- PHASE 1: CREATE SOURCE TABLES
-- ============================================================================

-- Main input table for customer feedback
CREATE OR REPLACE TABLE raw_customer_feedback (
    feedback_id INT PRIMARY KEY,
    customer_id INT,
    feedback_category VARCHAR,
    feedback_text VARCHAR,
    original_language VARCHAR,
    created_date TIMESTAMP,
    processed_flag BOOLEAN DEFAULT FALSE
);

-- Insert comprehensive sample data
INSERT INTO raw_customer_feedback VALUES
(1001, 5001, 'product', 'Excellent product! Very satisfied with quality and features.', 'en', '2024-01-20 10:00:00', FALSE),
(1002, 5002, 'support', 'Horrible customer service. Waited 2 hours with no help.', 'en', '2024-01-20 11:30:00', FALSE),
(1003, 5003, 'billing', 'I was charged incorrectly. Please fix my invoice.', 'en', '2024-01-20 12:45:00', FALSE),
(1004, 5004, 'product', 'Good value for money. Would recommend to friends.', 'en', '2024-01-20 14:15:00', FALSE),
(1005, 5005, 'feature', 'Please add dark mode support. It would be great!', 'en', '2024-01-20 15:30:00', FALSE),
(1006, 5006, 'product', 'Disappointed with the quality. Expected better.', 'en', '2024-01-20 16:45:00', FALSE),
(1007, 5007, 'support', 'Amazing support team! Quick response and helpful.', 'en', '2024-01-20 17:00:00', FALSE),
(1008, 5008, 'billing', 'Invoice looks correct. Thank you for the refund.', 'en', '2024-01-20 18:15:00', FALSE),
(1009, 5009, 'product', 'Product works as advertised. Happy with purchase.', 'en', '2024-01-20 19:30:00', FALSE),
(1010, 5010, 'other', 'Just wanted to say thanks for the great service!', 'en', '2024-01-20 20:45:00', FALSE);

-- ============================================================================
-- PHASE 2: CREATE RESULTS TABLES FOR PIPELINE STAGES
-- ============================================================================

-- Stage 1: Classification Results
CREATE OR REPLACE TABLE classification_results (
    classification_id INT AUTOINCREMENT,
    feedback_id INT,
    customer_id INT,
    original_text VARCHAR,
    detected_category VARCHAR,
    category_confidence FLOAT,
    secondary_category VARCHAR,
    secondary_confidence FLOAT,
    processing_timestamp TIMESTAMP DEFAULT CURRENT_TIMESTAMP(),
    FOREIGN KEY (feedback_id) REFERENCES raw_customer_feedback(feedback_id)
);

-- Stage 2: Sentiment Analysis Results
CREATE OR REPLACE TABLE sentiment_results (
    sentiment_id INT AUTOINCREMENT,
    feedback_id INT,
    customer_id INT,
    sentiment_score FLOAT,
    sentiment_label VARCHAR,
    confidence_level VARCHAR,
    processing_timestamp TIMESTAMP DEFAULT CURRENT_TIMESTAMP(),
    FOREIGN KEY (feedback_id) REFERENCES raw_customer_feedback(feedback_id)
);

-- Stage 3: Summarization Results (for long feedback)
CREATE OR REPLACE TABLE summarization_results (
    summary_id INT AUTOINCREMENT,
    feedback_id INT,
    original_text VARCHAR,
    original_length INT,
    generated_summary VARCHAR,
    summary_length INT,
    compression_ratio FLOAT,
    processing_timestamp TIMESTAMP DEFAULT CURRENT_TIMESTAMP(),
    FOREIGN KEY (feedback_id) REFERENCES raw_customer_feedback(feedback_id)
);

-- Stage 4: Translation Results (if non-English)
CREATE OR REPLACE TABLE translation_results (
    translation_id INT AUTOINCREMENT,
    feedback_id INT,
    original_language VARCHAR,
    original_text VARCHAR,
    translated_text VARCHAR,
    target_language VARCHAR,
    processing_timestamp TIMESTAMP DEFAULT CURRENT_TIMESTAMP(),
    FOREIGN KEY (feedback_id) REFERENCES raw_customer_feedback(feedback_id)
);

-- Stage 5: Answer Extraction Results
CREATE OR REPLACE TABLE answer_extraction_results (
    extraction_id INT AUTOINCREMENT,
    feedback_id INT,
    question VARCHAR,
    extracted_answer VARCHAR,
    confidence_score FLOAT,
    processing_timestamp TIMESTAMP DEFAULT CURRENT_TIMESTAMP(),
    FOREIGN KEY (feedback_id) REFERENCES raw_customer_feedback(feedback_id)
);

-- Final consolidated results table
CREATE OR REPLACE TABLE pipeline_results (
    result_id INT AUTOINCREMENT,
    feedback_id INT,
    customer_id INT,
    original_text VARCHAR,
    detected_category VARCHAR,
    sentiment_score FLOAT,
    sentiment_label VARCHAR,
    summary VARCHAR,
    key_issue VARCHAR,
    processing_status VARCHAR,
    processing_timestamp TIMESTAMP DEFAULT CURRENT_TIMESTAMP(),
    PRIMARY KEY (feedback_id)
);

-- ============================================================================
-- PHASE 3: BUILD THE COMPLETE NLP PIPELINE
-- ============================================================================

CREATE OR REPLACE PROCEDURE execute_complete_nlp_pipeline()
RETURNS TABLE (
    stage_name VARCHAR,
    records_processed INT,
    processing_time_ms INT,
    status VARCHAR
)
LANGUAGE SQL
AS
$$
DECLARE
    v_stage_count INT;
    v_start_time TIMESTAMP;
    v_processing_time INT;
BEGIN
    -- STAGE 1: TEXT CLASSIFICATION
    SET v_start_time = CURRENT_TIMESTAMP();

    INSERT INTO classification_results (
        feedback_id,
        customer_id,
        original_text,
        detected_category,
        category_confidence,
        secondary_category,
        secondary_confidence
    )
    SELECT
        rcf.feedback_id,
        rcf.customer_id,
        rcf.feedback_text,
        CLASSIFY_TEXT(
            rcf.feedback_text,
            ['product', 'support', 'billing', 'feature', 'other']
        )['category'] as detected_category,
        CLASSIFY_TEXT(
            rcf.feedback_text,
            ['product', 'support', 'billing', 'feature', 'other']
        )['confidence'] as category_confidence,
        CLASSIFY_TEXT(
            rcf.feedback_text,
            ['product', 'support', 'billing', 'feature', 'other']
        )['secondary_category'] as secondary_category,
        CLASSIFY_TEXT(
            rcf.feedback_text,
            ['product', 'support', 'billing', 'feature', 'other']
        )['secondary_confidence'] as secondary_confidence
    FROM raw_customer_feedback rcf
    WHERE rcf.processed_flag = FALSE;

    SET v_stage_count = ROW_COUNT();
    SET v_processing_time = DATEDIFF('ms', v_start_time, CURRENT_TIMESTAMP());

    INSERT INTO DUAL VALUES ('Classification', v_stage_count, v_processing_time, 'Completed');

    -- STAGE 2: SENTIMENT ANALYSIS
    SET v_start_time = CURRENT_TIMESTAMP();

    INSERT INTO sentiment_results (
        feedback_id,
        customer_id,
        sentiment_score,
        sentiment_label,
        confidence_level
    )
    SELECT
        rcf.feedback_id,
        rcf.customer_id,
        SENTIMENT(rcf.feedback_text) as sentiment_score,
        CASE
            WHEN SENTIMENT(rcf.feedback_text) >= 0.5 THEN 'Positive'
            WHEN SENTIMENT(rcf.feedback_text) <= -0.5 THEN 'Negative'
            ELSE 'Neutral'
        END as sentiment_label,
        CASE
            WHEN ABS(SENTIMENT(rcf.feedback_text)) >= 0.7 THEN 'High'
            WHEN ABS(SENTIMENT(rcf.feedback_text)) >= 0.4 THEN 'Medium'
            ELSE 'Low'
        END as confidence_level
    FROM raw_customer_feedback rcf
    WHERE rcf.processed_flag = FALSE;

    SET v_stage_count = ROW_COUNT();
    SET v_processing_time = DATEDIFF('ms', v_start_time, CURRENT_TIMESTAMP());

    INSERT INTO DUAL VALUES ('Sentiment Analysis', v_stage_count, v_processing_time, 'Completed');

    -- STAGE 3: SUMMARIZATION (for longer feedback)
    SET v_start_time = CURRENT_TIMESTAMP();

    INSERT INTO summarization_results (
        feedback_id,
        original_text,
        original_length,
        generated_summary,
        summary_length,
        compression_ratio
    )
    SELECT
        rcf.feedback_id,
        rcf.feedback_text,
        LENGTH(rcf.feedback_text),
        SUMMARIZE(rcf.feedback_text),
        LENGTH(SUMMARIZE(rcf.feedback_text)),
        ROUND((1.0 - (LENGTH(SUMMARIZE(rcf.feedback_text)) / NULLIF(LENGTH(rcf.feedback_text), 0))) * 100, 2)
    FROM raw_customer_feedback rcf
    WHERE rcf.processed_flag = FALSE
        AND LENGTH(TRIM(rcf.feedback_text)) > 100;

    SET v_stage_count = ROW_COUNT();
    SET v_processing_time = DATEDIFF('ms', v_start_time, CURRENT_TIMESTAMP());

    INSERT INTO DUAL VALUES ('Summarization', v_stage_count, v_processing_time, 'Completed');

    -- STAGE 4: TRANSLATION (for non-English)
    SET v_start_time = CURRENT_TIMESTAMP();

    INSERT INTO translation_results (
        feedback_id,
        original_language,
        original_text,
        translated_text,
        target_language
    )
    SELECT
        rcf.feedback_id,
        rcf.original_language,
        rcf.feedback_text,
        TRANSLATE(rcf.feedback_text, rcf.original_language, 'en'),
        'en'
    FROM raw_customer_feedback rcf
    WHERE rcf.processed_flag = FALSE
        AND rcf.original_language != 'en';

    SET v_stage_count = ROW_COUNT();
    SET v_processing_time = DATEDIFF('ms', v_start_time, CURRENT_TIMESTAMP());

    INSERT INTO DUAL VALUES ('Translation', v_stage_count, v_processing_time, 'Completed');

    -- STAGE 5: ANSWER EXTRACTION (extract key information)
    SET v_start_time = CURRENT_TIMESTAMP();

    INSERT INTO answer_extraction_results (
        feedback_id,
        question,
        extracted_answer,
        confidence_score
    )
    SELECT
        rcf.feedback_id,
        'What is the main issue or compliment?',
        EXTRACT_ANSWER(rcf.feedback_text, 'What is the main issue or compliment?'),
        0.85  -- Assuming high confidence for extraction
    FROM raw_customer_feedback rcf
    WHERE rcf.processed_flag = FALSE;

    SET v_stage_count = ROW_COUNT();
    SET v_processing_time = DATEDIFF('ms', v_start_time, CURRENT_TIMESTAMP());

    INSERT INTO DUAL VALUES ('Answer Extraction', v_stage_count, v_processing_time, 'Completed');

    -- STAGE 6: CONSOLIDATE RESULTS
    SET v_start_time = CURRENT_TIMESTAMP();

    INSERT INTO pipeline_results (
        feedback_id,
        customer_id,
        original_text,
        detected_category,
        sentiment_score,
        sentiment_label,
        summary,
        key_issue,
        processing_status
    )
    SELECT
        rcf.feedback_id,
        rcf.customer_id,
        rcf.feedback_text,
        cr.detected_category,
        sr.sentiment_score,
        sr.sentiment_label,
        COALESCE(smr.generated_summary, SUBSTRING(rcf.feedback_text, 1, 100)) as summary,
        aer.extracted_answer,
        'Completed'
    FROM raw_customer_feedback rcf
    LEFT JOIN classification_results cr ON rcf.feedback_id = cr.feedback_id
    LEFT JOIN sentiment_results sr ON rcf.feedback_id = sr.feedback_id
    LEFT JOIN summarization_results smr ON rcf.feedback_id = smr.feedback_id
    LEFT JOIN answer_extraction_results aer ON rcf.feedback_id = aer.feedback_id
    WHERE rcf.processed_flag = FALSE;

    SET v_stage_count = ROW_COUNT();
    SET v_processing_time = DATEDIFF('ms', v_start_time, CURRENT_TIMESTAMP());

    INSERT INTO DUAL VALUES ('Results Consolidation', v_stage_count, v_processing_time, 'Completed');

    -- Update processing flag
    UPDATE raw_customer_feedback
    SET processed_flag = TRUE
    WHERE processed_flag = FALSE;

END
$$;

-- ============================================================================
-- PHASE 4: EXECUTE THE PIPELINE
-- ============================================================================

CALL execute_complete_nlp_pipeline();

-- ============================================================================
-- PHASE 5: COMPREHENSIVE ANALYSIS AND REPORTING
-- ============================================================================

-- Report 1: Overall Pipeline Results
SELECT
    'Total Feedback Processed' as metric,
    COUNT(*) as value,
    CURRENT_TIMESTAMP() as report_generated
FROM pipeline_results
UNION ALL
SELECT
    'Positive Sentiment',
    COUNT(*),
    CURRENT_TIMESTAMP()
FROM pipeline_results
WHERE sentiment_label = 'Positive'
UNION ALL
SELECT
    'Negative Sentiment',
    COUNT(*),
    CURRENT_TIMESTAMP()
FROM pipeline_results
WHERE sentiment_label = 'Negative'
UNION ALL
SELECT
    'Neutral Sentiment',
    COUNT(*),
    CURRENT_TIMESTAMP()
FROM pipeline_results
WHERE sentiment_label = 'Neutral';

-- Report 2: Sentiment by Category
SELECT
    detected_category,
    sentiment_label,
    COUNT(*) as count,
    ROUND(AVG(sentiment_score), 3) as avg_sentiment,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (PARTITION BY detected_category), 1) as percentage_in_category
FROM pipeline_results
GROUP BY detected_category, sentiment_label
ORDER BY detected_category, COUNT(*) DESC;

-- Report 3: Detailed Pipeline Output
SELECT
    result_id,
    feedback_id,
    customer_id,
    SUBSTRING(original_text, 1, 60) as feedback_summary,
    detected_category,
    sentiment_score,
    sentiment_label,
    SUBSTRING(summary, 1, 80) as generated_summary,
    SUBSTRING(key_issue, 1, 80) as extracted_key_issue,
    processing_timestamp
FROM pipeline_results
ORDER BY result_id;

-- Report 4: Quality Metrics
SELECT
    'Classification Accuracy' as metric,
    COUNT(*) as total,
    COUNT(CASE WHEN category_confidence >= 0.8 THEN 1 END) as high_confidence,
    ROUND(COUNT(CASE WHEN category_confidence >= 0.8 THEN 1 END) * 100.0 / COUNT(*), 2) as high_confidence_percentage
FROM classification_results
UNION ALL
SELECT
    'Sentiment Confidence',
    COUNT(*),
    COUNT(CASE WHEN confidence_level = 'High' THEN 1 END),
    ROUND(COUNT(CASE WHEN confidence_level = 'High' THEN 1 END) * 100.0 / COUNT(*), 2)
FROM sentiment_results;

-- Report 5: Issues Requiring Attention (High Priority)
SELECT
    feedback_id,
    customer_id,
    detected_category,
    sentiment_label,
    sentiment_score,
    SUBSTRING(key_issue, 1, 100) as key_issue,
    CASE
        WHEN sentiment_label = 'Negative' AND detected_category IN ('support', 'billing') THEN 'CRITICAL'
        WHEN sentiment_label = 'Negative' THEN 'HIGH'
        WHEN sentiment_label = 'Neutral' THEN 'MEDIUM'
        ELSE 'LOW'
    END as priority
FROM pipeline_results
WHERE sentiment_label IN ('Negative', 'Neutral')
ORDER BY
    CASE
        WHEN sentiment_label = 'Negative' AND detected_category IN ('support', 'billing') THEN 1
        WHEN sentiment_label = 'Negative' THEN 2
        WHEN sentiment_label = 'Neutral' THEN 3
    END,
    sentiment_score;

-- ============================================================================
-- PHASE 6: CREATE REUSABLE PIPELINE FUNCTION
-- ============================================================================

CREATE OR REPLACE FUNCTION process_feedback_nlp(
    p_feedback_text VARCHAR,
    p_language VARCHAR DEFAULT 'en'
)
RETURNS OBJECT
LANGUAGE SQL
AS
$$
    SELECT OBJECT_CONSTRUCT(
        'original_text', p_feedback_text,
        'language', p_language,
        'classification', OBJECT_CONSTRUCT(
            'category', CLASSIFY_TEXT(p_feedback_text, ['product', 'support', 'billing', 'feature', 'other'])['category'],
            'confidence', CLASSIFY_TEXT(p_feedback_text, ['product', 'support', 'billing', 'feature', 'other'])['confidence']
        ),
        'sentiment', OBJECT_CONSTRUCT(
            'score', SENTIMENT(p_feedback_text),
            'label', CASE
                WHEN SENTIMENT(p_feedback_text) >= 0.5 THEN 'Positive'
                WHEN SENTIMENT(p_feedback_text) <= -0.5 THEN 'Negative'
                ELSE 'Neutral'
            END
        ),
        'summary', CASE
            WHEN LENGTH(p_feedback_text) > 100 THEN SUMMARIZE(p_feedback_text)
            ELSE p_feedback_text
        END,
        'key_issue', EXTRACT_ANSWER(p_feedback_text, 'What is the main issue?'),
        'processing_timestamp', CURRENT_TIMESTAMP()
    ) as result;
$$;

-- Test the reusable function
CALL process_feedback_nlp('The product quality is excellent, best purchase ever!');

-- ============================================================================
-- PHASE 7: ADVANCED ANALYTICS
-- ============================================================================

-- Customer Satisfaction Score (CSS) by Category
CREATE OR REPLACE VIEW customer_satisfaction_view AS
SELECT
    detected_category,
    COUNT(*) as total_feedback,
    COUNT(CASE WHEN sentiment_label = 'Positive' THEN 1 END) as positive_count,
    COUNT(CASE WHEN sentiment_label = 'Negative' THEN 1 END) as negative_count,
    COUNT(CASE WHEN sentiment_label = 'Neutral' THEN 1 END) as neutral_count,
    ROUND(
        (COUNT(CASE WHEN sentiment_label = 'Positive' THEN 1 END) * 100.0 / COUNT(*)),
        1
    ) as positive_percentage,
    ROUND(AVG(sentiment_score), 3) as average_sentiment_score,
    CASE
        WHEN ROUND(AVG(sentiment_score), 3) >= 0.5 THEN 'Excellent'
        WHEN ROUND(AVG(sentiment_score), 3) >= 0.2 THEN 'Good'
        WHEN ROUND(AVG(sentiment_score), 3) >= -0.2 THEN 'Fair'
        ELSE 'Poor'
    END as satisfaction_rating
FROM pipeline_results
GROUP BY detected_category
ORDER BY average_sentiment_score DESC;

-- View satisfaction metrics
SELECT * FROM customer_satisfaction_view;

-- ============================================================================
-- PHASE 8: COST ANALYSIS
-- ============================================================================

-- Calculate pipeline costs
SELECT
    'SENTIMENT' as function_used,
    COUNT(*) as rows_processed,
    ROUND(COUNT(*) * 0.000006, 4) as estimated_cost_usd,
    CURRENT_TIMESTAMP() as calculation_time
FROM sentiment_results
UNION ALL
SELECT
    'CLASSIFY_TEXT',
    COUNT(*),
    ROUND(COUNT(*) * 0.000006, 4),
    CURRENT_TIMESTAMP()
FROM classification_results
UNION ALL
SELECT
    'SUMMARIZE',
    COUNT(*),
    ROUND(COUNT(*) * 0.000012, 4),
    CURRENT_TIMESTAMP()
FROM summarization_results
UNION ALL
SELECT
    'EXTRACT_ANSWER',
    COUNT(*),
    ROUND(COUNT(*) * 0.000012, 4),
    CURRENT_TIMESTAMP()
FROM answer_extraction_results
ORDER BY estimated_cost_usd DESC;

-- Total pipeline cost
SELECT
    'Complete Pipeline' as operation,
    (SELECT COUNT(*) FROM sentiment_results) +
    (SELECT COUNT(*) FROM classification_results) as total_operations,
    ROUND(
        (SELECT COUNT(*) FROM sentiment_results) * 0.000006 +
        (SELECT COUNT(*) FROM classification_results) * 0.000006 +
        (SELECT COUNT(*) FROM summarization_results) * 0.000012 +
        (SELECT COUNT(*) FROM answer_extraction_results) * 0.000012,
        4
    ) as total_cost_usd,
    CURRENT_TIMESTAMP() as report_time;

-- ============================================================================
-- PHASE 9: PERFORMANCE METRICS
-- ============================================================================

-- Query execution monitoring
SELECT
    query_id,
    query_text,
    CASE
        WHEN query_text ILIKE '%SENTIMENT%' THEN 'Sentiment'
        WHEN query_text ILIKE '%CLASSIFY_TEXT%' THEN 'Classification'
        WHEN query_text ILIKE '%SUMMARIZE%' THEN 'Summarization'
        WHEN query_text ILIKE '%EXTRACT_ANSWER%' THEN 'Answer Extraction'
        ELSE 'Other'
    END as operation_type,
    execution_time / 1000.0 as execution_seconds,
    rows_produced,
    start_time
FROM TABLE(information_schema.query_history())
WHERE query_text ILIKE ANY ('%SENTIMENT%', '%CLASSIFY_TEXT%', '%SUMMARIZE%', '%EXTRACT_ANSWER%')
    AND start_time >= CURRENT_TIMESTAMP - INTERVAL '24 hours'
ORDER BY execution_time DESC
LIMIT 20;

-- ============================================================================
-- CLEANUP AND RESET PROCEDURES
-- ============================================================================

-- Reset pipeline for re-processing (uncomment to use)
-- UPDATE raw_customer_feedback SET processed_flag = FALSE;
-- TRUNCATE TABLE pipeline_results;
-- TRUNCATE TABLE classification_results;
-- TRUNCATE TABLE sentiment_results;
-- TRUNCATE TABLE summarization_results;
-- TRUNCATE TABLE translation_results;
-- TRUNCATE TABLE answer_extraction_results;

-- ============================================================================
-- PRODUCTION DEPLOYMENT CHECKLIST
-- ============================================================================
-- [ ] Backup source data before processing
-- [ ] Monitor pipeline execution time
-- [ ] Verify all results are populated
-- [ ] Review cost estimates
-- [ ] Set up error handling and alerts
-- [ ] Create scheduled tasks for batch processing
-- [ ] Document pipeline parameters and assumptions
-- [ ] Set up monitoring dashboard
-- [ ] Configure backup procedures
-- [ ] Test rollback procedures

-- ============================================================================
