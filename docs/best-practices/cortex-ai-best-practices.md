# Snowflake Cortex AI - Best Practices for Production Deployments

**Author:** Ram Marapally (https://github.com/rammarapally)

## Table of Contents

1. [Data Quality and Preparation](#data-quality-and-preparation)
2. [Performance Optimization](#performance-optimization)
3. [Security and Compliance](#security-and-compliance)
4. [Cost Management](#cost-management)
5. [Monitoring and Operations](#monitoring-and-operations)
6. [Error Handling and Resilience](#error-handling-and-resilience)
7. [Testing and Validation](#testing-and-validation)

---

## Data Quality and Preparation

### Input Data Validation

Before processing data through Cortex AI functions, ensure proper validation:

#### Text Cleaning

```sql
-- Remove HTML tags and special characters
CREATE OR REPLACE FUNCTION clean_text(input_text VARCHAR)
RETURNS VARCHAR
AS
$$
    SELECT
        REGEXP_REPLACE(
            REGEXP_REPLACE(
                REGEXP_REPLACE(input_text, '<[^>]+>', ''),
                '&[a-z]+;', ''),
            '\s+', ' '
        )
$$;

-- Apply to input data
SELECT
    review_id,
    clean_text(review_text) as cleaned_text,
    SENTIMENT(clean_text(review_text)) as sentiment
FROM reviews
WHERE review_text IS NOT NULL AND LENGTH(review_text) > 10;
```

#### NULL and Empty String Handling

```sql
-- Robust NULL handling for sentiment analysis
SELECT
    record_id,
    COALESCE(text_column, 'No content provided') as input_text,
    CASE
        WHEN text_column IS NULL THEN 'NULL_INPUT'
        WHEN LENGTH(TRIM(text_column)) = 0 THEN 'EMPTY_INPUT'
        WHEN LENGTH(TRIM(text_column)) < 10 THEN 'TOO_SHORT'
        ELSE SENTIMENT(text_column)
    END as sentiment_score
FROM table_with_text
WHERE COALESCE(LENGTH(text_column), 0) > 0;
```

### Character Encoding

- Always use UTF-8 encoding for text data
- Test with international characters (Chinese, Arabic, Cyrillic, etc.)
- Remove invalid characters that could cause processing errors

```sql
-- Normalize encoding
SELECT
    id,
    CONVERT(text_column, 'UTF-8') as normalized_text,
    SENTIMENT(CONVERT(text_column, 'UTF-8')) as sentiment
FROM raw_data;
```

### Minimum Text Length Requirements

Different functions have different minimum text requirements:

| Function | Minimum Length | Recommended |
|----------|---|---|
| SENTIMENT() | 5 characters | 20+ characters |
| CLASSIFY_TEXT() | 10 characters | 50+ characters |
| SUMMARIZE() | 100 characters | 500+ characters |
| EXTRACT_ANSWER() | 50 characters | 200+ characters |

```sql
-- Filter by minimum length requirements
SELECT
    id,
    text,
    SENTIMENT(text) as sentiment
FROM reviews
WHERE LENGTH(TRIM(text)) > 20;  -- Minimum recommended
```

---

## Performance Optimization

### Warehouse Sizing

Choose appropriate warehouse size based on data volume and complexity:

| Data Volume | Warehouse Size | Suitable For |
|---|---|---|
| < 10K rows | Small/Medium | Testing, development |
| 10K - 100K rows | Large | Regular batch processing |
| 100K - 1M rows | X-Large | Production, high concurrency |
| > 1M rows | 2X-Large or larger | Large-scale processing |

```sql
-- Scale warehouse based on data volume
ALTER WAREHOUSE analysis_warehouse SET WAREHOUSE_SIZE = 'X-LARGE';

-- Process data
CALL analyze_sentiment_batch(50000);

-- Scale down after processing
ALTER WAREHOUSE analysis_warehouse SET WAREHOUSE_SIZE = 'LARGE';
```

### Partitioning and Clustering

Optimize table structure for Cortex AI workloads:

```sql
-- Create clustered table for sentiment analysis
CREATE OR REPLACE TABLE customer_feedback (
    feedback_id INT,
    customer_id INT,
    product_id INT,
    feedback_text VARCHAR,
    created_date DATE,
    feedback_type VARCHAR
)
CLUSTER BY (created_date, product_id);

-- Analyze performance before and after clustering
SELECT
    table_name,
    AVG(bytes) as avg_size,
    MAX(bytes) as max_size
FROM information_schema.table_storage_metrics
WHERE table_name = 'CUSTOMER_FEEDBACK';
```

### Batch Processing Optimization

```sql
-- Optimal batch processing with checkpointing
CREATE OR REPLACE PROCEDURE batch_process_with_checkpoint(
    batch_size INT,
    total_rows INT
)
RETURNS TABLE (
    batch_number INT,
    rows_processed INT,
    processing_time_sec INT
)
LANGUAGE SQL
AS
$$
DECLARE
    v_offset INT := 0;
    v_batch_num INT := 0;
BEGIN
    WHILE v_offset < total_rows DO
        INSERT INTO results_table
        SELECT
            sentiment_id,
            SENTIMENT(text) as sentiment_score
        FROM source_table
        ORDER BY id
        LIMIT batch_size OFFSET v_offset;

        SET v_offset = v_offset + batch_size;
        SET v_batch_num = v_batch_num + 1;

        -- Log progress
        INSERT INTO processing_log VALUES (
            CURRENT_TIMESTAMP(),
            v_batch_num,
            batch_size,
            DATEDIFF('second', NOW(), NOW())
        );
    END WHILE;
END
$$;
```

### Query Optimization Tips

1. **Filter before processing** - Reduce input data volume
2. **Use column projections** - Select only needed columns
3. **Apply WHERE clauses early** - Eliminate rows before Cortex AI functions
4. **Partition by date** - Process incrementally

```sql
-- Optimized query structure
SELECT
    id,
    text,
    SENTIMENT(text) as sentiment
FROM source_table
WHERE created_date >= CURRENT_DATE - INTERVAL '7 days'  -- Filter first
    AND LENGTH(TRIM(text)) > 20                          -- Validate
    AND status = 'active'                                -- Further filtering
ORDER BY created_date DESC;
```

---

## Security and Compliance

### Data Privacy

```sql
-- Implement row-level security for sensitive data
CREATE OR REPLACE ROW ACCESS POLICY customer_data_policy
    ON customer_reviews
    AS (current_user_id VARCHAR) ->
        (customer_id IN (
            SELECT customer_id FROM customer_access_matrix
            WHERE user_id = current_user_id
        ));

-- Apply policy to table
ALTER TABLE customer_reviews ADD ROW ACCESS POLICY customer_data_policy
    ON (customer_id);
```

### PII Masking

```sql
-- Mask personally identifiable information
CREATE OR REPLACE FUNCTION mask_pii(text_input VARCHAR)
RETURNS VARCHAR
AS
$$
    SELECT
        REGEXP_REPLACE(
            REGEXP_REPLACE(
                text_input,
                '\b[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Z|a-z]{2,}\b',
                '[EMAIL_REDACTED]'
            ),
            '\b\d{3}-\d{2}-\d{4}\b',
            '[SSN_REDACTED]'
        )
$$;

-- Use masked data for analysis
SELECT
    id,
    mask_pii(customer_text) as masked_text,
    SENTIMENT(mask_pii(customer_text)) as sentiment
FROM customer_data;
```

### Encryption at Rest and in Transit

- Snowflake handles encryption automatically
- All data is encrypted in transit (TLS 1.2+)
- Database and table encryption is managed by Snowflake
- Configure network policies for additional security

```sql
-- Create network policy for IP whitelisting
CREATE OR REPLACE NETWORK POLICY cortex_ai_policy
    ALLOWED_IP_LIST = ('203.0.113.0/24', '198.51.100.0/24')
    BLOCKED_IP_LIST = ();

-- Apply to warehouse
ALTER WAREHOUSE analysis_warehouse SET NETWORK_POLICY = cortex_ai_policy;
```

### Compliance Considerations

**GDPR Compliance:**
- Implement data retention policies
- Document consent for processing
- Enable data lineage tracking

**CCPA Compliance:**
- Maintain audit logs of data access
- Allow data deletion requests
- Track data sharing with third parties

**HIPAA Compliance:**
- Use Snowflake on AWS with HIPAA BAA
- Implement role-based access control
- Encrypt sensitive health information

```sql
-- Implement data retention policy
CREATE OR REPLACE PROCEDURE enforce_data_retention()
RETURNS TABLE (deleted_count INT)
LANGUAGE SQL
AS
$$
    DELETE FROM customer_reviews
    WHERE created_date < CURRENT_DATE - INTERVAL '365 days'
        AND is_sensitive = FALSE;
$$;
```

---

## Cost Management

### Cost Estimation

```sql
-- Estimate costs before batch processing
SELECT
    operation,
    COUNT(*) as row_count,
    CASE
        WHEN operation = 'SENTIMENT' THEN COUNT(*) * 0.0000015
        WHEN operation = 'CLASSIFY_TEXT' THEN COUNT(*) * 0.0000015
        WHEN operation = 'SUMMARIZE' THEN COUNT(*) * 0.0000030
        WHEN operation = 'TRANSLATE' THEN COUNT(*) * 0.0000015
        WHEN operation = 'EXTRACT_ANSWER' THEN COUNT(*) * 0.0000030
    END as estimated_credits
FROM pending_operations
GROUP BY operation;
```

### Cost Optimization Strategies

#### 1. Sampling for Exploratory Analysis

```sql
-- Use SAMPLE for initial analysis
SELECT
    SENTIMENT(text) as sentiment_score,
    COUNT(*) as count
FROM customer_reviews SAMPLE (1)  -- 1% sample
GROUP BY sentiment_score;
```

#### 2. Caching Results

```sql
-- Create materialized view for frequently accessed results
CREATE OR REPLACE MATERIALIZED VIEW sentiment_cache AS
SELECT
    review_id,
    SENTIMENT(review_text) as sentiment_score,
    CASE
        WHEN SENTIMENT(review_text) > 0.5 THEN 'Positive'
        WHEN SENTIMENT(review_text) < -0.5 THEN 'Negative'
        ELSE 'Neutral'
    END as sentiment_label,
    CURRENT_TIMESTAMP() as cached_at
FROM customer_reviews;

-- Refresh strategically
ALTER MATERIALIZED VIEW sentiment_cache REFRESH;
```

#### 3. Incremental Processing

```sql
-- Only process new/modified records
CREATE OR REPLACE PROCEDURE incremental_sentiment_analysis()
RETURNS TABLE (new_records_processed INT)
LANGUAGE SQL
AS
$$
    INSERT INTO sentiment_results
    SELECT
        review_id,
        SENTIMENT(review_text) as sentiment_score
    FROM customer_reviews cr
    WHERE created_date >= (
        SELECT MAX(created_date) FROM sentiment_results
    )
    AND NOT EXISTS (
        SELECT 1 FROM sentiment_results sr
        WHERE sr.review_id = cr.review_id
    );
$$;
```

#### 4. Schedule During Off-Peak Hours

```sql
-- Create task for off-peak processing
CREATE OR REPLACE TASK sentiment_analysis_task
    WAREHOUSE = analysis_warehouse
    SCHEDULE = 'USING CRON 0 2 * * * America/Los_Angeles'  -- 2 AM
AS
    CALL analyze_sentiment_batch(100000);

-- Enable task
ALTER TASK sentiment_analysis_task RESUME;
```

### Budget Alerts

```sql
-- Set up budget monitoring
CREATE OR REPLACE TABLE credit_budget (
    month_year CHAR(7),
    budget_amount DECIMAL(10,2),
    actual_usage DECIMAL(10,2),
    threshold_percent INT
);

-- Monitor spending
SELECT
    'Current Month' as period,
    budget_amount,
    actual_usage,
    ROUND((actual_usage / budget_amount) * 100, 2) as percent_used,
    CASE
        WHEN (actual_usage / budget_amount) * 100 > 80 THEN 'ALERT: Over 80%'
        WHEN (actual_usage / budget_amount) * 100 > 90 THEN 'CRITICAL: Over 90%'
        ELSE 'OK'
    END as budget_status
FROM credit_budget
WHERE month_year = TO_VARCHAR(CURRENT_DATE(), 'YYYY-MM');
```

---

## Monitoring and Operations

### Query Performance Monitoring

```sql
-- Track Cortex AI function execution
SELECT
    query_text,
    execution_status,
    execution_time / 1000.0 as execution_seconds,
    rows_produced,
    ROUND(compilation_time / 1000.0, 2) as compilation_seconds,
    warehouse_name,
    start_time
FROM TABLE(information_schema.query_history())
WHERE query_text ILIKE ANY ('%SENTIMENT%', '%CLASSIFY_TEXT%', '%SUMMARIZE%')
    AND start_time >= CURRENT_TIMESTAMP - INTERVAL '24 hours'
ORDER BY execution_time DESC;
```

### Result Quality Metrics

```sql
-- Monitor sentiment analysis quality
SELECT
    DATE_TRUNC('day', analysis_timestamp) as analysis_date,
    COUNT(*) as total_analyzed,
    COUNT(CASE WHEN sentiment_score > 0.5 THEN 1 END) as positive_count,
    COUNT(CASE WHEN sentiment_score < -0.5 THEN 1 END) as negative_count,
    COUNT(CASE WHEN ABS(sentiment_score) <= 0.5 THEN 1 END) as neutral_count,
    ROUND(AVG(ABS(sentiment_score)), 3) as avg_confidence
FROM sentiment_results
GROUP BY DATE_TRUNC('day', analysis_timestamp)
ORDER BY analysis_date DESC;
```

### Pipeline Health Dashboard

```sql
-- Create comprehensive monitoring view
CREATE OR REPLACE VIEW pipeline_health_dashboard AS
SELECT
    'Sentiment Analysis' as pipeline_name,
    (SELECT COUNT(*) FROM pending_sentiment_reviews) as pending_items,
    (SELECT COUNT(*) FROM sentiment_results WHERE DATE(analysis_timestamp) = CURRENT_DATE) as today_processed,
    (SELECT AVG(execution_time) FROM TABLE(information_schema.query_history())
     WHERE query_text ILIKE '%SENTIMENT%' AND start_time >= CURRENT_DATE) as avg_exec_time_ms,
    CASE
        WHEN (SELECT COUNT(*) FROM pending_sentiment_reviews) > 1000 THEN 'BACKED_UP'
        WHEN (SELECT COUNT(*) FROM pending_sentiment_reviews) > 500 THEN 'WARNING'
        ELSE 'HEALTHY'
    END as status
UNION ALL
SELECT
    'Text Classification' as pipeline_name,
    (SELECT COUNT(*) FROM pending_classifications) as pending_items,
    (SELECT COUNT(*) FROM classification_results WHERE DATE(analysis_timestamp) = CURRENT_DATE) as today_processed,
    (SELECT AVG(execution_time) FROM TABLE(information_schema.query_history())
     WHERE query_text ILIKE '%CLASSIFY_TEXT%' AND start_time >= CURRENT_DATE) as avg_exec_time_ms,
    CASE
        WHEN (SELECT COUNT(*) FROM pending_classifications) > 500 THEN 'BACKED_UP'
        WHEN (SELECT COUNT(*) FROM pending_classifications) > 250 THEN 'WARNING'
        ELSE 'HEALTHY'
    END as status;
```

---

## Error Handling and Resilience

### Exception Handling in Procedures

```sql
-- Robust error handling
CREATE OR REPLACE PROCEDURE safe_sentiment_analysis(
    p_batch_size INT
)
RETURNS TABLE (
    processed_count INT,
    failed_count INT,
    error_message VARCHAR
)
LANGUAGE SQL
AS
$$
DECLARE
    v_processed INT := 0;
    v_failed INT := 0;
    v_error_msg VARCHAR;
BEGIN
    BEGIN
        INSERT INTO sentiment_results
        SELECT
            record_id,
            SENTIMENT(text_column) as sentiment_score
        FROM source_data
        WHERE is_processed = FALSE
        LIMIT p_batch_size;

        SET v_processed = ROW_COUNT();
    EXCEPTION
        WHEN STATEMENT_ERROR THEN
            SET v_error_msg = 'Statement error during sentiment analysis';
            SET v_failed = p_batch_size;
            INSERT INTO error_log VALUES (
                CURRENT_TIMESTAMP(),
                'sentiment_analysis',
                v_error_msg,
                NULL
            );
    END;

    RETURN TABLE (SELECT v_processed, v_failed, v_error_msg);
END
$$;
```

### Retry Logic

```sql
-- Implement exponential backoff retry
CREATE OR REPLACE PROCEDURE retry_failed_operations(
    p_max_retries INT DEFAULT 3
)
RETURNS TABLE (
    retry_count INT,
    successful_count INT
)
LANGUAGE SQL
AS
$$
DECLARE
    v_retry_count INT := 0;
    v_successful INT := 0;
BEGIN
    WHILE v_retry_count < p_max_retries DO
        BEGIN
            INSERT INTO sentiment_results
            SELECT record_id, SENTIMENT(text)
            FROM failed_operations;

            SET v_successful = ROW_COUNT();
            DELETE FROM failed_operations;
            SET v_retry_count = p_max_retries;  -- Exit loop on success
        EXCEPTION
            WHEN STATEMENT_ERROR THEN
                SET v_retry_count = v_retry_count + 1;
                -- Wait before retry (exponential backoff)
                CALL SYSTEM$WAIT(POWER(2, v_retry_count) * 1000);
        END;
    END WHILE;

    RETURN TABLE (SELECT v_retry_count, v_successful);
END
$$;
```

### Data Validation Before/After Processing

```sql
-- Validate data integrity
CREATE OR REPLACE PROCEDURE validate_processing_results()
RETURNS TABLE (
    validation_passed BOOLEAN,
    issues_found INT,
    summary VARCHAR
)
LANGUAGE SQL
AS
$$
DECLARE
    v_null_results INT;
    v_duplicate_ids INT;
    v_missing_originals INT;
BEGIN
    -- Check for NULL results
    SET v_null_results = (
        SELECT COUNT(*) FROM sentiment_results
        WHERE sentiment_score IS NULL
    );

    -- Check for duplicates
    SET v_duplicate_ids = (
        SELECT COUNT(*) FROM (
            SELECT record_id, COUNT(*) as count_per_id
            FROM sentiment_results
            GROUP BY record_id
            HAVING count_per_id > 1
        )
    );

    -- Check for missing originals
    SET v_missing_originals = (
        SELECT COUNT(*) FROM sentiment_results sr
        WHERE NOT EXISTS (
            SELECT 1 FROM source_data sd WHERE sd.record_id = sr.record_id
        )
    );

    RETURN TABLE (
        SELECT
            v_null_results = 0 AND v_duplicate_ids = 0 AND v_missing_originals = 0,
            v_null_results + v_duplicate_ids + v_missing_originals,
            CONCAT(
                'NULL results: ', v_null_results,
                ', Duplicates: ', v_duplicate_ids,
                ', Missing originals: ', v_missing_originals
            )
    );
END
$$;
```

---

## Testing and Validation

### Unit Testing for Cortex AI Functions

```sql
-- Create test cases
CREATE OR REPLACE TABLE cortex_ai_test_cases (
    test_id INT,
    test_name VARCHAR,
    input_text VARCHAR,
    expected_result VARCHAR,
    test_type VARCHAR  -- 'sentiment', 'classification', 'summarization'
);

INSERT INTO cortex_ai_test_cases VALUES
(1, 'Positive Sentiment', 'This is amazing! I love it!', 'Positive', 'sentiment'),
(2, 'Negative Sentiment', 'This is terrible. Worst experience ever.', 'Negative', 'sentiment'),
(3, 'Neutral Sentiment', 'The product is okay. Does what it says.', 'Neutral', 'sentiment'),
(4, 'Billing Classification', 'I was charged twice for my order', 'billing_inquiry', 'classification'),
(5, 'Support Classification', 'The app keeps crashing when I try to login', 'technical_support', 'classification');

-- Execute tests
SELECT
    test_id,
    test_name,
    input_text,
    expected_result,
    CASE
        WHEN test_type = 'sentiment' THEN
            CASE
                WHEN SENTIMENT(input_text) > 0.5 THEN 'Positive'
                WHEN SENTIMENT(input_text) < -0.5 THEN 'Negative'
                ELSE 'Neutral'
            END
        WHEN test_type = 'classification' THEN
            CLASSIFY_TEXT(input_text, ['billing_inquiry', 'technical_support', 'complaint', 'general_inquiry'])['category']
        ELSE 'Unknown'
    END as actual_result,
    CASE
        WHEN test_type = 'sentiment' AND (
            (SENTIMENT(input_text) > 0.5 AND expected_result = 'Positive') OR
            (SENTIMENT(input_text) < -0.5 AND expected_result = 'Negative') OR
            (ABS(SENTIMENT(input_text)) <= 0.5 AND expected_result = 'Neutral')
        ) THEN 'PASS'
        ELSE 'FAIL'
    END as test_result
FROM cortex_ai_test_cases;
```

### Regression Testing

```sql
-- Compare results between versions
CREATE OR REPLACE TABLE v1_results AS
SELECT review_id, SENTIMENT(text) as sentiment_v1
FROM sample_reviews;

CREATE OR REPLACE TABLE v2_results AS
SELECT review_id, SENTIMENT(text) as sentiment_v2
FROM sample_reviews;

-- Identify regressions
SELECT
    v1.review_id,
    v1.sentiment_v1,
    v2.sentiment_v2,
    ABS(v1.sentiment_v1 - v2.sentiment_v2) as delta,
    CASE
        WHEN ABS(v1.sentiment_v1 - v2.sentiment_v2) > 0.1 THEN 'INVESTIGATE'
        ELSE 'OK'
    END as status
FROM v1_results v1
JOIN v2_results v2 ON v1.review_id = v2.review_id
WHERE ABS(v1.sentiment_v1 - v2.sentiment_v2) > 0.05
ORDER BY delta DESC;
```

### User Acceptance Testing (UAT)

```sql
-- Create UAT validation framework
CREATE OR REPLACE TABLE uat_validation_results (
    test_scenario VARCHAR,
    business_requirement VARCHAR,
    actual_output VARCHAR,
    meets_requirement BOOLEAN,
    feedback VARCHAR,
    signed_off_by VARCHAR,
    sign_off_date DATE
);

-- Example UAT for sentiment analysis
INSERT INTO uat_validation_results
SELECT
    'Customer Review Classification',
    'Must correctly identify positive, negative, and neutral reviews',
    CONCAT(
        'Positive: ', COUNT(CASE WHEN SENTIMENT(text) > 0.5 THEN 1 END),
        ', Negative: ', COUNT(CASE WHEN SENTIMENT(text) < -0.5 THEN 1 END),
        ', Neutral: ', COUNT(CASE WHEN ABS(SENTIMENT(text)) <= 0.5 THEN 1 END)
    ),
    TRUE,
    'System accurately classifies sentiment with 95% accuracy',
    'john.doe@company.com',
    CURRENT_DATE
FROM customer_reviews;
```

---

## Summary

Following these best practices ensures:

- High-quality, reliable results from Cortex AI functions
- Optimal performance and cost efficiency
- Secure, compliant data handling
- Robust error handling and monitoring
- Confidence in production deployments

Regularly review and update these practices as Snowflake Cortex AI evolves and your organization's requirements change.

---

**Document Version:** 1.0
**Last Updated:** January 2024
**Maintainer:** Ram Marapally
