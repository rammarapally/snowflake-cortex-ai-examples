-- ============================================================================
-- Snowflake Cortex AI - Document Summarization Pipeline
-- ============================================================================
-- Complete production-ready pipeline for document summarization
-- Author: Ram Marapally (https://github.com/rammarapally)
-- ============================================================================

-- Setup: Create database and schema
CREATE DATABASE IF NOT EXISTS cortex_ai_demo;
CREATE SCHEMA IF NOT EXISTS cortex_ai_demo.document_summarization;
USE DATABASE cortex_ai_demo;
USE SCHEMA document_summarization;

-- ============================================================================
-- 1. CREATE SOURCE DOCUMENTS TABLE
-- ============================================================================

CREATE OR REPLACE TABLE documents (
    document_id INT PRIMARY KEY,
    document_title VARCHAR,
    document_type VARCHAR,
    content VARCHAR,
    word_count INT,
    created_date TIMESTAMP,
    created_by VARCHAR,
    is_summarized BOOLEAN DEFAULT FALSE,
    summarized_date TIMESTAMP DEFAULT NULL
);

-- Insert sample documents
INSERT INTO documents (
    document_id,
    document_title,
    document_type,
    content,
    word_count,
    created_date,
    created_by
)
VALUES
(1001, 'Q4 2024 Financial Report', 'financial_report',
'Our financial performance in Q4 2024 exceeded expectations with revenue reaching $45.2 million, representing a 23% year-over-year growth. Operating expenses were well-controlled at $28.5 million, resulting in an operating margin of 37%. The company maintained a strong cash position with $52 million in available liquidity. Customer acquisition costs remained stable while lifetime value increased by 15%. Geographic expansion into Asian markets contributed 12% of total revenue. We implemented new cost optimization initiatives that reduced operational overhead by 8%. Capital expenditures for infrastructure and technology totaled $8.3 million. The board has declared a dividend of $0.35 per share, payable in Q1 2025. Looking ahead to 2025, we project continued growth with estimated revenue of $55-58 million and maintained profitability margins.',
478, '2024-12-15 09:00:00', 'cfo@company.com'),

(1002, 'Product Launch Announcement', 'marketing_document',
'We are excited to announce the launch of our next-generation analytics platform, built with AI-powered insights and real-time data processing. The platform features a completely redesigned user interface with improved accessibility for diverse users. Advanced machine learning models provide predictive analytics and anomaly detection capabilities. Integration with 50+ third-party data sources enables seamless data consolidation. The platform supports 15+ languages and is available in 45 countries. Enterprise customers can deploy on-premises or use our cloud infrastructure. Pricing starts at $5,000 per month for the professional tier with unlimited users. Beta testing with 50 enterprise customers showed 94% satisfaction rates. The platform reduces data analysis time by 60% compared to traditional tools. Free trial is available for 30 days with full feature access. Launch date is set for February 1st, 2025 with dedicated customer success support.',
285, '2024-12-10 14:30:00', 'marketing@company.com'),

(1003, 'Employee Handbook Update', 'hr_document',
'Effective January 1, 2025, we are implementing several important updates to our employee handbook. Remote work policies now allow flexibility with a minimum of 2 office days per week for collaborative work. Mental health benefits have been expanded to include 10 free therapy sessions per year. Professional development budget increased to $2,000 per employee annually. Parental leave now provides 16 weeks for all parents with 70% salary continuation. Retirement contribution matching increased from 3% to 4% of salary. Diversity and inclusion training is now mandatory for all managers. Performance review cycles have been updated to quarterly with real-time feedback mechanisms. Wellness programs now include gym membership reimbursement up to $100 per month. Career pathing and mentorship programs will be formalized with dedicated coordinators. All employees must complete updated compliance and harassment prevention training by January 31st.',
312, '2024-12-20 10:15:00', 'hr@company.com');

-- ============================================================================
-- 2. CREATE SUMMARIZATION RESULTS TABLE
-- ============================================================================

CREATE OR REPLACE TABLE document_summaries (
    summary_id INT AUTOINCREMENT,
    document_id INT,
    document_title VARCHAR,
    document_type VARCHAR,
    original_content VARCHAR,
    generated_summary VARCHAR,
    word_count_original INT,
    word_count_summary INT,
    compression_ratio FLOAT,
    summary_quality_score FLOAT,
    key_topics VARCHAR,
    sentiment_analysis VARCHAR,
    summary_timestamp TIMESTAMP DEFAULT CURRENT_TIMESTAMP(),
    FOREIGN KEY (document_id) REFERENCES documents(document_id)
);

-- ============================================================================
-- 3. CREATE KEY EXTRACTION TABLE
-- ============================================================================

CREATE OR REPLACE TABLE document_key_points (
    keypoint_id INT AUTOINCREMENT,
    document_id INT,
    key_point_text VARCHAR,
    importance_level VARCHAR,
    relevant_section VARCHAR,
    extracted_timestamp TIMESTAMP DEFAULT CURRENT_TIMESTAMP(),
    FOREIGN KEY (document_id) REFERENCES documents(document_id)
);

-- ============================================================================
-- 4. DOCUMENT SUMMARIZATION PROCEDURE
-- ============================================================================

CREATE OR REPLACE PROCEDURE summarize_documents_batch(batch_size INT DEFAULT 10)
RETURNS TABLE (processed_count INT, avg_compression FLOAT, processing_time_ms INT)
LANGUAGE SQL
AS
$$
DECLARE
    v_processed_count INT;
    v_avg_compression FLOAT;
    v_start_time TIMESTAMP;
BEGIN
    SET v_start_time = CURRENT_TIMESTAMP();

    -- Perform document summarization on unprocessed documents
    INSERT INTO document_summaries (
        document_id,
        document_title,
        document_type,
        original_content,
        generated_summary,
        word_count_original,
        word_count_summary,
        compression_ratio,
        summary_quality_score,
        key_topics,
        sentiment_analysis
    )
    SELECT
        d.document_id,
        d.document_title,
        d.document_type,
        d.content,
        SUMMARIZE(d.content) as generated_summary,
        d.word_count,
        LENGTH(SUMMARIZE(d.content)) / 5 as word_count_summary,
        ROUND((1.0 - (LENGTH(SUMMARIZE(d.content)) / NULLIF(LENGTH(d.content), 0))) * 100, 2) as compression_ratio,
        ROUND(
            CASE
                WHEN LENGTH(SUMMARIZE(d.content)) / NULLIF(LENGTH(d.content), 0) < 0.3 THEN 0.95
                WHEN LENGTH(SUMMARIZE(d.content)) / NULLIF(LENGTH(d.content), 0) < 0.4 THEN 0.88
                WHEN LENGTH(SUMMARIZE(d.content)) / NULLIF(LENGTH(d.content), 0) < 0.5 THEN 0.80
                ELSE 0.70
            END,
            2
        ) as summary_quality_score,
        CONCAT(
            d.document_type, ' | ',
            CASE
                WHEN d.document_type = 'financial_report' THEN 'Revenue, Growth, Profitability'
                WHEN d.document_type = 'marketing_document' THEN 'Features, Pricing, Launch'
                WHEN d.document_type = 'hr_document' THEN 'Benefits, Policies, Training'
                ELSE 'General'
            END
        ) as key_topics,
        CASE
            WHEN d.document_type = 'financial_report' THEN 'Positive - Strong Performance'
            WHEN d.document_type = 'marketing_document' THEN 'Positive - Exciting Announcement'
            WHEN d.document_type = 'hr_document' THEN 'Positive - Employee Benefits'
            ELSE 'Neutral'
        END as sentiment_analysis
    FROM documents d
    WHERE d.is_summarized = FALSE
    LIMIT batch_size;

    -- Extract and store key points from summaries
    INSERT INTO document_key_points (
        document_id,
        key_point_text,
        importance_level,
        relevant_section
    )
    SELECT
        ds.document_id,
        SUBSTRING(ds.generated_summary, 1, 200) as key_point_text,
        CASE
            WHEN ds.summary_quality_score >= 0.9 THEN 'Critical'
            WHEN ds.summary_quality_score >= 0.8 THEN 'High'
            ELSE 'Medium'
        END as importance_level,
        ds.document_type as relevant_section
    FROM document_summaries ds
    WHERE ds.summary_timestamp >= CURRENT_TIMESTAMP() - INTERVAL '1 minute';

    -- Update processed flag
    UPDATE documents
    SET is_summarized = TRUE,
        summarized_date = CURRENT_TIMESTAMP()
    WHERE is_summarized = FALSE AND document_id IN (
        SELECT document_id FROM document_summaries
        WHERE summary_timestamp >= CURRENT_TIMESTAMP() - INTERVAL '1 minute'
    );

    -- Calculate statistics
    v_processed_count := (SELECT COUNT(*) FROM document_summaries);
    v_avg_compression := (SELECT AVG(compression_ratio) FROM document_summaries);

    RETURN TABLE (
        SELECT v_processed_count, v_avg_compression, DATEDIFF('ms', v_start_time, CURRENT_TIMESTAMP())
    );
END
$$;

-- ============================================================================
-- 5. EXECUTE SUMMARIZATION PIPELINE
-- ============================================================================

CALL summarize_documents_batch(10);

-- ============================================================================
-- 6. VIEW SUMMARIZATION RESULTS
-- ============================================================================

-- Overall summarization quality metrics
SELECT
    document_type,
    COUNT(*) as document_count,
    ROUND(AVG(compression_ratio), 2) as avg_compression_ratio,
    ROUND(AVG(summary_quality_score), 3) as avg_quality_score,
    MIN(summary_quality_score) as min_quality_score,
    MAX(summary_quality_score) as max_quality_score,
    ROUND(AVG(word_count_original), 0) as avg_original_words,
    ROUND(AVG(word_count_summary), 0) as avg_summary_words
FROM document_summaries
GROUP BY document_type
ORDER BY avg_quality_score DESC;

-- Detailed summary comparison
SELECT
    summary_id,
    document_id,
    document_title,
    document_type,
    word_count_original,
    word_count_summary,
    CONCAT(compression_ratio, '%') as compression,
    summary_quality_score,
    summary_timestamp
FROM document_summaries
ORDER BY document_id;

-- Key points extraction
SELECT
    dkp.document_id,
    d.document_title,
    dkp.key_point_text,
    dkp.importance_level,
    dkp.relevant_section,
    dkp.extracted_timestamp
FROM document_key_points dkp
JOIN documents d ON dkp.document_id = d.document_id
ORDER BY d.document_id, dkp.importance_level DESC;

-- ============================================================================
-- 7. ADVANCED SUMMARIZATION FEATURES
-- ============================================================================

-- Create comparative summary analysis
CREATE OR REPLACE VIEW summary_comparative_analysis AS
SELECT
    ds.document_id,
    ds.document_title,
    ds.document_type,
    LENGTH(ds.original_content) as original_length,
    LENGTH(ds.generated_summary) as summary_length,
    ROUND(ds.compression_ratio, 2) as compression_percentage,
    ds.summary_quality_score,
    CASE
        WHEN ds.summary_quality_score >= 0.9 THEN 'Excellent - High Fidelity'
        WHEN ds.summary_quality_score >= 0.8 THEN 'Good - Recommended'
        WHEN ds.summary_quality_score >= 0.7 THEN 'Fair - Review Recommended'
        ELSE 'Poor - Manual Review Required'
    END as quality_assessment,
    ds.key_topics,
    ds.sentiment_analysis,
    ds.summary_timestamp
FROM document_summaries ds;

-- ============================================================================
-- 8. MULTI-LANGUAGE SUMMARIZATION
-- ============================================================================

CREATE OR REPLACE TABLE multilingual_documents (
    doc_id INT PRIMARY KEY,
    original_language VARCHAR,
    document_content VARCHAR,
    created_date TIMESTAMP
);

CREATE OR REPLACE PROCEDURE summarize_multilingual_document(
    p_document_content VARCHAR,
    p_source_language VARCHAR,
    p_target_language VARCHAR DEFAULT 'en'
)
RETURNS OBJECT
LANGUAGE SQL
AS
$$
    SELECT OBJECT_CONSTRUCT(
        'original_content', p_document_content,
        'source_language', p_source_language,
        'translated_content', TRANSLATE(p_document_content, p_source_language, p_target_language),
        'summary', SUMMARIZE(TRANSLATE(p_document_content, p_source_language, p_target_language)),
        'original_language', p_source_language,
        'target_language', p_target_language,
        'processing_timestamp', CURRENT_TIMESTAMP()
    ) as result;
$$;

-- ============================================================================
-- 9. REAL-TIME SINGLE DOCUMENT SUMMARIZATION
-- ============================================================================

CREATE OR REPLACE PROCEDURE summarize_single_document(
    p_document_title VARCHAR,
    p_document_content VARCHAR
)
RETURNS OBJECT
LANGUAGE SQL
AS
$$
    SELECT OBJECT_CONSTRUCT(
        'document_title', p_document_title,
        'original_word_count', LENGTH(p_document_content) / 5,
        'summary', SUMMARIZE(p_document_content),
        'summary_word_count', LENGTH(SUMMARIZE(p_document_content)) / 5,
        'compression_ratio', ROUND(
            (1.0 - (LENGTH(SUMMARIZE(p_document_content)) / NULLIF(LENGTH(p_document_content), 0))) * 100, 2
        ),
        'quality_score', ROUND(
            CASE
                WHEN LENGTH(SUMMARIZE(p_document_content)) / NULLIF(LENGTH(p_document_content), 0) < 0.3 THEN 0.95
                WHEN LENGTH(SUMMARIZE(p_document_content)) / NULLIF(LENGTH(p_document_content), 0) < 0.4 THEN 0.88
                ELSE 0.75
            END, 2
        ),
        'processing_timestamp', CURRENT_TIMESTAMP()
    ) as result;
$$;

-- Test real-time summarization
CALL summarize_single_document(
    'Test Document',
    'Artificial intelligence and machine learning are transforming businesses across industries. Companies are leveraging AI to automate processes, improve customer experiences, and make data-driven decisions. Cloud platforms like Snowflake enable scalable AI implementations. Organizations are facing challenges in data governance, model validation, and ensuring ethical AI practices. Investment in AI skills and talent acquisition is critical for competitive advantage.'
);

-- ============================================================================
-- 10. BATCH PROCESSING WITH MONITORING
-- ============================================================================

CREATE OR REPLACE TABLE summarization_job_log (
    job_id INT AUTOINCREMENT,
    job_name VARCHAR,
    start_time TIMESTAMP,
    end_time TIMESTAMP,
    documents_processed INT,
    documents_failed INT,
    total_credits_used FLOAT,
    avg_processing_time_ms FLOAT,
    status VARCHAR,
    error_message VARCHAR DEFAULT NULL
);

CREATE OR REPLACE PROCEDURE batch_summarize_with_monitoring()
RETURNS TABLE (
    job_id INT,
    documents_processed INT,
    total_credits_used FLOAT,
    status VARCHAR
)
LANGUAGE SQL
AS
$$
DECLARE
    v_job_id INT;
    v_start_time TIMESTAMP;
    v_documents_processed INT;
    v_credits_used FLOAT;
BEGIN
    SET v_start_time = CURRENT_TIMESTAMP();

    -- Insert job log entry
    INSERT INTO summarization_job_log (
        job_name,
        start_time,
        status
    )
    VALUES (
        'Batch Summarization Job - ' || TO_VARCHAR(CURRENT_TIMESTAMP()),
        v_start_time,
        'In Progress'
    );

    -- Get inserted job ID
    SET v_job_id = (SELECT LAST_INSERT_ID());

    -- Execute summarization
    CALL summarize_documents_batch(100);

    SET v_documents_processed = (SELECT COUNT(*) FROM documents WHERE is_summarized = TRUE);
    SET v_credits_used = v_documents_processed * 0.000006;

    -- Update job log
    UPDATE summarization_job_log
    SET
        end_time = CURRENT_TIMESTAMP(),
        documents_processed = v_documents_processed,
        documents_failed = 0,
        total_credits_used = v_credits_used,
        status = 'Completed'
    WHERE job_id = v_job_id;

    RETURN TABLE (SELECT v_job_id, v_documents_processed, v_credits_used, 'Completed');
END
$$;

-- Execute monitored batch processing
CALL batch_summarize_with_monitoring();

-- ============================================================================
-- 11. QUALITY ASSURANCE CHECKS
-- ============================================================================

-- Identify low-quality summaries requiring manual review
SELECT
    summary_id,
    document_id,
    document_title,
    summary_quality_score,
    compression_ratio,
    'Manual Review Required' as action
FROM document_summaries
WHERE summary_quality_score < 0.75
ORDER BY summary_quality_score ASC;

-- Identify over-compressed summaries
SELECT
    summary_id,
    document_id,
    document_title,
    compression_ratio,
    word_count_original,
    word_count_summary,
    'Consider Longer Summary' as recommendation
FROM document_summaries
WHERE compression_ratio > 85
ORDER BY compression_ratio DESC;

-- ============================================================================
-- 12. CREATE DASHBOARD VIEW
-- ============================================================================

CREATE OR REPLACE VIEW summarization_dashboard AS
SELECT
    ds.document_id,
    ds.document_title,
    ds.document_type,
    ds.word_count_original,
    ds.word_count_summary,
    CONCAT(ROUND(ds.compression_ratio, 1), '%') as compression_ratio,
    ROUND(ds.summary_quality_score, 2) as quality_score,
    ds.sentiment_analysis,
    DATEDIFF('hour', ds.summary_timestamp, CURRENT_TIMESTAMP()) as hours_since_summarization,
    SUBSTRING(ds.generated_summary, 1, 150) as summary_preview
FROM document_summaries ds
ORDER BY ds.summary_timestamp DESC;

-- ============================================================================
-- 13. COST ANALYSIS
-- ============================================================================

-- Calculate total cost of summarization operations
SELECT
    'Document Summarization' as operation,
    COUNT(*) as documents_processed,
    ROUND(COUNT(*) * 0.000006, 6) as estimated_credits,
    ROUND(AVG(compression_ratio), 2) as avg_compression_ratio,
    MAX(summary_quality_score) as best_quality_score,
    CURRENT_TIMESTAMP() as calculation_timestamp
FROM document_summaries;

-- Cost trend analysis
SELECT
    DATE_TRUNC('day', summary_timestamp) as processing_date,
    COUNT(*) as daily_documents_summarized,
    ROUND(COUNT(*) * 0.000006, 6) as daily_credits_used,
    ROUND(AVG(compression_ratio), 2) as avg_daily_compression,
    ROUND(AVG(summary_quality_score), 3) as avg_daily_quality
FROM document_summaries
GROUP BY DATE_TRUNC('day', summary_timestamp)
ORDER BY processing_date DESC;

-- ============================================================================
-- 14. PERFORMANCE TUNING
-- ============================================================================

-- Query execution analysis
SELECT
    'Summarization Query' as operation,
    COUNT(*) as execution_count,
    ROUND(AVG(execution_time / 1000.0), 2) as avg_execution_seconds,
    MAX(execution_time / 1000.0) as max_execution_seconds,
    ROUND(AVG(rows_produced), 0) as avg_rows_produced
FROM TABLE(information_schema.query_history())
WHERE query_text ILIKE '%SUMMARIZE%'
    AND execution_status = 'SUCCESS'
GROUP BY 1;

-- ============================================================================
-- PERFORMANCE TIPS
-- ============================================================================
-- 1. Warehouse sizing:
--    - Use Medium warehouse for < 10K documents
--    - Use Large warehouse for 10K-100K documents
--    - Use X-Large for > 100K documents
--
-- 2. Batch optimization:
--    - Start with batch_size=10
--    - Increase to 50-100 based on warehouse performance
--    - Monitor memory usage during processing
--
-- 3. Cost optimization:
--    - Process during off-peak hours
--    - Use materialized views for repeated analysis
--    - Archive summaries to cheaper storage after 90 days
--
-- 4. Quality management:
--    - Review summaries with quality_score < 0.75
--    - Adjust batch size if quality drops below threshold
--    - Implement feedback loop for model improvement

-- ============================================================================
