-- ============================================================================
-- Snowflake Cortex AI - Sentiment Analysis Pipeline
-- ============================================================================
-- Complete production-ready pipeline for sentiment analysis
-- Author: Ram Marapally (https://github.com/rammarapally)
-- ============================================================================

-- Setup: Create database and schema
CREATE DATABASE IF NOT EXISTS cortex_ai_demo;
CREATE SCHEMA IF NOT EXISTS cortex_ai_demo.sentiment_analysis;
USE DATABASE cortex_ai_demo;
USE SCHEMA sentiment_analysis;

-- ============================================================================
-- 1. CREATE SOURCE DATA TABLE
-- ============================================================================

CREATE OR REPLACE TABLE customer_reviews (
    review_id INT PRIMARY KEY,
    customer_id INT,
    product_id INT,
    review_text VARCHAR,
    rating INT,
    created_date DATE,
    is_processed BOOLEAN DEFAULT FALSE,
    processed_date TIMESTAMP DEFAULT NULL
);

-- Insert sample review data
INSERT INTO customer_reviews (review_id, customer_id, product_id, review_text, rating, created_date)
VALUES
(1, 101, 1001, 'This product is absolutely amazing! Exceeded all my expectations. Highly recommend!', 5, '2024-01-15'),
(2, 102, 1002, 'Terrible quality. Broke after one week. Complete waste of money.', 1, '2024-01-16'),
(3, 103, 1001, 'Pretty good, does what it says. Nothing spectacular but solid for the price.', 3, '2024-01-17'),
(4, 104, 1003, 'Disappointed with my purchase. Expected much better quality for this price.', 2, '2024-01-18'),
(5, 105, 1002, 'Outstanding service and product! Will definitely order again.', 5, '2024-01-19'),
(6, 106, 1001, 'Average product. Some features work well, others are mediocre.', 3, '2024-01-20'),
(7, 107, 1003, 'Horrible experience. Worst purchase I have made in years.', 1, '2024-01-21'),
(8, 108, 1002, 'Excellent quality and fast shipping. Very satisfied with purchase.', 5, '2024-01-22'),
(9, 109, 1001, 'Not bad, but there are better alternatives available in the market.', 3, '2024-01-23'),
(10, 110, 1003, 'Fantastic product! Worth every penny. Highly recommend to everyone.', 5, '2024-01-24');

-- ============================================================================
-- 2. CREATE SENTIMENT ANALYSIS RESULTS TABLE
-- ============================================================================

CREATE OR REPLACE TABLE sentiment_results (
    result_id INT AUTOINCREMENT,
    review_id INT,
    customer_id INT,
    product_id INT,
    review_text VARCHAR,
    sentiment_score FLOAT,
    sentiment_label VARCHAR,
    confidence_level VARCHAR,
    rating INT,
    sentiment_rating_match BOOLEAN,
    analysis_timestamp TIMESTAMP DEFAULT CURRENT_TIMESTAMP(),
    FOREIGN KEY (review_id) REFERENCES customer_reviews(review_id)
);

-- ============================================================================
-- 3. SENTIMENT ANALYSIS PROCEDURE
-- ============================================================================

CREATE OR REPLACE PROCEDURE analyze_sentiment_batch(batch_size INT DEFAULT 100)
RETURNS TABLE (processed_count INT, avg_sentiment FLOAT, sentiment_distribution VARCHAR)
LANGUAGE SQL
AS
$$
DECLARE
    v_processed_count INT;
    v_avg_sentiment FLOAT;
    v_sentiment_dist VARCHAR;
BEGIN
    -- Perform sentiment analysis on unprocessed reviews
    INSERT INTO sentiment_results (
        review_id,
        customer_id,
        product_id,
        review_text,
        sentiment_score,
        sentiment_label,
        confidence_level,
        rating,
        sentiment_rating_match
    )
    SELECT
        cr.review_id,
        cr.customer_id,
        cr.product_id,
        cr.review_text,
        SENTIMENT(cr.review_text) as sentiment_score,
        CASE
            WHEN SENTIMENT(cr.review_text) >= 0.5 THEN 'Positive'
            WHEN SENTIMENT(cr.review_text) <= -0.5 THEN 'Negative'
            ELSE 'Neutral'
        END as sentiment_label,
        CASE
            WHEN ABS(SENTIMENT(cr.review_text)) >= 0.7 THEN 'High'
            WHEN ABS(SENTIMENT(cr.review_text)) >= 0.4 THEN 'Medium'
            ELSE 'Low'
        END as confidence_level,
        cr.rating,
        CASE
            WHEN (SENTIMENT(cr.review_text) >= 0.5 AND cr.rating >= 4) THEN TRUE
            WHEN (SENTIMENT(cr.review_text) <= -0.5 AND cr.rating <= 2) THEN TRUE
            ELSE FALSE
        END as sentiment_rating_match
    FROM customer_reviews cr
    WHERE cr.is_processed = FALSE
    LIMIT batch_size;

    -- Update processed flag
    UPDATE customer_reviews
    SET is_processed = TRUE,
        processed_date = CURRENT_TIMESTAMP()
    WHERE is_processed = FALSE AND review_id IN (
        SELECT review_id FROM sentiment_results
        WHERE analysis_timestamp >= CURRENT_TIMESTAMP() - INTERVAL '1 minute'
    );

    -- Calculate statistics
    v_processed_count := (SELECT COUNT(*) FROM sentiment_results);
    v_avg_sentiment := (SELECT AVG(sentiment_score) FROM sentiment_results);
    v_sentiment_dist := (
        SELECT CONCAT(
            'Positive: ', COUNT(CASE WHEN sentiment_label = 'Positive' THEN 1 END), ', ',
            'Neutral: ', COUNT(CASE WHEN sentiment_label = 'Neutral' THEN 1 END), ', ',
            'Negative: ', COUNT(CASE WHEN sentiment_label = 'Negative' THEN 1 END)
        )
        FROM sentiment_results
    );

    RETURN TABLE (SELECT v_processed_count, v_avg_sentiment, v_sentiment_dist);
END
$$;

-- ============================================================================
-- 4. EXECUTE SENTIMENT ANALYSIS
-- ============================================================================

-- Run the sentiment analysis pipeline
CALL analyze_sentiment_batch(100);

-- ============================================================================
-- 5. VIEW RESULTS
-- ============================================================================

-- Overall sentiment distribution
SELECT
    sentiment_label,
    COUNT(*) as count,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 2) as percentage,
    ROUND(AVG(sentiment_score), 3) as avg_sentiment_score,
    ROUND(AVG(rating), 2) as avg_product_rating
FROM sentiment_results
GROUP BY sentiment_label
ORDER BY count DESC;

-- Sentiment by product
SELECT
    product_id,
    COUNT(*) as review_count,
    ROUND(AVG(sentiment_score), 3) as avg_sentiment_score,
    ROUND(AVG(rating), 2) as avg_product_rating,
    COUNT(CASE WHEN sentiment_rating_match = TRUE THEN 1 END) as aligned_count,
    ROUND(COUNT(CASE WHEN sentiment_rating_match = TRUE THEN 1 END) * 100.0 / COUNT(*), 2) as alignment_percentage
FROM sentiment_results
GROUP BY product_id
ORDER BY avg_sentiment_score DESC;

-- Detailed review analysis
SELECT
    review_id,
    product_id,
    SUBSTRING(review_text, 1, 50) as review_snippet,
    sentiment_score,
    sentiment_label,
    confidence_level,
    rating,
    CASE
        WHEN sentiment_rating_match THEN 'Aligned'
        ELSE 'Misaligned'
    END as alignment_status,
    analysis_timestamp
FROM sentiment_results
ORDER BY ABS(sentiment_score) DESC;

-- ============================================================================
-- 6. ADVANCED ANALYTICS
-- ============================================================================

-- Sentiment trend over time
SELECT
    DATE_TRUNC('day', created_date) as review_date,
    COUNT(*) as daily_reviews,
    ROUND(AVG(sentiment_score), 3) as daily_avg_sentiment,
    COUNT(CASE WHEN sentiment_label = 'Positive' THEN 1 END) as positive_count,
    COUNT(CASE WHEN sentiment_label = 'Negative' THEN 1 END) as negative_count
FROM sentiment_results sr
JOIN customer_reviews cr ON sr.review_id = cr.review_id
GROUP BY DATE_TRUNC('day', created_date)
ORDER BY review_date;

-- High confidence positive and negative reviews
SELECT
    'Positive' as sentiment_type,
    review_id,
    SUBSTRING(review_text, 1, 75) as review_text,
    sentiment_score,
    confidence_level,
    rating
FROM sentiment_results
WHERE sentiment_label = 'Positive' AND confidence_level = 'High'
UNION ALL
SELECT
    'Negative' as sentiment_type,
    review_id,
    SUBSTRING(review_text, 1, 75) as review_text,
    sentiment_score,
    confidence_level,
    rating
FROM sentiment_results
WHERE sentiment_label = 'Negative' AND confidence_level = 'High'
ORDER BY ABS(sentiment_score) DESC;

-- ============================================================================
-- 7. CREATE MATERIALIZED VIEW FOR DASHBOARDS
-- ============================================================================

CREATE OR REPLACE VIEW sentiment_summary_view AS
SELECT
    sr.review_id,
    sr.customer_id,
    sr.product_id,
    sr.review_text,
    sr.sentiment_score,
    sr.sentiment_label,
    sr.confidence_level,
    sr.rating,
    sr.sentiment_rating_match,
    sr.analysis_timestamp,
    CASE
        WHEN sr.sentiment_score >= 0.7 THEN 'Very Positive'
        WHEN sr.sentiment_score >= 0.4 THEN 'Positive'
        WHEN sr.sentiment_score >= -0.4 THEN 'Neutral'
        WHEN sr.sentiment_score >= -0.7 THEN 'Negative'
        ELSE 'Very Negative'
    END as sentiment_category,
    DATEDIFF('day', cr.created_date, CURRENT_DATE) as days_since_review,
    DATEDIFF('day', cr.created_date, sr.analysis_timestamp) as days_to_process
FROM sentiment_results sr
JOIN customer_reviews cr ON sr.review_id = cr.review_id;

-- ============================================================================
-- 8. COST MONITORING QUERY
-- ============================================================================

-- Estimate credits consumed by sentiment analysis
SELECT
    'SENTIMENT Analysis' as operation,
    COUNT(*) as rows_processed,
    COUNT(*) * 0.0000015 as estimated_credits,
    CURRENT_TIMESTAMP() as execution_time
FROM customer_reviews
WHERE is_processed = TRUE;

-- ============================================================================
-- 9. CLEANUP AND UTILITY FUNCTIONS
-- ============================================================================

-- Reset processed flag for re-analysis
-- UNCOMMENT TO USE:
-- UPDATE customer_reviews SET is_processed = FALSE WHERE is_processed = TRUE;

-- Clear results table
-- UNCOMMENT TO USE:
-- TRUNCATE TABLE sentiment_results;

-- ============================================================================
-- USAGE EXAMPLES
-- ============================================================================

-- Example 1: Analyze specific review
SELECT
    SENTIMENT('This product is fantastic and works perfectly!') as positive_example,
    SENTIMENT('Horrible quality, completely disappointed.') as negative_example,
    SENTIMENT('It is okay, nothing special.') as neutral_example;

-- Example 2: Process streaming/real-time reviews
CREATE OR REPLACE PROCEDURE analyze_single_review(
    p_review_text VARCHAR,
    p_rating INT
)
RETURNS OBJECT
LANGUAGE SQL
AS
$$
    SELECT OBJECT_CONSTRUCT(
        'sentiment_score', SENTIMENT(p_review_text),
        'sentiment_label',
            CASE
                WHEN SENTIMENT(p_review_text) >= 0.5 THEN 'Positive'
                WHEN SENTIMENT(p_review_text) <= -0.5 THEN 'Negative'
                ELSE 'Neutral'
            END,
        'confidence_level',
            CASE
                WHEN ABS(SENTIMENT(p_review_text)) >= 0.7 THEN 'High'
                WHEN ABS(SENTIMENT(p_review_text)) >= 0.4 THEN 'Medium'
                ELSE 'Low'
            END,
        'rating', p_rating,
        'is_aligned',
            CASE
                WHEN (SENTIMENT(p_review_text) >= 0.5 AND p_rating >= 4) THEN TRUE
                WHEN (SENTIMENT(p_review_text) <= -0.5 AND p_rating <= 2) THEN TRUE
                ELSE FALSE
            END
    ) as result;
$$;

-- Call the real-time procedure
CALL analyze_single_review('Amazing product, very happy with my purchase!', 5);

-- ============================================================================
-- PERFORMANCE TIPS
-- ============================================================================
-- 1. Add index on frequently filtered columns:
--    CREATE INDEX idx_product_id ON customer_reviews(product_id);
--    CREATE INDEX idx_created_date ON customer_reviews(created_date);
--
-- 2. Use clustering for large tables:
--    ALTER TABLE customer_reviews CLUSTER BY (product_id, created_date);
--
-- 3. For batch processing, use:
--    - Warehouse size matching your data volume (X-Large for 10M+ rows)
--    - Processing during off-peak hours
--    - Incremental updates with WHERE clauses
--
-- 4. Monitor execution:
--    SELECT * FROM TABLE(information_schema.query_history())
--    WHERE query_type = 'DML' ORDER BY start_time DESC LIMIT 10;

-- ============================================================================
